#!/usr/bin/env python3
"""Lab 04-09: measure alert tuning — alert volume, precision and missed attacks — on one labelled synthetic day.

  tune_eval.py [--write-events events.jsonl]
Generates SSH events (UTC, deterministic) with ground truth labels:
  - 'noise': 140 users mistyping once or twice during the day
  - 'scanner': the authorised scanner SCAN01 10.0.160.40 doing a credential check (300 failures at 02:00)
  - 'bruteforce': 198.51.100.66, 60 failures in 2 minutes then a success (incident A)
  - 'spray': 203.0.113.77, one failure every 7 minutes for 6 hours across many users (incident B, low and slow)
Then replays them through three rule sets: INITIAL (alert on every failure), TUNED (frequency 8/120 s per source,
scanner suppressed, success-after-brute-force), TUNED+SPRAY (adds a 6-hour distinct-user rule per source).
"""
import argparse
import json
import random
from collections import defaultdict, deque
from datetime import datetime, timedelta

rng = random.Random(409)  # noqa: S311 - synthetic data only
DAY = datetime(2026, 12, 29)


def events():
    ev = []
    for i in range(140):
        t = DAY + timedelta(hours=7 + rng.random() * 11)
        for k in range(rng.choice([1, 1, 2])):
            ev.append({"ts": t + timedelta(seconds=5 * k), "src": f"10.0.10.{20 + i % 200}", "user": f"user{i}",
                       "ok": False, "label": "noise"})
        ev.append({"ts": t + timedelta(seconds=20), "src": f"10.0.10.{20 + i % 200}", "user": f"user{i}", "ok": True,
                   "label": "noise"})
    for i in range(300):
        ev.append({"ts": DAY + timedelta(hours=2, seconds=i), "src": "10.0.160.40", "user": f"svc{i % 30}", "ok": False,
                   "label": "scanner"})
    t = DAY + timedelta(hours=3, minutes=10)
    for i in range(60):
        ev.append({"ts": t + timedelta(seconds=2 * i), "src": "198.51.100.66", "user": "backup", "ok": False,
                   "label": "bruteforce"})
    ev.append({"ts": t + timedelta(seconds=125), "src": "198.51.100.66", "user": "backup", "ok": True, "label": "bruteforce"})
    t = DAY + timedelta(hours=9)
    for i in range(52):
        ev.append({"ts": t + timedelta(minutes=7 * i), "src": "203.0.113.77", "user": f"user{i}", "ok": False,
                   "label": "spray"})
    return sorted(ev, key=lambda e: e["ts"])


def run(ev, ruleset):
    alerts = []
    window = defaultdict(deque)
    users6h = defaultdict(deque)
    brute_seen = {}
    for e in ev:
        if ruleset == "INITIAL":
            if not e["ok"]:
                alerts.append(("ssh failure", e))
            continue
        if not e["ok"]:
            w = window[e["src"]]
            w.append(e["ts"])
            while w and e["ts"] - w[0] > timedelta(seconds=120):
                w.popleft()
            if len(w) >= 8 and e["src"] != "10.0.160.40" and brute_seen.get(e["src"], DAY) < e["ts"] - timedelta(minutes=10):
                alerts.append(("brute force", e))
                brute_seen[e["src"]] = e["ts"]
            if ruleset == "TUNED+SPRAY":
                u = users6h[e["src"]]
                u.append((e["ts"], e["user"]))
                while u and e["ts"] - u[0][0] > timedelta(hours=6):
                    u.popleft()
                if len({x[1] for x in u}) == 20:
                    alerts.append(("password spray", e))
        elif e["src"] in brute_seen and e["ts"] - brute_seen[e["src"]] < timedelta(minutes=10):
            alerts.append(("success after brute force", e))
    return alerts


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--write-events")
    a = ap.parse_args()
    ev = events()
    if a.write_events:
        with open(a.write_events, "w", encoding="utf-8") as fh:
            for e in ev:
                fh.write(json.dumps({**e, "ts": e["ts"].isoformat() + "Z"}) + "\n")
    print(f"{len(ev)} events; incidents: A=bruteforce+success, B=password spray")
    print(f"{'ruleset':12} {'alerts':>6} {'true pos':>8} {'false pos':>9} {'precision':>9}  incidents detected")
    for rs in ("INITIAL", "TUNED", "TUNED+SPRAY"):
        al = run(ev, rs)
        tp = sum(1 for _, e in al if e["label"] in ("bruteforce", "spray"))
        fp = len(al) - tp
        found = sorted({"A" if e["label"] == "bruteforce" else "B" for _, e in al if e["label"] in ("bruteforce", "spray")})
        names = sorted({n for n, e in al if e["label"] in ("bruteforce", "spray")})
        print(f"{rs:12} {len(al):>6} {tp:>8} {fp:>9} {tp / len(al):>9.1%}  {','.join(found) or '-'}  ({'; '.join(names)})")


if __name__ == "__main__":
    main()
