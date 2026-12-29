#!/usr/bin/env python3
"""Zero Trust SSH certificate broker (policy decision point) for Security+ lab 01-05.

  zt_cert_broker.py <requests.json> [--ca ca_key] [--log access.log] [--out certs/]

For each access request the broker verifies explicitly (MFA, device inventory and health), grants least
privilege (only principals of roles the user holds, shortest allowed lifetime), and records every decision in the
hash-chained accounting log. With --ca it signs the user's public key with ssh-keygen (short-lived OpenSSH user
certificate). Without --ca it only prints decisions (dry run).
"""
from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from hashchain_log import append  # noqa: E402

DATA = HERE.parent / "data"


def decide(req: dict, inv: dict, rm: dict) -> tuple[str, list[str], int, list[str]]:
    reasons: list[str] = []
    user = rm["users"].get(req["user"])
    dev = inv.get(req["device"])
    pol = rm["posture"]
    if not user:
        return "DENY", [], 0, ["unknown user"]
    if not (req.get("mfa") and user["mfa_enrolled"]):
        reasons.append("authentication: MFA not satisfied")
    if not dev:
        reasons.append("device not in inventory")
    else:
        if pol["require_managed"] and not dev["managed"]:
            reasons.append("device unmanaged")
        if dev["os_patch_age_days"] > pol["max_patch_age_days"]:
            reasons.append(f"device health: patches {dev['os_patch_age_days']} days old")
        if pol["require_disk_encryption"] and not dev["disk_encrypted"]:
            reasons.append("device health: disk not encrypted")
        if pol["require_edr"] and not dev["edr_running"]:
            reasons.append("device health: EDR not running")
        if dev["owner"] != req["user"]:
            reasons.append(f"device assigned to {dev['owner']}")
    if reasons:
        return "DENY", [], 0, reasons
    allowed = {p for r in user["roles"] for p in rm["roles"][r]["principals"]}
    granted = [p for p in req["principals"] if p in allowed]
    dropped = [p for p in req["principals"] if p not in allowed]
    if not granted:
        return "DENY", [], 0, ["no requested principal is authorised"]
    max_h = min(rm["roles"][r]["max_hours"] for r in user["roles"]
                if set(rm["roles"][r]["principals"]) & set(granted))
    hours = min(req["hours"], max_h)
    if dropped:
        reasons.append("least privilege: dropped " + ",".join(dropped))
    if hours < req["hours"]:
        reasons.append(f"lifetime capped to {hours}h")
    return "ALLOW", granted, hours, reasons


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("requests")
    ap.add_argument("--ca")
    ap.add_argument("--log", default="access.log")
    ap.add_argument("--out", default="certs")
    a = ap.parse_args(argv)
    inv = json.loads((DATA / "device-inventory.json").read_text())
    rm = json.loads((DATA / "role-map.json").read_text())
    reqs = json.loads(Path(a.requests).read_text())
    out = Path(a.out)
    for r in reqs:
        verdict, princ, hours, why = decide(r, inv, rm)
        print(f"{r['id']}  {verdict:<5} {r['user']:<7} {r['device']:<8} "
              f"{','.join(princ) or '-':<8} {str(hours) + 'h' if hours else '-':<4} {'; '.join(why)}")
        rec = {"event": "cert_request", "req": r["id"], "user": r["user"], "device": r["device"],
               "decision": verdict, "principals": princ, "hours": hours, "reasons": why}
        if verdict == "ALLOW" and a.ca:
            if not shutil.which("ssh-keygen"):
                sys.exit("ssh-keygen not found")
            out.mkdir(exist_ok=True)
            key = out / f"{r['user']}-{r['id']}"
            if not key.exists():
                subprocess.run(["ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-C", f"{r['user']}@{r['device']}",
                                "-f", str(key)], check=True)       # lab only: in real use the user sends a public key
            subprocess.run(["ssh-keygen", "-q", "-s", a.ca, "-I", f"{r['user']}-{r['id']}", "-n", ",".join(princ),
                            "-V", f"+{hours}h", "-O", "clear", "-O", "permit-pty",
                            f"{key}.pub"], check=True)
            rec["cert"] = f"{key.name}-cert.pub"
        append(Path(a.log), rec)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
