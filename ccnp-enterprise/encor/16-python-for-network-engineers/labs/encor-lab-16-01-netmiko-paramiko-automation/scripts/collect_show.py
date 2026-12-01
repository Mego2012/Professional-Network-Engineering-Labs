#!/usr/bin/env python3
"""Collect show-command output from many devices concurrently with Netmiko.

Read-only: only exec-mode show commands are sent. Results are written as one JSON file
per device (raw text, plus structured data when --textfsm is used and a template exists).

Examples
  python3 collect_show.py --dry-run
  python3 collect_show.py --limit routers -c "show ip interface brief" -c "show version" --textfsm
"""
from __future__ import annotations

import argparse
import json
import sys
from concurrent.futures import ThreadPoolExecutor, as_completed
from datetime import datetime, timezone
from pathlib import Path

from netlab_common import Device, get_credentials, load_inventory, netmiko_params, warn

DEFAULT_COMMANDS = ["show version", "show ip interface brief"]


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    here = Path(__file__).resolve().parent
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("-i", "--inventory", type=Path, default=here / "inventory.yaml")
    p.add_argument("-l", "--limit", action="append", help="device name or group (repeatable)")
    p.add_argument("-c", "--command", action="append", dest="commands", help="show command (repeatable)")
    p.add_argument("--textfsm", action="store_true", help="also return TextFSM-parsed data")
    p.add_argument("-w", "--workers", type=int, default=5, help="parallel sessions (default 5, max 20)")
    p.add_argument("-t", "--timeout", type=int, default=10, help="connect timeout in seconds (default 10)")
    p.add_argument("--read-timeout", type=int, default=60, help="per-command read timeout (default 60)")
    p.add_argument("-o", "--output-dir", type=Path, default=here / "output")
    p.add_argument("--dry-run", action="store_true", help="list targets and commands, do not connect")
    p.add_argument("--no-strict-host-key", action="store_true",
                   help="accept unknown SSH host keys (lab only; prints a warning)")
    args = p.parse_args(argv)
    args.commands = args.commands or DEFAULT_COMMANDS
    if not 1 <= args.workers <= 20:
        p.error("--workers must be between 1 and 20")
    bad = [c for c in args.commands if not c.strip().lower().startswith("show ")]
    if bad:
        p.error(f"only show commands are allowed: {bad}")
    return args


def collect(dev: Device, args: argparse.Namespace, creds) -> dict:
    # Imported here so --dry-run and --help work without netmiko installed.
    from netmiko import ConnectHandler, NetmikoAuthenticationException, NetmikoTimeoutException

    result: dict = {"device": dev.name, "host": dev.host, "ok": False, "commands": {}}
    params = netmiko_params(dev, creds, args.timeout, strict_host_key=not args.no_strict_host_key)
    try:
        with ConnectHandler(**params) as conn:
            result["prompt"] = conn.find_prompt()
            for cmd in args.commands:
                raw = conn.send_command(cmd, read_timeout=args.read_timeout)
                entry: dict = {"raw": raw}
                if args.textfsm:
                    parsed = conn.send_command(cmd, read_timeout=args.read_timeout, use_textfsm=True)
                    # Netmiko returns the raw string when no template matches.
                    entry["parsed"] = parsed if isinstance(parsed, list) else None
                result["commands"][cmd] = entry
        result["ok"] = True
    except NetmikoTimeoutException as exc:
        result["error"] = f"timeout: {exc}"
    except NetmikoAuthenticationException as exc:
        result["error"] = f"authentication failed: {exc}"
    except Exception as exc:  # noqa: BLE001 - report any per-device failure and continue with the others
        result["error"] = f"{type(exc).__name__}: {exc}"
    return result


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    devices = load_inventory(args.inventory, args.limit)
    if not devices:
        print("no devices matched the inventory/limit", file=sys.stderr)
        return 2
    if args.dry_run:
        print("DRY RUN - no connections will be made")
        for d in devices:
            print(f"  {d.name:<6} {d.host:<15} {d.device_type}")
        for c in args.commands:
            print(f"  command: {c}")
        return 0
    if args.no_strict_host_key:
        warn("SSH host keys will NOT be verified. Use only in an isolated lab.")
    try:
        creds = get_credentials()
    except RuntimeError as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 2
    args.output_dir.mkdir(parents=True, exist_ok=True)
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    failures = 0
    with ThreadPoolExecutor(max_workers=args.workers) as pool:
        futures = {pool.submit(collect, d, args, creds): d for d in devices}
        for fut in as_completed(futures):
            res = fut.result()
            out = args.output_dir / f"{res['device']}_{stamp}.json"
            out.write_text(json.dumps(res, indent=2), encoding="utf-8")
            status = "OK " if res["ok"] else "ERR"
            print(f"[{status}] {res['device']:<6} -> {out.name}" + ("" if res["ok"] else f"  ({res['error']})"))
            failures += 0 if res["ok"] else 1
    print(f"{len(devices) - failures}/{len(devices)} devices collected")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
