#!/usr/bin/env python3
"""Hunt for tunnelling, encryption, proxy and encapsulation evasion in a capture (lab 02-09).

Usage: python3 evasion_hunt.py evasion.pcap [dns|icmp|tls|proxy|encap|p2p|all]

  dns    per parent domain: queries, unique subdomains, mean label length, Shannon entropy, TXT share
  icmp   echo payload sizes and content per conversation (normal pings are small and fixed)
  tls    TLS ClientHello server names, ports and timing per client
  proxy  HTTP CONNECT / absolute-URI requests to non-approved proxies, base64-looking parameters
  encap  decapsulate VXLAN (UDP 4789) and GRE and show the inner conversation
  p2p    fan-out: distinct TCP peers per source and BitTorrent handshakes
The thresholds are teaching values: tune them on your own baseline before trusting them.
"""
from __future__ import annotations

import base64
import math
import re
import statistics
import sys
from collections import Counter, defaultdict

from scapy.all import DNS, GRE, ICMP, IP, TCP, UDP, VXLAN, Raw, rdpcap

APPROVED_PROXIES = {"10.20.99.80"}


def entropy(s: str) -> float:
    c = Counter(s)
    return abs(sum(v / len(s) * math.log2(v / len(s)) for v in c.values())) if s else 0.0


def parent(name: str) -> str:
    parts = name.rstrip(".").split(".")
    return ".".join(parts[-3:]) if len(parts) > 3 else ".".join(parts[-2:])


def dns(pkts) -> None:
    by = defaultdict(lambda: {"q": 0, "subs": set(), "lens": [], "txt": 0, "clients": set()})
    for p in pkts:
        if DNS in p and p[DNS].qr == 0 and p[DNS].qd is not None:
            name = p[DNS].qd.qname.decode().rstrip(".")
            d = by[parent(name)]
            d["q"] += 1
            sub = name[: -len(parent(name))].rstrip(".")
            d["subs"].add(sub)
            d["lens"].append(len(sub))
            d["txt"] += p[DNS].qd.qtype == 16
            d["clients"].add(p[IP].src)
    print(f"{'parent domain':28} {'queries':>7} {'unique':>6} {'mean_len':>8} {'entropy':>7} {'TXT%':>5} clients")
    for dom, d in sorted(by.items(), key=lambda kv: -kv[1]["q"]):
        allsub = "".join(d["subs"])
        flag = "  <-- TUNNEL-LIKE" if statistics.mean(d["lens"]) > 30 and len(d["subs"]) > 20 else ""
        print(f"{dom:28} {d['q']:7} {len(d['subs']):6} {statistics.mean(d['lens']):8.1f} {entropy(allsub):7.2f} "
              f"{100 * d['txt'] / d['q']:5.0f} {','.join(sorted(d['clients']))}{flag}")


def icmp(pkts) -> None:
    by = defaultdict(list)
    for p in pkts:
        if ICMP in p and p[ICMP].type in (0, 8):
            by[(p[IP].src, p[IP].dst, p[ICMP].type)].append(bytes(p[ICMP].payload))
    for (s, d, t), loads in sorted(by.items()):
        sizes = Counter(len(x) for x in loads)
        printable = sum(32 <= b < 127 for x in loads for b in x) / max(sum(len(x) for x in loads), 1)
        flag = "  <-- DATA IN ICMP" if max(sizes) > 100 or len(sizes) > 1 and max(sizes) > 64 else ""
        print(f"{s:15} -> {d:15} {'request' if t == 8 else 'reply  '} n={len(loads):3} sizes={dict(sizes)} "
              f"printable={printable:.0%} first={loads[0][:24]!r}{flag}")


