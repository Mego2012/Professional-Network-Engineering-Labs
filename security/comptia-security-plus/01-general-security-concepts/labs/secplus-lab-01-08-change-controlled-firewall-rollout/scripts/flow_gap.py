#!/usr/bin/env python3
"""Compare observed flows with an nftables allow list (Security+ lab 01-08).

  flow_gap.py <observed-flows.csv> <ruleset.nft>

Understands the simple rule forms used in this lab:
  ip saddr <addr|net|@set> <tcp|udp> dport <port> accept      (input chain)
  ip daddr <addr|net|@set> <tcp|udp> dport <port> accept      (output chain)
For every observed flow it reports whether an accept rule covers it, so missing dependencies are found BEFORE
the default-deny policy goes live. Rules that match no observed flow are listed as candidates for removal.
"""
from __future__ import annotations

import csv
import ipaddress
import re
import sys

RULE = re.compile(r"ip (saddr|daddr) (\S+) (tcp|udp) dport (\d+) accept")
SET = re.compile(r"set (\S+) \{[^}]*elements = \{([^}]*)\}")


def parse(path: str) -> list[dict]:
    text = open(path, encoding="utf-8").read()
    sets = {n: [e.strip() for e in els.split(",") if e.strip()] for n, els in SET.findall(text)}
    rules, chain = [], None
    for line in text.splitlines():
        m = re.match(r"\s*chain (\w+)", line)
        if m:
            chain = m.group(1)
        r = RULE.search(line)
        if r:
            field, peer, proto, port = r.groups()
            peers = sets.get(peer[1:], []) if peer.startswith("@") else [peer]
            rules.append({"chain": chain, "dir": "in" if field == "saddr" else "out", "proto": proto,
                          "port": int(port), "nets": [ipaddress.ip_network(p, strict=False) for p in peers],
                          "text": line.strip(), "hits": 0})
    return rules


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print(__doc__)
        return 2
    rules = parse(argv[1])
    rows = [r for r in csv.DictReader(line for line in open(argv[0], encoding="utf-8") if not line.startswith("#"))]
    missing = 0
    for f in rows:
        net = ipaddress.ip_network(f["peer"], strict=False)
        hit = next((r for r in rules if r["dir"] == f["direction"] and r["proto"] == f["proto"]
                    and r["port"] == int(f["port"]) and any(net.subnet_of(n) for n in r["nets"])), None)
        if hit:
            hit["hits"] += 1
        else:
            missing += 1
        print(f"{'ALLOWED' if hit else 'MISSING':<8} {f['direction']:<3} {f['proto']} {f['peer']:<15} "
              f"{f['port']:>5}  {int(f['count']):>7} flows  {f['process']}")
    unused = [r for r in rules if not r["hits"]]
    for r in unused:
        print(f"UNUSED   {r['text']}")
    print(f"\n{missing} observed flow(s) would be dropped; {len(unused)} rule(s) matched no observed flow")
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
