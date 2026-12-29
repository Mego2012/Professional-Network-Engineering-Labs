#!/usr/bin/env python3
"""Generate the Lab 04-07 capture: header anomalies and evasion attempts, all on a lab-owned network.

Segments (UTC times from 2027-01-28 09:00:00):
  S1  Ethernet  CAM-table flood: 200 frames with random source MACs            09:00:10
  S2  ARP       Gratuitous replies claim the gateway IP 10.0.30.1               09:01:00
  S3  IPv6      Rogue router advertisement, prefix 2001:db8:bad::/64             09:01:30
  S4  TCP       NULL, FIN and Xmas scans against 10.0.30.80                      09:02:00
  S5  IPv4/TCP  Forged RST with an out-of-profile TTL and IP ID                  09:03:00
  S6  IPv4      Overlapping fragments: benign first copy, attack second copy    09:04:00
  S7  ICMP      Echo tunnel: large base64 payloads                               09:05:00
  S8  DNS       TXT tunnel: long base32 labels under t.tunnel.example.net        09:06:00
  S9  UDP       Non-DNS data to UDP 53                                           09:07:00
  S10 SMTP      Envelope/header sender mismatch (look-alike CEO mail)            09:08:00
  S11 TLS/HTTP  SNI and Host that no DNS answer explains                         09:09:00
  S12 HTTP/2    h2c prior-knowledge request with a traversal path                09:10:00
Usage: python3 gen_anomalies.py -o anomalies.pcap
"""
from __future__ import annotations

import argparse
import base64
import random
import struct

from labpcap import Clock, dns_pair, frame, http_get, http_resp, mac_for, stamp, tcp_session
from scapy.all import (
    ARP,
    DNS,
    DNSQR,
    DNSRR,
    ICMP,
    IP,
    TCP,
    UDP,
    Ether,
    ICMPv6ND_RA,
    ICMPv6NDOptMTU,
    ICMPv6NDOptPrefixInfo,
    ICMPv6NDOptSrcLLAddr,
    IPv6,
    Raw,
    wrpcap,
)

T0 = 1801126800.0  # 2027-01-28 09:00:00 UTC
GW, VICTIM, WEB, MAIL, DNS_SRV = "10.0.30.1", "10.0.30.25", "10.0.30.80", "10.0.30.90", "10.0.30.53"
ATT_LAN_MAC = "02:66:66:66:66:66"   # lab attacker VM on the LAN
ATT_EXT = "203.0.113.99"            # lab attacker outside
GW_MAC = mac_for(GW)


def eth(src_ip: str, dst_ip: str):
    return Ether(src=mac_for(src_ip), dst=mac_for(dst_ip))


def l2fix(pkts):
    """Put off-LAN peers behind the gateway MAC so Ethernet headers look like a real routed LAN."""
    for p in pkts:
        if IP in p:
            if not p[IP].src.startswith("10.0.30."):
                p[Ether].src = GW_MAC
            if not p[IP].dst.startswith("10.0.30."):
                p[Ether].dst = GW_MAC
    return pkts


def s1_cam_flood(c: Clock, rng: random.Random):
    out = []
    for _ in range(200):
        octets = [rng.randrange(256) for _ in range(6)]
        octets[0] &= 0xFE                                      # unicast source, as flooding tools generate
        mac = "%02x:%02x:%02x:%02x:%02x:%02x" % tuple(octets)
        dst = "%02x:%02x:%02x:%02x:%02x:%02x" % tuple(rng.randrange(256) & 0xFE for _ in range(6))
        p = Ether(src=mac, dst=dst) / IP(src=f"10.0.30.{rng.randrange(150, 250)}", dst=f"10.0.30.{rng.randrange(150, 250)}",
                                         ttl=64) / UDP(sport=rng.randrange(1024, 65535), dport=rng.randrange(1, 1024))
        out.append(stamp(p, c, 0.0005))
    return out


