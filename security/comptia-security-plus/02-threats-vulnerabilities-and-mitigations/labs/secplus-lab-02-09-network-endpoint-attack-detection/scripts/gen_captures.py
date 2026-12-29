#!/usr/bin/env python3
"""Generate lan.pcap (Ethernet/IP attacks) and wifi.pcap (802.11 RF attacks) for lab 02-09 (needs scapy).

Every packet is synthetic: lab addresses (10.2.0.0/16), RFC 5737 'Internet' hosts, EICAR as the only "malware".
Usage: python3 gen_captures.py [outdir]
"""
from __future__ import annotations

import sys
from pathlib import Path

from scapy.all import (ARP, BOOTP, DHCP, DNS, DNSQR, DNSRR, IP, TCP, UDP, Dot11, Dot11Beacon, Dot11Deauth,  # type: ignore
                       Dot11Elt, Ether, RadioTap, Raw, wrpcap)

EICAR = rb"X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*"
T0 = 1797811200.0          # 2026-12-21 00:00:00 UTC
pkts: list = []
clock = [T0]
MAC = {"gw": "00:aa:bb:00:00:01", "rogue": "02:de:ad:00:00:66", "host": "00:11:22:33:44:01"}


def add(p, dt: float = 0.01) -> None:
    clock[0] += dt
    p.time = clock[0]
    pkts.append(p)


def eth(src_mac: str = MAC["host"], dst_mac: str = MAC["gw"]):
    return Ether(src=src_mac, dst=dst_mac)


def tcp_session(c: str, s: str, cport: int, sport: int, c_data: bytes = b"", s_data: bytes = b"", dt: float = 0.01) -> None:
    cs, ss = 1000, 5000
    add(eth() / IP(src=c, dst=s) / TCP(sport=cport, dport=sport, flags="S", seq=cs), dt)
    add(eth() / IP(src=s, dst=c) / TCP(sport=sport, dport=cport, flags="SA", seq=ss, ack=cs + 1))
    add(eth() / IP(src=c, dst=s) / TCP(sport=cport, dport=sport, flags="A", seq=cs + 1, ack=ss + 1))
    cs, ss = cs + 1, ss + 1
    if s_data and not c_data:                         # server speaks first (banners)
        add(eth() / IP(src=s, dst=c) / TCP(sport=sport, dport=cport, flags="PA", seq=ss, ack=cs) / Raw(s_data))
        ss += len(s_data)
    if c_data:
        add(eth() / IP(src=c, dst=s) / TCP(sport=cport, dport=sport, flags="PA", seq=cs, ack=ss) / Raw(c_data))
        cs += len(c_data)
        if s_data:
            add(eth() / IP(src=s, dst=c) / TCP(sport=sport, dport=cport, flags="PA", seq=ss, ack=cs) / Raw(s_data))
            ss += len(s_data)
    add(eth() / IP(src=c, dst=s) / TCP(sport=cport, dport=sport, flags="FA", seq=cs, ack=ss))
    add(eth() / IP(src=s, dst=c) / TCP(sport=sport, dport=cport, flags="FA", seq=ss, ack=cs + 1))
    add(eth() / IP(src=c, dst=s) / TCP(sport=cport, dport=sport, flags="A", seq=cs + 1, ack=ss + 1))


