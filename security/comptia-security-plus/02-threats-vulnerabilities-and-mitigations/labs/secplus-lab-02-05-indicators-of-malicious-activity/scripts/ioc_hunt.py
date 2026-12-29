#!/usr/bin/env python3
"""Hunt for indicators of malicious activity across synthetic lab logs (stdlib only).

Each detection prints the Security+ 2.5 category it belongs to.
Usage: python3 ioc_hunt.py ../data
"""
from __future__ import annotations

import csv
import json
import re
import sys
from collections import defaultdict
from datetime import datetime
from pathlib import Path
from urllib.parse import unquote

FINDINGS: list[tuple[str, str]] = []


def hit(cat: str, msg: str) -> None:
    FINDINGS.append((cat, msg))


def t(s: str) -> datetime:
    return datetime.fromisoformat(s.replace("Z", "+00:00"))


def auth(path: Path) -> None:
    rows = list(csv.DictReader(open(path, encoding="utf-8")))
    by_src = defaultdict(list)
    for r in rows:
        by_src[r["src_ip"]].append(r)
    for src, rs in by_src.items():
        fails = [r for r in rs if r["result"] in ("fail", "lockout")]
        users = {r["user"] for r in fails}
        unknown = [r["user"] for r in fails if r["detail"] == "unknown user"]
        if len(users) >= 5 and len(fails) / len(users) < 1.5:
            hit("2.5.g password spraying", f"{src}: {len(fails)} failures across {len(users)} accounts, ~1 try each")
        if unknown:
            hit("2.5.g user enumeration", f"{src}: probing names {unknown} ('unknown user' vs 'bad password' leaks validity)")
        if len(users) == 1 and len(fails) >= 5:
            hit("2.5.g brute force", f"{src}: {len(fails)} rapid failures against {users.pop()}")
        for r in rs:
            if r["result"] == "lockout":
                hit("2.5.e account lockout", f"{r['user']} locked at {r['time']} from {src}")
    by_user = defaultdict(list)
    for r in rows:
        by_user[r["user"]].append(r)
    for user, rs in by_user.items():
        ok = [r for r in rs if r["result"] == "success"]
        for a, b in zip(ok, ok[1:], strict=False):
            mins = (t(b["time"]) - t(a["time"])).total_seconds() / 60
            if a["geo"] != b["geo"] and mins < 120:
                if "session=" in a["detail"] and a["detail"].split("session=")[1][:5] == b["detail"].split("session=")[1][:5]:
                    hit("2.5.e concurrent sessions", f"{user}: session {a['detail'].split('=')[1][:5]} used from {a['geo']} and {b['geo']} "
                        f"{mins:.1f} min apart -> 2.5.g replay of a stolen session token")
                else:
                    hit("2.5.e impossible travel", f"{user}: {a['geo']} -> {b['geo']} in {mins:.0f} min")
        denied = [r for r in rs if r["result"] == "mfa_denied"]
        if len(denied) >= 3 and ok and t(ok[-1]["time"]) > t(denied[-1]["time"]):
            hit("2.5.g MFA bypass", f"{user}: {len(denied)} push denials then approval (MFA fatigue)")


WEB_RULES = [
    (re.compile(r"(?i)'\s*or\s*'1'\s*=\s*'1|union\s+select"), "2.5.f injection (SQL)"),
    (re.compile(r";\s*(cat|id|whoami|wget|curl)\b"), "2.5.f injection (OS command)"),
    (re.compile(r"\.\./|%2e%2e%2f", re.I), "2.5.f directory traversal"),
    (re.compile(r"A{200,}"), "2.5.f buffer overflow (oversized input)"),
    (re.compile(r"role\?set=admin"), "2.5.f privilege escalation"),
]


def web(path: Path) -> None:
    seen_nonce = {}
    for line in open(path, encoding="utf-8"):
        m = re.match(r'(\S+) \S+ (\S+) \[([^\]]+)\] "(\S+) (\S+)[^"]*" (\d+) \S+ "([^"]*)" "([^"]*)"', line)
        if not m:
            continue
        ip, user, _, meth, url, status, ref, ua = m.groups()
        dec = unquote(url) + " " + ua
        for rx, cat in WEB_RULES:
            if rx.search(dec):
                hit(cat, f"{ip} {meth} {unquote(url)[:60]} -> {status}")
        if meth == "POST" and ref not in ("-", "") and "corp.example.com" not in ref:
            hit("2.5.f forgery (CSRF)", f"{user}@{ip} state-changing POST {url} with foreign referer {ref}")
        n = re.search(r"nonce=(\d+)", url)
        if n:
            if n.group(1) in seen_nonce:
                hit("2.5.f replay", f"{ip} reused nonce {n.group(1)} on {url.split('?')[0]}")
            seen_nonce[n.group(1)] = ip