def s2_arp(c: Clock):
    out = [stamp(Ether(src=mac_for(VICTIM), dst="ff:ff:ff:ff:ff:ff") /
                 ARP(op=1, hwsrc=mac_for(VICTIM), psrc=VICTIM, pdst=GW), c),
           stamp(Ether(src=GW_MAC, dst=mac_for(VICTIM)) /
                 ARP(op=2, hwsrc=GW_MAC, psrc=GW, hwdst=mac_for(VICTIM), pdst=VICTIM), c)]
    for _ in range(5):
        c.jump(2)
        out.append(stamp(Ether(src=ATT_LAN_MAC, dst=mac_for(VICTIM)) /
                         ARP(op=2, hwsrc=ATT_LAN_MAC, psrc=GW, hwdst=mac_for(VICTIM), pdst=VICTIM), c))
    return out


def ra(src_ll: str, mac: str, prefix: str, prf: int, lifetime: int):
    return (Ether(src=mac, dst="33:33:00:00:00:01") / IPv6(src=src_ll, dst="ff02::1", hlim=255) /
            ICMPv6ND_RA(prf=prf, routerlifetime=lifetime) / ICMPv6NDOptSrcLLAddr(lladdr=mac) /
            ICMPv6NDOptMTU(mtu=1500) /
            ICMPv6NDOptPrefixInfo(prefix=prefix, prefixlen=64, L=1, A=1, validlifetime=86400, preferredlifetime=14400))


def s3_rogue_ra(c: Clock):
    return [stamp(ra("fe80::1", GW_MAC, "2001:db8:30::", 0, 1800), c),
            stamp(ra("fe80::6666", ATT_LAN_MAC, "2001:db8:bad::", 1, 9000), c, 5.0)]


def s4_scans(c: Clock):
    out = []
    open_ports = {22, 80}
    for flags, base in (("", 41000), ("F", 42000), ("FPU", 43000)):
        for i, port in enumerate((21, 22, 23, 25, 80, 443, 3389, 8080)):
            probe = IP(src=ATT_EXT, dst=WEB, ttl=48, id=0x5000 + i) / TCP(sport=base + i, dport=port, flags=flags,
                                                                          seq=0, window=1024)
            out.append(stamp(eth(ATT_EXT, WEB) / probe, c, 0.01))
            if port not in open_ports:                       # RFC 793: closed port answers RST/ACK
                out.append(stamp(eth(WEB, ATT_EXT) / IP(src=WEB, dst=ATT_EXT, ttl=64) /
                                 TCP(sport=port, dport=base + i, flags="RA", seq=0, ack=1), c, 0.002))
        c.jump(10)
    return out


def s5_forged_rst(c: Clock):
    pkts = tcp_session(c, VICTIM, "198.51.100.10", 50400, 443,
                       [("c", b"\x17\x03\x03\x00\x20" + bytes(32)), ("s", b"\x17\x03\x03\x00\x20" + bytes(range(32)))],
                       ttl_s=52, close="none")
    for p in pkts:
        if p[IP].src == "198.51.100.10":
            p[IP].id = 0
    last_s = [p for p in pkts if p[IP].src == "198.51.100.10"][-1]
    last_c = [p for p in pkts if p[IP].src == VICTIM][-1]
    seq = last_s[TCP].seq + len(last_s[TCP].payload)
    rst = eth("198.51.100.10", VICTIM) / IP(src="198.51.100.10", dst=VICTIM, ttl=64, id=0xBEEF, flags=0) / TCP(
        sport=443, dport=50400, flags="R", seq=seq, window=0)
    pkts.append(stamp(rst, c, 0.001))
    # the real server keeps talking (ack of the client data), which a reset session would not do
    pkts.append(stamp(eth("198.51.100.10", VICTIM) / IP(src="198.51.100.10", dst=VICTIM, ttl=52, id=0, flags="DF") /
                      TCP(sport=443, dport=50400, flags="A", seq=seq, ack=last_c[TCP].seq + len(last_c[TCP].payload),
                          window=509), c, 0.03))
    return pkts


