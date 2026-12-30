#!/usr/bin/env python3
"""Lab 04-14: XDR-style correlation — group identity, endpoint, network and deception signals per entity and time window.

  xdr_correlate.py data/xdr-events.jsonl --config configs/final/xdr.json
An entity (IP by default) becomes an incident when the weighted sum of DISTINCT sources inside the window reaches the
threshold; single-source signals stay as alerts for triage queues.
"""
import argparse
import json
from collections import defaultdict
from datetime import datetime, timedelta


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("events")
    ap.add_argument("--config", required=True)
    a = ap.parse_args()
    cfg = json.load(open(a.config, encoding="utf-8"))
    win = timedelta(minutes=cfg["window_minutes"])
    by_entity = defaultdict(list)
    for line in open(a.events, encoding="utf-8"):
        if line.strip():
            e = json.loads(line)
            e["t"] = datetime.fromisoformat(e["ts"].replace("Z", "+00:00"))
            by_entity[e.get(cfg["entity"], "?")].append(e)
    for entity, evs in sorted(by_entity.items()):
        evs.sort(key=lambda e: e["t"])
        best = []
        for i, first in enumerate(evs):
            group = [e for e in evs[i:] if e["t"] - first["t"] <= win]
            if len({e["source"] for e in group}) > len({e["source"] for e in best}):
                best = group
        sources = sorted({e["source"] for e in best})
        score = sum(cfg["weights"][s] for s in sources)
        kind = "INCIDENT" if score >= cfg["incident_threshold"] else "alert"
        print(f"{kind:8} {entity:15} score {score:3} sources={'+'.join(sources)}")
        if kind == "INCIDENT":
            for e in best:
                print(f"           {e['ts'][11:19]} {e['source']:9} {e['detail']}")


if __name__ == "__main__":
    main()
