#!/usr/bin/env python3
"""Sensor health / visibility report for one or more pcaps (lab 02-12).

For each capture it measures what a SOC needs to trust a sensor:
  VLANs seen               which segments reach the sensor
  TCP sessions             share of sessions where both SYN and SYN-ACK were captured (one-way = SPAN/TAP direction problem)
  inside clients           distinct 10.20.10.x hosts visible (0 behind NAT)
  encrypted bytes          share of TCP payload bytes that are TLS application records
  HTTP requests            cleartext requests readable, and how many carry X-Forwarded-For (true client behind a proxy/LB)
Usage: python3 sensor_health.py capture.pcap [capture2.pcap ...]
"""
from __future__ import annotations

import sys
from collections import defaultdict

from scapy.all import IP, TCP, Dot1Q, Raw, rdpcap


def report(path: str) -> None:
    pk = rdpcap(path)
    vlans: dict[int, int] = defaultdict(int)
    syn, synack = set(), set()
    clients, xff = set(), []
    tls_bytes = tcp_bytes = http = 0
    for p in pk:
        vlans[p[Dot1Q].vlan if Dot1Q in p else 0] += 1
        if IP not in p:
            continue
        for a in (p[IP].src, p[IP].dst):
            if a.startswith("10.20.10."):
                clients.add(a)
        if TCP in p:
            key = tuple(sorted([(p[IP].src, p[TCP].sport), (p[IP].dst, p[TCP].dport)]))
            if p[TCP].flags == "S":
                syn.add(key)
            elif p[TCP].flags == "SA":
                synack.add(key)
            if Raw in p:
                data = bytes(p[Raw].load)
                tcp_bytes += len(data)
                if data[:3] == b"\x17\x03\x03":
                    tls_bytes += len(data)
                if data[:4] in (b"GET ", b"POST"):
                    http += 1
                    for line in data.split(b"\r\n"):
                        if line.lower().startswith(b"x-forwarded-for:"):
                            xff.append(line.split(b":", 1)[1].strip().decode())
    sessions = syn | synack
    both = len(syn & synack)
    print(f"== {path}")
    print(f"  frames={len(pk)}  VLANs seen: " + ", ".join(f"{'untagged' if v == 0 else v}({n})" for v, n in sorted(vlans.items())))
    if sessions:
        print(f"  TCP sessions={len(sessions)}  both directions={both} ({100 * both / len(sessions):.0f}%)"
              f"  SYN only={len(syn - synack)}  SYN-ACK only={len(synack - syn)}")
    print(f"  inside clients visible={len(clients)} {sorted(clients) if clients else '(none - NAT or wrong segment)'}")
    if tcp_bytes:
        print(f"  TCP payload={tcp_bytes} B  TLS application data={100 * tls_bytes / tcp_bytes:.0f}%")
    print(f"  cleartext HTTP requests={http}  with X-Forwarded-For={len(xff)} {sorted(set(xff))}")
    warn = []
    if sessions and both / len(sessions) < 0.9:
        warn.append("one-way capture: check SPAN 'both' / TAP direction")
    if clients and len(vlans) <= 1 and 0 in vlans:
        warn.append("no VLAN tags: cannot tell segments apart (SPAN 'encapsulation replicate' or per-VLAN sessions)")
    if not clients:
        warn.append("no inside client addresses: capture point is after NAT")
    if tcp_bytes and tls_bytes / tcp_bytes > 0.8:
        warn.append("mostly encrypted: add a capture point behind the TLS terminator or use TLS metadata/logs")
    for w in warn:
        print(f"  WARN {w}")


def main() -> None:
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    for path in sys.argv[1:]:
        report(path)


if __name__ == "__main__":
    main()
