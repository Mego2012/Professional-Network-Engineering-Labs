#!/usr/bin/env python3
"""Write a synthetic pcap with benign and malicious-looking lab traffic for offline IPS testing.

No packets are sent; the file is built with scapy. EICAR is the harmless antivirus test string.
Usage: python3 make_pcap.py lab-traffic.pcap
"""
import sys

from scapy.all import DNS, DNSQR, IP, TCP, UDP, Ether, wrpcap

EICAR = r"X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*"
pkts = []


def http_session(cli, srv, cport, request: bytes, response: bytes = b"HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\nok"):
    e = Ether(src="02:00:00:00:00:01", dst="02:00:00:00:00:02")
    er = Ether(src="02:00:00:00:00:02", dst="02:00:00:00:00:01")
    c, s = 1000, 5000
    pkts.extend([
        e / IP(src=cli, dst=srv) / TCP(sport=cport, dport=80, flags="S", seq=c),
        er / IP(src=srv, dst=cli) / TCP(sport=80, dport=cport, flags="SA", seq=s, ack=c + 1),
        e / IP(src=cli, dst=srv) / TCP(sport=cport, dport=80, flags="A", seq=c + 1, ack=s + 1),
        e / IP(src=cli, dst=srv) / TCP(sport=cport, dport=80, flags="PA", seq=c + 1, ack=s + 1) / request,
        er / IP(src=srv, dst=cli) / TCP(sport=80, dport=cport, flags="PA", seq=s + 1, ack=c + 1 + len(request))
        / response,
        e / IP(src=cli, dst=srv) / TCP(sport=cport, dport=80, flags="FA", seq=c + 1 + len(request),
                                       ack=s + 1 + len(response)),
        er / IP(src=srv, dst=cli) / TCP(sport=80, dport=cport, flags="FA", seq=s + 1 + len(response),
                                        ack=c + 2 + len(request)),
    ])


def req(uri: str, ua: str = "curl/8.5.0", host: str = "portal.corp.example.com") -> bytes:
    return f"GET {uri} HTTP/1.1\r\nHost: {host}\r\nUser-Agent: {ua}\r\nAccept: */*\r\n\r\n".encode()


http_session("10.0.10.10", "172.16.100.10", 40001, req("/index.html"))                                  # benign
http_session("203.0.113.10", "172.16.100.10", 40002, req("/item?id=1%20UNION%20SELECT%20user,pass"))  # sid 1
http_session("203.0.113.10", "172.16.100.10", 40003, req("/static/../../etc/passwd"))                  # sid 2
http_session("10.0.10.10", "203.0.113.10", 40004, req("/c", ua="lab-beacon/1.0", host="203.0.113.10"))  # sid 3
http_session("10.0.10.10", "172.16.100.10", 40005, req("/eicar.com"),
             f"HTTP/1.1 200 OK\r\nContent-Length: {len(EICAR)}\r\n\r\n{EICAR}".encode())                # sid 5
pkts.append(Ether() / IP(src="10.0.10.10", dst="10.0.10.53") / UDP(sport=53001, dport=53)
            / DNS(rd=1, qd=DNSQR(qname="c2.bad-lab-domain.example")))                                  # sid 4
pkts.append(Ether() / IP(src="10.0.10.10", dst="10.0.10.53") / UDP(sport=53002, dport=53)
            / DNS(rd=1, qd=DNSQR(qname="www.example.com")))                                            # benign
wrpcap(sys.argv[1] if len(sys.argv) > 1 else "lab-traffic.pcap", pkts)
print(f"wrote {len(pkts)} packets")
