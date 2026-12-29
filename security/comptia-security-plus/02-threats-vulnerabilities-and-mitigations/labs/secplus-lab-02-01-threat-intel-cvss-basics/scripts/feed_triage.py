#!/usr/bin/env python3
"""Triage a STIX 2.1-style threat feed for the lab (stdlib only).

- profiles each threat actor (type, motivation, sophistication, resources -> likelihood hint)
- keeps only indicators that are inside their validity window on --date (indicator life cycle)
- flags indicators that can never match an external attacker (private RFC 1918 addresses)
- rates each indicator: likelihood (confidence + source reliability) x impact (actor capability)

Usage: python3 feed_triage.py ../data/feed.json --date 2026-12-29
"""
from __future__ import annotations

import argparse
import ipaddress
import json
import re
import sys
from datetime import datetime, timezone

RELIABILITY = {"isac": 3, "vendor": 3, "osint": 1}          # simple source-reliability weights
CAPABILITY = {"minimal": 1, "intermediate": 2, "advanced": 3, "expert": 4}
RFC1918 = [ipaddress.ip_network(n) for n in ("10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16")]


def ts(s: str) -> datetime:
    return datetime.fromisoformat(s.replace("Z", "+00:00"))


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("feed")
    ap.add_argument("--date", default=datetime.now(timezone.utc).date().isoformat())
    a = ap.parse_args()
    now = datetime.fromisoformat(a.date).replace(tzinfo=timezone.utc)
    objs = json.load(open(a.feed, encoding="utf-8"))["objects"]
    actors = {o["id"]: o for o in objs if o["type"] == "threat-actor"}

    print("== Threat actor profiles ==")
    for o in actors.values():
        print(f"{o['name']:<38} type={o['threat_actor_types'][0]:<16} motive={o['primary_motivation']:<15}"
              f" skill={o['sophistication']:<13} resources={o['resource_level']}")

    print(f"\n== Indicators on {a.date} ==")
    keep = 0
    for o in (x for x in objs if x["type"] == "indicator"):
        actor = actors.get(o["created_by"], {})
        value = re.search(r"= '([^']+)'", o["pattern"]).group(1)
        status = "active"
        if now < ts(o["valid_from"]):
            status = "not-yet-valid"
        elif now > ts(o["valid_until"]):
            status = "EXPIRED"
        elif o["pattern"].startswith("[ipv4-addr") and any(ipaddress.ip_address(value) in n for n in RFC1918):
            status = "REVIEW-private-address"
        likelihood = round(o["confidence"] / 100 * RELIABILITY[o["source"]], 1)   # 0..3
        impact = CAPABILITY.get(actor.get("sophistication"), 1)                    # 1..4
        if status == "active":
            keep += 1
        short = value if len(value) < 30 else value[:12] + "..." + value[-6:]
        print(f"{o['id']:<14} {short:<32} {status:<23} L={likelihood:<4} I={impact} risk={likelihood * impact:.1f}")
    print(f"\n{keep} indicator(s) are safe to push to the block list / SIEM watch list")
    return 0


if __name__ == "__main__":
    sys.exit(main())
