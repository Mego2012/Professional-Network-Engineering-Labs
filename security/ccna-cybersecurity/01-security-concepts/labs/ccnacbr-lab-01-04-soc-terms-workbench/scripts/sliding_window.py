#!/usr/bin/env python3
"""Sliding vs tumbling window counting of failed logins per source (lab ccnacbr-lab-01-04).

Shows why a burst that straddles a bucket boundary can hide from fixed (tumbling) windows but not
from a sliding window, and how a dynamic threshold (mean + k * stdev of earlier windows) compares
with a static one. Standard library only.

Usage: python3 sliding_window.py ../data/auth.csv [--window 60] [--threshold 8] [--k 3]
"""
from __future__ import annotations

import argparse
import csv
import statistics
from collections import defaultdict
from datetime import datetime


def parse(ts: str) -> float:
    return datetime.strptime(ts, "%Y-%m-%dT%H:%M:%SZ").timestamp()


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("auth")
    ap.add_argument("--window", type=int, default=60, help="seconds")
    ap.add_argument("--threshold", type=int, default=8, help="static threshold (failures per window)")
    ap.add_argument("--k", type=float, default=3.0, help="dynamic threshold: mean + k*stdev of tumbling counts")
    args = ap.parse_args()
    fails = defaultdict(list)
    with open(args.auth, newline="", encoding="utf-8") as fh:
        for row in csv.DictReader(fh):
            if row["result"] == "failure":
                fails[row["src_ip"]].append(parse(row["ts"]))
    w = args.window
    all_tumbling = []
    print(f"window={w}s static threshold={args.threshold}")
    print(f"{'source':12} {'fails':>5} {'max tumbling':>12} {'max sliding':>11}  static result")
    results = {}
    for src, times in sorted(fails.items()):
        times.sort()
        buckets = defaultdict(int)
        for t in times:
            buckets[int(t // w)] += 1
        all_tumbling.extend(buckets.values())
        max_t = max(buckets.values())
        max_s, left = 0, 0
        for right in range(len(times)):
            while times[right] - times[left] >= w:
                left += 1
            max_s = max(max_s, right - left + 1)
        results[src] = (max_t, max_s)
        verdict = ("ALERT (both)" if max_t >= args.threshold else
                   "ALERT (sliding only)" if max_s >= args.threshold else "ok")
        print(f"{src:12} {len(times):>5} {max_t:>12} {max_s:>11}  {verdict}")
    mean = statistics.mean(all_tumbling)
    sd = statistics.pstdev(all_tumbling)
    dyn = mean + args.k * sd
    print(f"\ndynamic threshold from all non-empty tumbling windows: mean={mean:.2f} sd={sd:.2f} "
          f"-> mean+{args.k:g}*sd = {dyn:.2f}")
    for src, (_t, s) in sorted(results.items()):
        if s > dyn:
            print(f"dynamic ALERT {src}: sliding max {s} > {dyn:.2f}")


if __name__ == "__main__":
    main()
