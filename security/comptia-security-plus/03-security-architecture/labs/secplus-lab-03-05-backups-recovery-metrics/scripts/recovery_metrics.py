#!/usr/bin/env python3
"""Recovery metrics for Security+ lab 03-05.

  recovery_metrics.py <incidents.csv> <targets.yaml>

Per incident: downtime (actual recovery time) vs RTO, data loss window (failure - last good backup) vs RPO.
Per system: number of failures, MTTR = total repair time / failures, MTBF = (period - downtime) / failures,
availability = MTBF / (MTBF + MTTR). Requires PyYAML.
"""
from __future__ import annotations

import csv
import sys
from collections import defaultdict
from datetime import datetime

import yaml


def hours(a: str, b: str) -> float:
    return (datetime.fromisoformat(b) - datetime.fromisoformat(a)).total_seconds() / 3600


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print(__doc__)
        return 2
    rows = list(csv.DictReader(open(argv[0], encoding="utf-8")))
    tg = yaml.safe_load(open(argv[1], encoding="utf-8"))
    period = tg.pop("period_hours")
    per = defaultdict(list)
    misses = 0
    print(f"{'system':<6} {'failed at':<17} {'down h':>6} {'RTO':>5} {'loss h':>6} {'RPO':>5}  cause")
    for r in rows:
        t = tg[r["system"]]
        down = hours(r["failed_at"], r["restored_at"])
        loss = hours(r["last_good_backup"], r["failed_at"])
        per[r["system"]].append(down)
        flags = ("" if down <= t["rto_hours"] else " RTO-MISS") + ("" if loss <= t["rpo_hours"] else " RPO-MISS")
        misses += bool(flags)
        print(f"{r['system']:<6} {r['failed_at']:<17} {down:6.2f} {t['rto_hours']:5g} {loss:6.2f} "
              f"{t['rpo_hours']:5g}  {r['cause']}{flags}")
    print()
    print(f"{'system':<6} {'fails':>5} {'MTTR h':>7} {'MTBF h':>8} {'avail %':>8} {'target':>7}")
    for s, downs in per.items():
        n, total = len(downs), sum(downs)
        mttr = total / n
        mtbf = (period - total) / n
        avail = mtbf / (mtbf + mttr) * 100
        ok = "" if avail >= tg[s]["availability_target"] else "  BELOW TARGET"
        print(f"{s:<6} {n:5d} {mttr:7.2f} {mtbf:8.1f} {avail:8.3f} {tg[s]['availability_target']:7g}{ok}")
    print(f"\n{misses} incident(s) missed RTO or RPO")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
