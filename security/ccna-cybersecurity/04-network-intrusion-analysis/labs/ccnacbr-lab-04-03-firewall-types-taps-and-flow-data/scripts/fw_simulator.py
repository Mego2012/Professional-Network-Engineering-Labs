#!/usr/bin/env python3
"""Replay a PCAP through three toy firewall engines and compare their decisions (objective 4.3).

  stateless : per-packet ACL on L3/L4 headers (like a router ACL with the 'established' keyword)
  stateful  : connection table; only NEW connections are checked against the policy
  dpi       : stateful + application-layer checks on the payload (protocol conformance and two signatures)

All three enforce the same business intent:
  * Internet may open HTTP (TCP 80) to the web server 10.0.50.10
  * users in 10.0.10.0/24 may open HTTP/HTTPS to the Internet
  * the resolver 10.0.100.53 may send DNS queries to the Internet

Usage:
    python3 fw_simulator.py edge.pcap            # summary per test case
    python3 fw_simulator.py edge.pcap -v         # every packet with each engine's decision and reason
This is a teaching model, not a firewall: it ignores fragments, NAT, timeouts and TCP window checks.
"""
from __future__ import annotations

import argparse
import ipaddress
import re
from collections import defaultdict

from scapy.all import IP, TCP, UDP, rdpcap

INSIDE = ipaddress.ip_network("10.0.0.0/8")
USERS = ipaddress.ip_network("10.0.10.0/24")
WEB = ipaddress.ip_address("10.0.50.10")
RESOLVER = ipaddress.ip_address("10.0.100.53")

HTTP_REQUEST = re.compile(rb"^(GET|POST|HEAD|PUT|DELETE|OPTIONS|PATCH) \S+ HTTP/1\.[01]\r\n")
SIGNATURES = [("path traversal in URI", re.compile(rb"^(GET|POST) [^ ]*(\.\./|%2e%2e%2f)", re.I))]

CASES = {50110: "T1 inbound HTTP to web server", 51200: "T2 user browses Internet",
         61000: "T3 ACK scan", 61001: "T3 ACK scan", 61002: "T3 ACK scan", 61003: "T3 ACK scan",
         61004: "T3 ACK scan", 51999: "T4 unsolicited DNS 'reply'", 50300: "T5 path traversal on allowed port",
         51300: "T6 SSH on TCP 80", 40001: "T7 resolver DNS query"}


def five_tuple(pkt):
    ip = pkt[IP]
    l4 = pkt[TCP] if TCP in pkt else pkt[UDP] if UDP in pkt else None
    if l4 is None:
        return None
    proto = "tcp" if TCP in pkt else "udp"
    return (proto, ipaddress.ip_address(ip.src), l4.sport, ipaddress.ip_address(ip.dst), l4.dport)


def case_of(t) -> str:
    return CASES.get(t[2]) or CASES.get(t[4]) or "other"


def policy_allows_new(t) -> bool:
    proto, src, _sport, dst, dport = t
    if proto == "tcp" and src not in INSIDE and dst == WEB and dport == 80:
        return True
    if proto == "tcp" and src in USERS and dst not in INSIDE and dport in (80, 443):
        return True
    return proto == "udp" and src == RESOLVER and dst not in INSIDE and dport == 53


def stateless(pkt, t):
    proto, src, sport, dst, dport = t
    inbound = dst in INSIDE and src not in INSIDE
    if not inbound:  # outbound ACL
        if policy_allows_new(t):
            return True, "permit outbound per policy"
        if proto == "tcp" and src == WEB and sport == 80:
            return True, "permit web server replies (sport 80)"
        return False, "implicit deny outbound"
    if proto == "tcp" and dst == WEB and dport == 80:
        return True, "ACE 1 permit tcp any host 10.0.50.10 eq 80"
    if proto == "tcp" and pkt[TCP].flags & 0x14:  # ACK or RST set
        return True, "ACE 2 permit tcp any 10.0.0.0/8 established (ACK/RST bit set)"
    if proto == "udp" and sport == 53:
        return True, "ACE 3 permit udp any eq domain 10.0.0.0/8"
    return False, "implicit deny inbound"


class Stateful:
    def __init__(self) -> None:
        self.table: set = set()

    @staticmethod
    def key(t):
        proto, a, ap, b, bp = t
        return (proto,) + tuple(sorted([(a, ap), (b, bp)], key=str))

    def decide(self, pkt, t):
        k = self.key(t)
        if k in self.table:
            return True, "ESTABLISHED (in connection table)"
        if t[0] == "tcp" and not (pkt[TCP].flags & 0x02 and not pkt[TCP].flags & 0x10):
            return False, "INVALID (not a SYN and no table entry)"
        if policy_allows_new(t):
            self.table.add(k)
            return True, "NEW connection permitted by policy, entry created"
        return False, "NEW connection denied by policy"


class Dpi(Stateful):
    def __init__(self) -> None:
        super().__init__()
        self.blocked: set = set()

    def decide(self, pkt, t):
        k = self.key(t)
        if k in self.blocked:
            return False, "flow already blocked by DPI"
        ok, why = super().decide(pkt, t)
        if not ok:
            return ok, why
        payload = bytes(pkt[TCP].payload) if TCP in pkt else b""
        if payload and t[4] == 80 and t[0] == "tcp":  # client-to-server data on an HTTP port
            if not HTTP_REQUEST.match(payload):
                self.blocked.add(k)
                proto_guess = "SSH" if payload.startswith(b"SSH-") else "non-HTTP"
                return False, f"app control: {proto_guess} protocol on TCP 80 (expected HTTP)"
            for name, rx in SIGNATURES:
                if rx.search(payload):
                    self.blocked.add(k)
                    return False, f"IPS signature: {name}"
        return True, why


def main() -> None:
    ap = argparse.ArgumentParser(description="Compare stateless, stateful and DPI decisions on a PCAP")
    ap.add_argument("pcap")
    ap.add_argument("-v", "--verbose", action="store_true")
    args = ap.parse_args()
    engines = {"stateless": None, "stateful": Stateful(), "dpi": Dpi()}
    summary = defaultdict(lambda: defaultdict(lambda: [0, 0]))
    for n, pkt in enumerate(rdpcap(args.pcap), 1):
        if IP not in pkt:
            continue
        t = five_tuple(pkt)
        if t is None:
            continue
        line = []
        for name, eng in engines.items():
            ok, why = stateless(pkt, t) if eng is None else eng.decide(pkt, t)
            summary[case_of(t)][name][0 if ok else 1] += 1
            line.append(f"{name}={'PASS' if ok else 'DROP'} ({why})")
        if args.verbose:
            flags = f" {pkt[TCP].flags}" if TCP in pkt else ""
            print(f"{n:3d} {t[0]} {t[1]}:{t[2]} -> {t[3]}:{t[4]}{flags}\n      " + "\n      ".join(line))
    print(f"{'test case':36} {'stateless':>14} {'stateful':>14} {'dpi':>14}   (packets passed/dropped)")
    for case in sorted(summary):
        cells = [f"{summary[case][e][0]:>3} / {summary[case][e][1]:<3}" for e in engines]
        print(f"{case:36} " + " ".join(f"{c:>14}" for c in cells))


if __name__ == "__main__":
    main()
