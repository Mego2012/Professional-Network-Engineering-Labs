#!/usr/bin/env python3
"""Generate what three sensor placements would record for the same five minutes of traffic (lab 02-12).

  view-span-initial.pcap  SW1 SPAN as handed over: source VLAN 10 only, rx only on the trunk (one direction)
  view-span-final.pcap    SW1 SPAN after the fix: VLANs 10, 100, 110, both directions, 802.1Q tags kept
  view-edge.pcap          a TAP outside R1: everything is after PAT/static NAT, client side of the LB is TLS

Traffic: users 10.20.10.21-.24 browse an Internet site (PAT to 203.0.113.1), use DNS on 10.20.100.53, and
10.20.10.24 uploads to 203.0.113.99; Internet clients reach the shop on LB1 (static NAT 203.0.113.10 ->
10.20.110.100:443, TLS terminated) and LB1 forwards plain HTTP with X-Forwarded-For to WEB1 10.20.100.10.
Nothing is sent on a network.  Usage: python3 gen_sensor_views.py OUTDIR   (requires scapy)
"""
from __future__ import annotations

import sys
from pathlib import Path

from scapy.all import DNS, DNSQR, IP, TCP, UDP, Dot1Q, Ether, Raw, wrpcap

T0 = 1797152400.0  # 2026-12-13 09:00:00 UTC
PAT, LB_PUB, LB, WEB, DNS_SRV = "203.0.113.1", "203.0.113.10", "10.20.110.100", "10.20.100.10", "10.20.100.53"
flows: list[dict] = []  # each packet: inside view (src, dst, vlan, dir) + edge view (src, dst) or None


def add(t, inside, vlan, to_inside, edge, l4) -> None:
    flows.append({"t": t, "inside": inside, "vlan": vlan, "to_inside": to_inside, "edge": edge, "l4": l4})


def tcp_session(t, cli, srv, sport, dport, req: bytes, rsp: bytes, vlan, edge_cli=None, edge_srv=None, cli_inside=True):
    """Packets of one TCP session.  to_inside = packet travels from R1 towards SW1 (toward the inside host)."""
    seq_c, seq_s = 1000, 5000
    edge = edge_cli is not None
    steps = [(True, "S", b""), (False, "SA", b""), (True, "A", b""), (True, "PA", req), (False, "PA", rsp),
             (True, "FA", b""), (False, "FA", b""), (True, "A", b"")]
    for i, (from_cli, flags, data) in enumerate(steps):
        src, dst = (cli, srv) if from_cli else (srv, cli)
        sp, dp = (sport, dport) if from_cli else (dport, sport)
        l4 = TCP(sport=sp, dport=dp, flags=flags, seq=seq_c if from_cli else seq_s, ack=seq_s if from_cli else seq_c)
        if data:
            l4 = l4 / Raw(data)
        to_inside = (not from_cli) if cli_inside else from_cli
        e = None
        if edge:
            e = (edge_cli, edge_srv) if from_cli else (edge_srv, edge_cli)
        add(t + i * 0.01, (src, dst), vlan, to_inside, e, l4)


def tls_record(n: int) -> bytes:
    return b"\x17\x03\x03" + n.to_bytes(2, "big") + bytes((i * 37) & 0xFF for i in range(n))


def build() -> None:
    t = T0
    users = ["10.20.10.21", "10.20.10.22", "10.20.10.23", "10.20.10.24"]
    for k in range(40):
        u = users[k % 4]
        tcp_session(t + k * 7, u, "203.0.113.80", 40000 + k, 80, b"GET /news HTTP/1.1\r\nHost: news.example.net\r\n\r\n",
                    b"HTTP/1.1 200 OK\r\nContent-Length: 4\r\n\r\nnews", 10, edge_cli=PAT, edge_srv="203.0.113.80")
        q = DNS(id=k, rd=1, qd=DNSQR(qname="news.example.net"))
        add(t + k * 7 - 0.5, (u, DNS_SRV), 10, False, None, UDP(sport=50000 + k, dport=53) / q)
        add(t + k * 7 - 0.49, (DNS_SRV, u), 100, False, None, UDP(sport=53, dport=50000 + k) / DNS(id=k, qr=1, qd=q.qd))
    # upload from .24 (large outbound) - visible only in the outbound direction
    tcp_session(t + 100, "10.20.10.24", "203.0.113.99", 41999, 443, tls_record(1200) * 8, tls_record(40), 10,
                edge_cli=PAT, edge_srv="203.0.113.99")
    # Internet clients -> LB (TLS) -> WEB (HTTP + XFF)
    for k, c in enumerate(["198.51.100.31", "198.51.100.32", "198.51.100.33", "192.0.2.77"]):
        tcp_session(t + 20 + k * 30, c, LB, 52000 + k, 443, tls_record(300), tls_record(900), 110,
                    edge_cli=c, edge_srv=LB_PUB, cli_inside=False)
        uri = "/search?q=%27%20OR%201%3D1--" if c == "192.0.2.77" else "/catalog"
        tcp_session(t + 20.2 + k * 30, LB, WEB, 33000 + k, 80,
                    f"GET {uri} HTTP/1.1\r\nHost: shop.corp.example.com\r\nX-Forwarded-For: {c}\r\n\r\n".encode(),
                    b"HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\nok", 100, cli_inside=True)


def frame(f, tagged: bool, edge: bool):
    src, dst = f["edge"] if edge else f["inside"]
    ip = IP(src=src, dst=dst) / f["l4"].copy()
    eth = Ether(src="02:00:00:00:00:01", dst="02:00:00:00:00:02")
    p = eth / Dot1Q(vlan=f["vlan"]) / ip if tagged else eth / ip
    p.time = f["t"]
    return p


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    build()
    flows.sort(key=lambda f: f["t"])
    initial = [frame(f, False, False) for f in flows if f["vlan"] == 10 and f["to_inside"]]
    final = [frame(f, True, False) for f in flows]
    edge = [frame(f, False, True) for f in flows if f["edge"]]
    wrpcap(str(out / "view-span-initial.pcap"), initial)
    wrpcap(str(out / "view-span-final.pcap"), final)
    wrpcap(str(out / "view-edge.pcap"), edge)
    print(f"initial={len(initial)} final={len(final)} edge={len(edge)} packets written to {out}")


if __name__ == "__main__":
    main()
