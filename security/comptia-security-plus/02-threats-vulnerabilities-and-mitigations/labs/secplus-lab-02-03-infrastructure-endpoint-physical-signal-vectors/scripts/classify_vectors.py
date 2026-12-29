#!/usr/bin/env python3
"""Map lab evidence to Security+ threat vectors (needs scapy for the pcap part).

Usage: python3 classify_vectors.py vectors.pcap ../data
"""
from __future__ import annotations

import csv
import sys
from pathlib import Path

from scapy.all import IP, TCP, UDP, rdpcap  # type: ignore

PORTS = {
    161: ("network-based: infrastructure device", "SNMP"), 23: ("network-based: infrastructure device", "Telnet"),
    902: ("network-based: virtualized device", "hypervisor mgmt"), 3389: ("remote access: remote desktop", "RDP"),
    5900: ("remote access: VNC", "VNC"), 500: ("remote access: VPN", "IKE"),
    443: ("supply chain: managed service provider", "HTTPS"), 554: ("IoT: camera", "RTSP"),
    9100: ("IoT: printer", "PJL"), 1883: ("IoT: sensor", "MQTT"), 502: ("OT-based", "Modbus/TCP"),
}
LOTL = ("certutil", "mshta", "rundll32", "regsvr32", "bitsadmin", "wmic", "powershell -enc")


def pcap_part(path: str) -> None:
    print("== Network evidence ==")
    seen = set()
    for p in rdpcap(path):
        if IP not in p or (TCP not in p and UDP not in p):
            continue
        l4 = p[TCP] if TCP in p else p[UDP]
        if l4.dport not in PORTS or (p[IP].src, l4.dport) in seen:
            continue
        seen.add((p[IP].src, l4.dport))
        vec, svc = PORTS[l4.dport]
        ext = "EXTERNAL" if not p[IP].src.startswith("10.") else "internal"
        print(f"{p[IP].src:>14} -> {p[IP].dst:<12} {l4.dport:>5}/{'tcp' if TCP in p else 'udp'} {svc:<16} {ext:<9} {vec}")


def rows(folder: Path, name: str) -> list[dict]:
    with open(folder / name, newline="", encoding="utf-8") as fh:
        return list(csv.DictReader(fh))


def logs_part(folder: Path) -> None:
    print("\n== Endpoint evidence (living off the land) ==")
    for r in rows(folder, "process-events.csv"):
        if any(t in r["command_line"].lower() for t in LOTL):
            print(f"{r['host']:<6} {r['device_type']:<12} trusted={r['trusted']:<5} {r['command_line']}")
    print("\n== External media ==")
    for r in rows(folder, "usb-events.csv"):
        if r["class"] == "HID" and "storage" in r["product"].lower():
            print(f"{r['host']}: '{r['product']}' enumerated as a KEYBOARD (HID) -> malicious USB / keystroke injection")
    print("\n== Signal-based ==")
    for r in rows(folder, "rf-survey.csv"):
        if r["risk"] != "ok":
            print(f"{r['tech']:<10} {r['name']:<22} {r['detail']:<42} {r['risk']}")
    print("\n== Supply chain ==")
    for r in rows(folder, "suppliers.csv"):
        gaps = [k for k in ("mfa", "contract_security_clause", "access_review") if r[k] != "yes"]
        if gaps:
            print(f"{r['supplier']:<22} {r['type']:<26} missing: {', '.join(gaps)}")


def main() -> int:
    pcap_part(sys.argv[1])
    logs_part(Path(sys.argv[2]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
