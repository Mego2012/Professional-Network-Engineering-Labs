#!/usr/bin/env python3
"""Independent repository capacity forecast to cross-check Veeam ONE capacity reports and deployment projects.

Input: CSV with columns date (YYYY-MM-DD), used_gb, capacity_gb - for example copied from a Veeam ONE repository
capacity report or from daily `Get-VBRBackupRepository` samples. The script fits a least-squares line to used space,
predicts when usage crosses the threshold (default 90 %) and optionally adds a what-if load:
new machines x full size GB, a daily change rate and a retention in days (forever-forward incremental approximation:
one full + retention x daily increments per machine).

    python3 repo_forecast.py samples.csv --threshold 90
    python3 repo_forecast.py samples.csv --add-vms 4 --vm-full-gb 120 --change-rate 0.05 --retention 14

The model is deliberately simple (linear growth, no compression/deduplication modelling). Treat it as a sanity check:
if it disagrees strongly with Veeam ONE, find out why before buying or deleting anything.
"""
from __future__ import annotations

import argparse
import csv
import json
import sys
from datetime import date, timedelta
from pathlib import Path


def load(path: Path) -> list[tuple[date, float, float]]:
    rows = []
    with path.open(newline="", encoding="utf-8-sig") as fh:
        for r in csv.DictReader(fh):
            rows.append((date.fromisoformat(r["date"].strip()), float(r["used_gb"]), float(r["capacity_gb"])))
    rows.sort()
    if len(rows) < 3:
        raise ValueError("need at least 3 samples")
    return rows


def fit(rows: list[tuple[date, float, float]]) -> tuple[float, float]:
    """Return (slope GB/day, intercept GB at day 0 = first sample)."""
    d0 = rows[0][0]
    xs = [(d - d0).days for d, _, _ in rows]
    ys = [u for _, u, _ in rows]
    n = len(xs)
    mx, my = sum(xs) / n, sum(ys) / n
    sxx = sum((x - mx) ** 2 for x in xs)
    if sxx == 0:
        raise ValueError("all samples have the same date")
    slope = sum((x - mx) * (y - my) for x, y in zip(xs, ys, strict=True)) / sxx
    return slope, my - slope * mx


def what_if_gb(vms: int, full_gb: float, change_rate: float, retention: int) -> float:
    return vms * (full_gb + retention * full_gb * change_rate)


def forecast(rows, threshold_pct: float, extra_gb: float = 0.0) -> dict:
    slope, intercept = fit(rows)
    d0, last = rows[0][0], rows[-1]
    capacity = last[2]
    limit = capacity * threshold_pct / 100
    today_x = (last[0] - d0).days
    projected_now = intercept + slope * today_x + extra_gb
    result = {"samples": len(rows), "last_sample": last[0].isoformat(), "capacity_gb": capacity,
              "used_gb_last": last[1], "growth_gb_per_day": round(slope, 2), "threshold_pct": threshold_pct,
              "threshold_gb": round(limit, 1), "extra_gb_what_if": round(extra_gb, 1),
              "used_pct_now": round(100 * (last[1] + extra_gb) / capacity, 1)}
    if last[1] + extra_gb >= limit:
        result.update(days_left=0, crosses_on=last[0].isoformat(), verdict="ALREADY OVER THRESHOLD")
    elif slope <= 0:
        result.update(days_left=None, crosses_on=None, verdict="no growth trend")
    else:
        days = (limit - projected_now) / slope
        result.update(days_left=round(days), crosses_on=(last[0] + timedelta(days=round(days))).isoformat(),
                      verdict="OK" if days > 90 else "ACT WITHIN 90 DAYS" if days > 30 else "ACT NOW")
    return result


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("csv", type=Path)
    ap.add_argument("--threshold", type=float, default=90.0, help="percent of capacity (default 90)")
    ap.add_argument("--add-vms", type=int, default=0)
    ap.add_argument("--vm-full-gb", type=float, default=0.0)
    ap.add_argument("--change-rate", type=float, default=0.05, help="daily change as a fraction of the full (0.05 = 5 %%)")
    ap.add_argument("--retention", type=int, default=14, help="restore points kept per VM")
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args(argv)

    rows = load(args.csv)
    extra = what_if_gb(args.add_vms, args.vm_full_gb, args.change_rate, args.retention)
    res = forecast(rows, args.threshold, extra)
    if args.json:
        print(json.dumps(res, indent=2))
    else:
        for k, v in res.items():
            print(f"{k:20} {v}")
    return 2 if res["verdict"] in ("ACT NOW", "ALREADY OVER THRESHOLD") else 0


if __name__ == "__main__":
    sys.exit(main())