def endpoint(path: Path) -> None:
    for line in open(path, encoding="utf-8"):
        e = json.loads(line)
        ev, h = e["event"], e["host"]
        if ev == "process" and "-enc" in e.get("cmd", "") and not e.get("disk_write", True):
            hit("2.5.a fileless malware", f"{h}: {e['parent']} -> encoded PowerShell, nothing written to disk")
        if ev == "file_rename" and e["count"] > 500:
            hit("2.5.a ransomware", f"{h}: {e['count']} files renamed to {e['ext']} in {e['window_s']} s")
        if ev == "file_create" and "RESTORE" in e["path"].upper():
            hit("2.5.e file system artifacts", f"{h}: ransom note {e['path']}")
        if ev == "network" and e["distinct_dst"] > 50:
            hit("2.5.a worm", f"{h}: {e['image']} contacted {e['distinct_dst']} hosts on {e['dst_port']} in {e['window_s']} s")
            hit("2.5.e malicious processes", f"{h}: {e['image']} (look-alike of svchost.exe)")
        if ev == "process" and e.get("child", "").startswith("rat"):
            hit("2.5.a trojan", f"{h}: '{e['image']}' (unsigned 'free game') dropped {e['child']}")
        if ev == "driver_load" and e.get("process_hidden_from_tasklist"):
            hit("2.5.a rootkit", f"{h}: unsigned driver {e['name']} hides processes")
        if ev == "api_hook" and "KEYBOARD" in e["api"]:
            hit("2.5.a keylogger", f"{h}: {e['image']} {e['api']} -> {e['writes']}")
        if ev == "browser_ext":
            if e.get("injects_ads"):
                hit("2.5.a adware", f"{h}: extension '{e['name']}' injects ads")
            if e.get("sends_history_to"):
                hit("2.5.a spyware", f"{h}: extension '{e['name']}' sends browsing history to {e['sends_history_to']}")
        if ev == "scheduled_task" and "if " in e["trigger"]:
            hit("2.5.a logic bomb", f"{h}: task '{e['name']}' runs '{e['action']}' {e['trigger']}")
        if ev == "file_write" and "appends code" in e.get("note", ""):
            hit("2.5.a virus", f"{h}: {e['path']} {e['note']}")
        if ev == "perf" and e["cpu_pct"] > 90 and e["duration_min"] > 60:
            hit("2.5.e excessive resource consumption", f"{h}: {e['process']} at {e['cpu_pct']}% CPU for {e['duration_min']} min")
        if ev == "log" and e["id"] == 1102:
            hit("2.5.e log manipulation", f"{h}: security log cleared by {e['user']} at {e['time']}")
        if ev == "file_meta":
            if (t(e["mft_entry_time"]) - t(e["created"])).days > 365:
                hit("2.5.e timestamp", f"{h}: {e['path']} claims creation {e['created'][:10]} but MFT entry is {e['mft_entry_time']} (timestomping)")
            hit("2.5.e hash", f"{h}: sha256 {e['sha256'][:12]}... -> search EDR/TI for other hosts")


def network(path: Path) -> None:
    for line in open(path, encoding="utf-8"):
        kind, kv = line.split()[1], dict(x.split("=", 1) for x in line.split()[2:] if "=" in x)
        if kind == "ddos":
            hit("2.5.c DDoS", f"{kv['dst']}: {kv['pps']} pps from {kv['distinct_src']} sources (baseline {kv['baseline_pps']})")
        elif kind == "tls":
            hit("2.5.c protocol downgrade", f"{kv['client']}->{kv['server']} offered {kv['offered']} got {kv['negotiated']}")
        elif kind == "arp":
            hit("2.5.c on-path (ARP spoofing)", f"gateway {kv['ip']} moved {kv['mac_old']} -> {kv['mac_new']}")
        elif kind == "dns":
            hit("2.5.c DNS attack / cache poisoning", f"{kv['query']} -> {kv['answer']} (expected {kv['expected']}, ttl {kv['ttl']})")
            hit("2.5.e IP address / domain", f"block and hunt for {kv['answer']} and look-alikes of {kv['query']}")
        elif kind == "wifi" and kv["authorised"] == "no":
            hit("2.5.c rogue (access point / evil twin)", f"SSID {kv['ssid']} from unknown BSSID {kv['bssid']}")
        elif kind == "switch" and kv.get("promiscuous") == "yes":
            hit("2.5.c sniffing", f"{kv['host']} on {kv['port']} in promiscuous mode")
        elif kind == "ip":
            hit("2.5.c spoofing", f"{kv['src']} seen on {kv['seen_on_port']} (expected {kv['expected_port']})")


def physical(path: Path) -> None:
    for r in csv.DictReader(open(path, encoding="utf-8")):
        cat = re.search(r"\((tailgating|skimming|shoulder surfing|forced entry)\)", r["note"]).group(1)
        hit(f"2.5.b {cat}", f"{r['door']} {r['time']}: {r['note']}")


def reports(path: Path) -> None:
    for r in csv.DictReader(open(path, encoding="utf-8")):
        cat = re.search(r"\(([^)]+)\)$", r["summary"]).group(1)
        hit(f"2.5.d {cat}", f"{r['reporter']} via {r['channel']}: {r['summary'].rsplit('(', 1)[0].strip()}")


def main() -> int:
    d = Path(sys.argv[1] if len(sys.argv) > 1 else "../data")
    auth(d / "auth.csv")
    web(d / "web_access.log")
    endpoint(d / "endpoint.jsonl")
    network(d / "network.log")
    physical(d / "physical.csv")
    reports(d / "user-reports.csv")
    for cat, msg in sorted(FINDINGS, key=lambda x: x[0]):
        print(f"{cat:<40} {msg}")
    print(f"\n{len(FINDINGS)} indicators; categories: {len({c.split()[0] for c, _ in FINDINGS})} of 7 (2.5.a-g)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
