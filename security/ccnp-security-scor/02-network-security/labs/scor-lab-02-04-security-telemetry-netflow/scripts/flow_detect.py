#!/usr/bin/env python3
"""Flow-based detections, in the spirit of a network behaviour analytics engine (own simplified logic).

Input: nfdump output produced with
  nfdump -R <dir> -q -o "fmt:%ts,%sa,%da,%sp,%dp,%pr,%flg,%pkt,%byt" > flows.txt
Detections (thresholds are lab defaults - tune them to your baseline):
  SCAN     one source -> one destination, >= 50 distinct destination ports in 60 s, mostly SYN-only flows
  BEACON   one source -> one destination:port, >= 10 flows whose inter-arrival times have a coefficient of
           variation <= 0.1 (very regular) and a mean interval >= 5 s (excludes bursts such as scan replies)
  EXFIL    one internal source sends >= 50 MB to an external destination in the capture window
Usage: python3 flow_detect.py flows.txt [--internal 10.0.0.0/8]
"""
from __future__ import annotations

import argparse
import ipaddress
import statistics
import sys
from collections import defaultdict
from datetime import datetime


def parse(path: str) -> list[dict]:
    flows = []
    with open(path, encoding="utf-8") as fh:
        for line in fh:
            parts = [p.strip() for p in line.split(",")]
            if len(parts) != 9 or not parts[0][:4].isdigit():
                continue
            ts, sa, da, sp, dp, pr, flg, pkt, byt = parts
            flows.append({"ts": datetime.strptime(ts, "%Y-%m-%d %H:%M:%S.%f").timestamp(), "sa": sa, "da": da,
                          "sp": int(float(sp)), "dp": int(float(dp)), "pr": pr, "flg": flg,
                          "pkt": int(float(pkt)), "byt": _num(byt)})
    return flows


def _num(v: str) -> int:
    mult = {"K": 1e3, "M": 1e6, "G": 1e9}
    v = v.strip()
    if v and v[-1] in mult:
        return int(float(v[:-1].strip()) * mult[v[-1]])
    return int(float(v))


def detect(flows: list[dict], internal: ipaddress.IPv4Network) -> list[str]:
    alerts = []
    ports = defaultdict(list)
    for f in flows:
        if f["pr"] == "TCP" and "S" in f["flg"] and "A" not in f["flg"]:
            ports[(f["sa"], f["da"])].append((f["ts"], f["dp"]))
    for (sa, da), items in ports.items():
        items.sort()
        start = 0
        for end in range(len(items)):
            while items[end][0] - items[start][0] > 60:
                start += 1
            distinct = {p for _, p in items[start:end + 1]}
            if len(distinct) >= 50:
                alerts.append(f"SCAN    {sa} -> {da}: {len({p for _, p in items})} ports, SYN-only")
                break
    times = defaultdict(list)
    for f in flows:
        if ipaddress.ip_address(f["sa"]) in internal:
            times[(f["sa"], f["da"], f["dp"])].append(f["ts"])
    for (sa, da, dp), ts in times.items():
        if len(ts) < 10:
            continue
        ts.sort()
        gaps = [b - a for a, b in zip(ts, ts[1:], strict=False)]
        mean = statistics.mean(gaps)
        cv = statistics.pstdev(gaps) / mean if mean else 1
        if mean >= 5 and cv <= 0.1:
            alerts.append(f"BEACON  {sa} -> {da}:{dp}: {len(ts)} flows, mean interval {mean:.1f}s, cv {cv:.3f}")
    sent = defaultdict(int)
    for f in flows:
        if ipaddress.ip_address(f["sa"]) in internal and ipaddress.ip_address(f["da"]) not in internal:
            sent[(f["sa"], f["da"])] += f["byt"]
    for (sa, da), b in sent.items():
        if b >= 50_000_000:
            alerts.append(f"EXFIL   {sa} -> {da}: {b / 1e6:.1f} MB sent")
    return alerts


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("flows")
    ap.add_argument("--internal", default="10.0.0.0/8")
    a = ap.parse_args()
    flows = parse(a.flows)
    alerts = detect(flows, ipaddress.ip_network(a.internal))
    print(f"{len(flows)} flows analysed, {len(alerts)} alert(s)")
    for line in alerts:
        print(line)
    return 0


if __name__ == "__main__":
    sys.exit(main())
