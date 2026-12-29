#!/usr/bin/env python3
"""Write vectors.pcap: one short, synthetic exchange per network-reachable threat vector (needs scapy).

All hosts are lab addresses (10.2.0.0/16) or RFC 5737; payloads are harmless banners.
Usage: python3 gen_vectors_pcap.py [out.pcap]
"""
from __future__ import annotations

import sys

from scapy.all import IP, ISAKMP, SNMP, TCP, UDP, Raw, SNMPget, SNMPvarbind, wrpcap  # type: ignore
from scapy.asn1.asn1 import ASN1_OID  # type: ignore

SNMP_GET = bytes(SNMP(community="public", PDU=SNMPget(varbindlist=[SNMPvarbind(oid=ASN1_OID("1.3.6.1.2.1.1.1.0"))])))
IKE_INIT = bytes(ISAKMP(init_cookie=b"\x11" * 8, exch_type=2))

FLOWS = [
    # (src, dst, proto, sport, dport, payload, note)
    ("10.2.10.66", "10.2.99.2", "udp", 40001, 161, SNMP_GET, "SNMPv2c community 'public' to switch"),
    ("10.2.10.66", "10.2.99.1", "tcp", 40002, 23, b"User Access Verification\r\nUsername:", "Telnet to router"),
    ("10.2.10.66", "10.2.99.10", "tcp", 40003, 902, b"220 VMware Authentication Daemon", "Hypervisor management"),
    ("198.51.100.20", "10.2.100.30", "tcp", 40004, 3389, b"\x03\x00\x00\x13\x0e\xe0\x00\x00", "RDP from Internet"),
    ("10.2.10.66", "10.2.10.31", "tcp", 40005, 5900, b"RFB 003.008\n", "VNC to workstation"),
    ("198.51.100.21", "10.2.99.5", "udp", 500, 500, IKE_INIT, "IKE to VPN gateway"),
    ("203.0.113.80", "10.2.100.40", "tcp", 40006, 443, b"RMM-AGENT/7.2 tenant=msp-example", "MSP remote-management agent"),
    ("10.2.10.66", "10.2.40.21", "tcp", 40007, 554, b"OPTIONS rtsp://10.2.40.21/stream RTSP/1.0\r\n", "IP camera RTSP"),
    ("10.2.10.66", "10.2.40.22", "tcp", 40008, 9100, b"\x1b%-12345X@PJL INFO ID\r\n", "Printer raw/PJL"),
    ("10.2.40.23", "10.2.100.50", "tcp", 40009, 1883, b"\x10\x10\x00\x04MQTT\x04\x02\x00<\x00\x04sens", "Sensor MQTT, no TLS"),
    ("10.2.10.66", "10.2.50.10", "tcp", 40010, 502, b"\x00\x01\x00\x00\x00\x06\x01\x05\x00\x01\xff\x00", "Modbus write single coil to PLC"),
]


def main() -> None:
    out = sys.argv[1] if len(sys.argv) > 1 else "vectors.pcap"
    pkts = []
    for src, dst, proto, sp, dp, payload, _ in FLOWS:
        if proto == "udp":
            pkts.append(IP(src=src, dst=dst) / UDP(sport=sp, dport=dp) / Raw(payload))
        else:
            pkts += [IP(src=src, dst=dst) / TCP(sport=sp, dport=dp, flags="S", seq=1000),
                     IP(src=dst, dst=src) / TCP(sport=dp, dport=sp, flags="SA", seq=5000, ack=1001),
                     IP(src=src, dst=dst) / TCP(sport=sp, dport=dp, flags="A", seq=1001, ack=5001),
                     IP(src=src, dst=dst) / TCP(sport=sp, dport=dp, flags="PA", seq=1001, ack=5001) / Raw(payload)]
    for i, p in enumerate(pkts):
        p.time = 1797811200 + i * 0.5      # 2026-12-21 00:00:00 UTC
    wrpcap(out, pkts)
    print(f"wrote {len(pkts)} packets / {len(FLOWS)} flows to {out}")


if __name__ == "__main__":
    main()
