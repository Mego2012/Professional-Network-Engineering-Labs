#!/usr/bin/env python3
"""Generate the Lab 04-02 sensor capture: one morning of DMZ and user traffic with labelled events.

Events (the answer key in the README explains the verdicts):
  E1  authorised vulnerability scanner 10.0.99.50 sweeps the DMZ web server (SYN scan)
  E2  203.0.113.66 sends a SQL-injection request that returns data
  E3  a staff PC browses a catalogue URL that merely contains the word "select"
  E4  a user downloads "invoice-viewer.exe" whose body is the EICAR test string
  E5  203.0.113.66 sends an OS command-injection request (no IDS rule covers it)
  E6  a PC opens an SSH session to an Internet host on TCP 443
  E0  ordinary DNS and web traffic (background)

Usage: python3 gen_events_pcap.py -o sensor.pcap      (scapy required; nothing is transmitted)
"""
from __future__ import annotations

import argparse

from labpcap import EICAR, Clock, dns_pair, frame, http_get, http_resp, stamp, tcp_session
from scapy.all import TCP, wrpcap

T0 = 1799744400.0  # 2027-01-12 09:00:00 UTC
WEB = "172.16.50.10"        # DMZ web server www.corp.example.com
SCANNER = "10.0.99.50"      # security team's scanner (management VLAN)
ATTACKER = "203.0.113.66"
FILES = "198.51.100.77"     # files.example.net
SSH_EXT = "198.51.100.99"
RESOLVER = "10.0.100.53"


def build() -> list:
    c = Clock(T0)
    p = []
    # E0 background: DNS + normal page view
    p += dns_pair(c, "10.0.10.23", RESOLVER, "www.corp.example.com", WEB, qid=0x2201, sport=51001)
    p += tcp_session(c, "10.0.10.23", WEB, 51002, 80, [("c", http_get("www.corp.example.com", "/index.html")),
                                                       ("s", http_resp(b"<html><body>Corp Example</body></html>"))])
    # E1 benign: authorised SYN scan of 20 ports, open ports answer SYN/ACK, closed ones RST/ACK
    c.jump(60)
    for i, port in enumerate([21, 22, 23, 25, 53, 80, 110, 135, 139, 143, 443, 445, 993, 995, 1433, 3306, 3389,
                              5900, 8080, 8443]):
        p.append(stamp(frame(SCANNER, WEB, TCP(sport=40000, dport=port, flags="S", seq=777000 + i), ttl=63,
                             ip_id=1000 + i), c, 0.001))
        flags = "SA" if port in (80, 443) else "RA"
        p.append(stamp(frame(WEB, SCANNER, TCP(sport=port, dport=40000, flags=flags, seq=5000, ack=777001 + i)),
                       c, 0.001))
        if flags == "SA":
            p.append(stamp(frame(SCANNER, WEB, TCP(sport=40000, dport=port, flags="R", seq=777001 + i), ttl=63), c,
                           0.001))
    # E2 true positive: SQL injection with data returned
    c.jump(240)
    sqli = "/products.php?id=1%27%20UNION%20SELECT%20username,password_hash%20FROM%20users--%20-"
    rows = b"<table><tr><td>admin</td><td>$2y$10$LABONLYLABONLYLABONLYLu</td></tr></table>"
    p += tcp_session(c, ATTACKER, WEB, 55123, 80, [("c", http_get("www.corp.example.com", sqli,
                                                                  ua="sqlmap/1.8 (https://sqlmap.org)")),
                                                   ("s", http_resp(rows))], ttl_c=49)
    # E3 false positive: catalogue page with "select" in a parameter value
    c.jump(95)
    p += tcp_session(c, "10.0.10.23", WEB, 51077, 80,
                     [("c", http_get("www.corp.example.com", "/catalog?view=select-items&sort=price")),
                      ("s", http_resp(b"<html>catalogue</html>"))])
    # E4 true positive (contained by AV): download of the EICAR test string disguised as an .exe
    c.jump(130)
    p += dns_pair(c, "10.0.10.21", RESOLVER, "files.example.net", FILES, qid=0x2202, sport=51101)
    p += tcp_session(c, "10.0.10.21", FILES, 51102, 80,
                     [("c", http_get("files.example.net", "/dl/invoice-viewer.exe")),
                      ("s", http_resp(EICAR, ctype="application/octet-stream",
                                      extra='Content-Disposition: attachment; filename="invoice-viewer.exe"\r\n'))],
                     ttl_s=50)
    # E5 false negative: command injection, no signature for it
    c.jump(310)
    cmdi = "/tools/ping.php?host=127.0.0.1%3Bcat%20/etc/passwd"
    passwd = b"<pre>PING 127.0.0.1 ...\nroot:x:0:0:root:/root:/bin/bash\nwww-data:x:33:33::/var/www:/usr/sbin/nologin\n</pre>"
    p += tcp_session(c, ATTACKER, WEB, 55190, 80, [("c", http_get("www.corp.example.com", cmdi,
                                                                  ua="curl/8.5.0")), ("s", http_resp(passwd))],
                     ttl_c=49)
    # E6 policy: SSH protocol on TCP 443 to the Internet
    c.jump(200)
    p += tcp_session(c, "10.0.10.31", SSH_EXT, 51333, 443,
                     [("c", b"SSH-2.0-OpenSSH_9.6p1 Ubuntu-3ubuntu13\r\n"), ("s", b"SSH-2.0-OpenSSH_9.2p1\r\n"),
                      ("c", bytes(range(256)) * 2), ("s", bytes(range(255, -1, -1)) * 2)], ttl_s=50)
    # E0 background at the end
    p += dns_pair(c, "10.0.10.23", RESOLVER, "intranet.corp.example.com", "10.0.100.80", qid=0x2203, sport=51401)
    return p


def main() -> None:
    ap = argparse.ArgumentParser(description="Generate the Lab 04-02 sensor PCAP")
    ap.add_argument("-o", "--output", default="sensor.pcap")
    args = ap.parse_args()
    pkts = build()
    wrpcap(args.output, pkts)
    print(f"wrote {len(pkts)} packets to {args.output}")


if __name__ == "__main__":
    main()
