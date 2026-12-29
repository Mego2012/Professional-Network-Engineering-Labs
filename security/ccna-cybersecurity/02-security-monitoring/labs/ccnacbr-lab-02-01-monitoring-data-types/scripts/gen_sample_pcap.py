#!/usr/bin/env python3
"""Generate a small, fully synthetic packet capture for lab 02-01.

Every address is private (RFC 1918) or documentation space (RFC 5737); every name is
example.com. Nothing here is real traffic and nothing is sent on the wire: the packets are
built in memory with scapy and written to a pcap file.

Sessions in the capture (times are seconds after 2026-12-01 09:00:00 UTC):
  1. DNS lookup of www.example.com by CL1
  2. HTTP GET by CL1 to the simulated Internet web server
  3. TLS 1.3-style ClientHello (with SNI) and encrypted records to the same server
  4. SMTP message from CL2 to the internal mail server
  5. TCP SYN probes from an outside host to SRV1 ports 21-25 and 80 (a small port scan)
  6. ICMP echo between CL1 and SRV1

Usage: python3 gen_sample_pcap.py [-o soc-sample.pcap]
Requires: pip install scapy
"""
from __future__ import annotations

import argparse
import struct

from scapy.all import DNS, DNSQR, DNSRR, ICMP, IP, TCP, UDP, Ether, Raw, wrpcap

BASE = 1764579600.0  # 2026-12-01 09:00:00 UTC
CL1, CL2, SRV1, DNS1, MAIL1 = "10.20.10.21", "10.20.10.22", "10.20.100.10", "10.20.100.53", "10.20.100.25"
WEB = "203.0.113.80"
SCANNER = "198.51.100.77"
MAC_GW, MAC_HOST = "02:00:00:00:00:01", "02:00:00:00:00:21"


class Capture:
    def __init__(self) -> None:
        self.pkts = []

    def add(self, t: float, pkt) -> None:
        pkt.time = BASE + t
        self.pkts.append(pkt)

    def l2(self):
        return Ether(src=MAC_HOST, dst=MAC_GW)

    def tcp_session(self, t: float, cli: str, sport: int, srv: str, dport: int,
                    exchanges: list[tuple[str, bytes]], rtt: float = 0.02) -> float:
        """Three-way handshake, data exchanges ('c' client->server, 's' server->client), FIN close."""
        cseq, sseq = 1000, 5000
        self.add(t, self.l2() / IP(src=cli, dst=srv) / TCP(sport=sport, dport=dport, flags="S", seq=cseq))
        t += rtt
        self.add(t, self.l2() / IP(src=srv, dst=cli) / TCP(sport=dport, dport=sport, flags="SA", seq=sseq, ack=cseq + 1))
        t += 0.001
        cseq += 1
        sseq += 1
        self.add(t, self.l2() / IP(src=cli, dst=srv) / TCP(sport=sport, dport=dport, flags="A", seq=cseq, ack=sseq))
        for direction, payload in exchanges:
            t += rtt
            if direction == "c":
                self.add(t, self.l2() / IP(src=cli, dst=srv) /
                         TCP(sport=sport, dport=dport, flags="PA", seq=cseq, ack=sseq) / Raw(payload))
                cseq += len(payload)
            else:
                self.add(t, self.l2() / IP(src=srv, dst=cli) /
                         TCP(sport=dport, dport=sport, flags="PA", seq=sseq, ack=cseq) / Raw(payload))
                sseq += len(payload)
        t += rtt
        self.add(t, self.l2() / IP(src=cli, dst=srv) / TCP(sport=sport, dport=dport, flags="FA", seq=cseq, ack=sseq))
        t += 0.001
        self.add(t, self.l2() / IP(src=srv, dst=cli) / TCP(sport=dport, dport=sport, flags="FA", seq=sseq, ack=cseq + 1))
        t += 0.001
        self.add(t, self.l2() / IP(src=cli, dst=srv) / TCP(sport=sport, dport=dport, flags="A", seq=cseq + 1, ack=sseq + 1))
        return t


def client_hello(sni: str) -> bytes:
    """Minimal, syntactically valid TLS ClientHello with an SNI extension (no real key material)."""
    host = sni.encode()
    sni_ext = struct.pack("!HHHBH", 0x0000, len(host) + 5, len(host) + 3, 0, len(host)) + host
    versions_ext = struct.pack("!HHB", 0x002B, 3, 2) + b"\x03\x04"  # supported_versions: TLS 1.3
    groups_ext = struct.pack("!HHH", 0x000A, 4, 2) + b"\x00\x1d"  # supported_groups: x25519
    exts = sni_ext + versions_ext + groups_ext
    suites = b"\x13\x01\x13\x02\xc0\x2f"  # TLS_AES_128_GCM_SHA256, TLS_AES_256_GCM_SHA384, ECDHE-RSA-AES128-GCM
    body = (b"\x03\x03" + bytes(32) + b"\x00" + struct.pack("!H", len(suites)) + suites + b"\x01\x00"
            + struct.pack("!H", len(exts)) + exts)
    hs = b"\x01" + len(body).to_bytes(3, "big") + body
    return b"\x16\x03\x01" + struct.pack("!H", len(hs)) + hs


