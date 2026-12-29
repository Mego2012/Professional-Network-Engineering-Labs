#!/usr/bin/env python3
"""Lab 04-02: write a synthetic capture (lab0402.pcap) that exercises the local Suricata rules.

Contents (all addresses are lab/documentation ranges):
  1. LNX01 10.0.10.60 SYN-scans SRV-APP01 10.0.110.40 on ports 1-40      -> sid 9004201
  2. 198.51.100.66 opens 10 SSH connections to 10.0.110.40                 -> sid 9004202
  3. 198.51.100.66 sends GET /item?id=1 UNION SELECT ... to WEB01          -> sid 9004203
  4. 10.0.10.60 connects to the honeypot 10.0.110.66:445                   -> sid 9004204
  5. normal HTTPS-like traffic from CL01 (no alert expected)
Requires scapy (pip install scapy). No packets are sent; the file is only written to disk.
"""
import sys

from scapy.all import IP, TCP, Raw, wrpcap

pkts = []
t = 1767000000.0  # fixed timestamps make the output reproducible


def add(p):
    global t
    t += 0.05
    p.time = t
    pkts.append(p)


def tcp_session(src, sport, dst, dport, payload=b"", reply=b"HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\nok"):
    seq_c, seq_s = 1000, 5000
    add(IP(src=src, dst=dst) / TCP(sport=sport, dport=dport, flags="S", seq=seq_c))
    add(IP(src=dst, dst=src) / TCP(sport=dport, dport=sport, flags="SA", seq=seq_s, ack=seq_c + 1))
    add(IP(src=src, dst=dst) / TCP(sport=sport, dport=dport, flags="A", seq=seq_c + 1, ack=seq_s + 1))
    if payload:
        add(IP(src=src, dst=dst) / TCP(sport=sport, dport=dport, flags="PA", seq=seq_c + 1, ack=seq_s + 1) / Raw(payload))
        add(IP(src=dst, dst=src) / TCP(sport=dport, dport=sport, flags="A", seq=seq_s + 1, ack=seq_c + 1 + len(payload)))
        add(IP(src=dst, dst=src) / TCP(sport=dport, dport=sport, flags="PA", seq=seq_s + 1,
                                      ack=seq_c + 1 + len(payload)) / Raw(reply))
        seq_c += len(payload)
        seq_s += len(reply)
    add(IP(src=src, dst=dst) / TCP(sport=sport, dport=dport, flags="FA", seq=seq_c + 1, ack=seq_s + 1))
    add(IP(src=dst, dst=src) / TCP(sport=dport, dport=sport, flags="FA", seq=seq_s + 1, ack=seq_c + 2))
    add(IP(src=src, dst=dst) / TCP(sport=sport, dport=dport, flags="A", seq=seq_c + 2, ack=seq_s + 2))


# 1. SYN scan
for port in range(1, 41):
    add(IP(src="10.0.10.60", dst="10.0.110.40") / TCP(sport=40000 + port, dport=port, flags="S"))
    add(IP(src="10.0.110.40", dst="10.0.10.60") / TCP(sport=port, dport=40000 + port, flags="RA"))
# 2. SSH burst
for i in range(10):
    tcp_session("198.51.100.66", 50000 + i, "10.0.110.40", 22)
# 3. SQL injection in URI
req = (b"GET /item?id=1%20UNION%20SELECT%20username,password%20FROM%20users HTTP/1.1\r\n"
       b"Host: web01.corp.example.com\r\nUser-Agent: lab-client\r\n\r\n")
tcp_session("198.51.100.66", 51000, "10.0.150.20", 80, req)
# 4. Honeypot touch
tcp_session("10.0.10.60", 52000, "10.0.110.66", 445)
# 5. Normal traffic
for i in range(3):
    tcp_session("10.0.10.50", 53000 + i, "10.0.110.40", 443, b"\x16\x03\x01\x00\x05hello", b"\x16\x03\x03\x00\x02ok")

out = sys.argv[1] if len(sys.argv) > 1 else "lab0402.pcap"
wrpcap(out, pkts)
print(f"wrote {len(pkts)} packets to {out}")
