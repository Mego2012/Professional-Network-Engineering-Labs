#!/usr/bin/env python3
"""Score detections against the ground truth of Lab 04-09.

Sources (any combination):
  --eve eve.json            Suricata alerts, matched to sessions by 5-tuple (either direction)
  --proxy proxy.log --proxy-category uncategorized[,other]
                            proxy lines whose category is listed count as detections (matched by src, dst, dport 80)
  --av av.log               antivirus detections (host PC-NN = 10.0.50.NN), matched to that host's HTTP downloads
                            in the 120 s before the detection
  --detections file.csv     generic CSV with columns source,src,dst,dport (e.g. from flow_beacon.py)

Verdict per alerted session: malicious -> TP, authorized -> benign, normal -> FP.
Per session without alert: malicious -> FN, otherwise TN.
Usage: python3 score.py -l data/labels.csv --eve ids/eve.json [--per-rule]
"""
from __future__ import annotations

import argparse
import csv
import json
import re
from collections import defaultdict


def load_labels(path: str) -> list[dict]:
    with open(path, newline="") as fh:
        return list(csv.DictReader(fh))


def by_tuple(labels: list[dict]) -> dict:
    idx = {}
    for row in labels:
        key = (row["src"], int(row["sport"]), row["dst"], int(row["dport"]))
        idx[key] = row
        idx[(key[2], key[3], key[0], key[1])] = row
    return idx


def eve_hits(path: str, idx: dict) -> dict[str, set[str]]:
    hits: dict[str, set[str]] = defaultdict(set)
    with open(path) as fh:
        for line in fh:
            e = json.loads(line)
            if e.get("event_type") != "alert":
                continue
            key = (e["src_ip"], int(e.get("src_port", 0)), e["dest_ip"], int(e.get("dest_port", 0)))
            row = idx.get(key)
            if row:
                hits[f"ids:{e['alert']['signature_id']}"].add(row["id"])
    return hits


def proxy_hits(path: str, categories: set[str], labels: list[dict]) -> dict[str, set[str]]:
    hits: dict[str, set[str]] = defaultdict(set)
    rx = re.compile(r"^\S+\s+\d+ (?P<src>\S+) \S+ \d+ \S+ http://[^/]+\S* - HIER_DIRECT/(?P<dst>\S+) \S+ category=(?P<cat>\S+)")
    pairs = set()
    with open(path) as fh:
        for line in fh:
            m = rx.match(line)
            if m and m["cat"] in categories:
                pairs.add((m["src"], m["dst"]))
    for row in labels:
        if (row["src"], row["dst"]) in pairs and row["dport"] == "80":
            hits["proxy:category"].add(row["id"])
    return hits


def av_hits(path: str, labels: list[dict]) -> dict[str, set[str]]:
    hits: dict[str, set[str]] = defaultdict(set)
    with open(path) as fh:
        for line in fh:
            m = re.match(r"^(?P<t>[\d.]+) host=PC-(?P<n>\d+) ", line)
            if not m:
                continue
            host, t = f"10.0.50.{int(m['n'])}", float(m["t"])
            for row in labels:
                if row["src"] == host and row["dport"] == "80" and t - 120 <= float(row["start"]) <= t:
                    hits["av:quarantine"].add(row["id"])
    return hits


def generic_hits(path: str, labels: list[dict]) -> dict[str, set[str]]:
    hits: dict[str, set[str]] = defaultdict(set)
    with open(path, newline="") as fh:
        for d in csv.DictReader(fh):
            for row in labels:
                if row["src"] == d["src"] and row["dst"] == d["dst"] and row["dport"] == d["dport"]:
                    hits[d["source"]].add(row["id"])
    return hits


def table(name: str, ids: set[str], labels: list[dict]) -> str:
    lab = {r["id"]: r["label"] for r in labels}
    tp = sum(1 for i in ids if lab[i] == "malicious")
    ben = sum(1 for i in ids if lab[i] == "authorized")
    fp = sum(1 for i in ids if lab[i] == "normal")
    mal = sum(1 for r in labels if r["label"] == "malicious")
    prec = (tp + ben) / len(ids) if ids else float("nan")
    return f"{name:<22} sessions={len(ids):3d}  TP={tp:3d} benign={ben:2d} FP={fp:3d}  precision={prec:5.2f}  " \
           f"session-recall={tp / mal:5.2f}"


def main() -> None:
    ap = argparse.ArgumentParser(description="Score detections against Lab 04-09 ground truth")
    ap.add_argument("-l", "--labels", required=True)
    ap.add_argument("--eve")
    ap.add_argument("--proxy")
    ap.add_argument("--proxy-category", default="uncategorized")
    ap.add_argument("--av")
    ap.add_argument("--detections")
    ap.add_argument("--per-rule", action="store_true", help="one line per rule/source as well as the total")
    args = ap.parse_args()
    labels = load_labels(args.labels)
    hits: dict[str, set[str]] = defaultdict(set)
    if args.eve:
        hits.update(eve_hits(args.eve, by_tuple(labels)))
    if args.proxy:
        hits.update(proxy_hits(args.proxy, set(args.proxy_category.split(",")), labels))
    if args.av:
        hits.update(av_hits(args.av, labels))
    if args.detections:
        for k, v in generic_hits(args.detections, labels).items():
            hits[k] |= v
    alerted = set().union(*hits.values()) if hits else set()
    if args.per_rule:
        for name in sorted(hits):
            print(table(name, hits[name], labels))
        print("-" * 100)
    print(table("ALL SOURCES", alerted, labels))
    # confusion matrix per session and recall per attack category
    lab = {r["id"]: r for r in labels}
    fn = [i for i, r in lab.items() if r["label"] == "malicious" and i not in alerted]
    tn = [i for i, r in lab.items() if r["label"] != "malicious" and i not in alerted]
    print(f"confusion: TP={sum(1 for i in alerted if lab[i]['label'] == 'malicious')} "
          f"benign={sum(1 for i in alerted if lab[i]['label'] == 'authorized')} "
          f"FP={sum(1 for i in alerted if lab[i]['label'] == 'normal')} FN={len(fn)} TN={len(tn)}")
    cats: dict[str, list[int]] = defaultdict(lambda: [0, 0])
    for r in labels:
        if r["label"] == "malicious":
            cats[r["category"]][1] += 1
            cats[r["category"]][0] += r["id"] in alerted
    print("attack categories: " + ", ".join(f"{c} {d}/{n}{'' if d else ' MISSED'}" for c, (d, n) in sorted(cats.items())))


if __name__ == "__main__":
    main()
