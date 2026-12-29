#!/usr/bin/env python3
"""Generate a synthetic, benign "baseline" PCAP for Lab 04-01.

The capture contains one example of every protocol the lab dissects: ARP, ICMP, ICMPv6
(echo + neighbour discovery), DNS over UDP, HTTP/1.1 with a downloadable ZIP file,
cleartext HTTP/2 (h2c), a TLS ClientHello/ServerHello with SNI and ALPN, SMTP with a
base64 attachment, POP3 and IMAP. All addresses are RFC 1918 / RFC 5737 / 2001:db8::/32
and every payload is harmless text written by this script.

Usage:
    python3 gen_baseline_pcap.py -o baseline.pcap

Requires scapy (pip install scapy) — no root needed, nothing is sent on the wire.
"""
from __future__ import annotations

import argparse
import base64
import io
import random
import struct
import zipfile

from scapy.all import ARP, DNS, DNSQR, DNSRR, IP, TCP, UDP, Ether, ICMP, IPv6, Raw, wrpcap
from scapy.layers.inet6 import ICMPv6EchoReply, ICMPv6EchoRequest, ICMPv6ND_NA, ICMPv6ND_NS, ICMPv6NDOptDstLLAddr

PC1 = {"mac": "02:00:00:00:10:21", "ip": "10.0.10.21", "ip6": "2001:db8:0:10::21"}
GW = {"mac": "02:00:00:00:10:01", "ip": "10.0.10.1", "ip6": "2001:db8:0:10::1"}
DNS_SRV = "10.0.100.53"
WEB = "198.51.100.80"      # www.example.com (simulated Internet)
H2 = "198.51.100.82"       # h2c.example.com
TLS_SRV = "203.0.113.10"   # portal.example.com
MAIL = "10.0.100.25"       # mail.corp.example.com

T0 = 1798761600.0  # 2027-01-01 00:00:00 UTC, fixed so output is reproducible


class Clock:
    def __init__(self, start: float) -> None:
        self.t = start

    def tick(self, step: float = 0.002) -> float:
        self.t += step
        return self.t


def stamp(pkt, clock: Clock, step: float = 0.002):
    pkt.time = clock.tick(step)
    return pkt


def l2(src_mac: str, dst_mac: str) -> Ether:
    return Ether(src=src_mac, dst=dst_mac)


def tcp_session(clock, cmac, smac, cip, sip, sport, dport, exchanges, v6=False, ttl_c=64, ttl_s=52):
    """Build a complete TCP conversation.

    exchanges: list of (direction, bytes) with direction 'c' (client->server) or 's'.
    Returns a list of packets including handshake, data/ACKs and FIN teardown.
    """
    def ipc():
        return IPv6(src=cip, dst=sip, hlim=ttl_c) if v6 else IP(src=cip, dst=sip, ttl=ttl_c)

    def ips():
        return IPv6(src=sip, dst=cip, hlim=ttl_s) if v6 else IP(src=sip, dst=cip, ttl=ttl_s)

    pkts = []
    cseq, sseq = 1000, 50000
    pkts.append(stamp(l2(cmac, smac) / ipc() / TCP(sport=sport, dport=dport, flags="S", seq=cseq,
                                                    window=64240, options=[("MSS", 1460), ("SAckOK", b""),
                                                                           ("WScale", 7)]), clock))
    pkts.append(stamp(l2(smac, cmac) / ips() / TCP(sport=dport, dport=sport, flags="SA", seq=sseq, ack=cseq + 1,
                                                    window=65160, options=[("MSS", 1460), ("SAckOK", b""),
                                                                           ("WScale", 7)]), clock, 0.020))
    cseq += 1
    sseq += 1
    pkts.append(stamp(l2(cmac, smac) / ipc() / TCP(sport=sport, dport=dport, flags="A", seq=cseq, ack=sseq,
                                                    window=502), clock))
    for direction, data in exchanges:
        for off in range(0, len(data), 1400):
            chunk = data[off:off + 1400]
            if direction == "c":
                pkts.append(stamp(l2(cmac, smac) / ipc() / TCP(sport=sport, dport=dport, flags="PA", seq=cseq,
                                                                ack=sseq, window=502) / Raw(chunk), clock))
                cseq += len(chunk)
                pkts.append(stamp(l2(smac, cmac) / ips() / TCP(sport=dport, dport=sport, flags="A", seq=sseq,
                                                                ack=cseq, window=509), clock, 0.015))
            else:
                pkts.append(stamp(l2(smac, cmac) / ips() / TCP(sport=dport, dport=sport, flags="PA", seq=sseq,
                                                                ack=cseq, window=509) / Raw(chunk), clock, 0.015))
                sseq += len(chunk)
                pkts.append(stamp(l2(cmac, smac) / ipc() / TCP(sport=sport, dport=dport, flags="A", seq=cseq,
                                                                ack=sseq, window=502), clock))
    pkts.append(stamp(l2(cmac, smac) / ipc() / TCP(sport=sport, dport=dport, flags="FA", seq=cseq, ack=sseq), clock))
    pkts.append(stamp(l2(smac, cmac) / ips() / TCP(sport=dport, dport=sport, flags="FA", seq=sseq, ack=cseq + 1),
                      clock, 0.015))
    pkts.append(stamp(l2(cmac, smac) / ipc() / TCP(sport=sport, dport=dport, flags="A", seq=cseq + 1,
                                                    ack=sseq + 1), clock))
    return pkts


