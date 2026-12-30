#!/usr/bin/env python3
"""Build an asset inventory and a posture verdict per endpoint from osquery/MDM data (lab 05-02).

Posture policy (lab values, set by Corp's endpoint standard):
  R1 supported OS: Ubuntu >= 24.04            R2 full-disk encryption on
  R3 host firewall has rules                  R4 EDR agent running
  R5 MDM enrolled and checked in <= 14 days   R6 corporate ownership (personal devices -> limited access)
Usage: python3 posture_inventory.py ../data/fleet-snapshot.json --today 2026-12-30
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import sys

MIN_OS = (24, 4)
CHECKIN_DAYS = 14


def version_tuple(v: str) -> tuple[int, ...]:
    return tuple(int(p) for p in v.split(".")[:2])


def assess(host: dict, today: dt.date) -> tuple[str, list[str]]:
    failed: list[str] = []
    if host["os"]["name"] != "Ubuntu" or version_tuple(host["os"]["version"]) < MIN_OS:
        failed.append("R1 unsupported OS version")
    if not host["disk_encrypted"]:
        failed.append("R2 disk not encrypted")
    if host["firewall_rules"] <= 0:
        failed.append("R3 host firewall has no rules")
    if not host["edr_running"]:
        failed.append("R4 EDR agent not running")
    mdm = host["mdm"]
    if not mdm["enrolled"]:
        failed.append("R5 not MDM-enrolled")
    elif (today - dt.date.fromisoformat(mdm["last_checkin"])).days > CHECKIN_DAYS:
        failed.append("R5 MDM check-in stale")
    if mdm["ownership"] != "corporate":
        return "byod-limited", failed
    return ("compliant" if not failed else "non-compliant"), failed


def unmanaged(data: dict) -> list[str]:
    known = {h["hostname"] for h in data["hosts"]}
    return sorted(set(data["dhcp_seen"]) - known)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("snapshot")
    ap.add_argument("--today", default=dt.date.today().isoformat())
    a = ap.parse_args()
    data = json.load(open(a.snapshot, encoding="utf-8"))
    today = dt.date.fromisoformat(a.today)
    print(f"{'host':<11} {'owner':<6} {'os':<14} {'status':<14} failed requirements")
    for h in data["hosts"]:
        status, failed = assess(h, today)
        print(f"{h['hostname']:<11} {h['owner']:<6} {h['os']['name'] + ' ' + h['os']['version']:<14} {status:<14} "
              + ("; ".join(failed) or "-"))
    print("\nseen on the network but not in inventory (unmanaged):", ", ".join(unmanaged(data)) or "none")
    return 0


if __name__ == "__main__":
    sys.exit(main())
