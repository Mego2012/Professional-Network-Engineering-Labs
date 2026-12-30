#!/usr/bin/env python3
"""Risk-based vulnerability prioritisation for lab findings.

Ranking (highest first):
  P1  known exploited (KEV = yes) AND (internet facing OR high-criticality asset)
  P2  CVSS base >= 9.0, or CVSS >= 7.0 on an internet-facing asset
  P3  CVSS >= 7.0, or any finding on a high-criticality asset
  P4  everything else
Inside a priority, findings are ordered by an adjusted score:
  base * exposure factor (1.0 internet / 0.8 internal) * criticality factor (1.0 / 0.9 / 0.7)

Usage: python3 prioritise.py ../data/findings.csv
"""
from __future__ import annotations

import csv
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from cvss31 import base_score, severity  # noqa: E402

CRIT = {"high": 1.0, "medium": 0.9, "low": 0.7}
SLA_DAYS = {"P1": 2, "P2": 7, "P3": 30, "P4": 90}


def priority(row: dict[str, str], score: float) -> str:
    kev = row["kev"] == "yes"
    exposed = row["internet_facing"] == "yes"
    critical = row["asset_criticality"] == "high"
    if kev and (exposed or critical):
        return "P1"
    if score >= 9.0 or (score >= 7.0 and exposed):
        return "P2"
    if score >= 7.0 or critical:
        return "P3"
    return "P4"


def main(path: str) -> int:
    rows = []
    with open(path, newline="", encoding="utf-8") as fh:
        for row in csv.DictReader(fh):
            score, _ = base_score(row["vector"])
            adjusted = score * (1.0 if row["internet_facing"] == "yes" else 0.8) * CRIT[row["asset_criticality"]]
            rows.append((priority(row, score), -adjusted, score, row))
    rows.sort(key=lambda r: (r[0], r[1]))
    print(f"{'PRI':3} {'SLA':>4} {'CVSS':>4} {'ADJ':>4} {'SEVERITY':8} {'ID':13} {'ASSET':10} WEAKNESS")
    for pri, neg_adj, score, row in rows:
        print(f"{pri:3} {SLA_DAYS[pri]:>3}d {score:4.1f} {-neg_adj:4.1f} {severity(score):8} {row['id']:13} "
              f"{row['asset']:10} {row['weakness']}")
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    sys.exit(main(sys.argv[1]))