def make_zip() -> bytes:
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as zf:
        info = zipfile.ZipInfo("q3-summary.txt", date_time=(2027, 1, 1, 0, 0, 0))
        info.compress_type = zipfile.ZIP_DEFLATED
        rng = random.Random(4)  # noqa: S311 - deterministic filler so the ZIP spans several TCP segments
        rows = [f"{rng.randrange(10**8):08d},{rng.choice(['north', 'south', 'east', 'west'])},"
                f"{rng.randrange(10**6)}" for _ in range(400)]
        zf.writestr(info, "Corp Example - Q3 summary (lab sample, harmless text)\n" + "\n".join(rows) + "\n")
    return buf.getvalue()


def tls_ext(ext_type: int, body: bytes) -> bytes:
    return struct.pack("!HH", ext_type, len(body)) + body


def client_hello(sni: str, alpn: list[str]) -> bytes:
    name = sni.encode()
    sni_body = struct.pack("!H", len(name) + 3) + b"\x00" + struct.pack("!H", len(name)) + name
    protos = b"".join(bytes([len(p)]) + p.encode() for p in alpn)
    alpn_body = struct.pack("!H", len(protos)) + protos
    sv_body = b"\x04\x03\x04\x03\x03"  # supported_versions: TLS 1.3, TLS 1.2
    groups = b"\x00\x04\x00\x1d\x00\x17"  # x25519, secp256r1
    exts = tls_ext(0, sni_body) + tls_ext(16, alpn_body) + tls_ext(43, sv_body) + tls_ext(10, groups)
    ciphers = b"\x13\x01\x13\x02\xc0\x2f"
    body = (b"\x03\x03" + bytes(range(32)) + b"\x00" + struct.pack("!H", len(ciphers)) + ciphers + b"\x01\x00"
            + struct.pack("!H", len(exts)) + exts)
    hs = b"\x01" + struct.pack("!I", len(body))[1:] + body
    return b"\x16\x03\x01" + struct.pack("!H", len(hs)) + hs


def server_hello(alpn: str) -> bytes:
    p = alpn.encode()
    exts = tls_ext(16, struct.pack("!H", len(p) + 1) + bytes([len(p)]) + p)
    body = (b"\x03\x03" + bytes(range(32, 64)) + b"\x00" + b"\xc0\x2f" + b"\x00"
            + struct.pack("!H", len(exts)) + exts)
    hs = b"\x02" + struct.pack("!I", len(body))[1:] + body
    record = b"\x16\x03\x03" + struct.pack("!H", len(hs)) + hs
    # a short "encrypted" application-data record: opaque bytes, nothing to decode
    appdata = b"\x17\x03\x03\x00\x20" + bytes((i * 37) % 256 for i in range(32))
    return record + appdata


def h2_frame(ftype: int, flags: int, stream: int, payload: bytes) -> bytes:
    return struct.pack("!I", len(payload))[1:] + bytes([ftype, flags]) + struct.pack("!I", stream) + payload


def h2c_exchange() -> list[tuple[str, bytes]]:
    preface = b"PRI * HTTP/2.0\r\n\r\nSM\r\n\r\n"
    settings = h2_frame(4, 0, 0, b"")
    authority = b"h2c.example.com"
    # HPACK: :method GET (2), :scheme http (6), :path / (4), :authority literal w/ incremental indexing (name idx 1)
    hdrs = b"\x82\x86\x84\x41" + bytes([len(authority)]) + authority
    req = preface + settings + h2_frame(1, 0x05, 1, hdrs)  # END_STREAM | END_HEADERS
    body = b"hello over cleartext HTTP/2\n"
    resp = h2_frame(4, 0, 0, b"") + h2_frame(4, 1, 0, b"") + h2_frame(1, 0x04, 1, b"\x88") + h2_frame(0, 0x01, 1, body)
    return [("c", req), ("s", resp)]


