#!/usr/bin/env python3
"""Awareness programme effectiveness review: recompute dashboard metrics from raw sources and flag distortions.

Usage:
    python3 awareness_review.py DATA_DIR [--min-duration 300]

DATA_DIR must contain:
  dashboard.json      metrics as reported to the board
  lms.csv             email,course,started_utc,completed_utc,quiz_score
  sim-delivery.csv    email,campaign,gateway_verdict        (delivered | quarantined)
  sim-results.csv     email,campaign,clicked,reported       (yes/no)
  report-button.csv   time_utc,email,destination            (mailbox the add-in sent the report to)
  incidents.csv       quarter,real_phish_total,first_reported_by_user,median_minutes_to_report
Standard library only.
"""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import json
import sys
from pathlib import Path

SOC_MAILBOX = "phish-report@corp.example.com"


def read(path: Path) -> list[dict[str, str]]:
    with path.open(newline="", encoding="utf-8") as fh:
        return [{k.strip(): (v or "").strip() for k, v in r.items() if k} for r in csv.DictReader(fh)]


def ts(text: str) -> dt.datetime:
    return dt.datetime.fromisoformat(text.replace("Z", "+00:00"))


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    ap.add_argument("data", type=Path)
    ap.add_argument("--min-duration", type=int, default=300, help="seconds; faster completions are suspicious")
    a = ap.parse_args()
    dash = json.loads((a.data / "dashboard.json").read_text(encoding="utf-8"))
    findings: list[str] = []

    lms = read(a.data / "lms.csv")
    done = [r for r in lms if r["completed_utc"]]
    fast = [r for r in done if (ts(r["completed_utc"]) - ts(r["started_utc"])).total_seconds() < a.min_duration]
    no_quiz = [r for r in done if not r["quiz_score"]]
    genuine = [r for r in done if r not in fast and r not in no_quiz]
    print("Training completion")
    print(f"  dashboard {dash['training_completion']:.0%}; LMS raw {len(done) / len(lms):.0%}; "
          f"genuine (>= {a.min_duration}s and quiz taken) {len(genuine) / len(lms):.0%}")
    if fast or no_quiz:
        findings.append(f"{len(fast)} completion(s) under {a.min_duration}s and {len(no_quiz)} without a quiz score "
                        f"(possible auto-completion: {sorted({r['course'] for r in fast + no_quiz})})")

    deliv = read(a.data / "sim-delivery.csv")
    res = {(r["email"], r["campaign"]): r for r in read(a.data / "sim-results.csv")}
    delivered = [d for d in deliv if d["gateway_verdict"] == "delivered"]
    quarantined = len(deliv) - len(delivered)
    clicks = sum(res.get((d["email"], d["campaign"]), {}).get("clicked") == "yes" for d in delivered)
    reports = sum(res.get((d["email"], d["campaign"]), {}).get("reported") == "yes" for d in delivered)
    print("Simulations")
    print(f"  sent {len(deliv)}, quarantined by the mail gateway {quarantined}, delivered {len(delivered)}")
    print(f"  click rate: dashboard {dash['click_rate']:.1%} (clicks / sent) vs {clicks / len(delivered):.1%} "
          f"(clicks / delivered)")
    print(f"  report rate: dashboard {dash['report_rate']:.1%} vs {reports / len(delivered):.1%} (reports / delivered)")
    if quarantined:
        findings.append(f"{quarantined}/{len(deliv)} simulation e-mails quarantined: rates computed on 'sent' are "
                        "diluted; allow-list the simulation platform for simulations only")

    btn = read(a.data / "report-button.csv")
    wrong = [b for b in btn if b["destination"].lower() != SOC_MAILBOX]
    print("Report button")
    print(f"  {len(btn)} reports, {len(wrong)} sent to a mailbox other than {SOC_MAILBOX}")
    if wrong:
        first = min(ts(b["time_utc"]) for b in wrong).date()
        findings.append(f"report button misrouted {len(wrong)} report(s) since {first} to "
                        f"{sorted({b['destination'] for b in wrong})}")

    inc = read(a.data / "incidents.csv")
    print("Outcome metric: real phishing reported first by a user")
    for q in inc:
        share = int(q["first_reported_by_user"]) / int(q["real_phish_total"])
        print(f"  {q['quarter']}: {share:.0%} of {q['real_phish_total']} real campaigns, "
              f"median {q['median_minutes_to_report']} min to first report")

    print(f"\nFindings: {len(findings)}")
    for f in findings:
        print(f"  - {f}")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main())
