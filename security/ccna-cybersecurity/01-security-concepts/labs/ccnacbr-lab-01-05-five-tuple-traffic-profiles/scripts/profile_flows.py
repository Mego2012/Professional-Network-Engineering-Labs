#!/usr/bin/env python3
"""Flow, host-profile and detection views of a PCAP, for lab ccnacbr-lab-01-05.

A small, readable stand-in for what Zeek conn.log, NetFlow and a SIEM do: group packets into
bidirectional flows keyed by the 5-tuple, build a traffic profile per inside host, and run one
rule-based and three statistical/behavioural detections.

Usage:
  python3 profile_flows.py office.pcap flows [--top 15]
  python3 profile_flows.py office.pcap hosts
  python3 profile_flows.py office.pcap tuple 10.0.10.23 51544 198.51.100.77 443 tcp
  python3 profile_flows.py office.pcap detect [--window 10 --ports 20]
Needs:  pip install scapy
"""
from __future__ import annotations

import argparse
import ipaddress
import statistics
from collections import defaultdict
from datetime import datetime, timezone

from scapy.all import DNS, IP, TCP, UDP, PcapReader, Raw

INSIDE = ipaddress.ip_network("10.0.10.0/24")
# Lab-internal space. Do not use ip_address().is_private: Python also treats the RFC 5737
# documentation ranges used here as "simulated Internet" as private.
INTERNAL = [ipaddress.ip_network(n) for n in ("10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16")]
PROTO = {6: "tcp", 17: "udp", 1: "icmp"}


def ts(t: float) -> str:
    return datetime.fromtimestamp(float(t), tz=timezone.utc).strftime("%H:%M:%S")


def load(path: str):
    flows: dict[tuple, dict] = {}
    dns_answers: dict[str, set[str]] = defaultdict(set)  # client -> resolved addresses
    syns: list[tuple[float, str, str, int]] = []
    payload_hits: list[tuple[float, tuple, bytes]] = []
    with PcapReader(path) as reader:
        for p in reader:
            if IP not in p:
                continue
            ip = p[IP]
            l4 = p[TCP] if TCP in p else p[UDP] if UDP in p else None
            sport, dport = (l4.sport, l4.dport) if l4 is not None else (0, 0)
            key = (ip.src, sport, ip.dst, dport, ip.proto)
            rkey = (ip.dst, dport, ip.src, sport, ip.proto)
            if rkey in flows:
                f, direction = flows[rkey], "s2c"
            else:
                f = flows.setdefault(key, {"first": p.time, "last": p.time, "c2s": 0, "s2c": 0, "pkts": 0})
                direction = "c2s"
            f["last"] = p.time
            f["pkts"] += 1
            f[direction] += len(l4.payload) if l4 is not None else len(ip.payload)
            if TCP in p and p[TCP].flags == "S":
                syns.append((float(p.time), ip.src, ip.dst, p[TCP].dport))
            if DNS in p and p[DNS].qr == 1 and p[DNS].an is not None:
                for i in range(p[DNS].ancount):
                    rr = p[DNS].an[i]
                    if rr.type == 1:
                        dns_answers[ip.dst].add(str(rr.rdata))
            if TCP in p and Raw in p and p[Raw].load.strip(b"\x00"):
                payload_hits.append((float(p.time), key, bytes(p[Raw].load)))
    return flows, dns_answers, syns, payload_hits


def cmd_flows(flows, top: int) -> None:
    rows = sorted(flows.items(), key=lambda kv: kv[1]["c2s"], reverse=True)[:top]
    print(f"{'start':8} {'proto':5} {'client':>21} -> {'server':<21} {'pkts':>5} {'bytes_c2s':>10} "
          f"{'bytes_s2c':>10} {'dur_s':>6}")
    for (src, sp, dst, dp, pr), f in rows:
        print(f"{ts(f['first']):8} {PROTO.get(pr, pr):5} {src + ':' + str(sp):>21} -> {dst + ':' + str(dp):<21} "
              f"{f['pkts']:>5} {f['c2s']:>10} {f['s2c']:>10} {float(f['last'] - f['first']):>6.1f}")


def host_profiles(flows, dns_answers):
    prof = defaultdict(lambda: {"flows": 0, "out": 0, "in": 0, "dsts": set(), "nodns": set()})
    for (src, _sp, dst, dp, pr), f in flows.items():
        if ipaddress.ip_address(src) not in INSIDE:
            continue
        h = prof[src]
        h["flows"] += 1
        h["out"] += f["c2s"]
        h["in"] += f["s2c"]
        h["dsts"].add(dst)
        external = not any(ipaddress.ip_address(dst) in net for net in INTERNAL)
        if external and dst not in dns_answers.get(src, set()) and pr == 6:
            h["nodns"].add(f"{dst}:{dp}")
    return prof


