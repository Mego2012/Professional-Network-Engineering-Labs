#!/usr/bin/env python3
"""Lab 02-02: what does a sensor see before and after ACLs, NAT/PAT, tunnels, encryption, P2P, Tor and load balancers?

  generate DIR   write synthetic paired captures (one file per capture point) into DIR
  compare  DIR   print, for every capture, what an analyst can and cannot read

All traffic is synthetic and built in memory with scapy (RFC 1918 / RFC 5737 addresses, .example names).
The "Tor" and "P2P" captures only imitate the shape of that traffic; no real relay or peer is involved.

Requires: pip install scapy
"""
from __future__ import annotations

import argparse
import os
import random
from pathlib import Path

from scapy.all import ESP, GRE, IP, TCP, UDP, Ether, Raw, rdpcap, wrpcap

BASE = 1796119200.0  # 2026-12-01 10:00:00 UTC
HTTP_REQ = (b"GET /payroll/report.pdf HTTP/1.1\r\nHost: intranet.corp.example.com\r\n"
            b"User-Agent: curl/8.5.0\r\nCookie: session=LAB-ONLY\r\n\r\n")


def eth():
    return Ether(src="02:00:00:00:00:21", dst="02:00:00:00:00:01")


def stamp(pkts: list, start: float = 0.0, gap: float = 0.01) -> list:
    for i, p in enumerate(pkts):
        p.time = BASE + start + i * gap
    return pkts


def scenarios() -> dict[str, list]:
    rnd = random.Random(2026)  # noqa: S311 - deterministic synthetic data, not cryptography
    s: dict[str, list] = {}
    # 1. ACL: the outside sensor sees the probes, the inside sensor sees nothing (they were dropped and logged)
    s["acl-outside"] = stamp([eth() / IP(src="198.51.100.77", dst="203.0.113.1") / TCP(sport=41000 + p, dport=p, flags="S")
                              for p in (22, 23, 445, 3389)])
    s["acl-inside"] = []
    # 2. PAT: inside capture shows the real client, outside capture shows only R1's address with new ports
    inside, outside = [], []
    for i, (cli, sport) in enumerate([("10.20.10.21", 49152), ("10.20.10.22", 49152), ("10.20.10.23", 50500)]):
        inside.append(eth() / IP(src=cli, dst="192.0.2.80") / TCP(sport=sport, dport=80, flags="S"))
        outside.append(eth() / IP(src="203.0.113.1", dst="192.0.2.80") / TCP(sport=1024 + i, dport=80, flags="S"))
    s["pat-inside"], s["pat-outside"] = stamp(inside), stamp(outside, 0.001)
    # 3. GRE encapsulation (no encryption): outer header between tunnel endpoints, inner packet readable
    inner = IP(src="10.20.10.21", dst="10.21.10.21") / TCP(sport=49200, dport=80, flags="PA") / Raw(HTTP_REQ)
    s["gre-transit"] = stamp([eth() / IP(src="203.0.113.1", dst="198.51.100.2") / GRE() / inner])
    # 4. GRE protected by IPsec ESP (transport mode): only the ESP header and SPI are readable
    s["ipsec-transit"] = stamp([eth() / IP(src="203.0.113.1", dst="198.51.100.2") /
                                ESP(spi=0x1A2B3C4D, seq=i + 1) / Raw(bytes(rnd.getrandbits(8) for _ in range(160)))
                                for i in range(3)])
    # 5. TLS: handshake metadata visible, application data opaque
    tls_rec = b"\x17\x03\x03\x00\x80" + bytes(rnd.getrandbits(8) for _ in range(128))
    s["tls-session"] = stamp([eth() / IP(src="10.20.10.21", dst="192.0.2.80") / TCP(sport=49300, dport=443, flags="PA") /
                              Raw(tls_rec) for _ in range(3)])
    # 6. Load balancer: client -> VIP, then LB (source NAT) -> pool member with X-Forwarded-For
    s["lb-frontend"] = stamp([eth() / IP(src="10.20.10.21", dst="10.20.10.100") / TCP(sport=49400, dport=80, flags="PA") /
                              Raw(b"GET / HTTP/1.1\r\nHost: shop.corp.example.com\r\n\r\n")])
    s["lb-backend"] = stamp([eth() / IP(src="10.20.10.100", dst=f"10.20.10.11{n}") / TCP(sport=33000 + n, dport=8080, flags="PA") /
                             Raw(b"GET / HTTP/1.1\r\nHost: shop.corp.example.com\r\nX-Forwarded-For: 10.20.10.21\r\n\r\n")
                             for n in (1, 2)], 0.002)
    # 7. P2P: one host talking to many peers on high ports, BitTorrent handshake string
    s["p2p"] = stamp([eth() / IP(src="10.20.10.23", dst=f"198.51.100.{rnd.randint(2, 250)}") /
                      TCP(sport=6881, dport=rnd.randint(20000, 65000), flags="PA") /
                      Raw(b"\x13BitTorrent protocol" + bytes(8) + bytes(40)) for _ in range(12)])
    # 8. Tor-like: TLS to a relay on ORPort 9001 with a random-looking server name
    host = "www." + "".join(rnd.choice("abcdefghijklmnopqrstuvwxyz234567") for _ in range(14)) + ".example"
    s["tor-like"] = stamp([eth() / IP(src="10.20.10.24", dst="203.0.113.201") / TCP(sport=49500, dport=9001, flags="PA") /
                           Raw(b"\x16\x03\x01\x00\x30\x01" + host.encode())] +
                          [eth() / IP(src="10.20.10.24", dst="203.0.113.201") / TCP(sport=49500, dport=9001, flags="PA") /
                           Raw(b"\x17\x03\x03\x02\x00" + bytes(512)) for _ in range(4)])
    return s


