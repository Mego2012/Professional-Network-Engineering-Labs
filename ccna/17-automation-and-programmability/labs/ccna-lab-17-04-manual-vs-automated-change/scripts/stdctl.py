#!/usr/bin/env python3
"""Lab 17-04 - apply and audit the operations standard over SSH with Netmiko.

  stdctl.py validate                       offline: check standard/ops-standard.yaml
  stdctl.py render --device R1             offline: print the lines for one router
  stdctl.py check --label manual           read running-config, count deviations, save results/deviations-<label>.json
  stdctl.py apply                          push only what is missing/unexpected, in parallel, and time it
  stdctl.py report                         compare methods from results/timings.csv + deviations files

Credentials: IOS_USER and IOS_PASSWORD environment variables (getpass prompt if the password is unset).
Exit codes: 0 ok / compliant, 2 deviations found, 3 invalid standard, 4 device error.
"""
from __future__ import annotations

import argparse
import csv
import getpass
import json
import os
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from opsstd import compliance, load_standard, read_timings, render_lines, summarise, validate_standard

LAB = Path(__file__).resolve().parent.parent
RESULTS = LAB / "results"


def credentials() -> tuple[str, str]:
    user = os.environ.get("IOS_USER", "netadmin")
    password = os.environ.get("IOS_PASSWORD") or getpass.getpass(f"SSH password for {user}: ")
    return user, password


def connect(host: str, user: str, password: str):
    from netmiko import ConnectHandler  # imported here so offline commands work without netmiko

    return ConnectHandler(device_type="cisco_ios", host=host, username=user, password=password,
                          secret=password, timeout=15)


def check_one(doc: dict, name: str, creds: tuple[str, str]) -> dict:
    with connect(doc["devices"][name]["host"], *creds) as conn:
        running = conn.send_command("show running-config")
    return compliance(doc, name, running)


def apply_one(doc: dict, name: str, creds: tuple[str, str]) -> dict:
    start = time.perf_counter()
    with connect(doc["devices"][name]["host"], *creds) as conn:
        before = compliance(doc, name, conn.send_command("show running-config"))
        commands = before["missing"] + [f"no {ln}" for ln in before["unexpected"]]
        if commands:
            conn.send_config_set(commands)
            conn.save_config()
        after = compliance(doc, name, conn.send_command("show running-config"))
    return {"device": name, "sent": commands, "after": after, "seconds": round(time.perf_counter() - start, 1)}


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("command", choices=["validate", "render", "check", "apply", "report"])
    ap.add_argument("--standard", default=str(LAB / "standard" / "ops-standard.yaml"))
    ap.add_argument("--device", help="limit to one device")
    ap.add_argument("--label", default="manual", help="name for the deviations file written by 'check'")
    ap.add_argument("--workers", type=int, default=10, help="parallel SSH sessions for 'apply'")
    ap.add_argument("--timings", default=str(RESULTS / "timings.csv"))
    ap.add_argument("--fleet", type=int, default=500, help="fleet size for the projection in 'report'")
    args = ap.parse_args()

    doc = load_standard(args.standard)
    problems = validate_standard(doc)
    if problems:
        for p in problems:
            print(f"INVALID {p}")
        return 3
    names = [args.device] if args.device else sorted(doc["devices"])

    if args.command == "validate":
        print(f"standard OK: {len(names)} device(s), {len(render_lines(doc, names[0]))} line(s) per device")
        return 0
    if args.command == "render":
        for name in names:
            print(f"! {name}")
            print("\n".join(render_lines(doc, name)))
        return 0
    if args.command == "report":
        timings = read_timings(args.timings)
        devs = {}
        for f in RESULTS.glob("deviations-*.json"):
            devs[f.stem.removeprefix("deviations-")] = json.loads(f.read_text(encoding="utf-8"))
        print(f"{'method':<10}{'devices':>8}{'s/device':>10}{'error rate':>12}{f'hours for {args.fleet}':>16}")
        for row in summarise(timings, devs, fleet=args.fleet, workers=args.workers):
            print(f"{row['method']:<10}{row['devices']:>8}{row['mean_seconds']:>10}{row['error_rate']:>12.0%}"
                  f"{row['projected_hours']:>16}")
        return 0

    creds = credentials()
    try:
        with ThreadPoolExecutor(max_workers=args.workers) as pool:
            if args.command == "check":
                reports = list(pool.map(lambda n: check_one(doc, n, creds), names))
            else:
                wall = time.perf_counter()
                results = list(pool.map(lambda n: apply_one(doc, n, creds), names))
                wall = round(time.perf_counter() - wall, 1)
    except Exception as exc:  # report any SSH/Netmiko failure cleanly and exit 4
        print(f"ERROR device communication failed: {exc}")
        return 4

    RESULTS.mkdir(exist_ok=True)
    if args.command == "check":
        for r in reports:
            state = "COMPLIANT" if r["compliant"] else f"{r['deviations']} DEVIATION(S)"
            print(f"{r['device']}: {state}")
            for ln in r["missing"]:
                print(f"   missing     {ln}")
            for ln in r["unexpected"]:
                print(f"   unexpected  {ln}")
        out = RESULTS / f"deviations-{args.label}.json"
        out.write_text(json.dumps({r["device"]: r["deviations"] for r in reports}, indent=2), encoding="utf-8")
        print(f"saved {out.relative_to(LAB)}")
        return 0 if all(r["compliant"] for r in reports) else 2

    new_file = not Path(args.timings).exists()
    with open(args.timings, "a", encoding="utf-8", newline="") as fh:
        writer = csv.writer(fh)
        if new_file:
            writer.writerow(["method", "host", "seconds"])
        for r in results:
            writer.writerow(["netmiko", r["device"], r["seconds"]])
            state = "compliant" if r["after"]["compliant"] else f"{r['after']['deviations']} deviation(s) left"
            print(f"{r['device']}: sent {len(r['sent'])} line(s) in {r['seconds']} s -> {state}")
    print(f"wall-clock for {len(results)} device(s) with {args.workers} worker(s): {wall} s")
    return 0 if all(r["after"]["compliant"] for r in results) else 2


if __name__ == "__main__":
    sys.exit(main())
