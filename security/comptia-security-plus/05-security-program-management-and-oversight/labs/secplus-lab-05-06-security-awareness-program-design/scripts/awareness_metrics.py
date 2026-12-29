#!/usr/bin/env python3
"""Security awareness programme metrics, managerial report and personnel behaviour risk score.

Usage:
    python3 awareness_metrics.py DATA_DIR [--today YYYY-MM-DD] [--top N] [--weights FILE]

DATA_DIR holds staff.csv, training.csv, simulations.csv and reports.csv (columns in the lab README).
The behaviour risk score is a transparent points model; weights can be overridden with a CSV
(factor,points). Use the score to target support and training, never as a disciplinary verdict.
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

DEFAULT_WEIGHTS = {
    "overdue_training": 2,       # each overdue assignment
    "failed_quiz": 1,            # each quiz below 80%
    "clicked_simulation": 3,     # each simulated phish clicked in the last 180 days
    "submitted_data": 5,         # each simulated phish where credentials/data were submitted
    "reported_simulation": -2,   # each simulated phish reported (good behaviour lowers the score)
    "privileged_access": 2,      # role multiplies the impact of a mistake
    "finance_approver": 2,       # BEC target
}


def read(path: Path) -> list[dict[str, str]]:
    with path.open(newline="", encoding="utf-8") as fh:
        return [{k.strip(): (v or "").strip() for k, v in r.items() if k} for r in csv.DictReader(fh)]


def pct(n: int, d: int) -> str:
    return f"{n / d:.0%}" if d else "n/a"


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    ap.add_argument("data", type=Path)
    ap.add_argument("--today", type=dt.date.fromisoformat, default=dt.date.today())
    ap.add_argument("--top", type=int, default=5)
    ap.add_argument("--weights", type=Path)
    a = ap.parse_args()
    weights = dict(DEFAULT_WEIGHTS)
    if a.weights:
        weights.update({w["factor"]: int(w["points"]) for w in read(a.weights)})

    staff = {s["emp_id"]: s for s in read(a.data / "staff.csv")}
    training = read(a.data / "training.csv")
    sims = read(a.data / "simulations.csv")
    reports = read(a.data / "reports.csv")

    print(f"== Training by type (as of {a.today})")
    print(f"   {'Type':12} {'Assigned':>8} {'Done':>5} {'Overdue':>7} {'Median days':>11}")
    overdue: dict[str, int] = defaultdict(int)
    failed: dict[str, int] = defaultdict(int)
    for ttype in ["onboarding", "ongoing", "targeted", "corrective"]:
        rows = [t for t in training if t["type"] == ttype]
        done = [t for t in rows if t["completed_on"]]
        late = [t for t in rows if not t["completed_on"] and dt.date.fromisoformat(t["due_on"]) < a.today]
        for t in late:
            overdue[t["emp_id"]] += 1
        days = [(dt.date.fromisoformat(t["completed_on"]) - dt.date.fromisoformat(t["assigned_on"])).days for t in done]
        med = f"{statistics.median(days):.0f}" if days else "-"
        print(f"   {ttype:12} {len(rows):>8} {len(done):>5} {len(late):>7} {med:>11}")
    for t in training:
        if t["quiz_score"] and int(t["quiz_score"]) < 80:
            failed[t["emp_id"]] += 1

    print("== Completion by delivery mechanism")
    for mech in sorted({t["delivery"] for t in training}):
        rows = [t for t in training if t["delivery"] == mech]
        done = sum(1 for t in rows if t["completed_on"])
        print(f"   {mech:20} {pct(done, len(rows)):>5} of {len(rows)}")

    print("== Phishing simulations")
    recent = [s for s in sims if (a.today - dt.date.fromisoformat(s["sent_on"])).days <= 180]
    for camp in sorted({s["campaign"] for s in sims}):
        rows = [s for s in sims if s["campaign"] == camp]
        n = len(rows)
        clicked = sum(1 for s in rows if s["clicked"] == "yes")
        submitted = sum(1 for s in rows if s["submitted"] == "yes")
        reported = sum(1 for s in rows if s["reported"] == "yes")
        print(f"   {camp:22} sent {n:>3}  click {pct(clicked, n):>4}  submit {pct(submitted, n):>4}  "
              f"report {pct(reported, n):>4}")
    real = [r for r in reports if r["kind"] == "real"]
    confirmed = sum(1 for r in real if r["verdict"] == "malicious")
    print(f"   Real suspicious e-mails reported by staff: {len(real)} ({confirmed} confirmed malicious)")

    print("== Managerial report by department")
    print(f"   {'Department':12} {'Staff':>5} {'Overdue':>7} {'Click (180d)':>12} {'Report (180d)':>13}")
    for dept in sorted({s["dept"] for s in staff.values()}):
        ids = {e for e, s in staff.items() if s["dept"] == dept}
        rs = [s for s in recent if s["emp_id"] in ids]
        print(f"   {dept:12} {len(ids):>5} {sum(overdue[e] for e in ids):>7} "
              f"{pct(sum(1 for s in rs if s['clicked'] == 'yes'), len(rs)):>12} "
              f"{pct(sum(1 for s in rs if s['reported'] == 'yes'), len(rs)):>13}")

    print(f"== Personnel behaviour risk score (top {a.top}; for targeted support, not discipline)")
    scores = {}
    for e, s in staff.items():
        mine = [x for x in recent if x["emp_id"] == e]
        score = (overdue[e] * weights["overdue_training"] + failed[e] * weights["failed_quiz"]
                 + sum(x["clicked"] == "yes" for x in mine) * weights["clicked_simulation"]
                 + sum(x["submitted"] == "yes" for x in mine) * weights["submitted_data"]
                 + sum(x["reported"] == "yes" for x in mine) * weights["reported_simulation"]
                 + (weights["privileged_access"] if s["privileged"] == "yes" else 0)
                 + (weights["finance_approver"] if s["finance_approver"] == "yes" else 0))
        scores[e] = max(0, score)
    for e in sorted(scores, key=lambda x: (-scores[x], x))[: a.top]:
        s = staff[e]
        print(f"   {e} {s['dept']:12} {s['role'][:26]:26} score {scores[e]:>2}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
