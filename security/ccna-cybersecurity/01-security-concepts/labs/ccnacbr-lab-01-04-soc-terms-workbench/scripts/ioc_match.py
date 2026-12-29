#!/usr/bin/env python3
"""Match technical threat intelligence (STIX 2.1 indicators) against DNS and proxy logs.

Lab ccnacbr-lab-01-04. Understands only the simple equality patterns used in the lab bundle:
  [domain-name:value = '...'], [ipv4-addr:value = '...'], [file:hashes.'SHA-256' = '...'] and the
  HTTP User-Agent pattern. Standard library only.

Usage: python3 ioc_match.py ../data/ti-bundle.json ../data/dns.csv ../data/proxy.csv [--hashes FILE]
"""
from __future__ import annotations

import argparse
import csv
import json
import re
from collections import Counter

PATTERN = re.compile(r"\[(?P<obj>[\w-]+):(?P<prop>[^=]+?)\s*=\s*'(?P<val>[^']+)'\]")


def load_indicators(path: str):
    with open(path, encoding="utf-8") as fh:
        bundle = json.load(fh)
    by_id = {o["id"]: o for o in bundle["objects"]}
    iocs = []
    for o in bundle["objects"]:
        if o["type"] != "indicator":
            continue
        m = PATTERN.match(o["pattern"])
        if not m:
            print(f"skip unsupported pattern: {o['pattern']}")
            continue
        targets = [by_id[r["target_ref"]]["name"] for r in bundle["objects"]
                   if r["type"] == "relationship" and r["source_ref"] == o["id"]]
        kind = {"domain-name": "domain", "ipv4-addr": "ip", "file": "sha256"}.get(m["obj"], "user-agent")
        iocs.append({"kind": kind, "value": m["val"], "name": o["name"], "malware": ", ".join(targets)})
    actors = [o for o in bundle["objects"] if o["type"] == "threat-actor"]
    return iocs, actors


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("bundle")
    ap.add_argument("dns")
    ap.add_argument("proxy")
    ap.add_argument("--hashes", help="text file with 'sha256  filename' lines (sha256sum output)")
    args = ap.parse_args()
    iocs, actors = load_indicators(args.bundle)
    for a in actors:
        print(f"threat actor: {a['name']} | types={a['threat_actor_types']} | motivation={a['primary_motivation']}"
              f" | sophistication={a['sophistication']}")
    print(f"loaded {len(iocs)} indicators\n")
    hits: Counter = Counter()
    first: dict = {}
    with open(args.dns, newline="", encoding="utf-8") as fh:
        for row in csv.DictReader(fh):
            for i in iocs:
                if (i["kind"] == "domain" and row["query"] == i["value"]) or (
                        i["kind"] == "ip" and row["answer"] == i["value"]):
                    key = ("dns", row["client"], i["value"], i["name"])
                    hits[key] += 1
                    first.setdefault(key, row["ts"])
    with open(args.proxy, newline="", encoding="utf-8") as fh:
        for row in csv.DictReader(fh):
            for i in iocs:
                if ((i["kind"] == "domain" and row["host"] == i["value"])
                        or (i["kind"] == "ip" and row["host"] == i["value"])
                        or (i["kind"] == "user-agent" and row["user_agent"] == i["value"])):
                    key = ("proxy", f"{row['client']} ({row['user']})", i["value"], i["name"])
                    hits[key] += 1
                    first.setdefault(key, row["ts"])
    if args.hashes:
        with open(args.hashes, encoding="utf-8") as fh:
            for line in fh:
                digest, _, fname = line.strip().partition("  ")
                for i in iocs:
                    if i["kind"] == "sha256" and digest.lower() == i["value"]:
                        hits[("file", fname, digest[:16] + "...", i["name"])] += 1
                        first.setdefault(("file", fname, digest[:16] + "...", i["name"]), "-")
    print(f"{'source':6} {'first seen':20} {'count':>5}  {'who':24} {'indicator':32} meaning")
    for key, n in sorted(hits.items(), key=lambda kv: first[kv[0]]):
        src, who, val, name = key
        print(f"{src:6} {first[key]:20} {n:>5}  {who:24} {val:32} {name}")
    if not hits:
        print("no matches")


if __name__ == "__main__":
    main()
