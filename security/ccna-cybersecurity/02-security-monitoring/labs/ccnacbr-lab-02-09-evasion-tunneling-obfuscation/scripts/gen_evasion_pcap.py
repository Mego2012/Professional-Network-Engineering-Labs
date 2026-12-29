#!/usr/bin/env python3
"""Write evasion.pcap for lab 02-09: normal traffic mixed with synthetic evasion and obfuscation techniques.

  DNS tunnelling     10.20.10.58 -> resolver: 35-byte chunks as base32 labels under t.exfil-lab.example (TXT), data in answers
  ICMP tunnelling    10.20.10.58 -> 203.0.113.140: echo requests/replies carrying 1000-byte data blocks
  Encrypted C2       10.20.10.58 -> 203.0.113.141:443 TLS with SNI cdn-sync.example every 30 s
  Unapproved proxy   10.20.10.59 -> 198.51.100.200:3128 HTTP CONNECT, then TLS inside the tunnel
  Tor-like           10.20.10.60 -> 203.0.113.201:9001 TLS records of 512-byte cells
  P2P                10.20.10.61 -> many peers, BitTorrent handshakes
  VXLAN              172.16.50.1 -> 172.16.50.2 UDP/4789 carrying an inner HTTP request (encapsulation)
  Obfuscated URL     10.20.10.62 GET with a base64-encoded parameter

The "exfiltrated" data is a public lorem-ipsum style text. Nothing is sent. Requires scapy.
Usage: python3 gen_evasion_pcap.py [-o evasion.pcap]
"""
from __future__ import annotations

import argparse
import base64
import random

from scapy.all import DNS, DNSQR, DNSRR, ICMP, IP, TCP, UDP, VXLAN, Ether, Raw, wrpcap

T0 = 1796032800.0  # 2026-11-30 12:00:00 UTC
RES = "10.20.100.53"
rnd = random.Random(9)  # noqa: S311 - deterministic synthetic data, not cryptography
SECRET = (b"LAB DATA ONLY - quarterly-forecast.xlsx row 1..400: region,amount,owner; " * 40)
pkts: list = []


def add(t: float, p) -> None:
    p.time = T0 + t
    pkts.append(p)


def eth(p):
    return Ether(src="02:00:00:00:00:58", dst="02:00:00:00:00:01") / p


def tls_hello(sni: str) -> bytes:
    h = sni.encode()
    ext = (b"\x00\x00" + (len(h) + 5).to_bytes(2, "big") + (len(h) + 3).to_bytes(2, "big") + b"\x00" + len(h).to_bytes(2, "big") + h)
    body = b"\x03\x03" + bytes(32) + b"\x00" + b"\x00\x02\x13\x01" + b"\x01\x00" + len(ext).to_bytes(2, "big") + ext
    hs = b"\x01" + len(body).to_bytes(3, "big") + body
    return b"\x16\x03\x01" + len(hs).to_bytes(2, "big") + hs


