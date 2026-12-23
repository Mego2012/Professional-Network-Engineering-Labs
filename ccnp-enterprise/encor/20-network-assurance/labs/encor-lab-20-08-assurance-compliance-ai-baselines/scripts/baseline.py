#!/usr/bin/env python3
"""Compare a static threshold with a learned per-hour baseline on an assurance KPI time series.

This is a teaching model of what AI-driven issues in Catalyst Center (AI Network Analytics) do:
learn what is normal for *this* site at *this* time of day, and raise an issue when the KPI leaves
that band - instead of one fixed threshold for every site and hour.

  baseline   = mean and standard deviation of the same hour-of-day over the previous N days
  anomaly    = value > mean + K * stdev  and  value > mean * (1 + MIN_RISE)
  static     = value > THRESHOLD

Usage
  python3 baseline.py ../data/hq-onboarding-hourly.csv
  python3 baseline.py ../data/hq-onboarding-hourly.csv --threshold 3000 --days 7 --k 3
"""
from __future__ import annotations

import argparse
import csv
import statistics
import sys
from collections import defaultdict
from datetime import datetime
from pathlib import Path


def load(path: Path) -> list[tuple[datetime, int]]:
    with path.open(encoding="utf-8", newline="") as fh:
        rows = [(datetime.strptime(r["timestamp_utc"], "%Y-%m-%dT%H:%MZ"), int(r["wireless_onboarding_ms"]))
                for r in csv.DictReader(fh)]
    return sorted(rows)


def analyse(rows: list[tuple[datetime, int]], days: int, k: float, min_rise: float, threshold: int) -> dict:
    by_hour: dict[int, list[tuple[datetime, int]]] = defaultdict(list)
    static, learned, evaluated = [], [], 0
    for ts, value in rows:
        history = [v for t, v in by_hour[ts.hour] if 0 < (ts - t).days <= days]
        if len(history) >= days:
            evaluated += 1
            mean, sd = statistics.fmean(history), statistics.pstdev(history)
            upper = mean + k * sd
            if value > upper and value > mean * (1 + min_rise):
                learned.append((ts, value, round(mean), round(upper)))
            if value > threshold:
                static.append((ts, value, round(mean), round(upper)))
        by_hour[ts.hour].append((ts, value))
    return {"evaluated": evaluated, "static": static, "learned": learned}


def show(title: str, items: list[tuple]) -> None:
    print(f"\n{title}: {len(items)}")
    for ts, value, mean, upper in items:
        print(f"  {ts:%Y-%m-%d %H:%M}  value {value:>5} ms  baseline mean {mean:>5}  upper band {upper:>5}")


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("csv", type=Path)
    p.add_argument("--threshold", type=int, default=3000, help="static threshold in ms (default 3000)")
    p.add_argument("--days", type=int, default=7, help="days of history per hour-of-day (default 7)")
    p.add_argument("--k", type=float, default=3.0, help="standard deviations above the mean (default 3)")
    p.add_argument("--min-rise", type=float, default=0.2, help="minimum relative rise over the mean (default 0.2)")
    args = p.parse_args(argv)
    result = analyse(load(args.csv), args.days, args.k, args.min_rise, args.threshold)
    print(f"samples evaluated (after {args.days} days of learning): {result['evaluated']}")
    show(f"Static threshold > {args.threshold} ms alerts", result["static"])
    show(f"Baseline anomalies (mean + {args.k:g} sd)", result["learned"])
    return 0


if __name__ == "__main__":
    sys.exit(main())
