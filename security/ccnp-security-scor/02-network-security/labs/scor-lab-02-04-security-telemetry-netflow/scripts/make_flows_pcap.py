#!/usr/bin/env python3
"""Build a synthetic one-hour traffic capture for flow-telemetry analysis (nothing is sent).

Contents (all lab addresses):
  * normal web/DNS from 10.0.10.0/24 users
  * a TCP SYN scan from 10.0.10.66 over 200 ports of 10.0.20.5
  * a beacon from 10.0.10.23 to 198.51.100.77:443 every 60 s (+-1 s jitter)
  * a 60 MB upload from 10.0.10.31 to 203.0.113.200:443 (data exfiltration pattern)
Usage: python3 make_flows_pcap.py traffic.pcap
"""
# ruff: noqa: S311 - pseudo-random values only shape synthetic lab traffic, nothing security-relevant
import random
import sys

from scapy.all import DNS, DNSQR, IP, TCP, UDP, Ether, PcapWriter

random.seed(7)
T0 = 1_767_225_600.0  # 2026-01-01 00:00:00 UTC
out = PcapWriter(sys.argv[1] if len(sys.argv) > 1 else "traffic.pcap", sync=False)
E = Ether(src="02:00:00:00:00:01", dst="02:00:00:00:00:02")
n = 0


def w(ts: float, pkt) -> None:
    global n
    pkt.time = ts
    out.write(pkt)
    n += 1


def tcp_flow(ts, src, dst, sport, dport, up_bytes, down_bytes, mss=1400):
    w(ts, E / IP(src=src, dst=dst) / TCP(sport=sport, dport=dport, flags="S"))
    w(ts + 0.01, E / IP(src=dst, dst=src) / TCP(sport=dport, dport=sport, flags="SA"))
    t = ts + 0.02
    for size, (a, b, sp, dp) in ((up_bytes, (src, dst, sport, dport)), (down_bytes, (dst, src, dport, sport))):
        while size > 0:
            chunk = min(mss, size)
            w(t, E / IP(src=a, dst=b) / TCP(sport=sp, dport=dp, flags="PA") / (b"x" * chunk))
            size -= chunk
            t += 0.001
    w(t, E / IP(src=src, dst=dst) / TCP(sport=sport, dport=dport, flags="FA"))
    w(t + 0.01, E / IP(src=dst, dst=src) / TCP(sport=dport, dport=sport, flags="FA"))


# normal users
for _ in range(300):
    ts = T0 + random.uniform(0, 3500)
    user = f"10.0.10.{random.randint(100, 140)}"
    w(ts, E / IP(src=user, dst="10.0.10.53") / UDP(sport=random.randint(30000, 60000), dport=53)
      / DNS(rd=1, qd=DNSQR(qname="www.example.com")))
    tcp_flow(ts + 0.05, user, f"203.0.113.{random.randint(10, 40)}", random.randint(30000, 60000), 443,
             random.randint(500, 3000), random.randint(5000, 80000))
# port scan
for k, port in enumerate(range(1, 201)):
    ts = T0 + 900 + k * 0.05
    w(ts, E / IP(src="10.0.10.66", dst="10.0.20.5") / TCP(sport=45000, dport=port, flags="S"))
    w(ts + 0.001, E / IP(src="10.0.20.5", dst="10.0.10.66") / TCP(sport=port, dport=45000, flags="RA"))
# beacon
for k in range(55):
    tcp_flow(T0 + 120 + k * 60 + random.uniform(-1, 1), "10.0.10.23", "198.51.100.77", 50000 + k, 443, 320, 180)
# exfiltration
tcp_flow(T0 + 2400, "10.0.10.31", "203.0.113.200", 51515, 443, 60_000_000, 4000, mss=60000)
out.close()
print(f"wrote {n} packets")
