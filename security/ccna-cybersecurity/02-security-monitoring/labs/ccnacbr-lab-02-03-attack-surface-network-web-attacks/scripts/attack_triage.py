#!/usr/bin/env python3
"""First-pass triage of lab evidence for network and web application attacks.

  web  access.log   classify each request: SQL injection, command injection, XSS, path traversal or normal
  dos  flows.csv    per destination: SYN-only flow ratio, distinct sources, rate -> DoS vs DDoS verdict
  arp  arp.pcap     IP-to-MAC bindings that change (ARP spoofing / man-in-the-middle indicator)

The patterns are deliberately simple teaching heuristics, not a production WAF or IDS.
Usage: python3 attack_triage.py web access.log
"""
from __future__ import annotations

import argparse
import csv
import re
from collections import defaultdict
from datetime import datetime
from urllib.parse import unquote_plus

WEB_RULES = [
    ("SQL injection", re.compile(r"('|%27)\s*(or|and)\s+('?\d|'[^']*'\s*=)|union(\s|\+)+select|sleep\(\d+\)|--\s*-?$|;\s*drop\s", re.I)),
    ("Command injection", re.compile(r"(;|&&|\|\||\||`|\$\()\s*(cat|id|whoami|uname|ls|nc|curl|wget|bash|sh)\b", re.I)),
    ("Cross-site scripting", re.compile(r"<\s*script|on(error|load|mouseover)\s*=|javascript:", re.I)),
    ("Path traversal", re.compile(r"(\.\./){2,}|/etc/passwd|\\windows\\win\.ini", re.I)),
]
LOG_RE = re.compile(r'^(\S+) \S+ \S+ \[([^\]]+)\] "(\S+) (\S+) [^"]*" (\d{3}) \S+ "[^"]*" "([^"]*)"')


def web(path: str) -> None:
    per_src = defaultdict(lambda: defaultdict(int))
    for line in open(path, encoding="utf-8"):
        m = LOG_RE.match(line)
        if not m:
            continue
        src, when, method, url, status, ua = m.groups()
        decoded = unquote_plus(url)
        verdict = next((name for name, rx in WEB_RULES if rx.search(decoded)), "normal")
        per_src[src][verdict] += 1
        if verdict != "normal":
            print(f"{when} {src:13} {verdict:20} {method} {decoded[:70]}  ua={ua}")
    print("\nsummary per source:")
    for src, counts in per_src.items():
        print(f"  {src:13} " + ", ".join(f"{k}={v}" for k, v in sorted(counts.items())))


def dos(path: str) -> None:
    by_dst = defaultdict(lambda: {"flows": 0, "syn_only": 0, "srcs": set(), "first": None, "last": None, "syn_srcs": defaultdict(int)})
    for r in csv.DictReader(open(path, encoding="utf-8")):
        t = datetime.fromisoformat(r["start"])
        d = by_dst[f"{r['dst']}:{r['dport']} {t:%H:%M}"]  # one bucket per destination and minute
        d["first"] = min(d["first"] or t, t)
        d["last"] = max(d["last"] or t, t)
        d["flows"] += 1
        d["srcs"].add(r["src"])
        if r["flags"] == "S":
            d["syn_only"] += 1
            d["syn_srcs"][r["src"]] += 1
    for dst, d in sorted(by_dst.items()):
        secs = max((d["last"] - d["first"]).total_seconds(), 1)
        ratio = d["syn_only"] / d["flows"]
        top = max(d["syn_srcs"].values(), default=0)
        if ratio < 0.5:
            verdict = "normal (handshakes complete)"
        elif top / max(d["syn_only"], 1) > 0.3:
            verdict = "DoS: SYN flood dominated by one source"
        else:
            verdict = "DDoS-like: SYN flood from many sources"
        print(f"{dst:24} flows={d['flows']:5} syn_only={ratio:5.1%} sources={len(d['srcs']):4} "
              f"rate={d['flows'] / secs:7.1f}/s top_source_share={top / max(d['syn_only'], 1):5.1%} -> {verdict}")
        for src, n in sorted(d["syn_srcs"].items(), key=lambda kv: -kv[1])[:3]:
            print(f"    top SYN source {src:15} {n}")


def arp(path: str) -> None:
    from scapy.all import ARP, rdpcap
    seen: dict[str, str] = {}
    for p in rdpcap(path):
        if ARP not in p:
            continue
        ip, mac = p[ARP].psrc, p[ARP].hwsrc
        if ip in seen and seen[ip] != mac:
            print(f"ALERT {ip} moved from {seen[ip]} to {mac} (op={'reply' if p[ARP].op == 2 else 'request'} to {p[ARP].pdst}) - possible ARP spoofing / MITM")
        seen[ip] = mac
    print("final IP-to-MAC table:", ", ".join(f"{k}={v}" for k, v in seen.items()))


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("mode", choices=["web", "dos", "arp"])
    ap.add_argument("file")
    a = ap.parse_args()
    {"web": web, "dos": dos, "arp": arp}[a.mode](a.file)


if __name__ == "__main__":
    main()
