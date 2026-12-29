#!/usr/bin/env python3
"""Command-and-control (C2) beaconing: generate, simulate safely, and detect.

  gen-log FILE          write a synthetic proxy log (CSV) with normal browsing and one beaconing host
  simulate URL N SECS   benign beacon: N HTTP GETs to a LAB URL with SECS +/-20% jitter (it executes nothing)
  detect FILE           find (source, host) pairs whose connection intervals are regular (low jitter)

The detector uses the coefficient of variation (stdev / mean) of the gaps between requests: people browse in
bursts (high variation), timers do not. Real C2 adds jitter and sleeps, so treat this as a triage aid.
"""
from __future__ import annotations

import csv
import random
import statistics
import sys
import time
import urllib.request
from collections import defaultdict
from datetime import datetime, timedelta, timezone
from itertools import pairwise

T0 = datetime(2026, 12, 1, 11, 0, 0, tzinfo=timezone.utc)


def gen_log(path: str) -> None:
    rnd = random.Random(42)  # noqa: S311 - deterministic synthetic data, not cryptography
    rows = []
    sites = ["www.example.com", "news.example.org", "intranet.corp.example.com", "docs.example.net"]
    for user in range(10, 16):  # people: bursts of requests separated by long, irregular pauses
        t = T0 + timedelta(seconds=rnd.randint(0, 300))
        while t < T0 + timedelta(hours=1):
            for _ in range(rnd.randint(1, 8)):
                rows.append([t.isoformat(), f"10.20.10.{user}", rnd.choice(sites), "GET", "/", rnd.randint(2000, 90000)])
                t += timedelta(seconds=rnd.uniform(0.2, 4))
            t += timedelta(seconds=rnd.uniform(30, 900))
    t = T0
    while t < T0 + timedelta(hours=1):  # the implant: one small request every 60 s +/- 10 %
        rows.append([t.isoformat(), "10.20.10.24", "cdn-update.example.net", "GET", "/api/v2/check?id=7f3a", rnd.randint(180, 220)])
        t += timedelta(seconds=60 * rnd.uniform(0.9, 1.1))
    rows.sort()
    with open(path, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["time", "src", "host", "method", "path", "bytes_in"])
        w.writerows(rows)
    print(f"wrote {len(rows)} rows to {path}")


def simulate(url: str, n: int, secs: float) -> None:
    if not any(h in url for h in ("10.", "192.168.", "172.16.", ".example", "localhost")):
        sys.exit("refusing: point the simulator only at a lab web server")
    for i in range(n):
        try:
            with urllib.request.urlopen(url, timeout=5) as r:  # noqa: S310 - lab URL checked above
                print(f"{datetime.now(timezone.utc):%H:%M:%S} beacon {i + 1}/{n} -> HTTP {r.status}")
        except OSError as e:
            print(f"beacon {i + 1}/{n} failed: {e}")
        time.sleep(secs * random.uniform(0.8, 1.2))  # noqa: S311 - jitter only


def detect(path: str) -> None:
    times, sizes = defaultdict(list), defaultdict(list)
    for r in csv.DictReader(open(path, encoding="utf-8")):
        key = (r["src"], r["host"])
        times[key].append(datetime.fromisoformat(r["time"]))
        sizes[key].append(int(r["bytes_in"]))
    print(f"{'source':13} {'host':28} {'reqs':>4} {'mean_gap':>8} {'cv':>5} {'avg_bytes':>9} verdict")
    for key, ts in sorted(times.items(), key=lambda kv: -len(kv[1])):
        if len(ts) < 10:
            continue
        gaps = [(b - a).total_seconds() for a, b in pairwise(ts)]
        mean = statistics.mean(gaps)
        cv = statistics.pstdev(gaps) / mean if mean else 0
        verdict = "BEACON-LIKE" if cv < 0.25 and mean > 5 else "human-like"
        print(f"{key[0]:13} {key[1]:28} {len(ts):4} {mean:8.1f} {cv:5.2f} {statistics.mean(sizes[key]):9.0f} {verdict}")


def main() -> None:
    a = sys.argv[1:]
    if a[:1] == ["gen-log"] and len(a) == 2:
        gen_log(a[1])
    elif a[:1] == ["simulate"] and len(a) == 4:
        simulate(a[1], int(a[2]), float(a[3]))
    elif a[:1] == ["detect"] and len(a) == 2:
        detect(a[1])
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