def describe(p) -> str:
    ip = p[IP]
    if GRE in p:
        i = p[GRE].payload
        first = bytes(i[Raw].load).split(b"\r\n")[0].decode() if Raw in i else ""
        return f"outer {ip.src} > {ip.dst} GRE | inner {i.src} > {i.dst} {i.proto and 'TCP'}:{i[TCP].dport} | payload readable: '{first}'"
    if ESP in p:
        return f"{ip.src} > {ip.dst} ESP spi=0x{p[ESP].spi:08x} seq={p[ESP].seq} | inner header and payload: ENCRYPTED"
    if TCP in p:
        t, load = p[TCP], bytes(p[Raw].load) if Raw in p else b""
        if load.startswith(b"\x17\x03"):
            view = "TLS application data: ENCRYPTED"
        elif load.startswith(b"\x16\x03"):
            view = "TLS handshake: server name '" + load[6:].decode(errors="replace") + "'"
        elif load.startswith(b"\x13BitTorrent"):
            view = "BitTorrent handshake"
        elif load:
            lines = load.split(b"\r\n")
            xff = [ln.decode() for ln in lines if ln.lower().startswith(b"x-forwarded-for")]
            view = "HTTP '" + lines[0].decode() + "'" + (f" {xff[0]}" if xff else "")
        else:
            view = f"flags {t.flags}, no payload"
        return f"{ip.src}:{t.sport} > {ip.dst}:{t.dport} | {view}"
    if UDP in p:
        return f"{ip.src}:{p[UDP].sport} > {ip.dst}:{p[UDP].dport}"
    return f"{ip.src} > {ip.dst} proto {ip.proto}"


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("action", choices=["generate", "compare"])
    ap.add_argument("dir")
    a = ap.parse_args()
    d = Path(a.dir)
    if a.action == "generate":
        d.mkdir(parents=True, exist_ok=True)
        for name, pkts in scenarios().items():
            path = d / f"{name}.pcap"
            if pkts:
                wrpcap(str(path), pkts)
            else:
                path.write_bytes(b"")  # nothing reached this capture point
            print(f"{path}: {len(pkts)} packet(s)")
        return
    for path in sorted(d.glob("*.pcap")):
        print(f"== {path.stem}")
        if os.path.getsize(path) == 0:
            print("   (no packets: traffic never reached this capture point)")
            continue
        peers = set()
        for p in rdpcap(str(path)):
            peers.add(p[IP].dst)
            print("   " + describe(p))
        if len(peers) > 5:
            print(f"   -> {len(peers)} distinct remote peers from one host")


if __name__ == "__main__":
    main()
