#!/usr/bin/env python3
"""Find beacon-like traffic: many connections from one host to one destination at regular intervals.

Input: CSV produced by tshark, one row per TCP SYN or HTTP request:
    tshark -r drill.pcap -Y "tcp.flags.syn==1 && tcp.flags.ack==0" -T fields -E separator=, \
        -e frame.time_epoch -e ip.src -e ip.dst -e tcp.dstport > conns.csv

A flow is reported when it has at least MIN_EVENTS connections and the coefficient of variation (stdev / mean) of
the gaps between them is below MAX_CV. Human browsing is irregular (high CV); malware check-ins are regular.

    python3 beacon_detect.py conns.csv
    python3 beacon_detect.py --demo        # synthetic data: one beacon with jitter, normal browsing
"""
from __future__ import annotations

import argparse
import csv
import random
import statistics
import sys
from collections import defaultdict

MIN_EVENTS = 6
MAX_CV = 0.25


def load(path: str) -> list[tuple[float, str, str, str]]:
    rows = []
    with open(path, newline="", encoding="utf-8") as fh:
        for rec in csv.reader(fh):
            if len(rec) >= 4 and rec[0] and not rec[0].startswith("#"):
                rows.append((float(rec[0]), rec[1], rec[2], rec[3]))
    return rows


def demo() -> list[tuple[float, str, str, str]]:
    rnd = random.Random(1602)  # noqa: S311 - reproducible synthetic data, not cryptography
    rows = []
    t = 1_767_000_000.0
    for _ in range(40):                                  # beacon: 30 s +/- 5 s
        rows.append((t, "10.10.10.30", "198.51.100.50", "8080"))
        t += 30 + rnd.uniform(-5, 5)
    t = 1_767_000_000.0
    for _ in range(40):                                  # browsing: bursts and long pauses
        rows.append((t, "10.10.10.21", "203.0.113.80", "443"))
        t += rnd.choice([0.4, 1.2, 3, 45, 180, 600]) * rnd.uniform(0.5, 1.5)
    return rows


def analyse(rows: list[tuple[float, str, str, str]]) -> list[dict]:
    flows: dict[tuple[str, str, str], list[float]] = defaultdict(list)
    for ts, src, dst, port in rows:
        flows[(src, dst, port)].append(ts)
    results = []
    for (src, dst, port), times in flows.items():
        times.sort()
        gaps = [b - a for a, b in zip(times, times[1:], strict=False)]
        if len(gaps) < MIN_EVENTS - 1:
            continue
        mean = statistics.mean(gaps)
        cv = statistics.pstdev(gaps) / mean if mean else 0.0
        results.append({"src": src, "dst": dst, "port": port, "events": len(times),
                        "mean_gap_s": round(mean, 1), "cv": round(cv, 2), "beacon": cv < MAX_CV})
    return sorted(results, key=lambda r: r["cv"])


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("csv", nargs="?", help="tshark CSV: epoch,src,dst,dport")
    ap.add_argument("--demo", action="store_true", help="analyse built-in synthetic data")
    args = ap.parse_args(argv)
    if not args.demo and not args.csv:
        ap.error("give a CSV file or --demo")
    rows = demo() if args.demo else load(args.csv)
    print(f"{'source':<15} {'destination':<15} {'port':>5} {'events':>6} {'mean gap s':>10} {'CV':>5}  verdict")
    found = 0
    for r in analyse(rows):
        verdict = "BEACON-LIKE" if r["beacon"] else "irregular"
        found += r["beacon"]
        print(f"{r['src']:<15} {r['dst']:<15} {r['port']:>5} {r['events']:>6} {r['mean_gap_s']:>10} {r['cv']:>5}  {verdict}")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
