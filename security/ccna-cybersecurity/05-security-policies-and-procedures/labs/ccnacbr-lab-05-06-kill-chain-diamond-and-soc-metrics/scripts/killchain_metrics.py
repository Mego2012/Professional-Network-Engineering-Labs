#!/usr/bin/env python3
"""Lab 05-06: classify intrusion events (Cyber Kill Chain, Diamond Model) and compute SOC metrics.

  classify  score a classification CSV against a key, then print the kill-chain view and the Diamond
  metrics   compute time to detect / respond / contain / control for one record or a history file

Metric definitions used in this lab (organisations define their own - write yours in the IR plan):
  time to detect  (TTD)  first malicious activity -> detection (alert or report)
  time to respond (TTR)  detection -> first human/automated response action (case opened)
  time to contain (TTC)  detection -> threat can no longer spread or act (host isolated, account disabled)
  time to control        detection -> adversary removed and the environment stable (eradicated, monitored)
Standard library only.
"""
from __future__ import annotations

import argparse
import csv
import statistics
from collections import defaultdict
from datetime import datetime
from pathlib import Path

PHASES = ["reconnaissance", "weaponization", "delivery", "exploitation", "installation",
          "command-and-control", "actions-on-objectives"]
VERTICES = ["adversary", "capability", "infrastructure", "victim"]


def load(path: Path) -> list[dict]:
    with path.open(newline="", encoding="utf-8") as fh:
        return list(csv.DictReader(fh))


def ts(value: str) -> datetime:
    return datetime.fromisoformat(value.replace("Z", "+00:00"))


def hours(delta) -> str:
    h = delta.total_seconds() / 3600
    return f"{h:8.2f} h" if h >= 1 else f"{h * 60:8.1f} m"


def classify(args) -> None:
    mine = {r["id"]: r for r in load(args.answers)}
    key = load(args.key)
    events = {r["id"]: r for r in load(args.events)}
    score = 0
    for k in key:
        m = mine.get(k["id"], {})
        ok_phase = (m.get("kill_chain_phase") or "").strip() == k["kill_chain_phase"]
        ok_vertex = (m.get("diamond_vertex") or "").strip() == k["diamond_vertex"]
        score += ok_phase + ok_vertex
        if not (ok_phase and ok_vertex):
            print(f"  {k['id']}: you {m.get('kill_chain_phase') or '-'} / {m.get('diamond_vertex') or '-'}"
                  f"   key {k['kill_chain_phase']} / {k['diamond_vertex']}")
    print(f"score {score}/{2 * len(key)}")
    print("\n== Kill chain view (key) ==")
    by_phase = defaultdict(list)
    for k in key:
        by_phase[k["kill_chain_phase"]].append(k["id"])
    for p in PHASES:
        ids = by_phase.get(p, [])
        first = min((events[i]["time_utc"] for i in ids), default="-")
        print(f"  {p:<22} {', '.join(ids) or '(no evidence)':<26} first evidence {first}")
    print("\n== Diamond model (key) ==")
    for v in VERTICES:
        vals = [k["diamond_value"] for k in key if k["diamond_vertex"] == v]
        print(f"  {v:<15} " + ("; ".join(vals) if vals else "UNKNOWN - attribution not established"))


def metrics(args) -> None:
    if args.record:
        rec = {r["milestone"]: ts(r["time_utc"]) for r in load(args.record)}
        d = rec["detected"]
        print(f"incident {load(args.record)[0]['incident']}")
        print(f"  time to detect   {hours(d - rec['first_malicious_activity'])}")
        print(f"  time to respond  {hours(rec['responded'] - d)}")
        print(f"  time to contain  {hours(rec['contained'] - d)}")
        print(f"  time to control  {hours(rec['controlled'] - d)}")
    if args.history:
        rows = [r for r in load(args.history) if r["category"] not in args.exclude]
        print(f"\n{'incident':<12} {'category':<21} {'TTD':>10} {'TTR':>10} {'TTC':>10} {'control':>10} hosts")
        cols = defaultdict(list)
        for r in rows:
            d = ts(r["detected"])
            vals = {"TTD": d - ts(r["first_malicious_activity"]), "TTR": ts(r["responded"]) - d,
                    "TTC": ts(r["contained"]) - d, "control": ts(r["controlled"]) - d}
            for k, v in vals.items():
                cols[k].append(v.total_seconds() / 3600)
            cols["hosts"].append(int(r["hosts_affected"]))
            print(f"{r['incident']:<12} {r['category']:<21} " + " ".join(f"{hours(v):>10}" for v in vals.values())
                  + f" {r['hosts_affected']:>5}")
        print("\n" + " ".join(f"{k}: mean {statistics.mean(cols[k]):.2f} h median {statistics.median(cols[k]):.2f} h;"
                              for k in ("TTD", "TTR", "TTC", "control")))
        r = statistics.correlation(cols["TTD"], cols["hosts"])
        print(f"Pearson r(TTD hours, hosts affected) = {r:.2f} over {len(rows)} incidents"
              + (f" (excluded: {', '.join(args.exclude)})" if args.exclude else ""))


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    sub = ap.add_subparsers(dest="cmd", required=True)
    c = sub.add_parser("classify")
    c.add_argument("--events", type=Path, required=True)
    c.add_argument("--answers", type=Path, required=True)
    c.add_argument("--key", type=Path, required=True)
    c.set_defaults(func=classify)
    m = sub.add_parser("metrics")
    m.add_argument("--record", type=Path)
    m.add_argument("--history", type=Path)
    m.add_argument("--exclude", action="append", default=[], help="category to leave out (repeatable)")
    m.set_defaults(func=metrics)
    args = ap.parse_args()
    args.func(args)


if __name__ == "__main__":
    main()
