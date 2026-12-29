"""Small helper library used by the Module 04 PCAP generators (identical copy in each lab's scripts/ folder).

It builds complete, well-formed conversations with scapy and writes them to a file. Nothing is sent on the wire.
"""
from __future__ import annotations

from scapy.all import DNS, DNSQR, DNSRR, IP, TCP, UDP, Ether, IPv6, Raw

EICAR = (b"X5O!P%@AP[4\\PZX54(P^)7CC)7}$" + b"EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*")  # split so the script itself is not flagged


class Clock:
    """Monotonic fake clock so every capture is reproducible."""

    def __init__(self, start: float) -> None:
        self.t = start

    def tick(self, step: float = 0.002) -> float:
        self.t += step
        return self.t

    def jump(self, seconds: float) -> None:
        self.t += seconds


def stamp(pkt, clock: Clock, step: float = 0.002):
    pkt.time = clock.tick(step)
    return pkt


def mac_for(ip: str) -> str:
    """Deterministic, locally administered MAC derived from an IPv4 address (02:xx...)."""
    a, b, c, d = (int(x) for x in ip.split("."))
    return f"02:{a:02x}:{b:02x}:{c:02x}:{d:02x}:01"


def frame(src: str, dst: str, l4, ttl: int = 64, ip_id: int = 1, flags: str = "DF"):
    return Ether(src=mac_for(src), dst=mac_for(dst)) / IP(src=src, dst=dst, ttl=ttl, id=ip_id, flags=flags) / l4


def tcp_session(clock: Clock, cip: str, sip: str, sport: int, dport: int, exchanges, ttl_c: int = 64,
                ttl_s: int = 63, close: str = "fin", gap: float = 0.015, v6: bool = False, mtu_payload: int = 1400):
    """Return the packets of a full TCP conversation.

    exchanges: list of (direction, bytes) where direction is "c" (client to server) or "s" (server to client).
    close: "fin" (graceful), "rst" (client resets) or "none" (left open).
    """
    def ip(src, dst, ttl):
        return IPv6(src=src, dst=dst, hlim=ttl) if v6 else IP(src=src, dst=dst, ttl=ttl, flags="DF")

    def c2s(**kw):
        return Ether(src=mac_for(cip) if not v6 else "02:00:00:00:00:21", dst=mac_for(sip) if not v6 else
                     "02:00:00:00:00:fe") / ip(cip, sip, ttl_c) / TCP(sport=sport, dport=dport, **kw)

    def s2c(**kw):
        return Ether(src=mac_for(sip) if not v6 else "02:00:00:00:00:fe", dst=mac_for(cip) if not v6 else
                     "02:00:00:00:00:21") / ip(sip, cip, ttl_s) / TCP(sport=dport, dport=sport, **kw)

    opts = [("MSS", 1460), ("SAckOK", b""), ("WScale", 7)]
    cseq, sseq = 1000 + sport, 70000 + dport
    pkts = [stamp(c2s(flags="S", seq=cseq, window=64240, options=opts), clock),
            stamp(s2c(flags="SA", seq=sseq, ack=cseq + 1, window=65160, options=opts), clock, gap)]
    cseq += 1
    sseq += 1
    pkts.append(stamp(c2s(flags="A", seq=cseq, ack=sseq, window=502), clock))
    for direction, data in exchanges:
        for off in range(0, len(data), mtu_payload):
            chunk = data[off:off + mtu_payload]
            if direction == "c":
                pkts.append(stamp(c2s(flags="PA", seq=cseq, ack=sseq, window=502) / Raw(chunk), clock))
                cseq += len(chunk)
                pkts.append(stamp(s2c(flags="A", seq=sseq, ack=cseq, window=509), clock, gap))
            else:
                pkts.append(stamp(s2c(flags="PA", seq=sseq, ack=cseq, window=509) / Raw(chunk), clock, gap))
                sseq += len(chunk)
                pkts.append(stamp(c2s(flags="A", seq=cseq, ack=sseq, window=502), clock))
    if close == "fin":
        pkts.append(stamp(c2s(flags="FA", seq=cseq, ack=sseq), clock))
        pkts.append(stamp(s2c(flags="FA", seq=sseq, ack=cseq + 1), clock, gap))
        pkts.append(stamp(c2s(flags="A", seq=cseq + 1, ack=sseq + 1), clock))
    elif close == "rst":
        pkts.append(stamp(c2s(flags="R", seq=cseq), clock))
    return pkts


def http_get(host: str, uri: str, ua: str = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) LabBrowser/1.0",
             extra: str = "") -> bytes:
    return (f"GET {uri} HTTP/1.1\r\nHost: {host}\r\nUser-Agent: {ua}\r\nAccept: */*\r\n{extra}"
            "Connection: close\r\n\r\n").encode()


def http_post(host: str, uri: str, body: bytes, ctype: str = "application/octet-stream",
              ua: str = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) LabBrowser/1.0") -> bytes:
    return (f"POST {uri} HTTP/1.1\r\nHost: {host}\r\nUser-Agent: {ua}\r\nContent-Type: {ctype}\r\n"
            f"Content-Length: {len(body)}\r\nConnection: close\r\n\r\n").encode() + body


def http_resp(body: bytes, ctype: str = "text/html", status: str = "200 OK", extra: str = "") -> bytes:
    return (f"HTTP/1.1 {status}\r\nServer: nginx\r\nContent-Type: {ctype}\r\nContent-Length: {len(body)}\r\n"
            f"{extra}Connection: close\r\n\r\n").encode() + body


def dns_pair(clock: Clock, client: str, resolver: str, name: str, answer: str | None, qtype: str = "A",
             qid: int = 0x1000, sport: int = 53000, ttl: int = 300, rcode: int = 0):
    q = frame(client, resolver, UDP(sport=sport, dport=53) / DNS(id=qid, rd=1, qd=DNSQR(qname=name, qtype=qtype)))
    an = DNSRR(rrname=name, type=qtype, ttl=ttl, rdata=answer) if answer is not None else None
    r = frame(resolver, client, UDP(sport=53, dport=sport) /
              DNS(id=qid, qr=1, rd=1, ra=1, rcode=rcode, qd=DNSQR(qname=name, qtype=qtype), an=an), ttl=63)
    return [stamp(q, clock), stamp(r, clock, 0.004)]
