#!/usr/bin/env python3
"""Generate the Lab 04-05 case: a user-VLAN PCAP plus the matching proxy, firewall, AV and Sysmon logs.

Everything is produced from one event model, so times, addresses and ports agree across sources exactly as they
would in a real SOC (including the usual traps: the proxy hides users behind its own address, and the firewall logs
in local time CET = UTC+1 without a year).

Usage: python3 gen_case.py -d case/          -> case/user-vlan.pcap, proxy-access.log, fw1-kern.log,
                                                  endpoint-av.log, sysmon.jsonl
Requires scapy. All content is synthetic; the only "malware" is the EICAR test string.
"""
from __future__ import annotations

import argparse
import json
import pathlib
import random
import time

from labpcap import EICAR, Clock, dns_pair, frame, http_get, http_post, http_resp, stamp, tcp_session
from scapy.all import TCP, wrpcap

T0 = 1800525600.0  # 2027-01-21 10:00:00 UTC (a Thursday)
PROXY, DNS_SRV = "10.0.100.31", "10.0.100.53"
PC = {"PC-15": "10.0.20.15", "PC-22": "10.0.20.22", "PC-30": "10.0.20.30", "PC-40": "10.0.20.40",
      "PC-50": "10.0.20.50"}
SERVERS = {"intranet.corp.example.com": "10.0.100.80", "docs.corp.example.com": "10.0.100.81",
           "c0rp-example.example": "203.0.113.25", "files.example.net": "198.51.100.77",
           "cdn-sync.example.org": "198.51.100.120"}
UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36"
UA_OLD = "Mozilla/4.0 (compatible; MSIE 6.0; Windows NT 5.1)"


class Case:
    def __init__(self) -> None:
        self.c = Clock(T0)
        self.pkts: list = []
        self.proxy: list[str] = []
        self.fw: list[str] = []
        self.av: list[str] = []
        self.sysmon: list[dict] = []
        self.sport = 50100
        self.rng = random.Random(21)  # noqa: S311 - deterministic test data

    def at(self, hhmmss: str) -> None:
        h, m, s = (int(x) for x in hhmmss.split(":"))
        self.c.t = T0 + (h - 10) * 3600 + m * 60 + s

    def utc(self, t: float | None = None) -> str:
        t = self.c.t if t is None else t
        return time.strftime("%Y-%m-%d %H:%M:%S", time.gmtime(t)) + f".{int((t % 1) * 1000):03d}"

    def fw_log(self, action: str, src: str, dst: str, spt: int, dpt: int, flags: str = "SYN") -> None:
        local = time.strftime("%b %d %H:%M:%S", time.gmtime(self.c.t + 3600))  # CET, no year, no zone
        iface = "eth2" if src == PROXY else "eth1"
        self.fw.append(f"{local} fw1 kernel: FW1-{action} IN={iface} OUT=eth0 SRC={src} DST={dst} LEN=60 TOS=0x00 "
                       f"PREC=0x00 TTL=127 ID={self.rng.randrange(65535)} DF PROTO=TCP SPT={spt} DPT={dpt} "
                       f"WINDOW=64240 RES=0x00 {flags} URGP=0")

    def via_proxy(self, pc: str, method: str, host: str, path: str, resp_body: bytes, ctype: str = "text/html",
                  status: str = "200 OK", req_body: bytes = b"", ua: str = UA, log_status: str = "TCP_MISS") -> None:
        """Client -> explicit proxy (captured on the user VLAN) + proxy access.log + firewall NEW-connection log.

        Squid writes the access.log line when the transaction completes, so its timestamp is the end time."""
        self.sport += 1
        url = f"http://{host}{path}"
        req = http_get(host, url, ua=ua) if method == "GET" else http_post(host, url, req_body,
                                                                             ctype="application/x-www-form-urlencoded",
                                                                             ua=ua)
        start = self.c.t
        self.pkts += tcp_session(self.c, PC[pc], PROXY, self.sport, 3128,
                                 [("c", req), ("s", http_resp(resp_body, ctype=ctype, status=status))], ttl_s=64)
        elapsed = int((self.c.t - start) * 1000)
        size = len(resp_body) + 180
        hier = f"HIER_DIRECT/{SERVERS[host]}"
        self.proxy.append(f"{self.c.t:.3f} {elapsed:6d} {PC[pc]} {log_status}/{status[:3]} {size} {method} {url} - "
                          f"{hier} {ctype}")
        if not host.endswith("corp.example.com"):
            self.fw_log("ACCEPT-NEW", PROXY, SERVERS[host], 33000 + self.sport % 1000, 80)

    def sm(self, event_id: int, host: str, **fields) -> None:
        self.sysmon.append({"EventID": event_id, "UtcTime": self.utc(), "Computer": f"{host}.corp.example.com",
                            **fields})


