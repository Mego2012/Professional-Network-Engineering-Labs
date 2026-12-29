#!/usr/bin/env python3
"""Generate the Lab 04-06 captures: the same 4 minutes of traffic seen from two sensor positions.

  span-access.pcap  SW1 SPAN of VLAN 10 + VLAN 99 with "encapsulation replicate": 802.1Q tags kept, private
                    addresses, before NAT
  edge.pcap         TAP on R1's outside link: untagged, after PAT (192.0.2.1) and static NAT for two lab hosts
  span-lossy.pcap   span-access.pcap with ~25 % of frames missing (an oversubscribed SPAN port)

Traffic: normal web browsing, an SSH session from a user PC to the jump server MGMT1 (VLAN 10 -> 99),
a GRE tunnel from 10.0.10.66 carrying HTTP with a command-injection string, and 6in4 (IPv4 protocol 41) from
10.0.10.67 carrying IPv6 HTTP. Usage: python3 gen_visibility.py -d out/
"""
from __future__ import annotations

import argparse
import pathlib
import random

from labpcap import Clock, http_get, http_resp, tcp_session
from scapy.all import GRE, IP, TCP, UDP, Dot1Q, Ether, IPv6, wrpcap

T0 = 1800961200.0  # 2027-01-26 11:00:00 UTC
GW_MAC = "02:0a:00:0a:01:01"
PAT_ADDR = "192.0.2.1"
STATIC_NAT = {"10.0.10.66": "192.0.2.66", "10.0.10.67": "192.0.2.67"}
VLAN_OF = {"10.0.10.": 10, "10.0.99.": 99}


def vlans_of(addr: str) -> int | None:
    for prefix, vid in VLAN_OF.items():
        if addr.startswith(prefix):
            return vid
    return None


def tagged(pkt) -> list:
    """Return the copies a SPAN of VLANs 10 and 99 ('encapsulation replicate') delivers for one packet.

    Traffic routed between the two monitored VLANs is copied twice: once as it enters on the source VLAN and once
    as it leaves on the destination VLAN (new MAC addresses, TTL decremented). Analysts must expect duplicates.
    """
    ip = pkt[IP]
    v_src, v_dst = vlans_of(ip.src), vlans_of(ip.dst)
    eth = pkt[Ether]
    copies = []
    if v_src is not None:
        dst_mac = GW_MAC if v_dst != v_src else eth.dst
        copies.append(Ether(src=eth.src, dst=dst_mac) / Dot1Q(vlan=v_src) / ip.copy())
    if v_dst is not None and v_dst != v_src:
        routed = ip.copy()
        if v_src is not None:                    # routed between two monitored VLANs: one hop on the L3 switch
            routed.ttl -= 1
            del routed.chksum
        copies.append(Ether(src=GW_MAC, dst=eth.dst) / Dot1Q(vlan=v_dst) / routed)
    for i, cpy in enumerate(copies):
        cpy.time = pkt.time + i * 0.0001
    return copies


def wrap_gre(inner_pkts, outer_c: str, outer_s: str, inner_c: str):
    out = []
    for p in inner_pkts:
        src, dst = (outer_c, outer_s) if p[IP].src == inner_c else (outer_s, outer_c)
        o = Ether(src="02:0a:00:0a:42:01", dst=GW_MAC) / IP(src=src, dst=dst, ttl=64 if src == outer_c else 52,
                                                                 proto=47) / GRE(proto=0x0800) / p[IP].copy()
        o.time = p.time
        out.append(o)
    return out


def wrap_6in4(inner_pkts, outer_c: str, outer_s: str, inner_c6: str):
    out = []
    for p in inner_pkts:
        src, dst = (outer_c, outer_s) if p[IPv6].src == inner_c6 else (outer_s, outer_c)
        o = Ether(src="02:0a:00:0a:43:01", dst=GW_MAC) / IP(src=src, dst=dst, ttl=64 if src == outer_c else 52,
                                                                 proto=41) / p[IPv6].copy()
        o.time = p.time
        out.append(o)
    return out


