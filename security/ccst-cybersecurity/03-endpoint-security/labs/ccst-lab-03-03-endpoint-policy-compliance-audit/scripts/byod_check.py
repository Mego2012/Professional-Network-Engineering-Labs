#!/usr/bin/env python3
"""Check a BYOD device register against policy EP-09 (lab 03-03).

Reads a CSV register (see data/byod-devices.csv) and prints one line per device with
COMPLIANT or NON-COMPLIANT and every reason. Optionally writes the result as CSV.

Usage:
    python3 byod_check.py ../data/byod-devices.csv --as-of 2026-12-20 [--out byod-result.csv]
"""
from __future__ import annotations

import argparse
import csv
import sys
from datetime import date

# Latest major OS versions assumed for the lab; update when you repeat the lab.
LATEST_MAJOR = {"ios": 18, "android": 15}
MAX_MAJOR_BEHIND = 2
MIN_PASSCODE = 6
MAX_CHECKIN_DAYS = 14
TRUSTED_SOURCES = {"company-portal", "app-store", "play-store"}


def check(row: dict[str, str], as_of: date) -> list[str]:
    reasons = []
    platform = row["platform"].strip().lower()
    if row["mdm_enrolled"].strip().lower() != "yes":
        reasons.append("not enrolled in device management (MDM)")
    if row["encrypted"].strip().lower() != "yes":
        reasons.append("device storage not encrypted")
    if int(row["passcode_len"]) < MIN_PASSCODE:
        reasons.append(f"passcode shorter than {MIN_PASSCODE}")
    if row["jailbroken_or_rooted"].strip().lower() != "no":
        reasons.append("jailbroken/rooted")
    if row["app_source"].strip().lower() not in TRUSTED_SOURCES:
        reasons.append(f"apps from untrusted source '{row['app_source']}'")
    latest = LATEST_MAJOR.get(platform)
    if latest is None:
        reasons.append(f"unknown platform '{platform}'")
    elif latest - int(row["os_major"]) > MAX_MAJOR_BEHIND:
        reasons.append(f"OS {row['os_major']} more than {MAX_MAJOR_BEHIND} major versions behind {latest}")
    age = (as_of - date.fromisoformat(row["last_checkin"])).days
    if age > MAX_CHECKIN_DAYS:
        reasons.append(f"no check-in for {age} days (configuration state unknown)")
    return reasons


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("register")
    ap.add_argument("--as-of", default=date.today().isoformat(), help="audit date YYYY-MM-DD")
    ap.add_argument("--out", help="write results to this CSV file")
    args = ap.parse_args(argv)
    as_of = date.fromisoformat(args.as_of)

    with open(args.register, newline="", encoding="utf-8") as fh:
        rows = list(csv.DictReader(fh))
    results = []
    for row in rows:
        reasons = check(row, as_of)
        status = "COMPLIANT" if not reasons else "NON-COMPLIANT"
        results.append({"device_id": row["device_id"], "owner": row["owner"], "status": status,
                        "reasons": "; ".join(reasons)})
        print(f"{row['device_id']:9} {row['owner']:18} {status:14} {'; '.join(reasons)}")
    bad = sum(r["status"] != "COMPLIANT" for r in results)
    print(f"\n{len(results)} devices, {len(results) - bad} compliant, {bad} non-compliant")
    if args.out:
        with open(args.out, "w", newline="", encoding="utf-8") as fh:
            w = csv.DictWriter(fh, fieldnames=list(results[0]))
            w.writeheader()
            w.writerows(results)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