def s6_overlap(c: Clock):
    """Two copies of bytes 24..47 of the same datagram: the first benign, the second the attack."""
    out = tcp_session(c, ATT_EXT, WEB, 44444, 80, [], ttl_c=48, ttl_s=64, close="none")
    cseq, sseq = out[2][TCP].seq, out[2][TCP].ack
    # The URI is exactly payload bytes 4..27 = TCP bytes 24..47 = the overlapping fragment (offset 3 x 8 bytes)
    tail = b" HTTP/1.1\r\nHost: www.corp.example.com\r\nUser-Agent: lab-frag/1.0\r\n\r\n"
    req_good = b"GET /v?f=news/2027/today.txt" + tail
    req_bad = b"GET /v?f=../../../etc/passwd" + tail
    assert len(req_bad) == len(req_good) and req_good[28:] == req_bad[28:]

    def seg(payload: bytes) -> bytes:
        p = IP(src=ATT_EXT, dst=WEB, ttl=48, id=0x7777, proto=6) / TCP(sport=44444, dport=80, flags="PA", seq=cseq,
                                                                       ack=sseq, window=502) / Raw(payload)
        return bytes(p[TCP])                                    # checksum computed for this payload

    bad = seg(req_bad)                                          # TCP checksum is valid for the attack version
    good = bad[:20] + req_good                                  # same header, benign bytes
    def frag(data: bytes, off8: int, more: bool):
        p = eth(ATT_EXT, WEB) / IP(src=ATT_EXT, dst=WEB, ttl=48, id=0x7777, proto=6, flags="MF" if more else 0,
                                   frag=off8) / Raw(data)
        return stamp(p, c, 0.001)

    # 20 B TCP header + payload. Fragments: [0,24) [24,48)=benign [24,48)=attack [48,end)
    out += [frag(good[0:24], 0, True), frag(good[24:48], 3, True), frag(bad[24:48], 3, True),
            frag(good[48:], 6, False)]
    out.append(stamp(eth(WEB, ATT_EXT) / IP(src=WEB, dst=ATT_EXT, ttl=64) /
                     TCP(sport=80, dport=44444, flags="A", seq=sseq, ack=cseq + len(req_good), window=509), c, 0.01))
    return out


def s7_icmp_tunnel(c: Clock, rng: random.Random):
    out = []
    for seq in range(1, 4):                                  # normal Windows-style pings first
        pay = b"abcdefghijklmnopqrstuvwabcdefghi"
        out.append(stamp(frame(VICTIM, "198.51.100.1", ICMP(type=8, id=1, seq=seq) / Raw(pay), ttl=128), c, 1.0))
        out.append(stamp(frame("198.51.100.1", VICTIM, ICMP(type=0, id=1, seq=seq) / Raw(pay), ttl=52), c, 0.02))
    secret = ("Q3 board pack - lab sample - " + "".join(rng.choice("abcdefghij0123456789") for _ in range(1400))).encode()
    blob = base64.b64encode(secret)
    for seq, off in enumerate(range(0, len(blob), 480), start=1):
        chunk = b"TUN1" + blob[off:off + 480]
        out.append(stamp(frame(VICTIM, "203.0.113.200", ICMP(type=8, id=0x7a7a, seq=seq) / Raw(chunk), ttl=128), c, 0.5))
        out.append(stamp(frame("203.0.113.200", VICTIM, ICMP(type=0, id=0x7a7a, seq=seq) / Raw(b"TUN1ACK" + bytes(8)),
                               ttl=50), c, 0.03))
    return out