def nat(pkt, port_map: dict):
    """Translate an inside packet to the outside view (PAT for TCP/UDP, static NAT for the two lab hosts)."""
    if IP not in pkt:
        return None
    ip = pkt[IP].copy()
    if ip.dst.startswith("10.0.99.") or (ip.src.startswith("10.") and ip.dst.startswith("10.")):
        return None                                  # internal only: never reaches the edge
    if ip.src in STATIC_NAT:
        ip.src = STATIC_NAT[ip.src]
    elif ip.dst in STATIC_NAT:
        ip.dst = STATIC_NAT[ip.dst]
    elif ip.src.startswith("10.") and (TCP in ip or UDP in ip):
        l4 = ip[TCP] if TCP in ip else ip[UDP]
        key = (ip.src, l4.sport)
        port_map.setdefault(key, 1024 + len(port_map))
        ip.src, l4.sport = PAT_ADDR, port_map[key]
    elif ip.dst.startswith("10.") and (TCP in ip or UDP in ip):
        l4 = ip[TCP] if TCP in ip else ip[UDP]
        key = (ip.dst, l4.dport)
        port_map.setdefault(key, 1024 + len(port_map))
        ip.dst, l4.dport = PAT_ADDR, port_map[key]
    del ip.chksum
    if TCP in ip:
        del ip[TCP].chksum
    out = Ether(src="02:c0:00:02:01:01", dst="02:cb:00:71:01:01") / ip
    out.time = pkt.time + 0.0004                     # a little forwarding delay
    return out


def build():
    c = Clock(T0)
    inside = []
    # normal browsing from two users
    for host, sport in (("10.0.10.21", 50001), ("10.0.10.22", 50002)):
        inside += tcp_session(c, host, "198.51.100.80", sport, 80,
                              [("c", http_get("www.example.com", "/")), ("s", http_resp(b"<html>ok</html>"))])
        c.jump(3)
    # SSH from a user PC to the management jump server MGMT1 (VLAN 10 -> VLAN 99, routed by the L3 switch SW1)
    c.jump(20)
    inside += tcp_session(c, "10.0.10.23", "10.0.99.2", 50010, 22,
                          [("s", b"SSH-2.0-OpenSSH_9.6p1 Ubuntu-3ubuntu13\r\n"), ("c", b"SSH-2.0-PuTTY_Release_0.81\r\n"),
                           ("c", bytes(range(64))), ("s", bytes(range(64)))], ttl_s=64)
    # GRE tunnel with HTTP inside
    c.jump(30)
    inner = tcp_session(c, "172.31.0.2", "172.31.0.1", 40100, 80,
                        [("c", http_get("172.31.0.1", "/panel.php?cmd=whoami", ua="python-requests/2.32")),
                         ("s", http_resp(b"corp\\svc_backup\n", ctype="text/plain"))])
    inside += wrap_gre(inner, "10.0.10.66", "203.0.113.5", "172.31.0.2")
    # 6in4 tunnel with IPv6 HTTP inside
    c.jump(30)
    inner6 = tcp_session(c, "2001:db8:66::2", "2001:db8:66::1", 40200, 80,
                         [("c", http_get("[2001:db8:66::1]", "/sync?host=pc67")), ("s", http_resp(b"ok"))], v6=True)
    inside += wrap_6in4(inner6, "10.0.10.67", "203.0.113.6", "2001:db8:66::2")
    # one more normal session at the end
    c.jump(60)
    inside += tcp_session(c, "10.0.10.21", "198.51.100.81", 50020, 443,
                          [("c", b"\x17\x03\x03\x00\x10" + bytes(16)), ("s", b"\x17\x03\x03\x00\x10" + bytes(range(16)))])
    inside.sort(key=lambda p: p.time)
    span = [cpy for p in inside for cpy in tagged(p)]
    port_map: dict = {}
    edge = [e for e in (nat(p, port_map) for p in inside) if e is not None]
    rng = random.Random(6)  # noqa: S311 - reproducible "drops"
    lossy = [p for i, p in enumerate(span) if i < 3 or rng.random() > 0.25]
    return span, edge, lossy


def main() -> None:
    ap = argparse.ArgumentParser(description="Generate the Lab 04-06 SPAN and edge captures")
    ap.add_argument("-d", "--dir", default="out")
    args = ap.parse_args()
    d = pathlib.Path(args.dir)
    d.mkdir(parents=True, exist_ok=True)
    span, edge, lossy = build()
    wrpcap(str(d / "span-access.pcap"), span)
    wrpcap(str(d / "edge.pcap"), edge)
    wrpcap(str(d / "span-lossy.pcap"), lossy)
    print(f"span-access.pcap {len(span)} frames, edge.pcap {len(edge)} frames, span-lossy.pcap {len(lossy)} frames")


if __name__ == "__main__":
    main()
