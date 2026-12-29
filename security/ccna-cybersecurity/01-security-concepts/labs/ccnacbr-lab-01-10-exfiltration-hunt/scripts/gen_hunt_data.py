#!/usr/bin/env python3
"""Generate the synthetic evidence set for lab ccnacbr-lab-01-10 (deterministic, seed 1017).

Writes to data/generated/: dhcp.csv, auth.csv, dns.csv (internal resolver, UTC), proxy.csv (explicit proxy,
LOCAL time UTC+3 without offset - like many appliances), nat.csv (edge firewall, UTC).
All addresses are RFC 1918 / RFC 5737; all names are under example.com/.net/.org. No real data.
"""
from __future__ import annotations

import base64
import csv
import random
from datetime import datetime, timedelta, timezone
from pathlib import Path

SEED = 1017
DAY = datetime(2026, 11, 17, 8, 0, 0, tzinfo=timezone.utc)
END = DAY + timedelta(hours=6)
PROXY = "10.0.100.8"
RESOLVER = "10.0.100.53"
NAT_POOL = ["203.0.113.5", "203.0.113.6"]
LOCAL = timezone(timedelta(hours=3))
OUT = Path(__file__).resolve().parent.parent / "data" / "generated"

SITES = [("www.example.com", "business"), ("intranet-sso.example.com", "business"), ("crm.example.net", "business"),
         ("news.example.org", "news"), ("cdn.example.net", "cdn"), ("mail.example.com", "webmail"),
         ("updates.example.com", "software-update"), ("video.example.org", "streaming"),
         ("docs.example.com", "business"), ("weather.example.org", "news")]
SITE_IP = {h: f"198.51.100.{10 + i}" for i, (h, _) in enumerate(SITES)}
SITE_IP.update({"files.share-drop.example.org": "198.51.100.200", "artifacts.example.com": "198.51.100.150"})


def iso(t: datetime) -> str:
    return t.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def local(t: datetime) -> str:
    return t.astimezone(LOCAL).strftime("%Y-%m-%d %H:%M:%S")


