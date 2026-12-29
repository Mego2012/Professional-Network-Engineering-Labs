#!/usr/bin/env python3
"""Compare three firewall models on the labelled sessions of Lab 04-09 (objective 4.3).

  stateless  packet filter: decides on each packet's header only. Return traffic needs a rule such as
             "permit tcp any any established" (ACK or RST bit set), which also admits crafted ACK packets.
  stateful   connection table: inbound packets are allowed only if they belong to a connection that an allowed
             outbound (or allowed inbound) SYN created.
  app-aware  stateful + application identity from DPI (Suricata app_proto) must match the port's expected
             protocol, and URL category "uncategorized" is blocked for web.

Policy (same intent for all three): inside users may open TCP 80/443 and UDP 53 to the resolver; the outside may
open TCP 80 to the web server 10.0.50.80 only; SSH to the web server only from inside.
Usage: python3 control_eval.py -l data/labels.csv --eve ids/eve.json --proxy data/proxy.log
"""
from __future__ import annotations

import argparse
import csv
import json
import re
from collections import defaultdict

INSIDE, WEB, RESOLVER = "10.0.50.", "10.0.50.80", "10.0.50.53"
EXPECTED_APP = {80: "http", 443: "tls", 53: "dns"}


def session_opened_by_syn(row: dict) -> bool:
    """In this dataset every session except the ACK-scan probes starts with a SYN (TCP) or a query (UDP)."""
    return row["category"] != "ack-scan"


def policy_allows_new(row: dict) -> bool:
    src, dst, dport, proto = row["src"], row["dst"], int(row["dport"]), row["proto"]
    if src.startswith(INSIDE) and dst.startswith(INSIDE):
        return True                                       # same segment: the edge firewall never sees it
    if src.startswith(INSIDE):
        return (proto == "tcp" and dport in (80, 443)) or (proto == "udp" and dport == 53 and dst == RESOLVER)
    return proto == "tcp" and dst == WEB and dport == 80


def stateless(row: dict) -> bool:
    if not session_opened_by_syn(row):
        return True                                       # "permit tcp any any established" admits lone ACKs
    return policy_allows_new(row)


def stateful(row: dict) -> bool:
    if not session_opened_by_syn(row):
        return False                                      # no connection-table entry -> dropped
    return policy_allows_new(row)


def app_aware(row: dict, app: str | None, category: str | None) -> bool:
    if not stateful(row):
        return False
    dport = int(row["dport"])
    if not row["dst"].startswith(INSIDE) or not row["src"].startswith(INSIDE):
        expected = EXPECTED_APP.get(dport)
        if expected and app and app != expected:
            return False                                  # e.g. SSH on 443
        if dport == 80 and category == "uncategorized":
            return False
    return True


def main() -> None:
    ap = argparse.ArgumentParser(description="Stateless vs stateful vs application-aware firewall on labelled data")
    ap.add_argument("-l", "--labels", required=True)
    ap.add_argument("--eve", required=True)
    ap.add_argument("--proxy", required=True)
    args = ap.parse_args()
    with open(args.labels, newline="") as fh:
        labels = list(csv.DictReader(fh))
    app = {}
    with open(args.eve) as fh:
        for line in fh:
            e = json.loads(line)
            if e.get("event_type") == "flow":
                app[(e["src_ip"], int(e.get("src_port", 0)), e["dest_ip"], int(e.get("dest_port", 0)))] = e.get("app_proto")
    cat = {}
    with open(args.proxy) as fh:
        for line in fh:
            m = re.search(r" (\d+\.\d+\.\d+\.\d+) \S+ \d+ \S+ \S+ - HIER_DIRECT/(\S+) \S+ category=(\S+)", line)
            if m:
                cat[(m[1], m[2])] = m[3]
    res: dict[str, dict[str, list[int]]] = defaultdict(lambda: defaultdict(lambda: [0, 0]))
    for r in labels:
        key = (r["src"], int(r["sport"]), r["dst"], int(r["dport"]))
        a = app.get(key)
        c = cat.get((r["src"], r["dst"]))
        for name, allowed in (("stateless", stateless(r)), ("stateful", stateful(r)), ("app-aware", app_aware(r, a, c))):
            group = r["category"] if r["label"] == "malicious" else f"({r['label']}) {r['category']}"
            res[group][name][0] += 0 if allowed else 1
            res[group][name][1] += 1
    print(f"{'category (sessions)':<34}{'stateless':>12}{'stateful':>12}{'app-aware':>12}   blocked/total")
    for group in sorted(res, key=lambda g: (g.startswith("("), g)):
        cells = "".join(f"{res[group][n][0]:>8}/{res[group][n][1]:<3}" for n in ("stateless", "stateful", "app-aware"))
        print(f"{group:<34}{cells}")


if __name__ == "__main__":
    main()