def build() -> Case:
    k = Case()
    # 10:00 background (true negatives)
    k.at("10:00:00")
    for pc in ("PC-15", "PC-30"):
        k.pkts += dns_pair(k.c, PC[pc], DNS_SRV, "intranet.corp.example.com", SERVERS["intranet.corp.example.com"],
                           qid=0x1100 + len(k.pkts), sport=53100 + len(k.pkts))
        k.via_proxy(pc, "GET", "intranet.corp.example.com", "/", b"<html>intranet</html>")
    # 10:02 phishing: look-alike domain, login page, credentials posted
    k.at("10:02:10")
    k.pkts += dns_pair(k.c, PC["PC-15"], DNS_SRV, "c0rp-example.example", SERVERS["c0rp-example.example"],
                       qid=0x1201, sport=53201)
    k.via_proxy("PC-15", "GET", "c0rp-example.example", "/login", b"<form method=post>Corp Example SSO</form>")
    k.at("10:02:40")
    k.via_proxy("PC-15", "POST", "c0rp-example.example", "/login", b"", status="302 Found",
                req_body=b"username=nora&password=CHANGE_ME_LAB_ONLY")
    # 10:03 authorised AV test (CHG-2077) on PC-22
    k.at("10:03:30")
    k.via_proxy("PC-22", "GET", "files.example.net", "/test/eicar.com", EICAR, ctype="application/octet-stream")
    k.at("10:03:31")
    k.av.append(f"{k.utc()[:19].replace(' ', 'T')}Z PC-22.corp.example.com AV: threat=Lab.Test.EICAR "
                'file="C:\\Users\\ahmed\\Downloads\\eicar.com" sha256=275a021bbfb6489e54d471899f7db9d1663fc695ec2fe2a2c4538aabf651fd0f '
                "user=CORP\\ahmed action=quarantined engine=lab-av-1.0")
    # 10:04 PC-30 opens a CMDB report (rule 9005004 is too loose)
    k.at("10:04:00")
    k.via_proxy("PC-30", "GET", "docs.corp.example.com", "/docs/cmdb-report.pdf", b"%PDF-1.7 lab sample",
                ctype="application/pdf")
    # 10:04:50 PC-40 infection chain (host telemetry) and a direct connection attempt blocked by FW1
    k.at("10:04:50")
    rundll = "C:\\Windows\\System32\\rundll32.exe"
    k.sm(1, "PC-40", Image=rundll, CommandLine=f"{rundll} C:\\ProgramData\\sync\\sync.dll,DllRegisterServer",
         ParentImage="C:\\Program Files\\Microsoft Office\\root\\Office16\\WINWORD.EXE", User="CORP\\kim",
         Hashes="SHA256=" + "9f" * 32)
    k.at("10:04:51")
    k.sm(7, "PC-40", Image=rundll, ImageLoaded="C:\\ProgramData\\sync\\sync.dll", Signed="false",
         Hashes="SHA256=4b1d0c0ffee4b1d0c0ffee4b1d0c0ffee4b1d0c0ffee4b1d0c0ffee4b1d0c0ff")
    k.at("10:04:52")
    k.sm(13, "PC-40", EventType="SetValue", Image=rundll,
         TargetObject="HKU\\S-1-5-21-1111111111-2222222222-3333333333-1107\\Software\\Microsoft\\Windows\\CurrentVersion\\Run\\SyncHelper",
         Details=f"{rundll} C:\\ProgramData\\sync\\sync.dll,DllRegisterServer")
    k.at("10:04:58")
    k.pkts.append(stamp(frame(PC["PC-40"], SERVERS["cdn-sync.example.org"], TCP(sport=50211, dport=443, flags="S", seq=1)), k.c))
    k.fw_log("DROP", PC["PC-40"], SERVERS["cdn-sync.example.org"], 50211, 443)
    # 10:05-10:11 beacons every 60 s through the proxy with an outdated User-Agent
    for i in range(7):
        k.at(f"10:{5 + i:02d}:00")
        if i == 0:
            k.sm(3, "PC-40", Image=rundll, Protocol="tcp", SourceIp=PC["PC-40"], DestinationIp=PROXY,
                 DestinationPort=3128, User="CORP\\kim")
        k.via_proxy("PC-40", "GET", "cdn-sync.example.org", f"/api/v1/ping?id=4f2a&n={i}", b"{\"cmd\":\"sleep\"}",
                    ctype="application/json", ua=UA_OLD)
    # 10:07:40 credential-access attempt on PC-40 (API-call artefact)
    k.at("10:07:40")
    k.sm(10, "PC-40", SourceImage=rundll, TargetImage="C:\\Windows\\system32\\lsass.exe", GrantedAccess="0x1010",
         CallTrace="C:\\Windows\\SYSTEM32\\ntdll.dll+9d4c4|C:\\Windows\\System32\\KERNELBASE.dll+2c13e|"
                   "C:\\ProgramData\\sync\\sync.dll+1a2b")
    # 10:08:20 staging and upload (no rule covers it)
    k.at("10:08:20")
    k.sm(11, "PC-40", Image=rundll, TargetFilename="C:\\ProgramData\\sync\\stage.7z")
    k.at("10:08:30")
    blob = b"7z\xbc\xaf\x27\x1c" + bytes(k.rng.getrandbits(8) for _ in range(60000))
    k.via_proxy("PC-40", "POST", "cdn-sync.example.org", "/api/v1/upload", b"{\"ok\":1}", ctype="application/json",
                req_body=blob)
    # 10:09 BitTorrent from PC-50 (application control), allowed by the port-based firewall
    k.at("10:09:00")
    hs = b"\x13BitTorrent protocol" + bytes(8) + bytes(range(20)) + b"-LB0001-" + bytes(12)
    k.pkts += tcp_session(k.c, PC["PC-50"], "203.0.113.80", 51800, 6881, [("c", hs), ("s", hs)], ttl_s=50)
    k.fw_log("ACCEPT-NEW", PC["PC-50"], "203.0.113.80", 51800, 6881)
    # 10:12 background
    k.at("10:12:00")
    k.via_proxy("PC-15", "GET", "intranet.corp.example.com", "/news", b"<html>news</html>")
    return k


def main() -> None:
    ap = argparse.ArgumentParser(description="Generate the Lab 04-05 case (PCAP + logs)")
    ap.add_argument("-d", "--dir", default="case")
    args = ap.parse_args()
    out = pathlib.Path(args.dir)
    out.mkdir(parents=True, exist_ok=True)
    k = build()
    k.pkts.sort(key=lambda p: p.time)
    wrpcap(str(out / "user-vlan.pcap"), k.pkts)
    (out / "proxy-access.log").write_text("\n".join(k.proxy) + "\n")
    (out / "fw1-kern.log").write_text("\n".join(k.fw) + "\n")
    (out / "endpoint-av.log").write_text("\n".join(k.av) + "\n")
    (out / "sysmon.jsonl").write_text("\n".join(json.dumps(e) for e in sorted(k.sysmon, key=lambda e: e["UtcTime"]))
                                      + "\n")
    print(f"wrote {len(k.pkts)} packets, {len(k.proxy)} proxy, {len(k.fw)} firewall, {len(k.av)} AV and "
          f"{len(k.sysmon)} Sysmon lines to {out}/")


if __name__ == "__main__":
    main()