def s8_dns_tunnel(c: Clock, rng: random.Random):
    out = []
    out += dns_pair(c, VICTIM, DNS_SRV, "www.example.com", "198.51.100.80", qid=0x2001, sport=53001)
    data = bytes(rng.randrange(256) for _ in range(300))
    b32 = base64.b32encode(data).decode().rstrip("=").lower()
    for n, off in enumerate(range(0, len(b32), 56)):
        name = f"{b32[off:off + 56]}.{n}.t.tunnel.example.net"
        q = frame(VICTIM, DNS_SRV, UDP(sport=53100 + n, dport=53) / DNS(id=0x3000 + n, rd=1, qd=DNSQR(qname=name,
                                                                                                    qtype="TXT")))
        r = frame(DNS_SRV, VICTIM, UDP(sport=53, dport=53100 + n) /
                  DNS(id=0x3000 + n, qr=1, rd=1, ra=1, qd=DNSQR(qname=name, qtype="TXT"),
                      an=DNSRR(rrname=name, type="TXT", ttl=0, rdata=f"ok{n:03d}")), ttl=63)
        out += [stamp(q, c, 0.8), stamp(r, c, 0.05)]
    return out


def s9_udp53_not_dns(c: Clock, rng: random.Random):
    out = []
    for i in range(3):
        blob = bytes([0x17, 0xFE, 0xFD]) + bytes(rng.randrange(256) for _ in range(120))
        out.append(stamp(frame(VICTIM, "203.0.113.53", UDP(sport=40053, dport=53) / Raw(blob), ttl=128), c, 2.0 + i))
    return out


def s10_smtp_spoof(c: Clock):
    msg = (b"Received: from mail.example.org (unknown [203.0.113.50])\r\n"
           b"Return-Path: <billing@example.org>\r\n"
           b"From: \"Corp CEO\" <ceo@corp.example.com>\r\n"
           b"Reply-To: <ceo.corp.office@example.net>\r\n"
           b"To: <finance@corp.example.com>\r\n"
           b"Subject: Urgent wire transfer today\r\n"
           b"Date: Thu, 28 Jan 2027 09:07:59 +0000\r\n"
           b"Message-ID: <lab0407.1@example.org>\r\n\r\n"
           b"Please process the attached request before noon. (lab training sample - no real request)\r\n.\r\n")
    ex = [("s", b"220 mx1.corp.example.com ESMTP\r\n"), ("c", b"EHLO mail.example.org\r\n"),
          ("s", b"250-mx1.corp.example.com\r\n250 SIZE 52428800\r\n"), ("c", b"MAIL FROM:<billing@example.org>\r\n"),
          ("s", b"250 2.1.0 Ok\r\n"), ("c", b"RCPT TO:<finance@corp.example.com>\r\n"), ("s", b"250 2.1.5 Ok\r\n"),
          ("c", b"DATA\r\n"), ("s", b"354 End data with <CR><LF>.<CR><LF>\r\n"), ("c", msg),
          ("s", b"250 2.0.0 Ok: queued as 4ZK7Q\r\n"), ("c", b"QUIT\r\n"), ("s", b"221 2.0.0 Bye\r\n")]
    return tcp_session(c, "203.0.113.50", MAIL, 33025, 25, ex, ttl_c=49, ttl_s=64)


def tls_ext(ext_type: int, body: bytes) -> bytes:
    return struct.pack("!HH", ext_type, len(body)) + body


def client_hello(sni: str) -> bytes:
    name = sni.encode()
    sni_body = struct.pack("!H", len(name) + 3) + b"\x00" + struct.pack("!H", len(name)) + name
    exts = tls_ext(0, sni_body) + tls_ext(43, b"\x04\x03\x04\x03\x03") + tls_ext(10, b"\x00\x02\x00\x1d")
    ciphers = b"\x13\x01\x13\x02\xc0\x2f"
    body = (b"\x03\x03" + bytes(range(32)) + b"\x00" + struct.pack("!H", len(ciphers)) + ciphers + b"\x01\x00"
            + struct.pack("!H", len(exts)) + exts)
    hs = b"\x01" + struct.pack("!I", len(body))[1:] + body
    return b"\x16\x03\x01" + struct.pack("!H", len(hs)) + hs


