#!/usr/bin/env python3
"""Internal audit of identity and access controls from exported evidence.

Usage:
    python3 iam_audit.py DATA_DIR [--as-of YYYY-MM-DD] [--dormant-days 90] [--previous PREVIOUS.csv]

DATA_DIR holds:
    hr.csv           employee_id,name,department,status,termination_date        (HR system of record)
    accounts.csv     SamAccountName,EmployeeID,Enabled,LastLogonDate,WhenCreated  (Get-ADUser export)
    privileged.csv   SamAccountName,Group                                         (Get-ADGroupMember export)
    approved-admins.csv  SamAccountName,Group,approved_by,approved_on
    reviews.csv      quarter,group,reviewer,signed_on                              (access review sign-offs)
Tests are the audit procedures of the lab; each exception is printed with the evidence row.
--previous compares exception counts with last year's results (benchmarking). Standard library only.
"""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import sys
from pathlib import Path


def read(path: Path) -> list[dict[str, str]]:
    with path.open(newline="", encoding="utf-8-sig") as fh:
        return [{k.strip(): (v or "").strip() for k, v in r.items() if k} for r in csv.DictReader(fh)]


def day(text: str) -> dt.date | None:
    return dt.date.fromisoformat(text[:10]) if text else None


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    ap.add_argument("data", type=Path)
    ap.add_argument("--as-of", type=dt.date.fromisoformat, default=dt.date.today())
    ap.add_argument("--dormant-days", type=int, default=90)
    ap.add_argument("--previous", type=Path)
    a = ap.parse_args()
    hr = {h["employee_id"]: h for h in read(a.data / "hr.csv")}
    accts = read(a.data / "accounts.csv")
    priv = read(a.data / "privileged.csv")
    approved = {(r["SamAccountName"].lower(), r["Group"]) for r in read(a.data / "approved-admins.csv")}
    reviews = read(a.data / "reviews.csv")
    results: dict[str, list[str]] = {}

    def add(test: str, msg: str) -> None:
        results.setdefault(test, []).append(msg)

    for acc in accts:
        sam, eid, enabled = acc["SamAccountName"], acc["EmployeeID"], acc["Enabled"].lower() == "true"
        last = day(acc["LastLogonDate"])
        person = hr.get(eid)
        if not eid or person is None:
            if enabled:
                add("T1 orphan accounts", f"{sam}: enabled, EmployeeID '{eid}' not in HR — no owner")
            continue
        term = day(person["termination_date"])
        if person["status"] == "terminated" and term:
            if enabled and (a.as_of - term).days > 1:
                add("T2 leavers enabled", f"{sam}: {person['name']} left {term}, account still enabled")
            if last and last > term:
                add("T3 use after termination", f"{sam}: last logon {last} after termination {term}")
        if enabled and person["status"] == "active" and (last is None or (a.as_of - last).days > a.dormant_days):
            add("T4 dormant accounts", f"{sam}: no logon since {last or 'never'}")
    for p in priv:
        if (p["SamAccountName"].lower(), p["Group"]) not in approved:
            add("T5 unapproved privilege", f"{p['SamAccountName']} in {p['Group']} without approval record")
    for r in reviews:
        if not r["signed_on"]:
            add("T6 access review not signed", f"{r['quarter']} {r['group']}: not signed (reviewer {r['reviewer'] or '-'})")
        elif r["reviewer"] and any(r["reviewer"].lower() == p["SamAccountName"].lower() and p["Group"] == r["group"]
                                   for p in priv):
            add("T6 access review not signed", f"{r['quarter']} {r['group']}: self-review by member {r['reviewer']}")

    tests = ["T1 orphan accounts", "T2 leavers enabled", "T3 use after termination", "T4 dormant accounts",
             "T5 unapproved privilege", "T6 access review not signed"]
    prev = {r["test"]: int(r["exceptions"]) for r in read(a.previous)} if a.previous else {}
    print(f"IAM audit as of {a.as_of}: {len(accts)} accounts, {len(hr)} HR records, {len(priv)} privileged memberships")
    for t in tests:
        found = results.get(t, [])
        trend = f" (last year {prev[t]})" if t in prev else ""
        print(f"{t:30} {len(found):>2} exception(s){trend}")
        for m in found:
            print(f"   - {m}")
    total = sum(len(v) for v in results.values())
    print(f"Total exceptions: {total}")
    return 1 if total else 0


if __name__ == "__main__":
    sys.exit(main())
