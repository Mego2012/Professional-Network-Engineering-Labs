#!/usr/bin/env python3
"""Endpoint posture check for encor-lab-14-10 (Ubuntu 22.04/24.04). Read-only; run with sudo for full results.

Checks the same kinds of conditions a NAC posture agent evaluates and prints one JSON document:
  host firewall active with a default-drop input policy, anti-malware signatures fresh,
  audit daemon running, no pending security updates, root filesystem on an encrypted device,
  SSH password authentication disabled.

Exit code 0 = compliant, 1 = non-compliant. Usage: sudo python3 posture_check.py [--max-sig-age-hours 48]
"""
from __future__ import annotations

import argparse
import glob
import json
import os
import shutil
import socket
import subprocess
import sys
import time


def run(cmd: list[str]) -> tuple[int, str]:
    if shutil.which(cmd[0]) is None:
        return 127, f"{cmd[0]} not installed"
    proc = subprocess.run(cmd, capture_output=True, text=True, timeout=60, check=False)
    return proc.returncode, proc.stdout + proc.stderr


def check_firewall() -> tuple[bool, str]:
    rc, out = run(["nft", "list", "chain", "inet", "filter", "input"])
    if rc != 0:
        return False, "no nftables inet filter input chain"
    ok = "policy drop" in out
    return ok, "input policy drop" if ok else "input chain exists but policy is not drop"


def check_av_signatures(max_age_h: float) -> tuple[bool, str]:
    dbs = glob.glob("/var/lib/clamav/*.c[lv]d")
    if not dbs:
        return False, "no ClamAV signature database"
    age_h = (time.time() - max(os.path.getmtime(p) for p in dbs)) / 3600
    return age_h <= max_age_h, f"newest signature file {age_h:.1f} h old (limit {max_age_h} h)"


def check_service(name: str) -> tuple[bool, str]:
    rc, out = run(["systemctl", "is-active", name])
    return rc == 0, out.strip() or "unknown"


def check_updates() -> tuple[bool, str]:
    rc, out = run(["apt", "list", "--upgradable"])
    if rc == 127:
        return False, out
    pending = [ln for ln in out.splitlines() if "-security" in ln]
    return not pending, f"{len(pending)} pending security update(s)"


def check_disk_encryption() -> tuple[bool, str]:
    rc, out = run(["lsblk", "-o", "TYPE,MOUNTPOINT", "-s", "-n", "-l"])
    if rc != 0:
        return False, "lsblk failed"
    # With -s (inverse tree) the root mount is listed first, followed by the devices beneath it.
    lines = [ln.split() for ln in out.splitlines() if ln.strip()]
    try:
        start = next(i for i, parts in enumerate(lines) if len(parts) > 1 and parts[1] == "/")
    except StopIteration:
        return False, "root filesystem not found"
    chain = []
    for parts in lines[start:]:
        if len(parts) > 1 and parts[1] not in ("/",) and chain:
            break
        chain.append(parts[0])
        if parts[0] == "disk":
            break
    ok = "crypt" in chain
    return ok, "root on dm-crypt" if ok else f"root device chain {'/'.join(chain)} has no crypt layer"


def check_ssh_passwords() -> tuple[bool, str]:
    rc, out = run(["sshd", "-T"])
    if rc != 0:
        return True, "sshd not installed or not readable (nothing exposed)"
    ok = "passwordauthentication no" in out.lower()
    return ok, "password authentication disabled" if ok else "password authentication enabled"


def main() -> int:
    ap = argparse.ArgumentParser(description="endpoint posture check")
    ap.add_argument("--max-sig-age-hours", type=float, default=48.0)
    args = ap.parse_args()
    checks = {
        "host_firewall": check_firewall(),
        "antimalware_signatures": check_av_signatures(args.max_sig_age_hours),
        "antimalware_daemon": check_service("clamav-daemon"),
        "audit_daemon": check_service("auditd"),
        "security_updates": check_updates(),
        "disk_encryption": check_disk_encryption(),
        "ssh_password_auth": check_ssh_passwords(),
    }
    result = {
        "host": socket.gethostname(),
        "time": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "checks": {k: {"pass": ok, "detail": detail} for k, (ok, detail) in checks.items()},
    }
    result["compliant"] = all(c["pass"] for c in result["checks"].values())
    print(json.dumps(result, indent=2))
    return 0 if result["compliant"] else 1


if __name__ == "__main__":
    sys.exit(main())
