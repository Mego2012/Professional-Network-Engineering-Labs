#!/usr/bin/env python3
"""Generate the Lab 04-09 labelled dataset: 30 minutes of segment 10.0.50.0/24 with ground truth.

Writes into the output directory:
  traffic.pcap     all sessions (sensor inside the edge firewall, before PAT)
  labels.csv       ground truth, one row per session: id,start,src,sport,dst,dport,proto,label,category
                   label = malicious | authorized (benign activity that looks like an attack) | normal
  proxy.log        transparent web proxy in monitor mode (Squid native format + URL category)
  av.log           endpoint antivirus detections
Everything is synthetic; the only "malware" is the EICAR test string. Usage: python3 gen_dataset.py -d data/
"""
from __future__ import annotations

import argparse
import base64
import csv
import pathlib
import random

from labpcap import EICAR, Clock, dns_pair, http_get, http_resp, mac_for, tcp_session
from scapy.all import IP, TCP, Ether, wrpcap

T0 = 1802872800.0  # 2027-02-17 14:00:00 UTC
NET = "10.0.50."
WEB, SCANNER, RESOLVER, GW = "10.0.50.80", "10.0.50.5", "10.0.50.53", "10.0.50.1"
CATEGORY = {"203.0.113.10": "uncategorized", "files.example.net": "file-sharing", "198.51.100.50": "software-updates",
            "news.example.com": "news", "shop.example.com": "shopping", "forum.example.org": "forums",
            "198.51.100.200": "-", "cdn.example.com": "content-delivery"}


class Builder:
    def __init__(self, rng: random.Random) -> None:
        self.rng = rng
        self.pkts: list = []
        self.labels: list = []
        self.proxy: list = []
        self.av: list = []
        self.sport = 40000

    def port(self) -> int:
        self.sport += 1
        return self.sport

    def add(self, pkts, src, sport, dst, dport, proto, label, category):
        self.pkts += pkts
        self.labels.append([f"S{len(self.labels) + 1:03d}", f"{float(pkts[0].time):.3f}", src, sport, dst, dport, proto,
                            label, category])

    def web(self, t, src, host, ip, uri, body, label, category, ua=None, status="200 OK"):
        c = Clock(t)
        sp = self.port()
        req = http_get(host, uri, ua=ua) if ua else http_get(host, uri)
        pk = tcp_session(c, src, ip, sp, 80, [("c", req), ("s", http_resp(body, status=status))],
                         ttl_s=52 if not ip.startswith(NET) else 64)
        self.add(pk, src, sp, ip, 80, "tcp", label, category)
        code = status.split()[0]
        cat = CATEGORY.get(host, CATEGORY.get(ip, "uncategorized"))
        if not ip.startswith(NET):
            self.proxy.append((t, f"{c.t:.3f} {int((c.t - t) * 1000):6d} {src} TCP_MISS/{code} {len(body) + 120} GET "
                                  f"http://{host}{uri} - HIER_DIRECT/{ip} text/html category={cat}"))
        return c.t


