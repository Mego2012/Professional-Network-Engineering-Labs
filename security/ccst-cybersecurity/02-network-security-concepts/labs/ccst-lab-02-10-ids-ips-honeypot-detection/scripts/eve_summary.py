#!/usr/bin/env python3
"""Summarise a Suricata eve.json file for triage (lab 02-10).

    python3 eve_summary.py /var/log/suricata/eve.json
    python3 eve_summary.py --demo            # synthetic events, no Suricata needed

Prints: alerts per signature with action (allowed/blocked), top alert sources, long DNS query names per source,
honeypot contacts, and a short verdict list for the incident ticket. Standard library only.
"""

from __future__ import annotations

import argparse
import json
import random
import sys
from collections import Counter, defaultdict
from collections.abc import Iterable, Iterator
from datetime import datetime, timedelta, timezone

HONEYPOT = "172.16.50.20"
LONG_QNAME = 60


def read_events(lines: Iterable[str]) -> Iterator[dict]:
    for n, line in enumerate(lines, 1):
        line = line.strip()
        if not line:
            continue
        try:
            yield json.loads(line)
        except json.JSONDecodeError:
            print(f"warning: line {n} is not JSON, skipped", file=sys.stderr)


def demo_events() -> list[str]:
    rnd = random.Random(7)  # noqa: S311 - synthetic data only
    t0 = datetime(2026, 1, 15, 9, 0, tzinfo=timezone.utc)
    ev: list[dict] = []

    def add(sec: float, **kw: object) -> None:
        ev.append({"timestamp": (t0 + timedelta(seconds=sec)).isoformat(), **kw})

    def alert(sig: str, sid: int, action: str = "allowed") -> dict:
        return {"signature": sig, "signature_id": sid, "action": action}

    for i in range(3):
        add(10 + i, event_type="alert", src_ip="203.0.113.66", dest_ip="172.16.50.10", proto="TCP",
            alert=alert("LAB DoS SYN flood toward HOME_NET", 9100001, "blocked"))
    add(40, event_type="alert", src_ip="203.0.113.66", dest_ip="172.16.50.10", proto="TCP",
        alert=alert("LAB web attack SQL injection UNION SELECT in URI", 9100003, "blocked"))
    add(41, event_type="alert", src_ip="203.0.113.66", dest_ip="172.16.50.10", proto="TCP",
        alert=alert("LAB web attack path traversal in raw URI", 9100004, "blocked"))
    add(42, event_type="alert", src_ip="203.0.113.66", dest_ip="172.16.50.10", proto="TCP",
        alert=alert("LAB scanner user agent sqlmap", 9100005))
    add(60, event_type="alert", src_ip="203.0.113.66", dest_ip=HONEYPOT, proto="TCP",
        alert=alert("LAB connection attempt to honeypot - investigate source", 9100007))
    add(65, event_type="alert", src_ip="10.0.10.21", dest_ip=HONEYPOT, proto="TCP",
        alert=alert("LAB connection attempt to honeypot - investigate source", 9100007))
    add(70, event_type="alert", src_ip="10.0.10.21", dest_ip="198.51.100.80", proto="TCP",
        alert=alert("LAB executable download over HTTP", 9100006))
    alphabet = "abcdefghijklmnopqrstuvwxyz0123456789"
    for i in range(30):
        label = "".join(rnd.choice(alphabet) for _ in range(52))
        add(100 + i * 2, event_type="dns", src_ip="10.0.10.21", dest_ip="203.0.113.53", proto="UDP",
            dns={"type": "query", "rrname": f"{label}.t.example.net", "rrtype": "TXT"})
    for name in ("www.example.com", "updates.example.org", "intranet.corp.example.com"):
        add(90, event_type="dns", src_ip="10.0.10.22", dest_ip="203.0.113.53", proto="UDP",
            dns={"type": "query", "rrname": name, "rrtype": "A"})
    add(160, event_type="alert", src_ip="10.0.10.21", dest_ip="203.0.113.53", proto="UDP",
        alert=alert("LAB possible DNS tunnelling - long query names", 9100002))
    return [json.dumps(e) for e in ev]


def summarise(events: Iterable[dict]) -> int:
    sigs: Counter[tuple[str, str]] = Counter()
    sources: Counter[str] = Counter()
    long_dns: dict[str, list[str]] = defaultdict(list)
    dns_total: Counter[str] = Counter()
    honey: Counter[str] = Counter()
    n = 0
    for e in events:
        n += 1
        et = e.get("event_type")
        if et == "alert":
            a = e.get("alert", {})
            sigs[(a.get("signature", "?"), a.get("action", "?"))] += 1
            sources[e.get("src_ip", "?")] += 1
            if e.get("dest_ip") == HONEYPOT:
                honey[e.get("src_ip", "?")] += 1
        elif et == "dns" and e.get("dns", {}).get("type") == "query":
            src = e.get("src_ip", "?")
            name = e["dns"].get("rrname", "")
            dns_total[src] += 1
            if len(name) > LONG_QNAME:
                long_dns[src].append(name)

    print(f"events read: {n}\n")
    print("ALERTS BY SIGNATURE")
    print(f"  {'count':>5}  {'action':<8} signature")
    for (sig, action), c in sigs.most_common():
        print(f"  {c:>5}  {action:<8} {sig}")
    print("\nTOP ALERT SOURCES")
    for src, c in sources.most_common(5):
        print(f"  {src:<16} {c}")
    print(f"\nDNS QUERY NAMES LONGER THAN {LONG_QNAME} CHARACTERS")
    for src, names in long_dns.items():
        share = 100 * len(names) / dns_total[src]
        print(f"  {src:<16} {len(names)} of {dns_total[src]} queries ({share:.0f} %), e.g. {names[0][:40]}...")
    print("\nHONEYPOT CONTACTS (no legitimate reason to connect)")
    for src, c in honey.items():
        where = "INSIDE host - possible compromise / lateral movement" if src.startswith("10.") else "outside scanner"
        print(f"  {src:<16} {c}  {where}")

    print("\nTRIAGE")
    if any(a == "allowed" for (_, a) in sigs):
        print("  - some alerts were only logged (allowed): confirm whether these rules should block")
    for src in long_dns:
        print(f"  - {src}: isolate and inspect for a DNS tunnelling tool")
    for src in honey:
        if src.startswith("10."):
            print(f"  - {src}: touched the honeypot from inside - investigate the host")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("eve", nargs="?", help="path to eve.json")
    ap.add_argument("--demo", action="store_true", help="use synthetic events")
    args = ap.parse_args()
    if args.demo:
        return summarise(read_events(demo_events()))
    if not args.eve:
        ap.error("give an eve.json path or --demo")
    with open(args.eve, encoding="utf-8") as fh:
        return summarise(read_events(fh))


if __name__ == "__main__":
    sys.exit(main())
