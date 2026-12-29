#!/usr/bin/env python3
"""Generate synthetic evidence for lab 02-03 (no packets are sent anywhere).

Writes into the output directory:
  access.log   Apache combined log of a DVWA-style web app: normal browsing, SQL injection,
               command injection, reflected XSS and a path traversal attempt
  flows.csv    flow records: normal traffic, a single-source SYN flood and a many-source (DDoS-like) SYN flood
  arp.pcap     ARP traffic in which a second MAC address claims the gateway IP (ARP spoofing / MITM)

Usage: python3 gen_attack_data.py OUTDIR
Requires: pip install scapy (only for arp.pcap)
"""
from __future__ import annotations

import csv
import random
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path
from urllib.parse import quote

T0 = datetime(2026, 12, 2, 14, 0, 0, tzinfo=timezone.utc)
ATTACKER, USER, WEB = "10.20.10.66", "10.20.10.21", "10.20.100.20"


def access_log(path: Path) -> None:
    reqs = [
        (USER, "GET", "/dvwa/login.php", 200, "Mozilla/5.0 (Windows NT 10.0; Win64; x64) LabBrowser/1.0"),
        (USER, "POST", "/dvwa/login.php", 302, "Mozilla/5.0 (Windows NT 10.0; Win64; x64) LabBrowser/1.0"),
        (USER, "GET", "/dvwa/vulnerabilities/sqli/?id=3&Submit=Submit", 200, "Mozilla/5.0 (Windows NT 10.0; Win64; x64) LabBrowser/1.0"),
        (ATTACKER, "GET", "/dvwa/vulnerabilities/sqli/?id=" + quote("1' OR '1'='1") + "&Submit=Submit", 200, "sqlmap/1.8 (lab)"),
        (ATTACKER, "GET", "/dvwa/vulnerabilities/sqli/?id=" + quote("1' UNION SELECT user,password FROM users-- -") + "&Submit=Submit",  # noqa: S608 - log text
         200, "sqlmap/1.8 (lab)"),
        (ATTACKER, "GET", "/dvwa/vulnerabilities/sqli/?id=" + quote("1' AND SLEEP(5)-- -") + "&Submit=Submit", 200, "sqlmap/1.8 (lab)"),
        (ATTACKER, "POST", "/dvwa/vulnerabilities/exec/?ip=" + quote("127.0.0.1; cat /etc/passwd"), 200, "curl/8.5.0"),
        (ATTACKER, "POST", "/dvwa/vulnerabilities/exec/?ip=" + quote("127.0.0.1 && id"), 200, "curl/8.5.0"),
        (ATTACKER, "GET", "/dvwa/vulnerabilities/xss_r/?name=" + quote("<script>alert(document.cookie)</script>"), 200, "curl/8.5.0"),
        (ATTACKER, "GET", "/dvwa/vulnerabilities/xss_r/?name=" + quote("<img src=x onerror=alert(1)>"), 200, "curl/8.5.0"),
        (ATTACKER, "GET", "/dvwa/vulnerabilities/fi/?page=" + quote("../../../../etc/passwd"), 200, "curl/8.5.0"),
        (USER, "GET", "/dvwa/index.php", 200, "Mozilla/5.0 (Windows NT 10.0; Win64; x64) LabBrowser/1.0"),
    ]
    with path.open("w", encoding="utf-8") as f:
        for i, (ip, method, url, status, ua) in enumerate(reqs):
            t = (T0 + timedelta(seconds=7 * i)).strftime("%d/%b/%Y:%H:%M:%S +0000")
            f.write(f'{ip} - - [{t}] "{method} {url} HTTP/1.1" {status} {900 + 37 * i} "-" "{ua}"\n')


def flows(path: Path) -> None:
    rnd = random.Random(7)  # noqa: S311 - deterministic synthetic data, not cryptography
    rows = []
    for i in range(30):  # normal clients: complete handshakes, several packets each
        rows.append([(T0 + timedelta(seconds=i)).isoformat(), f"10.20.10.{20 + i % 10}", rnd.randint(49152, 60000), WEB, 443,
                     "TCP", "SAPF", rnd.randint(8, 40), rnd.randint(2000, 60000)])
    for i in range(400):  # single-source SYN flood: SYN only, one packet per flow, random source ports
        rows.append([(T0 + timedelta(seconds=60, milliseconds=5 * i)).isoformat(), ATTACKER, rnd.randint(1024, 65535), WEB, 80,
                     "TCP", "S", 1, 40])
    for i in range(600):  # DDoS-like: many sources, SYN only
        rows.append([(T0 + timedelta(seconds=120, milliseconds=3 * i)).isoformat(), f"198.51.100.{rnd.randint(1, 254)}",
                     rnd.randint(1024, 65535), WEB, 80, "TCP", "S", 1, 40])
    with path.open("w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["start", "src", "sport", "dst", "dport", "proto", "flags", "packets", "bytes"])
        w.writerows(rows)


def arp_pcap(path: Path) -> None:
    from scapy.all import ARP, Ether, wrpcap
    gw_ip, gw_mac, atk_mac, vic_ip, vic_mac = "10.20.10.1", "02:00:00:00:00:01", "02:00:00:00:00:66", "10.20.10.21", "02:00:00:00:00:21"
    pkts = [Ether(src=vic_mac, dst="ff:ff:ff:ff:ff:ff") / ARP(op=1, hwsrc=vic_mac, psrc=vic_ip, pdst=gw_ip),
            Ether(src=gw_mac, dst=vic_mac) / ARP(op=2, hwsrc=gw_mac, psrc=gw_ip, hwdst=vic_mac, pdst=vic_ip)]
    for _ in range(5):  # unsolicited (gratuitous-style) replies from the attacker claiming the gateway IP
        pkts.append(Ether(src=atk_mac, dst=vic_mac) / ARP(op=2, hwsrc=atk_mac, psrc=gw_ip, hwdst=vic_mac, pdst=vic_ip))
        pkts.append(Ether(src=atk_mac, dst=gw_mac) / ARP(op=2, hwsrc=atk_mac, psrc=vic_ip, hwdst=gw_mac, pdst=gw_ip))
    for i, p in enumerate(pkts):
        p.time = T0.timestamp() + 300 + i * 2
    wrpcap(str(path), pkts)


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    access_log(out / "access.log")
    flows(out / "flows.csv")
    arp_pcap(out / "arp.pcap")
    print(f"wrote access.log, flows.csv and arp.pcap to {out}")


if __name__ == "__main__":
    main()