def build() -> list:
    clock = Clock(T0)
    pkts = []
    # --- ARP: PC1 resolves its default gateway
    pkts.append(stamp(Ether(src=PC1["mac"], dst="ff:ff:ff:ff:ff:ff") /
                      ARP(op=1, hwsrc=PC1["mac"], psrc=PC1["ip"], pdst=GW["ip"]), clock))
    pkts.append(stamp(Ether(src=GW["mac"], dst=PC1["mac"]) /
                      ARP(op=2, hwsrc=GW["mac"], psrc=GW["ip"], hwdst=PC1["mac"], pdst=PC1["ip"]), clock))
    # --- ICMP echo to the gateway
    pkts.append(stamp(l2(PC1["mac"], GW["mac"]) / IP(src=PC1["ip"], dst=GW["ip"], ttl=64) /
                      ICMP(type=8, id=0x1d1, seq=1) / Raw(b"abcdefghijklmnopqrstuvwabcdefghi"), clock))
    pkts.append(stamp(l2(GW["mac"], PC1["mac"]) / IP(src=GW["ip"], dst=PC1["ip"], ttl=255) /
                      ICMP(type=0, id=0x1d1, seq=1) / Raw(b"abcdefghijklmnopqrstuvwabcdefghi"), clock))
    # --- IPv6 neighbour discovery + ICMPv6 echo
    sn = "ff02::1:ff00:1"
    pkts.append(stamp(Ether(src=PC1["mac"], dst="33:33:ff:00:00:01") / IPv6(src=PC1["ip6"], dst=sn, hlim=255) /
                      ICMPv6ND_NS(tgt=GW["ip6"]), clock))
    pkts.append(stamp(l2(GW["mac"], PC1["mac"]) / IPv6(src=GW["ip6"], dst=PC1["ip6"], hlim=255) /
                      ICMPv6ND_NA(tgt=GW["ip6"], R=1, S=1, O=1) / ICMPv6NDOptDstLLAddr(lladdr=GW["mac"]), clock))
    pkts.append(stamp(l2(PC1["mac"], GW["mac"]) / IPv6(src=PC1["ip6"], dst=GW["ip6"], hlim=64) /
                      ICMPv6EchoRequest(id=7, seq=1, data=b"v6-ping"), clock))
    pkts.append(stamp(l2(GW["mac"], PC1["mac"]) / IPv6(src=GW["ip6"], dst=PC1["ip6"], hlim=64) /
                      ICMPv6EchoReply(id=7, seq=1, data=b"v6-ping"), clock))
    # --- DNS lookups (A and AAAA) for www.example.com
    for qid, qtype, rdata in ((0x3a11, "A", WEB), (0x3a12, "AAAA", "2001:db8:5100::80")):
        pkts.append(stamp(l2(PC1["mac"], GW["mac"]) / IP(src=PC1["ip"], dst=DNS_SRV) /
                          UDP(sport=53000 + qid % 100, dport=53) /
                          DNS(id=qid, rd=1, qd=DNSQR(qname="www.example.com", qtype=qtype)), clock))
        pkts.append(stamp(l2(GW["mac"], PC1["mac"]) / IP(src=DNS_SRV, dst=PC1["ip"], ttl=63) /
                          UDP(sport=53, dport=53000 + qid % 100) /
                          DNS(id=qid, qr=1, aa=0, rd=1, ra=1, qd=DNSQR(qname="www.example.com", qtype=qtype),
                              an=DNSRR(rrname="www.example.com", type=qtype, ttl=300, rdata=rdata)), clock, 0.004))
    # --- HTTP/1.1 download of a ZIP file
    zdata = make_zip()
    req = (b"GET /files/q3-summary.zip HTTP/1.1\r\nHost: www.example.com\r\n"
           b"User-Agent: Mozilla/5.0 (X11; Linux x86_64) LabBrowser/1.0\r\nAccept: */*\r\n\r\n")
    resp = (b"HTTP/1.1 200 OK\r\nServer: nginx\r\nContent-Type: application/zip\r\n"
            b"Content-Disposition: attachment; filename=\"q3-summary.zip\"\r\n"
            + f"Content-Length: {len(zdata)}\r\n\r\n".encode() + zdata)
    pkts += tcp_session(clock, PC1["mac"], GW["mac"], PC1["ip"], WEB, 49812, 80, [("c", req), ("s", resp)])
    # --- Cleartext HTTP/2 (prior knowledge) on TCP 80
    pkts += tcp_session(clock, PC1["mac"], GW["mac"], PC1["ip"], H2, 49814, 80, h2c_exchange())
    # --- HTTPS: TLS handshake with SNI and ALPN h2
    pkts += tcp_session(clock, PC1["mac"], GW["mac"], PC1["ip"], TLS_SRV, 49816, 443,
                        [("c", client_hello("portal.example.com", ["h2", "http/1.1"])), ("s", server_hello("h2"))])
    # --- SMTP with a base64 attachment
    att = base64.encodebytes(b"Invoice 4471 - lab sample attachment, harmless text.\n" * 6)
    msg = (b"From: Payroll <payroll@corp.example.com>\r\nTo: Ana <ana@corp.example.com>\r\n"
           b"Subject: Invoice 4471\r\nDate: Fri, 01 Jan 2027 00:00:05 +0000\r\n"
           b"Message-ID: <4471.lab@corp.example.com>\r\nMIME-Version: 1.0\r\n"
           b"Content-Type: multipart/mixed; boundary=\"LABBOUNDARY\"\r\n\r\n"
           b"--LABBOUNDARY\r\nContent-Type: text/plain\r\n\r\nPlease find the invoice attached.\r\n"
           b"--LABBOUNDARY\r\nContent-Type: text/plain; name=\"invoice-4471.txt\"\r\n"
           b"Content-Transfer-Encoding: base64\r\n"
           b"Content-Disposition: attachment; filename=\"invoice-4471.txt\"\r\n\r\n"
           + att.replace(b"\n", b"\r\n") + b"--LABBOUNDARY--\r\n.\r\n")
    smtp = [("s", b"220 mail.corp.example.com ESMTP\r\n"), ("c", b"EHLO pc1.corp.example.com\r\n"),
            ("s", b"250-mail.corp.example.com\r\n250-SIZE 10240000\r\n250 8BITMIME\r\n"),
            ("c", b"MAIL FROM:<payroll@corp.example.com>\r\n"), ("s", b"250 2.1.0 Ok\r\n"),
            ("c", b"RCPT TO:<ana@corp.example.com>\r\n"), ("s", b"250 2.1.5 Ok\r\n"),
            ("c", b"DATA\r\n"), ("s", b"354 End data with <CR><LF>.<CR><LF>\r\n"), ("c", msg),
            ("s", b"250 2.0.0 Ok: queued as 4C1A2\r\n"), ("c", b"QUIT\r\n"), ("s", b"221 2.0.0 Bye\r\n")]
    pkts += tcp_session(clock, PC1["mac"], GW["mac"], PC1["ip"], MAIL, 49820, 25, smtp, ttl_s=63)
    # --- POP3 (cleartext login with the lab placeholder)
    pop = [("s", b"+OK POP3 ready\r\n"), ("c", b"USER ana\r\n"), ("s", b"+OK\r\n"),
           ("c", b"PASS CHANGE_ME_LAB_ONLY\r\n"), ("s", b"+OK Logged in.\r\n"), ("c", b"STAT\r\n"),
           ("s", b"+OK 1 912\r\n"), ("c", b"QUIT\r\n"), ("s", b"+OK Logging out.\r\n")]
    pkts += tcp_session(clock, PC1["mac"], GW["mac"], PC1["ip"], MAIL, 49822, 110, pop, ttl_s=63)
    # --- IMAP
    imap = [("s", b"* OK [CAPABILITY IMAP4rev1 STARTTLS AUTH=PLAIN] ready\r\n"),
            ("c", b"a1 LOGIN ana CHANGE_ME_LAB_ONLY\r\n"), ("s", b"a1 OK Logged in\r\n"),
            ("c", b"a2 SELECT INBOX\r\n"), ("s", b"* 1 EXISTS\r\na2 OK [READ-WRITE] Select completed\r\n"),
            ("c", b"a3 LOGOUT\r\n"), ("s", b"* BYE Logging out\r\na3 OK Logout completed\r\n")]
    pkts += tcp_session(clock, PC1["mac"], GW["mac"], PC1["ip"], MAIL, 49824, 143, imap, ttl_s=63)
    return pkts


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("-o", "--output", default="baseline.pcap")
    args = ap.parse_args()
    pkts = build()
    wrpcap(args.output, pkts)
    print(f"wrote {len(pkts)} packets to {args.output}")


if __name__ == "__main__":
    main()