def server_hello() -> bytes:
    body = b"\x03\x03" + bytes(range(32, 64)) + b"\x00" + b"\xc0\x2f" + b"\x00" + b"\x00\x00"
    hs = b"\x02" + struct.pack("!I", len(body))[1:] + body
    return b"\x16\x03\x03" + struct.pack("!H", len(hs)) + hs + b"\x17\x03\x03\x00\x20" + bytes(range(32))


def s11_sni_host(c: Clock):
    out = dns_pair(c, VICTIM, DNS_SRV, "update.example.com", "198.51.100.40", qid=0x4001, sport=53201)
    out += tcp_session(c, VICTIM, "198.51.100.40", 50501, 443, [("c", client_hello("update.example.com")),
                                                                 ("s", server_hello())],
                       ttl_s=52)
    c.jump(20)
    # same SNI, but to an address no DNS answer gave: hard-coded IP in the implant
    out += tcp_session(c, VICTIM, "203.0.113.140", 50502, 443, [("c", client_hello("update.example.com")),
                                                                 ("s", server_hello())],
                       ttl_s=47)
    c.jump(10)
    out += tcp_session(c, VICTIM, "203.0.113.141", 50503, 80,
                       [("c", http_get("www.example.com", "/jquery.min.js", ua="Mozilla/5.0 (Windows NT 10.0)")),
                        ("s", http_resp(b"/* 404 */", ctype="application/javascript", status="404 Not Found"))],
                       ttl_s=47)
    return out


def h2_frame(ftype: int, flags: int, stream: int, payload: bytes) -> bytes:
    return struct.pack("!I", len(payload))[1:] + bytes([ftype, flags]) + struct.pack("!I", stream) + payload


def s12_h2c(c: Clock):
    path = b"/cgi-bin/view?f=../../../etc/passwd"
    authority = b"www.corp.example.com"
    # HPACK: :method GET (0x82), :scheme http (0x86), :path literal without indexing (0x04), :authority (0x41)
    hdrs = b"\x82\x86\x04" + bytes([len(path)]) + path + b"\x41" + bytes([len(authority)]) + authority
    req = b"PRI * HTTP/2.0\r\n\r\nSM\r\n\r\n" + h2_frame(4, 0, 0, b"") + h2_frame(1, 0x05, 1, hdrs)
    resp = (h2_frame(4, 0, 0, b"") + h2_frame(4, 1, 0, b"") + h2_frame(1, 0x04, 1, b"\x8d")  # :status 404
            + h2_frame(0, 0x01, 1, b"not found\n"))
    return tcp_session(c, ATT_EXT, WEB, 44600, 80, [("c", req), ("s", resp)], ttl_c=48, ttl_s=64)


def build():
    rng = random.Random(407)  # noqa: S311 - reproducible synthetic data, not security relevant
    pkts = []
    steps = [(10, lambda c: s1_cam_flood(c, rng)), (60, s2_arp), (90, s3_rogue_ra), (120, s4_scans),
             (180, s5_forged_rst), (240, s6_overlap), (300, lambda c: s7_icmp_tunnel(c, rng)),
             (360, lambda c: s8_dns_tunnel(c, rng)), (420, lambda c: s9_udp53_not_dns(c, rng)),
             (480, s10_smtp_spoof), (540, s11_sni_host), (600, s12_h2c)]
    for offset, fn in steps:
        c = Clock(T0 + offset)
        pkts += fn(c)
    pkts = l2fix(pkts)
    pkts.sort(key=lambda p: float(p.time))
    return pkts


def main() -> None:
    ap = argparse.ArgumentParser(description="Generate the Lab 04-07 anomaly capture")
    ap.add_argument("-o", "--out", default="anomalies.pcap")
    args = ap.parse_args()
    pkts = build()
    wrpcap(args.out, pkts)
    print(f"wrote {args.out}: {len(pkts)} frames")


if __name__ == "__main__":
    main()