def main() -> None:
    rnd = random.Random(SEED)  # noqa: S311 - reproducible synthetic data
    OUT.mkdir(parents=True, exist_ok=True)
    hosts = [(f"PC-{i:02d}", f"10.0.10.{20 + i}", f"user{i:02d}") for i in range(1, 31)]
    dhcp, auth, dns, proxy, nat = [], [], [], [], []

    # DHCP and logons: ordinary hosts get one lease at start of day
    for name, ip, user in hosts:
        t = DAY + timedelta(seconds=rnd.randint(0, 1800))
        dhcp.append([iso(t), "DHCPACK", ip, f"02:00:00:00:10:{int(ip.split('.')[-1]):02x}", name])
        auth.append([iso(t + timedelta(seconds=40)), name, user, "interactive", "success"])
    # Planted lease history for 10.0.10.57
    for ts, act, mac, hn in [("08:05:12", "DHCPACK", "02:00:00:00:20:02", "HR-PC02"),
                             ("10:58:40", "DHCPRELEASE", "02:00:00:00:20:02", "HR-PC02"),
                             ("11:02:03", "DHCPACK", "02:00:00:00:30:09", "FIN-PC09"),
                             ("12:51:30", "DHCPRELEASE", "02:00:00:00:30:09", "FIN-PC09"),
                             ("13:05:44", "DHCPACK", "02:00:00:00:40:01", "KIOSK-01")]:
        dhcp.append([f"2026-11-17T{ts}Z", act, "10.0.10.57", mac, hn])
    auth += [["2026-11-17T08:06:02Z", "HR-PC02", "hr.user02", "interactive", "success"],
             ["2026-11-17T11:03:15Z", "FIN-PC09", "fin.user09", "interactive", "success"],
             ["2026-11-17T11:05:51Z", "FIN-PC09", "fin.user09", "runas-admin", "failure"],
             ["2026-11-17T11:06:20Z", "FIN-PC09", "fin.user09", "runas-admin", "failure"],
             ["2026-11-17T13:06:30Z", "KIOSK-01", "kiosk", "autologon", "success"]]
    hosts.append(("FIN-PC09", "10.0.10.57", "fin.user09"))

    src_port = 40000
    def egress(t: datetime, inside: str, dst: str, dport: int, out_b: int, in_b: int, proto: str = "tcp") -> None:
        nonlocal src_port
        src_port += rnd.randint(1, 7)
        nat.append([iso(t), proto, inside, rnd.randint(32768, 60999), rnd.choice(NAT_POOL), src_port, dst, dport, out_b, in_b])

    # Normal browsing through the proxy (+ its DNS and NAT side effects)
    t = DAY
    while t < END:
        t += timedelta(seconds=rnd.expovariate(1 / 4))
        name, ip, user = rnd.choice(hosts[:-1])
        host, cat = rnd.choice(SITES)
        out_b, in_b = rnd.randint(800, 9000), rnd.randint(5000, 900000)
        dns.append([iso(t - timedelta(seconds=1)), ip, host, "A", "NOERROR", SITE_IP[host]])
        proxy.append([local(t), ip, user, "CONNECT", f"{host}:443", 200, out_b, in_b, cat, "allowed"])
        egress(t, PROXY, SITE_IP[host], 443, out_b + 600, in_b + 600)
    # Approved bulk upload by the build server (allow-listed)
    for k in range(3):
        tt = DAY + timedelta(hours=2 + 2 * k, seconds=17)
        proxy.append([local(tt), "10.0.100.30", "svc-build", "CONNECT", "artifacts.example.com:443", 200,
                      120_000_000 + k * 1_234_567, 48_000, "software-dev", "allowed"])
        egress(tt, PROXY, SITE_IP["artifacts.example.com"], 443, 120_000_600 + k * 1_234_567, 48_600)
    # Policy gap: PC-14 uses DNS-over-HTTPS directly (not via the proxy) - visibility challenge
    t = DAY + timedelta(minutes=3)
    while t < END:
        egress(t, "10.0.10.34", "198.51.100.53", 443, rnd.randint(300, 900), rnd.randint(500, 1400))
        t += timedelta(seconds=rnd.randint(20, 240))

    # Planted: DNS tunnelling from FIN-PC09 (10.0.10.57) 11:10-11:40
    t = datetime(2026, 11, 17, 11, 10, 4, tzinfo=timezone.utc)
    seq = 0
    while t < datetime(2026, 11, 17, 11, 40, 0, tzinfo=timezone.utc):
        chunk = base64.b32encode(rnd.randbytes(35)).decode().rstrip("=").lower()
        dns.append([iso(t), "10.0.10.57", f"{chunk}.{seq:04x}.t.cdn-metrics.example.net", "TXT", "NOERROR", "ack"])
        if seq % 25 == 0:
            egress(t, RESOLVER, "192.0.2.53", 53, 140, 220, "udp")
        seq += 1
        t += timedelta(seconds=rnd.choice([1, 2, 2, 3]))
    # Planted: HTTPS upload via the proxy at 11:42:07 UTC (proxy logs 14:42:07 local)
    up = datetime(2026, 11, 17, 11, 42, 7, tzinfo=timezone.utc)
    dns.append([iso(up - timedelta(seconds=2)), "10.0.10.57", "files.share-drop.example.org", "A", "NOERROR",
                SITE_IP["files.share-drop.example.org"]])
    proxy.append([local(up), "10.0.10.57", "-", "CONNECT", "files.share-drop.example.org:443", 200, 48_211_744, 9_120,
                  "file-sharing", "allowed"])
    nat.append([iso(up), "tcp", PROXY, 51234, "203.0.113.5", 40112, SITE_IP["files.share-drop.example.org"], 443,
                48_212_344, 9_720])
    # Same-second decoy egress from the proxy on the same public address (PAT: only the port tells them apart)
    nat.append([iso(up), "tcp", PROXY, 51240, "203.0.113.5", 40113, SITE_IP["news.example.org"], 443, 1_400, 52_000])
    # FIN-PC09 also hits the C2 domain over the proxy once (TI match)
    proxy.append([local(datetime(2026, 11, 17, 11, 8, 30, tzinfo=timezone.utc)), "10.0.10.57", "-", "CONNECT",
                  "cdn-metrics.example.net:443", 200, 1_032, 4_410, "uncategorized", "allowed"])

    def write(name: str, header: list[str], rows: list[list]) -> None:
        rows.sort(key=lambda r: r[0])
        with open(OUT / name, "w", newline="", encoding="utf-8") as fh:
            w = csv.writer(fh, lineterminator="\n")
            w.writerow(header)
            w.writerows(rows)
        print(f"{name:10} {len(rows):6} rows")

    write("dhcp.csv", ["ts_utc", "event", "ip", "mac", "hostname"], dhcp)
    write("auth.csv", ["ts_utc", "host", "user", "logon_type", "result"], auth)
    write("dns.csv", ["ts_utc", "client_ip", "query", "qtype", "rcode", "answer"], dns)
    write("proxy.csv", ["ts_local", "client_ip", "user", "method", "host_port", "status", "bytes_out", "bytes_in",
                        "category", "action"], proxy)
    write("nat.csv", ["ts_utc", "proto", "inside_ip", "inside_port", "outside_ip", "outside_port", "dst_ip", "dst_port",
                      "bytes_out", "bytes_in"], nat)


if __name__ == "__main__":
    main()