def build(rng: random.Random) -> Builder:
    b = Builder(rng)
    # --- normal browsing (normal) incl. URIs that contain SQL words
    intranet = "www.corp.example.com"
    normal_pages = [(intranet, WEB, "/news/union-strike-2027"),
                    ("news.example.com", "198.51.100.80", "/sport/results"),
                    (intranet, WEB, "/shop/select?item=3&colour=red"),
                    (intranet, WEB, "/store/order-history"),
                    ("forum.example.org", "198.51.100.82", "/forum/topics/2027"),
                    ("news.example.com", "198.51.100.80", "/opinion/editorial"),
                    (intranet, WEB, "/hr/forms/holiday-request"),
                    ("shop.example.com", "198.51.100.81", "/shop/select?item=17")]
    for i in range(24):
        host, ip, uri = normal_pages[i % len(normal_pages)]
        src = f"{NET}{30 + i % 6}"
        b.web(T0 + 20 + i * 70 + rng.uniform(0, 20), src, host, ip, uri, b"<html>lab page</html>", "normal", "web")
    # --- normal DNS, including long hex CDN labels (normal)
    for i in range(12):
        c = Clock(T0 + 15 + i * 140)
        name = f"{rng.getrandbits(128):032x}.cdn.example.com" if i % 2 else "www.example.com"
        sp = 53000 + i
        b.add(dns_pair(c, f"{NET}{30 + i % 6}", RESOLVER, name, "198.51.100.120", qid=0x5000 + i, sport=sp),
              f"{NET}{30 + i % 6}", sp, RESOLVER, 53, "udp", "normal", "dns")
    # --- software-update polling every 60 s exactly (normal, but periodic)
    for i in range(25):
        b.web(T0 + 30 + i * 60.0, f"{NET}24", "198.51.100.50", "198.51.100.50", "/v6/check?ver=11.2",
              b"{\"update\":false}", "normal", "update-poll", ua="LabUpdateAgent/11.2")
    # --- one admin SSH session to the web server (normal)
    c = Clock(T0 + 400)
    sp = b.port()
    b.add(tcp_session(c, "10.0.50.10", WEB, sp, 22, [("s", b"SSH-2.0-OpenSSH_9.6\r\n"), ("c", b"SSH-2.0-OpenSSH_9.6\r\n"),
                                                     ("c", bytes(range(200))), ("s", bytes(range(200)))]),
          "10.0.50.10", sp, WEB, 22, "tcp", "normal", "admin-ssh")
    # --- M1 C2 beacon: normal-looking UA, 60 s +/- 10 % (malicious)
    t = T0 + 45
    for i in range(25):
        b.web(t, f"{NET}21", "203.0.113.10", "203.0.113.10", f"/cdn/pixel.gif?u=7f3a{i:02d}", b"GIF89a\x01\x00\x01\x00",
              "malicious", "c2-beacon")
        t += 60 * (1 + rng.uniform(-0.1, 0.1))
    # --- M2 EICAR download (malicious)
    t2 = b.web(T0 + 610, f"{NET}22", "files.example.net", "198.51.100.77", "/tools/setup-helper.com", EICAR,
               "malicious", "malware-download")
    b.av.append(f"{Clock(t2).t + 1:.3f} host=PC-22 user=CORP\\li action=quarantined threat=EICAR-Test-File "
                f"path=C:\\Users\\li\\Downloads\\setup-helper.com")
    # --- M3 SQL injection from outside (malicious) and B1 the authorised scanner (authorized)
    sqli = ["/item?id=1%27%20OR%20%271%27=%271", "/item?id=1%20UNION%20SELECT%20username,password%20FROM%20users--",
            "/item?id=1;DROP%20TABLE%20items--", "/item?id=1%27%20AND%20SLEEP(5)--", "/search?q=%27%20OR%201=1--"]
    for i, uri in enumerate(sqli):
        c = Clock(T0 + 800 + i * 7)
        sp = b.port()
        b.add(tcp_session(c, "198.51.100.200", WEB, sp, 80, [("c", http_get("www.corp.example.com", uri, ua="sqlmap/1.8")),
                                                             ("s", http_resp(b"error", status="500 Internal Server Error"))],
                          ttl_c=49, ttl_s=64), "198.51.100.200", sp, WEB, 80, "tcp", "malicious", "sqli")
    for i, uri in enumerate(sqli[:3]):
        c = Clock(T0 + 1300 + i * 5)
        sp = b.port()
        b.add(tcp_session(c, SCANNER, WEB, sp, 80, [("c", http_get("www.corp.example.com", uri, ua="LabVulnScanner/3.1")),
                                                    ("s", http_resp(b"error", status="500 Internal Server Error"))]),
              SCANNER, sp, WEB, 80, "tcp", "authorized", "vuln-scan-CHG-4410")
    # --- M4 DNS tunnel: base32 labels (malicious)
    data = bytes(rng.randrange(256) for _ in range(400))
    b32 = base64.b32encode(data).decode().rstrip("=").lower()
    for n, off in enumerate(range(0, len(b32), 50)):
        c = Clock(T0 + 1000 + n * 4)
        sp = 54000 + n
        b.add(dns_pair(c, f"{NET}23", RESOLVER, f"{b32[off:off + 50]}.{n}.x.tunnel.example.net", "192.0.2.1",
                       qtype="A", qid=0x6000 + n, sport=sp), f"{NET}23", sp, RESOLVER, 53, "udp", "malicious", "dns-tunnel")
    # --- M5 SSH brute force from outside: 30 short sessions (malicious)
    for i in range(30):
        c = Clock(T0 + 1100 + i * 1.5)
        sp = b.port()
        b.add(tcp_session(c, "198.51.100.201", WEB, sp, 22, [("s", b"SSH-2.0-OpenSSH_9.6\r\n"), ("c", b"SSH-2.0-libssh_0.10\r\n"),
                                                             ("c", bytes(48)), ("s", bytes(16))], ttl_c=50, close="rst"),
              "198.51.100.201", sp, WEB, 22, "tcp", "malicious", "ssh-bruteforce")
    # --- M6 SSH tunnel over TCP 443 outbound (malicious; port-based firewalls allow it)
    c = Clock(T0 + 1200)
    sp = b.port()
    b.add(tcp_session(c, f"{NET}25", "203.0.113.44", sp, 443, [("s", b"SSH-2.0-OpenSSH_8.9\r\n"), ("c", b"SSH-2.0-PuTTY_Release_0.81\r\n"),
                                                               ("c", bytes(range(256)) * 4), ("s", bytes(range(256)) * 2)], ttl_s=48),
          f"{NET}25", sp, "203.0.113.44", 443, "tcp", "malicious", "ssh-over-443")
    # --- M7 large upload over TLS (malicious exfiltration; only volume visible)
    c = Clock(T0 + 1500)
    sp = b.port()
    blob = b"\x17\x03\x03" + bytes(rng.randrange(256) for _ in range(250000))
    b.add(tcp_session(c, f"{NET}21", "203.0.113.30", sp, 443, [("c", b"\x16\x03\x01\x00\x05\x01\x00\x00\x01\x00"),
                                                               ("s", b"\x16\x03\x03\x00\x02\x02\x00"), ("c", blob),
                                                               ("s", b"\x17\x03\x03\x00\x10" + bytes(16))], ttl_s=47),
          f"{NET}21", sp, "203.0.113.30", 443, "tcp", "malicious", "exfil-tls")
    # --- M8 TCP ACK scan from outside: lone ACK segments, hosts answer RST (malicious)
    for i, dst in enumerate([f"{NET}{n}" for n in (21, 22, 23, 24, 25, 30, 31, 32, 33, 80)]):
        c = Clock(T0 + 1600 + i * 0.3)
        sp = 61000 + i
        probe = Ether(src=mac_for(GW), dst=mac_for(dst)) / IP(src="198.51.100.202", dst=dst, ttl=45) / \
            TCP(sport=sp, dport=443, flags="A", seq=0, ack=12345, window=1024)
        reply = Ether(src=mac_for(dst), dst=mac_for(GW)) / IP(src=dst, dst="198.51.100.202", ttl=64) / \
            TCP(sport=443, dport=sp, flags="R", seq=12345, window=0)
        probe.time, reply.time = c.tick(), c.tick(0.0004)
        b.add([probe, reply], "198.51.100.202", sp, dst, 443, "tcp", "malicious", "ack-scan")
    # --- normal HTTPS sessions (normal)
    for i in range(6):
        c = Clock(T0 + 300 + i * 200)
        sp = b.port()
        b.add(tcp_session(c, f"{NET}{30 + i}", "198.51.100.120", sp, 443,
                          [("c", b"\x16\x03\x01\x00\x05\x01\x00\x00\x01\x00"), ("s", b"\x16\x03\x03\x00\x02\x02\x00"),
                           ("c", bytes(600)), ("s", bytes(rng.randrange(256) for _ in range(8000)))], ttl_s=52),
              f"{NET}{30 + i}", sp, "198.51.100.120", 443, "tcp", "normal", "web-tls")
    for p in b.pkts:
        if IP in p:
            if not p[IP].src.startswith(NET):
                p[Ether].src = mac_for(GW)
            if not p[IP].dst.startswith(NET):
                p[Ether].dst = mac_for(GW)
    b.pkts.sort(key=lambda p: float(p.time))
    b.proxy.sort()
    return b


def main() -> None:
    ap = argparse.ArgumentParser(description="Generate the Lab 04-09 labelled dataset")
    ap.add_argument("-d", "--dir", default="data")
    args = ap.parse_args()
    b = build(random.Random(409))  # noqa: S311 - reproducible synthetic data
    out = pathlib.Path(args.dir)
    out.mkdir(parents=True, exist_ok=True)
    wrpcap(str(out / "traffic.pcap"), b.pkts)
    with (out / "labels.csv").open("w", newline="") as fh:
        w = csv.writer(fh)
        w.writerow(["id", "start", "src", "sport", "dst", "dport", "proto", "label", "category"])
        w.writerows(b.labels)
    (out / "proxy.log").write_text("\n".join(line for _, line in b.proxy) + "\n")
    (out / "av.log").write_text("\n".join(b.av) + "\n")
    counts = {k: sum(1 for r in b.labels if r[7] == k) for k in ("malicious", "authorized", "normal")}
    print(f"traffic.pcap {len(b.pkts)} frames, {len(b.labels)} sessions {counts}, proxy.log {len(b.proxy)} lines")


if __name__ == "__main__":
    main()