def sni(load: bytes) -> str | None:
    """Walk a TLS ClientHello and return the server_name extension value, if any."""
    if len(load) < 44 or load[0] != 0x16 or load[5] != 0x01:
        return None
    i = 5 + 4 + 2 + 32
    i += 1 + load[i]                                   # session id
    i += 2 + int.from_bytes(load[i:i + 2], "big")      # cipher suites
    i += 1 + load[i]                                   # compression methods
    end = i + 2 + int.from_bytes(load[i:i + 2], "big")
    i += 2
    while i + 4 <= end:
        etype, elen = int.from_bytes(load[i:i + 2], "big"), int.from_bytes(load[i + 2:i + 4], "big")
        if etype == 0:
            n = int.from_bytes(load[i + 7:i + 9], "big")
            return load[i + 9:i + 9 + n].decode(errors="replace")
        i += 4 + elen
    return None


def tls(pkts) -> None:
    seen = defaultdict(list)
    for p in pkts:
        if TCP in p and Raw in p:
            name = sni(bytes(p[Raw].load))
            if name:
                seen[(p[IP].src, name, p[TCP].dport)].append(float(p.time))
    for (cli, name, port), ts in sorted(seen.items()):
        gaps = [b - a for a, b in zip(ts, ts[1:], strict=False)]
        rhythm = f" every ~{statistics.mean(gaps):.0f}s (cv {statistics.pstdev(gaps) / statistics.mean(gaps):.2f})" if len(gaps) > 2 else ""
        odd = " non-standard port" if port not in (443, 8443) else ""
        print(f"{cli:15} sni={name:30} port={port}{odd} hellos={len(ts)}{rhythm}")


def proxy(pkts) -> None:
    for p in pkts:
        if TCP in p and Raw in p:
            first = bytes(p[Raw].load).split(b"\r\n")[0].decode(errors="replace")
            if first.startswith("CONNECT ") or re.match(r"^(GET|POST) https?://", first):
                ok = "approved" if p[IP].dst in APPROVED_PROXIES else "NOT an approved proxy"
                print(f"{p[IP].src:15} -> {p[IP].dst}:{p[TCP].dport} '{first}' ({ok})")
            m = re.search(r"[?&]\w+=([A-Za-z0-9+/]{24,}={0,2})(\s|&)", first)
            if m:
                try:
                    decoded = base64.b64decode(m.group(1)).decode()
                    print(f"{p[IP].src:15} -> {p[IP].dst} base64 parameter decodes to: {decoded}")
                except ValueError:
                    pass


def encap(pkts) -> None:
    for p in pkts:
        inner, kind = None, ""
        if VXLAN in p:
            inner, kind = p[VXLAN].payload, f"VXLAN vni={p[VXLAN].vni}"
        elif GRE in p:
            inner, kind = p[GRE].payload, "GRE"
        if inner is not None and IP in inner:
            first = bytes(inner[Raw].load).split(b"\r\n")[0].decode() if Raw in inner else ""
            print(f"outer {p[IP].src} -> {p[IP].dst} {kind} | inner {inner[IP].src} -> {inner[IP].dst} '{first}'")


def p2p(pkts) -> None:
    peers, sig = defaultdict(set), defaultdict(int)
    for p in pkts:
        if TCP in p:
            peers[p[IP].src].add(p[IP].dst)
            if Raw in p and bytes(p[Raw].load).startswith(b"\x13BitTorrent protocol"):
                sig[p[IP].src] += 1
    for src, dsts in sorted(peers.items(), key=lambda kv: -len(kv[1]))[:5]:
        print(f"{src:15} distinct TCP peers={len(dsts):3} BitTorrent handshakes={sig[src]}")


VIEWS = {"dns": dns, "icmp": icmp, "tls": tls, "proxy": proxy, "encap": encap, "p2p": p2p}


def main() -> None:
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    pkts = [p for p in rdpcap(sys.argv[1]) if IP in p]
    which = sys.argv[2] if len(sys.argv) > 2 else "all"
    for v in (VIEWS if which == "all" else [which]):
        print(f"=== {v}")
        VIEWS[v](pkts)
    _ = UDP  # imported so scapy binds UDP/4789 to VXLAN when the capture is read


if __name__ == "__main__":
    main()
