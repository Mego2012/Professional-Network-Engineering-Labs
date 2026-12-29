#!/usr/bin/env python3
"""Compliance monitoring: mandatory training, policy acknowledgements and management attestations.

Usage:
    python3 compliance_tracker.py DATA_DIR [--today YYYY-MM-DD] [--detail]

DATA_DIR holds roster.csv, courses.csv, completions.csv, policies.csv, acknowledgements.csv and
attestations.csv (see the lab README for columns). Only active employees are measured.
Standard library only.
"""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import sys
from pathlib import Path


def read(path: Path) -> list[dict[str, str]]:
    with path.open(newline="", encoding="utf-8") as fh:
        return [{k.strip(): (v or "").strip() for k, v in r.items() if k} for r in csv.DictReader(fh)]


def add_months(d: dt.date, months: int) -> dt.date:
    y, m = divmod(d.month - 1 + months, 12)
    return dt.date(d.year + y, m + 1, min(d.day, 28))


def in_audience(person: dict[str, str], audience: str) -> bool:
    if audience == "all":
        return True
    tags = set(person["groups"].split(";")) | {person["dept"].lower()}
    return bool(tags & {a.strip() for a in audience.split(";")})


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    ap.add_argument("data", type=Path)
    ap.add_argument("--today", type=dt.date.fromisoformat, default=dt.date.today())
    ap.add_argument("--detail", action="store_true", help="list every non-compliant person")
    args = ap.parse_args()
    d, today = args.data, args.today

    people = [p for p in read(d / "roster.csv") if p["status"] == "active"]
    courses = read(d / "courses.csv")
    done: dict[tuple[str, str], dt.date] = {}
    for c in read(d / "completions.csv"):
        if int(c["score"]) >= int(next(x["pass_mark"] for x in courses if x["course_id"] == c["course_id"])):
            key = (c["emp_id"], c["course_id"])
            day = dt.date.fromisoformat(c["completed_on"])
            done[key] = max(day, done.get(key, day))

    issues = 0
    print(f"== Training (as of {today})")
    print(f"   {'Course':8} {'Title':34} {'In scope':>8} {'Current':>7} {'Rate':>6}")
    for c in courses:
        scope = [p for p in people if in_audience(p, c["audience"])]
        bad = []
        for p in scope:
            start = dt.date.fromisoformat(p["start_date"])
            last = done.get((p["emp_id"], c["course_id"]))
            if last is None:
                due = start + dt.timedelta(days=int(c["due_days_after_start"]))
                if due < today:
                    bad.append((p, f"never completed (due {due})"))
            elif add_months(last, int(c["frequency_months"])) < today:
                bad.append((p, f"expired (last {last})"))
        rate = 1 - len(bad) / len(scope) if scope else 1
        print(f"   {c['course_id']:8} {c['title'][:34]:34} {len(scope):>8} {len(scope) - len(bad):>7} {rate:>6.0%}")
        issues += len(bad)
        if args.detail:
            for p, why in bad:
                print(f"      - {p['emp_id']} {p['dept']:12} {why}")

    print("== Policy acknowledgements (current version only)")
    acks = {(a["emp_id"], a["document_id"], a["version"]) for a in read(d / "acknowledgements.csv")}
    for pol in read(d / "policies.csv"):
        scope = [p for p in people if in_audience(p, pol["audience"])]
        missing = [p for p in scope if (p["emp_id"], pol["document_id"], pol["version"]) not in acks]
        print(f"   {pol['document_id']} v{pol['version']:4} {pol['title'][:30]:30} "
              f"{len(scope) - len(missing)}/{len(scope)} acknowledged")
        issues += len(missing)
        if args.detail:
            for p in missing:
                print(f"      - {p['emp_id']} {p['dept']}")

    print("== Management attestations")
    for a in read(d / "attestations.csv"):
        due = dt.date.fromisoformat(a["due_on"])
        signed = a.get("signed_on", "")
        if signed:
            state = "signed" + (" LATE" if dt.date.fromisoformat(signed) > due else "")
            if a.get("exceptions"):
                state += f" with exceptions: {a['exceptions']}"
        elif due < today:
            state, issues = "OVERDUE", issues + 1
        else:
            state = "pending"
        print(f"   {a['attestation_id']:6} {a['owner']:24} {a['period']:8} {state}")
    print(f"Result: {issues} compliance gap(s)")
    return 1 if issues else 0


if __name__ == "__main__":
    sys.exit(main())
