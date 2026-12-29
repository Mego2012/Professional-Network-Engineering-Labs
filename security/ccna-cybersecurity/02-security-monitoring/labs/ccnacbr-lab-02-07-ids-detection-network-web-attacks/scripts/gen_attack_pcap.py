#!/usr/bin/env python3
"""Write attacks.pcap for lab 02-07: benign web traffic plus synthetic attacks, all on lab addresses.

Contents (WEB1 = 10.20.100.20, attacker = 10.20.10.66, open resolver = 10.20.100.53):
  - normal browsing from 10.20.10.21
  - TCP SYN port scan of WEB1 (40 ports)                 -> reconnaissance of the attack surface
  - SQL injection (tautology and UNION SELECT) in GET    -> 2.6
  - command injection in a POST body (DVWA-style)        -> 2.6
  - reflected XSS in GET                                 -> 2.6
  - SYN flood: 400 SYNs to WEB1:80 in about 1 s          -> 2.5 DoS
  - DNS reflection/amplification: 60 large DNS responses to a victim that never asked -> 2.5 DDoS technique
  - the same SQL injection over HTTPS (port 443, opaque) -> why content rules need decryption

Nothing is sent on the network. Usage: python3 gen_attack_pcap.py [-o attacks.pcap]   (needs scapy)
"""
from __future__ import annotations

import argparse
import random

from scapy.all import DNS, DNSQR, DNSRR, IP, TCP, UDP, Ether, Raw, wrpcap

WEB, ATK, USER, RESOLVER, VICTIM = "10.20.100.20", "10.20.10.66", "10.20.10.21", "10.20.100.53", "10.20.100.30"
T0 = 1796637600.0  # 2026-12-07 10:00:00 UTC
pkts: list = []
rnd = random.Random(5)  # noqa: S311 - deterministic synthetic data, not cryptography


def add(t: float, p) -> None:
    p.time = T0 + t
    pkts.append(Ether(src="02:00:00:00:00:66", dst="02:00:00:00:00:01") / p)


def session(t: float, cli: str, sport: int, srv: str, dport: int, req: bytes, rsp: bytes) -> None:
    c, s = 1000, 9000
    add(t, IP(src=cli, dst=srv) / TCP(sport=sport, dport=dport, flags="S", seq=c))
    add(t + 0.001, IP(src=srv, dst=cli) / TCP(sport=dport, dport=sport, flags="SA", seq=s, ack=c + 1))
    add(t + 0.002, IP(src=cli, dst=srv) / TCP(sport=sport, dport=dport, flags="A", seq=c + 1, ack=s + 1))
    add(t + 0.003, IP(src=cli, dst=srv) / TCP(sport=sport, dport=dport, flags="PA", seq=c + 1, ack=s + 1) / Raw(req))
    add(t + 0.004, IP(src=srv, dst=cli) / TCP(sport=dport, dport=sport, flags="A", seq=s + 1, ack=c + 1 + len(req)))
    add(t + 0.005, IP(src=srv, dst=cli) / TCP(sport=dport, dport=sport, flags="PA", seq=s + 1, ack=c + 1 + len(req)) / Raw(rsp))
    add(t + 0.006, IP(src=cli, dst=srv) / TCP(sport=sport, dport=dport, flags="A", seq=c + 1 + len(req), ack=s + 1 + len(rsp)))
    add(t + 0.007, IP(src=cli, dst=srv) / TCP(sport=sport, dport=dport, flags="FA", seq=c + 1 + len(req), ack=s + 1 + len(rsp)))
    add(t + 0.008, IP(src=srv, dst=cli) / TCP(sport=dport, dport=sport, flags="FA", seq=s + 1 + len(rsp), ack=c + 2 + len(req)))
    add(t + 0.009, IP(src=cli, dst=srv) / TCP(sport=sport, dport=dport, flags="A", seq=c + 2 + len(req), ack=s + 2 + len(rsp)))


def get(path: str, ua: str = "Mozilla/5.0 LabBrowser") -> bytes:
    return f"GET {path} HTTP/1.1\r\nHost: web1.corp.example.com\r\nUser-Agent: {ua}\r\nAccept: */*\r\n\r\n".encode()


OK = b"HTTP/1.1 200 OK\r\nContent-Type: text/html\r\nContent-Length: 20\r\n\r\n<html>lab page</html>"[:-1]


def build() -> list:
    session(0.0, USER, 50001, WEB, 80, get("/index.php"), OK)
    session(1.0, USER, 50002, WEB, 80, get("/vulnerabilities/sqli/?id=3&Submit=Submit"), OK)
    for i, port in enumerate(range(20, 60)):  # SYN scan of 40 ports
        add(5 + i * 0.01, IP(src=ATK, dst=WEB) / TCP(sport=61000, dport=port, flags="S", seq=1))
        flags = "SA" if port in (22, 25, 53) else "RA"
        add(5 + i * 0.01 + 0.001, IP(src=WEB, dst=ATK) / TCP(sport=port, dport=61000, flags=flags, seq=1, ack=2))
    session(10.0, ATK, 50101, WEB, 80, get("/vulnerabilities/sqli/?id=1%27%20OR%20%271%27%3D%271&Submit=Submit", "sqlmap/1.8"), OK)
    session(11.0, ATK, 50102, WEB, 80,
            get("/vulnerabilities/sqli/?id=1%27%20UNION%20SELECT%20user,password%20FROM%20users--%20-&Submit=Submit", "sqlmap/1.8"), OK)
    body = b"ip=127.0.0.1%3B+cat+%2Fetc%2Fpasswd&Submit=Submit"
    post = (b"POST /vulnerabilities/exec/ HTTP/1.1\r\nHost: web1.corp.example.com\r\nUser-Agent: curl/8.5.0\r\n"
            b"Content-Type: application/x-www-form-urlencoded\r\nContent-Length: " + str(len(body)).encode() + b"\r\n\r\n" + body)
    session(12.0, ATK, 50103, WEB, 80, post, OK)
    session(13.0, ATK, 50104, WEB, 80, get("/vulnerabilities/xss_r/?name=%3Cscript%3Ealert(document.cookie)%3C%2Fscript%3E", "curl/8.5.0"), OK)
    for i in range(400):  # SYN flood
        add(20 + i * 0.0025, IP(src=ATK, dst=WEB) / TCP(sport=rnd.randint(1024, 65535), dport=80, flags="S", seq=rnd.randint(1, 2**31)))
    big = [DNSRR(rrname="example.com", type="TXT", ttl=300, rdata=[c * 250]) for c in "xyz"]
    for i in range(60):  # amplification: answers arrive at a victim that sent no queries
        add(30 + i * 0.05, IP(src=RESOLVER, dst=VICTIM) / UDP(sport=53, dport=rnd.randint(1024, 65535)) /
            DNS(id=i, qr=1, rd=1, ra=1, qd=DNSQR(qname="example.com", qtype=255), an=big))
    tls = b"\x17\x03\x03\x00\x60" + bytes(rnd.getrandbits(8) for _ in range(96))
    session(40.0, ATK, 50105, WEB, 443, tls, tls)
    pkts.sort(key=lambda p: p.time)
    return pkts


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("-o", "--output", default="attacks.pcap")
    a = ap.parse_args()
    wrpcap(a.output, build())
    print(f"wrote {len(pkts)} packets to {a.output}")


if __name__ == "__main__":
    main()