def build() -> list:
    # normal DNS from several users
    for i, name in enumerate(["www.example.com", "intranet.corp.example.com", "docs.example.net", "news.example.org"] * 5):
        cli = f"10.20.10.{20 + i % 6}"
        add(i * 3.0, eth(IP(src=cli, dst=RES) / UDP(sport=50000 + i, dport=53) / DNS(id=i, rd=1, qd=DNSQR(qname=name))))
        add(i * 3.0 + 0.003, eth(IP(src=RES, dst=cli) / UDP(sport=53, dport=50000 + i) /
                                 DNS(id=i, qr=1, rd=1, ra=1, qd=DNSQR(qname=name), an=DNSRR(rrname=name, rdata="192.0.2.10"))))
    # DNS tunnel: 50-byte chunks -> base32 labels
    chunks = [SECRET[i:i + 35] for i in range(0, len(SECRET), 35)]
    for n, c in enumerate(chunks):
        label = base64.b32encode(c).decode().rstrip("=").lower()
        q = f"{label[:63]}.{label[63:]}.{n:04d}.t.exfil-lab.example" if len(label) > 63 else f"{label}.{n:04d}.t.exfil-lab.example"
        add(5 + n * 0.5, eth(IP(src="10.20.10.58", dst=RES) / UDP(sport=40000 + n, dport=53) /
                             DNS(id=1000 + n, rd=1, qd=DNSQR(qname=q, qtype="TXT"))))
        add(5 + n * 0.5 + 0.02, eth(IP(src=RES, dst="10.20.10.58") / UDP(sport=53, dport=40000 + n) /
                                    DNS(id=1000 + n, qr=1, rd=1, ra=1, qd=DNSQR(qname=q, qtype="TXT"),
                                        an=DNSRR(rrname=q, type="TXT", rdata=[f"ack{n:04d}"]))))
    # ICMP tunnel
    for n in range(30):
        block = SECRET[n * 100:n * 100 + 1000].ljust(1000, b".")
        add(70 + n, eth(IP(src="10.20.10.58", dst="203.0.113.140") / ICMP(type=8, id=0x4C42, seq=n) / Raw(block)))
        add(70 + n + 0.03, eth(IP(src="203.0.113.140", dst="10.20.10.58") / ICMP(type=0, id=0x4C42, seq=n) /
                               Raw(b"CMD:" + bytes(rnd.getrandbits(8) for _ in range(996)))))
    # normal pings for comparison (Windows-style 32-byte payload)
    for n in range(4):
        add(110 + n, eth(IP(src="10.20.10.21", dst="10.20.100.10") / ICMP(type=8, id=1, seq=n) / Raw(b"abcdefghijklmnopqrstuvwabcdefghi")))
    # encrypted C2 every 30 s
    for n in range(10):
        add(120 + n * 30 + rnd.uniform(-0.5, 0.5), eth(IP(src="10.20.10.58", dst="203.0.113.141") /
                                                      TCP(sport=51000 + n, dport=443, flags="PA") / Raw(tls_hello("cdn-sync.example"))))
    # unapproved proxy: CONNECT then TLS inside
    add(130, eth(IP(src="10.20.10.59", dst="198.51.100.200") / TCP(sport=52000, dport=3128, flags="PA") /
                 Raw(b"CONNECT files.example.net:443 HTTP/1.1\r\nHost: files.example.net:443\r\n\r\n")))
    add(130.05, eth(IP(src="198.51.100.200", dst="10.20.10.59") / TCP(sport=3128, dport=52000, flags="PA") /
                    Raw(b"HTTP/1.1 200 Connection established\r\n\r\n")))
    add(130.1, eth(IP(src="10.20.10.59", dst="198.51.100.200") / TCP(sport=52000, dport=3128, flags="PA") /
                   Raw(tls_hello("files.example.net"))))
    # Tor-like
    add(140, eth(IP(src="10.20.10.60", dst="203.0.113.201") / TCP(sport=52100, dport=9001, flags="PA") /
                 Raw(tls_hello("www.q7vb3kd2mz5xla.example"))))
    for n in range(6):
        add(140.2 + n * 0.1, eth(IP(src="10.20.10.60", dst="203.0.113.201") / TCP(sport=52100, dport=9001, flags="PA") /
                                 Raw(b"\x17\x03\x03\x02\x00" + bytes(512))))
    # P2P
    for n in range(15):
        add(150 + n * 0.2, eth(IP(src="10.20.10.61", dst=f"198.51.100.{rnd.randint(2, 250)}") /
                               TCP(sport=6881, dport=rnd.randint(20000, 65000), flags="PA") / Raw(b"\x13BitTorrent protocol" + bytes(48))))
    # VXLAN with inner HTTP
    inner = (Ether(src="02:00:00:00:aa:01", dst="02:00:00:00:aa:02") / IP(src="192.168.50.10", dst="192.168.50.20") /
             TCP(sport=40404, dport=80, flags="PA") / Raw(b"GET /admin/export?all=1 HTTP/1.1\r\nHost: 192.168.50.20\r\n\r\n"))
    add(160, eth(IP(src="172.16.50.1", dst="172.16.50.2") / UDP(sport=54321, dport=4789) / VXLAN(vni=5010) / inner))
    # obfuscated parameter
    blob = base64.b64encode(b"user=noor;host=PC-ACC07;files=ledger_*.xlsx").decode()
    add(170, eth(IP(src="10.20.10.62", dst="203.0.113.141") / TCP(sport=53000, dport=80, flags="PA") /
                 Raw(f"GET /pixel.gif?d={blob} HTTP/1.1\r\nHost: cdn-sync.example\r\n\r\n".encode())))
    pkts.sort(key=lambda p: p.time)
    return pkts


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("-o", "--output", default="evasion.pcap")
    a = ap.parse_args()
    wrpcap(a.output, build())
    print(f"wrote {len(pkts)} packets to {a.output}")


if __name__ == "__main__":
    main()
