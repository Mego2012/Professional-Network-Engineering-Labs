#!/usr/bin/env python3
"""Incident metrics from closed cases (lab 05-07): MTTD, MTTC and MTTR in hours, overall and per severity.

  MTTD = mean(detected - first_malicious)      (mean time to detect)
  MTTC = mean(contained - detected)            (mean time to contain)
  MTTR = mean(resolved - detected)             (mean time to resolve/recover)
Definitions vary between organisations - write yours into the IR plan (NIST 800-61 metrics).

Usage: ir_metrics.py ../data/closed-cases.csv
"""
from __future__ import annotations

import csv
import sys
from datetime import datetime
from statistics import mean


def hours(a: str, b: str) -> float:
    fa = datetime.fromisoformat(a.replace("Z", "+00:00"))
    fb = datetime.fromisoformat(b.replace("Z", "+00:00"))
    return (fb - fa).total_seconds() / 3600


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print(__doc__)
        return 2
    with open(argv[1], newline="") as fh:
        rows = list(csv.DictReader(fh))
    groups: dict[str, list[dict]] = {"ALL": rows}
    for r in rows:
        groups.setdefault(r["severity"], []).append(r)
    print(f"{'group':6} {'cases':>5} {'MTTD h':>8} {'MTTC h':>8} {'MTTR h':>8}")
    for name in sorted(groups, key=lambda g: (g != "ALL", g)):
        g = groups[name]
        mttd = mean(hours(r["first_malicious_utc"], r["detected_utc"]) for r in g)
        mttc = mean(hours(r["detected_utc"], r["contained_utc"]) for r in g)
        mttr = mean(hours(r["detected_utc"], r["resolved_utc"]) for r in g)
        print(f"{name:6} {len(g):5} {mttd:8.2f} {mttc:8.2f} {mttr:8.2f}")
    worst = max(rows, key=lambda r: hours(r["first_malicious_utc"], r["detected_utc"]))
    print(f"longest dwell before detection: {worst['case']} "
          f"({hours(worst['first_malicious_utc'], worst['detected_utc']):.2f} h)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
