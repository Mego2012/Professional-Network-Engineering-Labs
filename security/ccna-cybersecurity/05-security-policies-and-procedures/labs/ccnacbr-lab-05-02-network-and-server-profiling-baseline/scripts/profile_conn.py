#!/usr/bin/env python3
"""Build a network profile from a Zeek conn.log (CCNA Cybersecurity 5.7).

Profile elements:
  total throughput            bytes and average Mbit/s per hour, top talkers
  session duration            count / median / p95 / max per service
  ports used                  responder port + protocol, flows and distinct clients
  critical asset address space  who reaches the critical subnets, on which ports, how much

Throughput is attributed to the hour in which a connection *started* (a simplification: Zeek logs a
connection once, when it ends, with its total bytes). Standard library only.

  python3 scripts/profile_conn.py data/conn-baseline.log --critical 172.20.30.0/24 --save data/baseline.json
"""
from __future__ import annotations

import argparse
import ipaddress
import json
import statistics
from collections import Counter, defaultdict
from datetime import datetime, timezone
from pathlib import Path


def read_conn(path: Path) -> list[dict]:
    fields, out = [], []
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.startswith("#fields"):
            fields = line.split("\t")[1:]
        elif line and not line.startswith("#"):
            rec = dict(zip(fields, line.split("\t"), strict=True))
            rec["ts"] = float(rec["ts"])
            rec["duration"] = float(rec["duration"]) if rec["duration"] not in ("-", "") else 0.0
            rec["bytes"] = int(rec["orig_bytes"]) + int(rec["resp_bytes"])
            out.append(rec)
    return out


def pct(values: list[float], p: float) -> float:
    values = sorted(values)
    return values[min(len(values) - 1, int(round(p / 100 * (len(values) - 1))))]


def build_profile(recs: list[dict], critical: list[ipaddress.IPv4Network]) -> dict:
    per_hour = Counter()
    talkers = Counter()
    for r in recs:
        per_hour[datetime.fromtimestamp(r["ts"], tz=timezone.utc).hour] += r["bytes"]
        talkers[r["id.orig_h"]] += r["bytes"]
        talkers[r["id.resp_h"]] += r["bytes"]
    durations = defaultdict(list)
    for r in recs:
        durations[r["service"]].append(r["duration"])
    ports = defaultdict(lambda: {"flows": 0, "clients": set(), "service": ""})
    for r in recs:
        key = f"{r['id.resp_p']}/{r['proto']}"
        ports[key]["flows"] += 1
        ports[key]["clients"].add(r["id.orig_h"])
        ports[key]["service"] = r["service"]
    crit = defaultdict(lambda: [0, 0])
    for r in recs:
        dst = ipaddress.ip_address(r["id.resp_h"])
        src = ipaddress.ip_address(r["id.orig_h"])
        if any(dst in n for n in critical) or any(src in n for n in critical):
            k = f"{r['id.orig_h']} -> {r['id.resp_h']}:{r['id.resp_p']}/{r['proto']}"
            crit[k][0] += 1
            crit[k][1] += r["bytes"]
    return {
        "total_bytes": sum(per_hour.values()),
        "hourly_mbps": {h: round(per_hour[h] * 8 / 3600 / 1e6, 3) for h in range(24)},
        "top_talkers": talkers.most_common(5),
        "duration": {s: {"count": len(v), "median_s": round(statistics.median(v), 2),
                         "p95_s": round(pct(v, 95), 2), "max_s": round(max(v), 2)} for s, v in sorted(durations.items())},
        "ports": {k: {"service": v["service"], "flows": v["flows"], "clients": len(v["clients"])}
                  for k, v in sorted(ports.items(), key=lambda kv: -kv[1]["flows"])},
        "critical_paths": {k: {"flows": v[0], "bytes": v[1]} for k, v in sorted(crit.items())},
    }


def show(p: dict) -> None:
    print(f"== Total throughput: {p['total_bytes'] / 1e9:.2f} GB in {len(p['hourly_mbps'])} hours ==")
    peak = max(p["hourly_mbps"], key=p["hourly_mbps"].get)
    print("  hour(UTC) avg Mbit/s : " + " ".join(f"{h:02d}={p['hourly_mbps'][h]}" for h in range(24)))
    print(f"  peak hour {peak:02d}:00 ({p['hourly_mbps'][peak]} Mbit/s)")
    print("  top talkers (bytes):  " + ", ".join(f"{h} {b / 1e6:.0f} MB" for h, b in p["top_talkers"]))
    print("== Session duration per service (seconds) ==")
    for svc, d in p["duration"].items():
        print(f"  {svc:<11} n={d['count']:<4} median={d['median_s']:<9} p95={d['p95_s']:<9} max={d['max_s']}")
    print("== Ports used (responder side) ==")
    for port, d in p["ports"].items():
        print(f"  {port:<9} {d['service']:<11} flows={d['flows']:<4} distinct clients={d['clients']}")
    print("== Critical asset address space ==")
    for path, d in p["critical_paths"].items():
        print(f"  {path:<46} flows={d['flows']:<3} bytes={d['bytes']}")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("conn_log", type=Path)
    ap.add_argument("--critical", action="append", default=[], help="critical subnet (repeatable)")
    ap.add_argument("--save", type=Path, help="write the profile as JSON (the baseline)")
    args = ap.parse_args()
    nets = [ipaddress.ip_network(c) for c in args.critical] or [ipaddress.ip_network("172.20.30.0/24")]
    profile = build_profile(read_conn(args.conn_log), nets)
    show(profile)
    if args.save:
        args.save.write_text(json.dumps(profile, indent=1) + "\n", encoding="utf-8")
        print(f"baseline written to {args.save}")


if __name__ == "__main__":
    main()
