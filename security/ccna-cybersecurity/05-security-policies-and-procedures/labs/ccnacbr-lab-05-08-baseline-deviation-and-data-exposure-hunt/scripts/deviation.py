#!/usr/bin/env python3
"""Lab 05-08: compare a day of Zeek conn.log with the saved network baseline (lab 05-02).

Deviations reported for the four network-profiling elements:
  throughput   hours above max(3 x baseline, baseline + 1 Mbit/s)
  duration     connections longer than 3 x the baseline p95 of their service
  ports        responder ports not in the baseline, or used by more distinct clients
  critical     flows to/from the critical subnets that are not in the baseline matrix
Uses read_conn/build_profile from profile_conn.py (same folder). Standard library only.

  python3 scripts/deviation.py data/baseline.json data/conn-day2.log --critical 172.20.30.0/24
"""
from __future__ import annotations

import argparse
import ipaddress
import json
from datetime import datetime, timezone
from pathlib import Path

from profile_conn import build_profile, read_conn


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("baseline", type=Path)
    ap.add_argument("conn_log", type=Path)
    ap.add_argument("--critical", action="append", default=[])
    a = ap.parse_args()
    nets = [ipaddress.ip_network(c) for c in a.critical] or [ipaddress.ip_network("172.20.30.0/24")]
    base = json.loads(a.baseline.read_text(encoding="utf-8"))
    recs = read_conn(a.conn_log)
    day = build_profile(recs, nets)

    print("== Throughput deviations ==")
    for h in range(24):
        b, d = base["hourly_mbps"][str(h)], day["hourly_mbps"][h]
        if d > max(3 * b, b + 1):
            print(f"  {h:02d}:00 UTC {d} Mbit/s vs baseline {b}")
            top = sorted((r for r in recs if datetime.fromtimestamp(r["ts"], tz=timezone.utc).hour == h),
                         key=lambda r: -r["bytes"])[:2]
            for r in top:
                print(f"      {r['id.orig_h']} -> {r['id.resp_h']}:{r['id.resp_p']} {r['bytes'] / 1e9:.2f} GB")

    print("== Session duration deviations (> 3 x baseline p95) ==")
    for r in recs:
        p95 = base["duration"].get(r["service"], {}).get("p95_s")
        if p95 is not None and r["duration"] > 3 * p95 and r["duration"] > 60:
            print(f"  {r['id.orig_h']} -> {r['id.resp_h']}:{r['id.resp_p']} {r['service']} "
                  f"{r['duration'] / 3600:.2f} h (baseline p95 {p95} s)")

    print("== Ports used deviations ==")
    for port, d in day["ports"].items():
        b = base["ports"].get(port)
        if b is None:
            print(f"  NEW port {port} ({d['service']}) flows={d['flows']} clients={d['clients']}")
        elif d["clients"] > b["clients"]:
            print(f"  MORE CLIENTS on {port}: {b['clients']} -> {d['clients']}")

    print("== Critical asset address space deviations ==")
    for path, d in day["critical_paths"].items():
        if path not in base["critical_paths"]:
            print(f"  NEW path {path} flows={d['flows']} bytes={d['bytes']}")


if __name__ == "__main__":
    main()
