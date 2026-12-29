#!/usr/bin/env python3
"""SOC shift triage helper for lab 02-11.

Views:
  arp       IP-to-MAC changes for the same IP (ARP spoofing / cache poisoning)
  beacon    periodic outbound TLS sessions (interval mean and coefficient of variation per src/dst/SNI)
  timeline  one UTC timeline from email.log, proxy.log, ngfw.csv, sysmon.jsonl and flows.csv for one host (--host)
  context   for every Suricata alert in eve.json: asset owner/criticality and any change window that covers it
Usage:
  python3 shift_triage.py DIR arp|beacon
  python3 shift_triage.py DIR timeline --host 10.20.10.83
  python3 shift_triage.py DIR context --eve path/to/eve.json
DIR is the folder written by gen_shift.py.
"""
from __future__ import annotations

import argparse
import csv
import json
import statistics
from collections import defaultdict
from datetime import datetime, timezone
from pathlib import Path


def utc(s: str) -> datetime:
    return datetime.fromisoformat(s.replace("Z", "+00:00")).astimezone(timezone.utc)


def arp(d: Path) -> None:
    from scapy.all import ARP, rdpcap
    seen: dict[str, list] = defaultdict(list)
    for p in rdpcap(str(d / "shift.pcap")):
        if ARP in p and p[ARP].op == 2:
            t = datetime.fromtimestamp(float(p.time), timezone.utc).strftime("%H:%M:%S")
            if not seen[p[ARP].psrc] or seen[p[ARP].psrc][-1][1] != p[ARP].hwsrc:
                seen[p[ARP].psrc].append((t, p[ARP].hwsrc))
    for ip, hist in seen.items():
        flag = "  <-- MAC CHANGED (possible ARP spoofing)" if len({m for _, m in hist}) > 1 else ""
        print(f"{ip:15} " + " -> ".join(f"{m}@{t}" for t, m in hist) + flag)


def sni_of(raw: bytes) -> str:
    """Walk a ClientHello: record(5) hs(4) version(2) random(32) session_id, cipher_suites, compression, extensions."""
    i = 43
    i += 1 + raw[i]
    i += 2 + int.from_bytes(raw[i:i + 2], "big")
    i += 1 + raw[i]
    end = i + 2 + int.from_bytes(raw[i:i + 2], "big")
    i += 2
    while i + 4 <= end:
        etype, elen = int.from_bytes(raw[i:i + 2], "big"), int.from_bytes(raw[i + 2:i + 4], "big")
        if etype == 0:
            return raw[i + 9:i + 4 + elen].decode(errors="replace")
        i += 4 + elen
    return "?"


def beacon(d: Path) -> None:
    from scapy.all import IP, TCP, Raw, rdpcap
    times: dict[tuple, list] = defaultdict(list)
    for p in rdpcap(str(d / "shift.pcap")):
        if TCP in p and Raw in p and bytes(p[Raw].load)[:1] == b"\x16" and bytes(p[Raw].load)[5:6] == b"\x01":
            sni = sni_of(bytes(p[Raw].load))
            times[(p[IP].src, p[IP].dst, sni)].append(float(p.time))
    for (src, dst, sni), ts in times.items():
        gaps = [b - a for a, b in zip(ts, ts[1:], strict=False)]
        if len(gaps) >= 3:
            m = statistics.mean(gaps)
            cv = statistics.pstdev(gaps) / m
            flag = "  <-- REGULAR (beacon-like)" if cv < 0.1 else ""
            print(f"{src:15} -> {dst:15} sni={sni:24} n={len(ts):3} mean={m:6.1f}s cv={cv:.3f}{flag}")


def timeline(d: Path, host: str) -> None:
    rows = []
    hostname = next((r["hostname"] for r in csv.DictReader(open(d / "asset-inventory.csv")) if r["ip"] == host), host)
    for line in open(d / "email.log"):
        if "@corp.example.com" in line and any(u in line for u in (hostname.lower(), "dana")):
            rows.append((line[:20], "email", line[21:160].strip()))
    for line in open(d / "proxy.log"):
        if f" {host} " in line:
            rows.append((line[:20], "proxy", line[21:150].strip()))
    for r in csv.DictReader(open(d / "ngfw.csv")):
        if host in (r["src"], r["dst"]):
            rows.append((r["time"], "ngfw", f'{r["user"]} -> {r["dst"]}:{r["dport"]} app={r["app"]} risk={r["risk"]} {r["action"]}'))
    for line in open(d / "sysmon.jsonl"):
        e = json.loads(line)
        if e.get("Computer") == hostname:
            what = e.get("CommandLine") or f'{e["Image"].split(chr(92))[-1]} -> {e.get("DestinationHostname")}:{e.get("DestinationPort")}'
            rows.append((e["UtcTime"], f'sysmon{e["EventID"]}', what[:110]))
    for r in csv.DictReader(open(d / "flows.csv")):
        if host in (r["src"], r["dst"]):
            rows.append((r["start"], "flow", f'{r["src"]} -> {r["dst"]}:{r["dport"]}/{r["proto"]} pkts={r["packets"]} bytes={r["bytes"]}'))
    for t, src, what in sorted(rows):
        print(f"{t} {src:8} {what}")


def context(d: Path, eve: Path) -> None:
    assets = {r["ip"]: r for r in csv.DictReader(open(d / "asset-inventory.csv"))}
    changes = list(csv.DictReader(open(d / "change-calendar.csv")))
    alerts = [json.loads(line) for line in open(eve)]
    for e in sorted((a for a in alerts if a.get("event_type") == "alert"), key=lambda a: a["timestamp"]):
        t = datetime.fromtimestamp(datetime.fromisoformat(e["timestamp"]).timestamp(), timezone.utc)
        src, dst = e["src_ip"], e["dest_ip"]
        chg = [c["change"] for c in changes if src in c["source_hosts"].split() and utc(c["start_utc"]) <= t <= utc(c["end_utc"])]
        a = assets.get(dst, assets.get(src, {}))
        print(f'{t:%H:%M:%S} sid={e["alert"]["signature_id"]} {src} -> {dst} asset={a.get("hostname", "?")}({a.get("criticality", "?")})'
              f' change={",".join(chg) or "-"}  {e["alert"]["signature"]}')


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("dir", type=Path)
    ap.add_argument("view", choices=["arp", "beacon", "timeline", "context"])
    ap.add_argument("--host", default="10.20.10.83")
    ap.add_argument("--eve", type=Path)
    a = ap.parse_args()
    if a.view == "arp":
        arp(a.dir)
    elif a.view == "beacon":
        beacon(a.dir)
    elif a.view == "timeline":
        timeline(a.dir, a.host)
    else:
        if not a.eve:
            ap.error("context needs --eve")
        context(a.dir, a.eve)


if __name__ == "__main__":
    main()
