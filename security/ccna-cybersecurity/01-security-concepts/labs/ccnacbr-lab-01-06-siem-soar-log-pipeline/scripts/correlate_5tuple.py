#!/usr/bin/env python3
"""Pivot from an OUTSIDE 5-tuple to the inside host through the NAT (conntrack) log - lab 01-06.

Inputs (formats produced in the lab):
  --nat   GW01 /var/log/conntrack-nat.log    (conntrack -E -e NEW -o timestamp)
  --zeek  GW01 /opt/zeek/logs/current/conn.log (JSON, inside interface, before NAT)
  --ext   INET01 /var/log/nginx/lab-tuple.log  ("ip:port -> ip:port [iso-time] ...")

Usage:
  python3 correlate_5tuple.py --nat N --zeek Z --ext E --find '203.0.113.2:60001>198.51.100.77:443'
  python3 correlate_5tuple.py --nat N --zeek Z --ext E --find ... --naive        # the classic mistake
  python3 correlate_5tuple.py --zeek Z --group 10.0.10.23                       # everything one host did
Standard library only.
"""
from __future__ import annotations

import argparse
import json
import re
from datetime import datetime, timezone

CT = re.compile(r"^\[(?P<ts>[\d.]+)\]\s+\[NEW\]\s+(?P<proto>\w+)\s+\d+\s+\d+\s+(?:\w+\s+)?"
                r"src=(?P<src>\S+) dst=(?P<dst>\S+) sport=(?P<sport>\d+) dport=(?P<dport>\d+).*?"
                r"src=(?P<rsrc>\S+) dst=(?P<rdst>\S+) sport=(?P<rsport>\d+) dport=(?P<rdport>\d+)")
EXT = re.compile(r"^(?P<src>[\d.]+):(?P<sport>\d+) -> (?P<dst>[\d.]+):(?P<dport>\d+) \[(?P<time>[^\]]+)\] (?P<rest>.*)")


def load_nat(path):
    rows = []
    with open(path, encoding="utf-8") as fh:
        for line in fh:
            m = CT.match(line)
            if m:
                rows.append(m.groupdict())
    return rows


def load_zeek(path):
    with open(path, encoding="utf-8") as fh:
        return [json.loads(line) for line in fh if line.startswith("{")]


def load_ext(path):
    rows = []
    with open(path, encoding="utf-8") as fh:
        for line in fh:
            m = EXT.match(line.strip())
            if m:
                d = m.groupdict()
                d["epoch"] = datetime.fromisoformat(d["time"]).timestamp()
                rows.append(d)
    return rows


def hms(epoch) -> str:
    return datetime.fromtimestamp(float(epoch), tz=timezone.utc).strftime("%H:%M:%SZ")


def find(args) -> None:
    left, right = args.find.split(">")
    osrc, osport = left.split(":")
    odst, odport = right.split(":")
    ext = [e for e in load_ext(args.ext) if (e["src"], e["sport"], e["dst"], e["dport"]) == (osrc, osport, odst, odport)]
    print(f"[1] external log: {len(ext)} record(s) for {osrc}:{osport} -> {odst}:{odport}")
    for e in ext:
        print(f"    {e['time']} {e['rest']}")
    if not ext:
        return
    when = ext[0]["epoch"]
    nat = load_nat(args.nat)
    if args.naive:
        cands = [n for n in nat if n["sport"] == osport and n["dst"] == odst and n["dport"] == odport]
        print(f"[2] NAIVE: inside flows with the same source port {osport} (ignores the translation): {len(cands)}")
    else:
        cands = [n for n in nat if (n["rsrc"], n["rsport"], n["rdst"], n["rdport"]) == (odst, odport, osrc, osport)
                 and abs(float(n["ts"]) - when) <= args.tolerance]
        print(f"[2] NAT log: reply tuple {odst}:{odport} -> {osrc}:{osport} within +/-{args.tolerance:g} s: {len(cands)}")
    for n in cands:
        print(f"    {hms(n['ts'])} inside "
              f"{n['src']}:{n['sport']} -> {n['dst']}:{n['dport']}/{n['proto']}  (translated to {n['rdst']}:{n['rdport']})")
    zeek = load_zeek(args.zeek)
    for n in cands:
        hits = [z for z in zeek if (z["id.orig_h"], str(z["id.orig_p"]), z["id.resp_h"], str(z["id.resp_p"]))
                == (n["src"], n["sport"], n["dst"], n["dport"])]
        for z in hits:
            print(f"[3] Zeek (inside): uid={z['uid']} {z['id.orig_h']}:{z['id.orig_p']} -> {z['id.resp_h']}:"
                  f"{z['id.resp_p']}/{z['proto']} service={z.get('service')} orig_bytes={z['orig_bytes']} "
                  f"resp_bytes={z['resp_bytes']} duration={z['duration']}s")


def group(args) -> None:
    zeek = [z for z in load_zeek(args.zeek) if z["id.orig_h"] == args.group]
    total = sum(int(z["orig_bytes"]) for z in zeek)
    print(f"all flows from {args.group}: {len(zeek)} flows, {total} bytes sent")
    for z in zeek:
        print(f"  {hms(z['ts'])} {z['id.orig_h']}:{z['id.orig_p']}"
              f" -> {z['id.resp_h']}:{z['id.resp_p']}/{z['proto']} {z.get('service')} out={z['orig_bytes']}")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--nat")
    ap.add_argument("--zeek", required=True)
    ap.add_argument("--ext")
    ap.add_argument("--find", help="outside tuple 'src:port>dst:port'")
    ap.add_argument("--group", help="inside IP: list every flow of that host")
    ap.add_argument("--tolerance", type=float, default=10.0, help="seconds of clock difference allowed")
    ap.add_argument("--naive", action="store_true", help="match on source port only (wrong across PAT)")
    args = ap.parse_args()
    if args.find:
        find(args)
    if args.group:
        group(args)


if __name__ == "__main__":
    main()