def cmd_hosts(flows, dns_answers) -> None:
    prof = host_profiles(flows, dns_answers)
    print(f"{'host':12} {'flows':>5} {'bytes_out':>10} {'bytes_in':>10} {'out/in':>7} {'dsts':>4}  no-DNS external")
    for host in sorted(prof):
        h = prof[host]
        ratio = h["out"] / h["in"] if h["in"] else float("inf")
        print(f"{host:12} {h['flows']:>5} {h['out']:>10} {h['in']:>10} {ratio:>7.2f} {len(h['dsts']):>4}  "
              f"{', '.join(sorted(h['nodns'])) or '-'}")


def cmd_tuple(path: str, src: str, sport: int, dst: str, dport: int, proto: str) -> None:
    pnum = {v: k for k, v in PROTO.items()}[proto]
    a, b = (src, sport), (dst, dport)
    n = total = 0
    with PcapReader(path) as reader:
        for p in reader:
            if IP not in p or p[IP].proto != pnum:
                continue
            l4 = p[TCP] if TCP in p else p[UDP] if UDP in p else None
            if l4 is None:
                continue
            ends = {(p[IP].src, l4.sport), (p[IP].dst, l4.dport)}
            if ends == {a, b}:
                n += 1
                total += len(l4.payload)
                if n <= 6:
                    print(f"{ts(p.time)} {p[IP].src}:{l4.sport} -> {p[IP].dst}:{l4.dport} flags={l4.flags} "
                          f"payload={len(l4.payload)}")
    print(f"... {n} packets, {total} payload bytes in this 5-tuple")


def cmd_detect(flows, dns_answers, syns, hits, window: float, port_threshold: int) -> None:
    print("[rule]  payload signature '/sync/check-in' (cleartext HTTP)")
    seen = defaultdict(int)
    for _t, key, load in hits:
        if b"/sync/check-in" in load:
            seen[(key[0], key[2], key[3])] += 1
    for (src, dst, dp), cnt in sorted(seen.items()):
        print(f"        HIT {src} -> {dst}:{dp} x{cnt}")

    print(f"[window] distinct destination ports per source in any {window:.0f} s sliding window "
          f"(threshold {port_threshold})")
    by_src = defaultdict(list)
    for t, src, _dst, dp in syns:
        by_src[src].append((t, dp))
    for src, events in sorted(by_src.items()):
        events.sort()
        best, best_t, left = 0, 0.0, 0
        for right in range(len(events)):
            while events[right][0] - events[left][0] > window:
                left += 1
            ports = {p for _, p in events[left:right + 1]}
            if len(ports) > best:
                best, best_t = len(ports), events[left][0]
        flag = "ALERT" if best >= port_threshold else "ok   "
        print(f"        {flag} {src:12} max {best:>3} ports in window starting {ts(best_t)}")

    print("[stats] periodicity: >= 10 connections to one destination with low interval jitter")
    starts = defaultdict(list)
    for (src, _sp, dst, dp, pr), f in flows.items():
        if pr == 6:
            starts[(src, dst, dp)].append(float(f["first"]))
    for (src, dst, dp), times in sorted(starts.items()):
        if len(times) < 10:
            continue
        times.sort()
        gaps = [b - a for a, b in zip(times, times[1:], strict=False)]
        mean, sd = statistics.mean(gaps), statistics.pstdev(gaps)
        flag = "ALERT" if sd / mean < 0.1 else "ok   "
        print(f"        {flag} {src} -> {dst}:{dp} n={len(times)} mean={mean:.1f}s sd={sd:.2f}s cv={sd / mean:.3f}")

    print("[stats] upload volume: host bytes_out vs peer median (alert at >= 10x)")
    prof = host_profiles(flows, dns_answers)
    median = statistics.median(h["out"] for h in prof.values())
    for host in sorted(prof):
        factor = prof[host]["out"] / median if median else 0
        flag = "ALERT" if factor >= 10 else "ok   "
        print(f"        {flag} {host:12} bytes_out={prof[host]['out']:>9} ({factor:5.1f}x median {median:.0f})")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("pcap")
    sub = ap.add_subparsers(dest="cmd", required=True)
    f = sub.add_parser("flows")
    f.add_argument("--top", type=int, default=15)
    sub.add_parser("hosts")
    t = sub.add_parser("tuple")
    t.add_argument("src")
    t.add_argument("sport", type=int)
    t.add_argument("dst")
    t.add_argument("dport", type=int)
    t.add_argument("proto", choices=["tcp", "udp"])
    d = sub.add_parser("detect")
    d.add_argument("--window", type=float, default=10.0)
    d.add_argument("--ports", type=int, default=20)
    args = ap.parse_args()
    if args.cmd == "tuple":
        cmd_tuple(args.pcap, args.src, args.sport, args.dst, args.dport, args.proto)
        return
    flows, dns_answers, syns, hits = load(args.pcap)
    if args.cmd == "flows":
        cmd_flows(flows, args.top)
    elif args.cmd == "hosts":
        cmd_hosts(flows, dns_answers)
    else:
        cmd_detect(flows, dns_answers, syns, hits, args.window, args.ports)


if __name__ == "__main__":
    main()
