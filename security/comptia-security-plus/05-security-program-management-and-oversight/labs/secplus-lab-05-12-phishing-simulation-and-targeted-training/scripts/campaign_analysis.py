#!/usr/bin/env python3
"""Analyse a phishing-simulation raw-events export and generate targeted/corrective training assignments.

Usage:
    python3 campaign_analysis.py EVENTS.csv --staff STAFF.csv [--previous PREV_EVENTS.csv]
                                 [--assign assignments.csv]

EVENTS.csv columns (modelled on GoPhish's "Raw Events" CSV export; check the column names of your version):
    campaign_id,email,time,message,details
    message is one of: Email Sent, Email Opened, Clicked Link, Submitted Data, Email Reported
STAFF.csv columns: email,department,role
Standard library only.
"""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import statistics
import sys
from collections import defaultdict
from pathlib import Path

ORDER = ["Email Sent", "Email Opened", "Clicked Link", "Submitted Data"]


def read(path: Path) -> list[dict[str, str]]:
    with path.open(newline="", encoding="utf-8") as fh:
        return [{k.strip(): (v or "").strip() for k, v in r.items() if k} for r in csv.DictReader(fh)]


def per_user(events: list[dict[str, str]]) -> dict[str, dict[str, dt.datetime]]:
    users: dict[str, dict[str, dt.datetime]] = defaultdict(dict)
    for e in events:
        t = dt.datetime.fromisoformat(e["time"].replace("Z", "+00:00"))
        users[e["email"].lower()].setdefault(e["message"], t)  # first occurrence of each event
    return users


def fmt_minutes(values: list[float]) -> str:
    return f"{statistics.median(values):.0f} min" if values else "-"


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    ap.add_argument("events", type=Path)
    ap.add_argument("--staff", type=Path, required=True)
    ap.add_argument("--previous", type=Path)
    ap.add_argument("--assign", type=Path)
    a = ap.parse_args()
    staff = {s["email"].lower(): s for s in read(a.staff)}
    users = per_user(read(a.events))
    prev = per_user(read(a.previous)) if a.previous else {}

    sent = [u for u, ev in users.items() if "Email Sent" in ev]
    unknown = [u for u in users if u not in staff]
    n = len(sent)
    counts = {m: sum(1 for u in sent if m in users[u]) for m in ORDER[1:] + ["Email Reported"]}
    print(f"Targets: {n}" + (f"  (WARNING: {len(unknown)} address(es) not in staff list: {', '.join(unknown)})"
                             if unknown else ""))
    for m, c in counts.items():
        print(f"  {m:15} {c:3}  {c / n:5.0%}")
    t_click = [(users[u]["Clicked Link"] - users[u]["Email Sent"]).total_seconds() / 60
               for u in sent if "Clicked Link" in users[u]]
    t_rep = [(users[u]["Email Reported"] - users[u]["Email Sent"]).total_seconds() / 60
             for u in sent if "Email Reported" in users[u]]
    print(f"  Median time to first click: {fmt_minutes(t_click)}; to report: {fmt_minutes(t_rep)}")
    if t_click and t_rep:
        first_click, first_report = min(t_click), min(t_rep)
        print(f"  First click after {first_click:.0f} min, first report after {first_report:.0f} min -> "
              f"{'SOC could have warned staff before the first click' if first_report < first_click else 'the first click came before any report'}")

    print("By department (click / submit / report):")
    dep: dict[str, list[int]] = defaultdict(lambda: [0, 0, 0, 0])
    for u in sent:
        d = staff.get(u, {}).get("department", "UNKNOWN")
        dep[d][0] += 1
        dep[d][1] += "Clicked Link" in users[u]
        dep[d][2] += "Submitted Data" in users[u]
        dep[d][3] += "Email Reported" in users[u]
    for d, (tot, c, s, r) in sorted(dep.items()):
        print(f"  {d:12} n={tot:<3} {c / tot:5.0%} {s / tot:5.0%} {r / tot:5.0%}")

    assignments = []
    for u in sent:
        ev, s = users[u], staff.get(u, {})
        repeat = "Clicked Link" in prev.get(u, {})
        if "Submitted Data" in ev:
            assignments.append((u, "corrective", "one-to-one" if repeat else "lms", "Submitted data in simulation"))
        elif "Clicked Link" in ev:
            assignments.append((u, "corrective", "one-to-one" if repeat else "lms", "Clicked link in simulation"
                                + (" (repeat)" if repeat else "")))
        elif s.get("role") in {"finance-approver", "executive"} and "Email Reported" not in ev:
            assignments.append((u, "targeted", "self-service portal", "High-exposure role did not report"))
    print(f"Training assignments: {len(assignments)} "
          f"({sum(x[1] == 'corrective' for x in assignments)} corrective, "
          f"{sum(x[2] == 'one-to-one' for x in assignments)} one-to-one)")
    if a.assign:
        with a.assign.open("w", newline="", encoding="utf-8") as fh:
            w = csv.writer(fh)
            w.writerow(["email", "type", "delivery", "reason"])
            w.writerows(sorted(assignments))
        print(f"Assignments written to {a.assign} (import into the LMS)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
