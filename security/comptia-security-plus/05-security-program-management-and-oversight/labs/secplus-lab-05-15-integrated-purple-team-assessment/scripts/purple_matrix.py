#!/usr/bin/env python3
"""Purple-team results: rules-of-engagement check, detection coverage matrix and detection latency.

Usage:
    python3 purple_matrix.py --plan test-log.csv --detections detections.csv --roe roe.json [--max-latency 15]

test-log.csv   test_id,time_utc,operator,target,technique,tactic,kill_chain_phase,description
detections.csv alert_time_utc,host,rule,technique
roe.json       {"window_start": "...Z", "window_end": "...Z", "allowed_targets": [...], "operators": [...],
                "forbidden_techniques": [...], "forbidden_note": "..."}
A test counts as detected when an alert for the same technique on the same host arrives within --max-latency
minutes after the test. Standard library only.
"""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import json
import sys
from collections import defaultdict
from pathlib import Path


def read(path: Path) -> list[dict[str, str]]:
    with path.open(newline="", encoding="utf-8") as fh:
        return [{k.strip(): (v or "").strip() for k, v in r.items() if k} for r in csv.DictReader(fh)]


def ts(text: str) -> dt.datetime:
    return dt.datetime.fromisoformat(text.replace("Z", "+00:00"))


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    ap.add_argument("--plan", type=Path, required=True)
    ap.add_argument("--detections", type=Path, required=True)
    ap.add_argument("--roe", type=Path, required=True)
    ap.add_argument("--max-latency", type=float, default=15.0)
    a = ap.parse_args()
    tests = read(a.plan)
    alerts = read(a.detections)
    roe = json.loads(a.roe.read_text(encoding="utf-8"))
    start, end = ts(roe["window_start"]), ts(roe["window_end"])

    violations = []
    for t in tests:
        when = ts(t["time_utc"])
        if not start <= when <= end:
            violations.append(f"{t['test_id']}: outside the authorised window ({t['time_utc']})")
        if t["target"] not in roe["allowed_targets"]:
            violations.append(f"{t['test_id']}: target {t['target']} not authorised")
        if t["operator"] not in roe["operators"]:
            violations.append(f"{t['test_id']}: operator {t['operator']} not named in the RoE")
        if t["technique"] in roe["forbidden_techniques"]:
            violations.append(f"{t['test_id']}: forbidden technique {t['technique']} ({roe.get('forbidden_note', '')})")
    print(f"Rules of engagement: {len(violations)} violation(s)")
    for v in violations:
        print(f"   - {v}")

    print(f"\n{'Test':6} {'Phase':22} {'Technique':11} {'Target':12} {'Result':10} Latency")
    phase_stats: dict[str, list[int]] = defaultdict(lambda: [0, 0])
    detected = 0
    for t in tests:
        when = ts(t["time_utc"])
        hits = [ts(x["alert_time_utc"]) - when for x in alerts
                if x["technique"] == t["technique"] and x["host"] == t["target"]
                and dt.timedelta(0) <= ts(x["alert_time_utc"]) - when <= dt.timedelta(minutes=a.max_latency)]
        late = [x for x in alerts if x["technique"] == t["technique"] and x["host"] == t["target"]
                and ts(x["alert_time_utc"]) - when > dt.timedelta(minutes=a.max_latency)]
        phase_stats[t["kill_chain_phase"]][0] += 1
        if hits:
            detected += 1
            phase_stats[t["kill_chain_phase"]][1] += 1
            result, lat = "DETECTED", f"{min(hits).total_seconds() / 60:.0f} min"
        else:
            result, lat = ("LATE" if late else "MISSED"), "-"
        print(f"{t['test_id']:6} {t['kill_chain_phase'][:22]:22} {t['technique']:11} {t['target'][:12]:12} {result:10} {lat}")
    print(f"\nDetection coverage: {detected}/{len(tests)} tests ({detected / len(tests):.0%})")
    for phase, (n, d) in phase_stats.items():
        print(f"   {phase:22} {d}/{n}")
    unmatched = [x for x in alerts if not any(x["technique"] == t["technique"] and x["host"] == t["target"] for t in tests)]
    if unmatched:
        print(f"Alerts not linked to any test: {len(unmatched)} (investigate as possible real activity)")
        for x in unmatched:
            print(f"   - {x['alert_time_utc']} {x['host']} {x['rule']} {x['technique']}")
    return 1 if violations else 0


if __name__ == "__main__":
    sys.exit(main())