def lan() -> None:
    # 1 ARP: legitimate gateway reply, then a spoofed gratuitous reply (on-path)
    add(Ether(src=MAC["gw"], dst="ff:ff:ff:ff:ff:ff") / ARP(op=2, psrc="10.2.10.1", hwsrc=MAC["gw"], pdst="10.2.10.1"))
    add(Ether(src=MAC["rogue"], dst="ff:ff:ff:ff:ff:ff") / ARP(op=2, psrc="10.2.10.1", hwsrc=MAC["rogue"], pdst="10.2.10.1"), 1)
    # 2 rogue DHCP offer from 10.2.10.199
    add(Ether(src=MAC["rogue"], dst="ff:ff:ff:ff:ff:ff") / IP(src="10.2.10.199", dst="255.255.255.255") / UDP(sport=67, dport=68)
        / BOOTP(op=2, yiaddr="10.2.10.150", siaddr="10.2.10.199", chaddr=b"\x00\x11\x22\x33\x44\x02")
        / DHCP(options=[("message-type", "offer"), ("router", "10.2.10.199"), ("name_server", "10.2.10.199"), "end"]), 1)
    # 3 spoofed DNS answer from the rogue resolver
    add(eth(MAC["rogue"]) / IP(src="10.2.10.199", dst="10.2.10.40") / UDP(sport=53, dport=40053)
        / DNS(id=7, qr=1, aa=1, qd=DNSQR(qname="intranet.corp.example.com"),
              an=DNSRR(rrname="intranet.corp.example.com", ttl=86400, rdata="203.0.113.99")), 1)
    # 4 RDP brute force: 30 connection attempts in ~6 s from the Internet
    for i in range(30):
        add(eth() / IP(src="198.51.100.20", dst="10.2.100.30") / TCP(sport=41000 + i, dport=3389, flags="S", seq=1), 0.2)
    # 5 VNC banner, 6 SSHv1 banner (downgrade), 7 Telnet to a switch
    tcp_session("10.2.10.66", "10.2.10.31", 42001, 5900, s_data=b"RFB 003.008\n", dt=1)
    tcp_session("10.2.10.66", "10.2.99.1", 42002, 22, s_data=b"SSH-1.5-LabRouter-1.25\r\n", dt=1)
    tcp_session("10.2.10.66", "10.2.99.2", 42003, 23, s_data=b"\r\nUser Access Verification\r\n\r\nPassword: ", dt=1)
    # 8 Modbus write single coil from a user-VLAN host to the PLC
    tcp_session("10.2.10.66", "10.2.50.10", 42004, 502, c_data=b"\x00\x01\x00\x00\x00\x06\x01\x05\x00\x01\xff\x00",
                s_data=b"\x00\x01\x00\x00\x00\x06\x01\x05\x00\x01\xff\x00", dt=1)
    # 9 IoT sensor publishing to an Internet MQTT broker in clear text
    tcp_session("10.2.40.23", "198.51.100.90", 42005, 1883, c_data=b"\x10\x12\x00\x04MQTT\x04\x02\x00\x3c\x00\x06sens01",
                s_data=b"\x20\x02\x00\x00", dt=1)
    # 10 worm-like SMB fan-out: one host, 40 targets
    for i in range(40):
        add(eth() / IP(src="10.2.10.77", dst=f"10.2.10.{100 + i}") / TCP(sport=43000 + i, dport=445, flags="S", seq=1), 0.05)
    # 11 EICAR "update" downloaded over HTTP
    body = EICAR
    tcp_session("10.2.10.40", "203.0.113.9", 42006, 80,
                c_data=b"GET /tools/update.exe HTTP/1.1\r\nHost: update-check.example.net\r\nUser-Agent: Mozilla/5.0\r\n\r\n",
                s_data=b"HTTP/1.1 200 OK\r\nContent-Type: application/octet-stream\r\nContent-Length: "
                + str(len(body)).encode() + b"\r\n\r\n" + body, dt=1)
    # 12 password spraying against the web login: 10 users, 1 try each
    for i, u in enumerate(["anna", "omar", "li", "sara", "ben", "jon", "eva", "kim", "raj", "zoe"]):
        form = f"user={u}&pass=Winter2026".encode()
        tcp_session("203.0.113.50", "10.2.100.20", 44000 + i, 80,
                    c_data=b"POST /login HTTP/1.1\r\nHost: portal.corp.example.com\r\nContent-Type: application/x-www-form-urlencoded\r\n"
                    b"Content-Length: " + str(len(form)).encode() + b"\r\n\r\n" + form,
                    s_data=b"HTTP/1.1 401 Unauthorized\r\nContent-Length: 0\r\n\r\n", dt=0.3)
    # 13 beacon: same URI and odd user agent every 60 s
    for i in range(5):
        tcp_session("10.2.10.40", "203.0.113.45", 45000 + i, 80,
                    c_data=b"GET /c/ping HTTP/1.1\r\nHost: update-check.example.net\r\nUser-Agent: Mozilla/4.0 (compatible; LAB-BEACON)\r\n\r\n",
                    s_data=b"HTTP/1.1 204 No Content\r\n\r\n", dt=60)


def wifi() -> list:
    out, t = [], T0 + 3600

    def beacon(bssid: str, ssid: str, rsn: bool):
        cap = "ESS+privacy" if rsn else "ESS"
        p = RadioTap() / Dot11(type=0, subtype=8, addr1="ff:ff:ff:ff:ff:ff", addr2=bssid, addr3=bssid) \
            / Dot11Beacon(cap=cap) / Dot11Elt(ID="SSID", info=ssid)
        if rsn:
            p = p / Dot11Elt(ID=48, info=b"\x01\x00\x00\x0f\xac\x04\x01\x00\x00\x0f\xac\x04\x01\x00\x00\x0f\xac\x01\x00\x00")
        return p
    for _i in range(3):
        for p in (beacon("02:00:00:aa:00:01", "CORP-WIFI", True), beacon("02:00:00:11:22:33", "CORP-WIFI", False)):
            t += 0.1
            p.time = t
            out.append(p)
    for _ in range(50):                               # deauthentication flood, spoofing the legitimate AP
        t += 0.02
        p = RadioTap() / Dot11(type=0, subtype=12, addr1="ff:ff:ff:ff:ff:ff", addr2="02:00:00:aa:00:01",
                               addr3="02:00:00:aa:00:01") / Dot11Deauth(reason=7)
        p.time = t
        out.append(p)
    return out


def main() -> None:
    out = Path(sys.argv[1] if len(sys.argv) > 1 else ".")
    out.mkdir(exist_ok=True)
    lan()
    wrpcap(str(out / "lan.pcap"), pkts)
    w = wifi()
    wrpcap(str(out / "wifi.pcap"), w)
    print(f"lan.pcap: {len(pkts)} packets; wifi.pcap: {len(w)} frames")


if __name__ == "__main__":
    main()
