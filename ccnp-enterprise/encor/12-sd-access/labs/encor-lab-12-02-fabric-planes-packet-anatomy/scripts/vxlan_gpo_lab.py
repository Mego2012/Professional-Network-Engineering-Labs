#!/usr/bin/env python3
"""Craft, save and decode SD-Access style VXLAN-GPO packets (lab encor-lab-12-02).

SD-Access edges encapsulate user traffic in VXLAN with the Group Policy Option: the header carries
the VNI (the virtual network) and the 16-bit Scalable Group Tag of the source. No free emulator
produces that encapsulation, so this script builds the packets exactly as an edge would put them on
the wire, writes them to a pcap for Wireshark/tshark, and checks the MTU budget.

Usage:
  python3 vxlan_gpo_lab.py build  [--out fabric-dataplane.pcap]
  python3 vxlan_gpo_lab.py decode  PCAP
  python3 vxlan_gpo_lab.py budget  --inner-mtu 1500 --underlay-mtu 1500
"""
from __future__ import annotations

import argparse
import sys

from scapy.all import ARP, ICMP, IP, TCP, UDP, Ether, rdpcap, wrpcap
from scapy.layers.vxlan import VXLAN

VXLAN_PORT = 4789
ANYCAST_GW_MAC = "00:00:0c:9f:f0:0a"   # same virtual MAC on every edge (anycast gateway)
EDGE1_MAC, INT1_MAC = "52:54:00:00:01:01", "52:54:00:00:02:01"
H1_MAC, H2_MAC = "52:54:00:10:00:10", "52:54:00:20:00:10"
RLOC = {"EDGE1": "10.0.0.11", "EDGE2": "10.0.0.12", "BORDER": "10.0.0.1"}

# (description, source RLOC, destination RLOC, VNI, SGT, inner frame)
SCENARIOS = [
    ("L3 VN CORP: H1 (SGT 17 Employees) pings H2", "EDGE1", "EDGE2", 4099, 17,
     Ether(src=ANYCAST_GW_MAC, dst=ANYCAST_GW_MAC) / IP(src="10.0.10.10", dst="10.0.20.10") / ICMP()),
    ("L3 VN CORP: H1 HTTPS to server behind border (SGT 17)", "EDGE1", "BORDER", 4099, 17,
     Ether(src=ANYCAST_GW_MAC, dst=ANYCAST_GW_MAC) / IP(src="10.0.10.10", dst="10.0.100.20") / TCP(sport=51000, dport=443, flags="S")),
    ("L3 VN IOT: camera (SGT 30 Cameras) to recorder", "EDGE2", "BORDER", 4100, 30,
     Ether(src=ANYCAST_GW_MAC, dst=ANYCAST_GW_MAC) / IP(src="10.0.30.20", dst="10.0.130.5") / UDP(sport=50000, dport=554)),
    ("L2 VN (VLAN 1021): ARP between two hosts in the same subnet", "EDGE1", "EDGE2", 8188, 17,
     Ether(src=H1_MAC, dst=H2_MAC) / ARP(op=1, psrc="10.0.10.10", pdst="10.0.10.11", hwsrc=H1_MAC)),
]


def encapsulate(src: str, dst: str, vni: int, sgt: int, inner) -> Ether:
    """Return the frame an edge sends towards the underlay for one inner frame."""
    return (Ether(src=EDGE1_MAC, dst=INT1_MAC)
            / IP(src=RLOC[src], dst=RLOC[dst], ttl=255, flags="DF")
            / UDP(sport=49152 + vni % 1000, dport=VXLAN_PORT)
            / VXLAN(flags="G+Instance", gpid=sgt, vni=vni)
            / inner)


def build(out: str) -> int:
    pkts = [encapsulate(s, d, vni, sgt, inner) for _, s, d, vni, sgt, inner in SCENARIOS]
    wrpcap(out, pkts)
    print(f"wrote {len(pkts)} packets to {out}")
    for (desc, *_), p in zip(SCENARIOS, pkts, strict=True):
        outer, inner = len(p), len(p[VXLAN].payload)
        print(f"  {desc}\n    outer frame {outer} B = inner frame {inner} B + {outer - inner} B overhead")
    return 0


def decode(path: str) -> int:
    print(f"{'#':>2} {'outer src':>12} -> {'outer dst':<12} {'VNI':>5} {'SGT':>4} {'G':>2}  inner")
    for i, p in enumerate(rdpcap(path), 1):
        if VXLAN not in p:
            print(f"{i:>2} (not VXLAN)")
            continue
        v = p[VXLAN]
        g = "G" in str(v.flags)
        sgt = v.gpid if g else "-"
        inner = v.payload
        summary = inner[IP].summary() if IP in inner else inner.summary()
        print(f"{i:>2} {p[IP].src:>12} -> {p[IP].dst:<12} {v.vni:>5} {sgt!s:>4} {'y' if g else 'n':>2}  {summary}")
    return 0


def budget(inner_mtu: int, underlay_mtu: int) -> int:
    # Inner Ethernet header travels inside VXLAN; outer IP/UDP/VXLAN are added on top of it.
    inner_frame_no_fcs = inner_mtu + 14
    outer_ip_packet = inner_frame_no_fcs + 8 + 8 + 20
    print(f"host IP MTU {inner_mtu} -> inner frame {inner_frame_no_fcs} B -> outer IP packet {outer_ip_packet} B")
    print(f"underlay IP MTU {underlay_mtu}: {'fits' if outer_ip_packet <= underlay_mtu else 'DOES NOT FIT'}")
    print(f"largest host IP MTU that fits: {underlay_mtu - 50} B (VXLAN overhead = 50 B incl. inner Ethernet)")
    return 0 if outer_ip_packet <= underlay_mtu else 2


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    sub = ap.add_subparsers(dest="cmd", required=True)
    b = sub.add_parser("build")
    b.add_argument("--out", default="fabric-dataplane.pcap")
    d = sub.add_parser("decode")
    d.add_argument("pcap")
    m = sub.add_parser("budget")
    m.add_argument("--inner-mtu", type=int, default=1500)
    m.add_argument("--underlay-mtu", type=int, default=1500)
    a = ap.parse_args(argv)
    if a.cmd == "build":
        return build(a.out)
    if a.cmd == "decode":
        return decode(a.pcap)
    return budget(a.inner_mtu, a.underlay_mtu)


if __name__ == "__main__":
    sys.exit(main())
