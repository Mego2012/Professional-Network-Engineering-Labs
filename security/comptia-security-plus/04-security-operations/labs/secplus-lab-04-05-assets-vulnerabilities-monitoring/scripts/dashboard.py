#!/usr/bin/env python3
"""Lab 04-05: a one-screen SOC dashboard (text) from log-source health and alert counts.

  dashboard.py data/log-sources.csv data/alerts.csv [--now 2026-12-29T22:00:00]
Panels: log-source health (silent sources and volume anomalies vs baseline, grouped by systems/application/
infrastructure), and a 7-day alert trend by severity. Each line states what to do, so the dashboard drives action.
"""
import argparse
import csv
from collections import defaultdict
from datetime import datetime

SILENT_MINUTES = 60


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("sources")
    ap.add_argument("alerts")
    ap.add_argument("--now", default="2026-12-29T22:00:00")
    a = ap.parse_args()
    now = datetime.fromisoformat(a.now)
    print("=== Log-source health ===")
    with open(a.sources, encoding="utf-8") as fh:
        for r in csv.DictReader(fh):
            age = (now - datetime.fromisoformat(r["last_event_utc"])).total_seconds() / 60
            ratio = int(r["events_24h"]) / int(r["baseline_24h"])
            state = "OK"
            if age > SILENT_MINUTES:
                state = f"SILENT {age:.0f} min -> check forwarder/device"
            elif ratio > 3:
                state = f"SPIKE x{ratio:.1f} -> investigate"
            elif ratio < 0.3:
                state = f"DROP x{ratio:.2f} -> possible logging failure or tampering"
            print(f"  [{r['category']:14}] {r['source']:22} {r['events_24h']:>7}/24h  {state}")
    print("\n=== Alerts per day (H=high, M=medium; each # = 2 alerts) ===")
    days = defaultdict(dict)
    with open(a.alerts, encoding="utf-8") as fh:
        for r in csv.DictReader(fh):
            days[r["date"]][r["severity"]] = int(r["count"])
    for d in sorted(days):
        h, m, low = days[d].get("high", 0), days[d].get("medium", 0), days[d].get("low", 0)
        print(f"  {d}  H {h:>2} {'#' * (h // 2):<5} M {m:>2} {'#' * (m // 2):<22} low {low}")
    highs = [days[d].get("high", 0) for d in sorted(days)]
    avg = sum(highs[:-1]) / max(1, len(highs) - 1)
    print(f"\n  high today {highs[-1]} vs 6-day average {avg:.1f}"
          f" -> {'above trend: review' if highs[-1] > 1.5 * avg else 'within trend'}")


if __name__ == "__main__":
    main()