def app_data(n: int) -> bytes:
    return b"\x17\x03\x03" + struct.pack("!H", n) + bytes((i * 37) % 251 for i in range(n))


def build() -> list:
    cap = Capture()
    # 1. DNS
    q = DNS(id=0x1a2b, rd=1, qd=DNSQR(qname="www.example.com"))
    cap.add(0.0, cap.l2() / IP(src=CL1, dst=DNS1) / UDP(sport=53001, dport=53) / q)
    r = DNS(id=0x1a2b, qr=1, aa=0, rd=1, ra=1, qd=DNSQR(qname="www.example.com"),
            an=DNSRR(rrname="www.example.com", ttl=300, rdata=WEB))
    cap.add(0.004, cap.l2() / IP(src=DNS1, dst=CL1) / UDP(sport=53, dport=53001) / r)
    # 2. HTTP
    req = (b"GET /index.html HTTP/1.1\r\nHost: www.example.com\r\n"
           b"User-Agent: Mozilla/5.0 (X11; Linux x86_64) LabBrowser/1.0\r\nAccept: */*\r\n\r\n")
    body = b"<html><body>Lab page</body></html>"
    resp = (b"HTTP/1.1 200 OK\r\nServer: nginx\r\nContent-Type: text/html\r\nContent-Length: "
            + str(len(body)).encode() + b"\r\n\r\n" + body)
    cap.tcp_session(0.1, CL1, 49152, WEB, 80, [("c", req), ("s", resp)])
    # 3. TLS
    cap.tcp_session(1.0, CL1, 49153, WEB, 443,
                    [("c", client_hello("www.example.com")), ("s", app_data(1200)), ("c", app_data(320)),
                     ("s", app_data(4096)), ("s", app_data(4096))])
    # 4. SMTP
    smtp = [("s", b"220 mail1.corp.example.com ESMTP\r\n"), ("c", b"EHLO cl2.corp.example.com\r\n"),
            ("s", b"250 mail1.corp.example.com\r\n"), ("c", b"MAIL FROM:<alex@corp.example.com>\r\n"),
            ("s", b"250 2.1.0 Ok\r\n"), ("c", b"RCPT TO:<finance@corp.example.com>\r\n"),
            ("s", b"250 2.1.5 Ok\r\n"), ("c", b"DATA\r\n"), ("s", b"354 End data with <CR><LF>.<CR><LF>\r\n"),
            ("c", b"From: alex@corp.example.com\r\nTo: finance@corp.example.com\r\nSubject: Q4 invoice run\r\n\r\n"
                  b"Please see the shared folder.\r\n.\r\n"),
            ("s", b"250 2.0.0 Ok: queued as 4F2A1\r\n"), ("c", b"QUIT\r\n"), ("s", b"221 2.0.0 Bye\r\n")]
    cap.tcp_session(3.0, CL2, 50210, MAIL1, 25, smtp)
    # 5. SYN probes (scan) - closed ports answer RST, port 80 answers SYN/ACK then RST from scanner
    t = 5.0
    for i, port in enumerate([21, 22, 23, 24, 25, 80]):
        cap.add(t, cap.l2() / IP(src=SCANNER, dst=SRV1) / TCP(sport=40000 + i, dport=port, flags="S", seq=777))
        t += 0.002
        if port in (22, 80):
            cap.add(t, cap.l2() / IP(src=SRV1, dst=SCANNER) / TCP(sport=port, dport=40000 + i, flags="SA", seq=9, ack=778))
            t += 0.002
            cap.add(t, cap.l2() / IP(src=SCANNER, dst=SRV1) / TCP(sport=40000 + i, dport=port, flags="R", seq=778))
        else:
            cap.add(t, cap.l2() / IP(src=SRV1, dst=SCANNER) / TCP(sport=port, dport=40000 + i, flags="RA", seq=0, ack=778))
        t += 0.01
    # 6. ICMP
    for i in range(3):
        cap.add(6.0 + i, cap.l2() / IP(src=CL1, dst=SRV1) / ICMP(type=8, id=7, seq=i) / Raw(b"labping" * 4))
        cap.add(6.001 + i, cap.l2() / IP(src=SRV1, dst=CL1) / ICMP(type=0, id=7, seq=i) / Raw(b"labping" * 4))
    cap.pkts.sort(key=lambda p: p.time)
    return cap.pkts


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("-o", "--output", default="soc-sample.pcap")
    args = ap.parse_args()
    pkts = build()
    wrpcap(args.output, pkts)
    print(f"wrote {len(pkts)} packets to {args.output}")


if __name__ == "__main__":
    main()
