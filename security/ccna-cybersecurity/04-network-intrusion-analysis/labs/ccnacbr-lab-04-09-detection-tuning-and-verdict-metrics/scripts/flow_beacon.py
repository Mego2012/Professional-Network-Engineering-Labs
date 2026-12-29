#!/usr/bin/env python3
"""Flow-based detections for Lab 04-09 (transaction data only - no payload).

Reads nfdump text output made with:
  nfdump -R flows -q -o "fmt:%ts|%pr|%sa|%sp|%da|%dp|%pkt|%byt" > flows.txt
and reports two heuristics:
  beacon  >= --min-count connections from one source to one destination:port whose start-time intervals have a
          coefficient of variation (stdev / mean) <= --max-cv  (regular, machine-like timing)
  volume  a single flow from an inside host to an outside host with >= --min-bytes bytes
  fanout  one outside source with single-packet TCP flows to >= --min-hosts different inside hosts (scan)
Writes detections as CSV (source,src,dst,dport) for score.py with --out, and prints a summary.
An --allow file (one "dst:dport" per line) suppresses known-good periodic services.
"""
from __future__ import annotations

import argparse
import csv
import statistics
from collections import defaultdict
from datetime import datetime


def parse(path: str):
    with open(path) as fh:
        for line in fh:
            f = [x.strip() for x in line.split("|")]
            if len(f) != 8 or not f[6].isdigit():
                continue
            ts = datetime.strptime(f[0], "%Y-%m-%d %H:%M:%S.%f").timestamp()
            yield ts, f[1], f[2], f[3], f[4], f[5], int(f[6]), int(f[7])


def main() -> None:
    ap = argparse.ArgumentParser(description="Beacon and volume heuristics on NetFlow text output")
    ap.add_argument("flows")
    ap.add_argument("--inside", default="10.0.50.")
    ap.add_argument("--min-count", type=int, default=8)
    ap.add_argument("--max-cv", type=float, default=0.15)
    ap.add_argument("--min-bytes", type=int, default=100000)
    ap.add_argument("--min-hosts", type=int, default=8)
    ap.add_argument("--allow", help="file with dst:dport entries to ignore for the beacon heuristic")
    ap.add_argument("--out", help="write detections CSV for score.py")
    args = ap.parse_args()
    allow = set()
    if args.allow:
        with open(args.allow) as fh:
            allow = {ln.strip() for ln in fh if ln.strip() and not ln.startswith("#")}
    starts: dict[tuple, list[float]] = defaultdict(list)
    dets = []
    probes: dict[str, set[tuple[str, str]]] = defaultdict(set)
    for ts, proto, sa, _sp, da, dp, pkts, byts in parse(args.flows):
        if not sa.startswith(args.inside) and da.startswith(args.inside) and proto.upper().startswith("TCP") and pkts == 1:
            probes[sa].add((da, dp))
        outbound = sa.startswith(args.inside) and not da.startswith(args.inside)
        if outbound and proto.upper().startswith("TCP"):
            starts[(sa, da, dp)].append(ts)
        if outbound and byts >= args.min_bytes:
            dets.append(("netflow:volume", sa, da, dp))
            print(f"VOLUME  {sa} -> {da}:{dp}  {byts} bytes in one flow")
    for (sa, da, dp), ts in sorted(starts.items()):
        if len(ts) < args.min_count:
            continue
        ts.sort()
        gaps = [b - a for a, b in zip(ts, ts[1:], strict=False)]
        mean = statistics.mean(gaps)
        cv = statistics.pstdev(gaps) / mean if mean else 0.0
        if cv <= args.max_cv:
            tag = "allow-listed" if f"{da}:{dp}" in allow else "BEACON"
            print(f"{tag:<12} {sa} -> {da}:{dp}  n={len(ts)} mean={mean:.1f}s cv={cv:.3f}")
            if tag == "BEACON":
                dets.append(("netflow:beacon", sa, da, dp))
    for sa, targets in sorted(probes.items()):
        if len({d for d, _ in targets}) >= args.min_hosts:
            print(f"FANOUT  {sa} -> {len({d for d, _ in targets})} inside hosts with single-packet TCP flows")
            dets += [("netflow:fanout", sa, d, p) for d, p in sorted(targets)]
    if args.out:
        with open(args.out, "w", newline="") as fh:
            w = csv.writer(fh)
            w.writerow(["source", "src", "dst", "dport"])
            w.writerows(dets)


if __name__ == "__main__":
    main()
