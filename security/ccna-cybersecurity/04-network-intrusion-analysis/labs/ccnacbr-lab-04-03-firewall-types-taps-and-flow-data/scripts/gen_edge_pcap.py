#!/usr/bin/env python3
"""Generate the Lab 04-03 capture as seen on FW1's outside interface (203.0.113.0/24 side).

Test cases (T-numbers are used by fw_simulator.py and the README):
  T1  outside client opens HTTP to the published web server (allowed by every firewall type)
  T2  inside user browses an Internet site (outbound session + its return traffic)
  T3  ACK "scan": unsolicited TCP ACK packets from the Internet to inside hosts
  T4  spoofed "DNS reply": UDP from source port 53 to an inside high port, no query was sent
  T5  allowed HTTP session to the web server carrying a path-traversal exploit
  T6  inside user runs SSH to an Internet host on TCP 80

Usage: python3 gen_edge_pcap.py -o edge.pcap
"""
from __future__ import annotations

import argparse

from labpcap import Clock, dns_pair, frame, http_get, http_resp, stamp, tcp_session
from scapy.all import DNS, DNSQR, DNSRR, TCP, UDP, wrpcap

T0 = 1799830800.0  # 2027-01-13 09:00:00 UTC
WEB = "10.0.50.10"         # published web server (static NAT shown as inside address for simplicity)
PC = "10.0.10.21"
OUT_CLIENT = "198.51.100.40"
OUT_SITE = "198.51.100.80"
ATTACKER = "203.0.113.66"
SSH_EXT = "198.51.100.99"


def build() -> list:
    c = Clock(T0)
    p = []
    # T1
    p += tcp_session(c, OUT_CLIENT, WEB, 50110, 80, [("c", http_get("www.corp.example.com", "/")),
                                                     ("s", http_resp(b"<html>welcome</html>"))], ttl_c=55)
    # T2 (DNS via the internal resolver is not visible outside; the web session is)
    c.jump(5)
    p += tcp_session(c, PC, OUT_SITE, 51200, 80, [("c", http_get("www.example.com", "/news")),
                                                  ("s", http_resp(b"<html>news</html>"))], ttl_s=52)
    # T3 ACK scan: lone ACKs, no handshake
    c.jump(5)
    for i, port in enumerate((22, 80, 135, 445, 3389)):
        p.append(stamp(frame(ATTACKER, PC, TCP(sport=61000 + i, dport=port, flags="A", seq=1, ack=1), ttl=49), c,
                       0.01))
    # T4 spoofed DNS answer with no matching query
    c.jump(5)
    p.append(stamp(frame(ATTACKER, PC, UDP(sport=53, dport=51999) /
                         DNS(id=0x4141, qr=1, rd=1, ra=1, qd=DNSQR(qname="intranet.corp.example.com"),
                             an=DNSRR(rrname="intranet.corp.example.com", ttl=86400, rdata=ATTACKER)), ttl=49), c))
    # T5 allowed port, malicious payload
    c.jump(5)
    p += tcp_session(c, ATTACKER, WEB, 50300, 80,
                     [("c", http_get("www.corp.example.com", "/cgi-bin/show.cgi?file=../../../../etc/passwd",
                                     ua="curl/8.5.0")),
                      ("s", http_resp(b"root:x:0:0:root:/root:/bin/bash\n", ctype="text/plain"))], ttl_c=49)
    # T6 SSH protocol on TCP 80
    c.jump(5)
    p += tcp_session(c, PC, SSH_EXT, 51300, 80, [("c", b"SSH-2.0-OpenSSH_9.6p1\r\n"), ("s", b"SSH-2.0-OpenSSH_9.2p1\r\n"),
                                                 ("c", bytes(range(200))), ("s", bytes(range(200)))], ttl_s=50)
    # a little legitimate DNS from the resolver to the Internet for the NetFlow comparison
    c.jump(2)
    p += dns_pair(c, "10.0.100.53", "192.0.2.53", "www.example.com", OUT_SITE, qid=0x5101, sport=40001)
    return p


def main() -> None:
    ap = argparse.ArgumentParser(description="Generate the Lab 04-03 edge PCAP")
    ap.add_argument("-o", "--output", default="edge.pcap")
    args = ap.parse_args()
    pkts = build()
    wrpcap(args.output, pkts)
    print(f"wrote {len(pkts)} packets to {args.output}")


if __name__ == "__main__":
    main()
