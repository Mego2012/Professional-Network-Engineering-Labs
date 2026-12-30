#!/usr/bin/env python3
"""Evaluate a DR plan for Security+ lab 03-15: critical-path RTO, achievable RPO, capacity, power, people.

  dr_plan.py <plan.yaml> [--unavailable source1,source2]     (exercise injects remove data sources)

RTO  = longest dependency path through the runbook (critical path), and the runbook must restore data before the
       application is tested.
RPO  = age of the newest usable data source (verified backup with its key available at the DR site, or monitored
       replication).
"""
from __future__ import annotations

import math
import sys
from functools import cache

import yaml


def main(argv: list[str]) -> int:
    p = yaml.safe_load(open(argv[0], encoding="utf-8"))
    gone = set(argv[argv.index("--unavailable") + 1].split(",")) if "--unavailable" in argv else set()
    t = p["targets"]
    steps = {s["step"]: s for s in p["runbook"]}
    issues = []

    @cache
    def finish(name: str) -> float:
        s = steps[name]
        return s["hours"] + max((finish(a) for a in s["after"]), default=0.0)

    @cache
    def ancestors(name: str) -> frozenset:
        out = set()
        for a in steps[name]["after"]:
            out |= {a} | ancestors(a)
        return frozenset(out)

    end = max(steps, key=finish)
    path, cur = [end], end
    while steps[cur]["after"]:
        cur = max(steps[cur]["after"], key=finish)
        path.append(cur)
    rto = finish(end)
    print(f"RTO  critical path: {' -> '.join(reversed(path))}")
    print(f"     {rto:.2f} h vs target {t['rto_hours']} h   {'OK' if rto <= t['rto_hours'] else 'MISS'}")
    for s in steps:
        if "test" in s and not any("restore" in a for a in ancestors(s)):
            issues.append(f"dependency: '{s}' does not wait for the data restore")

    usable = []
    for d in p["data_sources"]:
        if d["name"] in gone:
            issues.append(f"{d['name']}: unavailable (exercise inject)")
            continue
        if d["kind"] == "backup":
            if not d["verified"]:
                issues.append(f"{d['name']}: never verified - cannot be relied on")
                continue
            if d["key_location"] not in (d["location"], p["dr_site"]["name"]) or d["key_location"] == "berlin":
                issues.append(f"{d['name']}: decryption key stored at {d['key_location']} (lost site)")
                continue
            usable.append((d["age_hours"], d["name"]))
        else:
            if not d["monitored"]:
                issues.append(f"{d['name']}: replication lag {d['lag_hours']} h unmonitored - RPO target already broken")
            usable.append((d["lag_hours"], d["name"]))
    rpo, src = min(usable) if usable else (math.inf, "none")
    print(f"RPO  newest usable source: {src} -> {rpo:g} h vs target {t['rpo_hours']} h   "
          f"{'OK' if rpo <= t['rpo_hours'] else 'MISS'}")

    c = p["capacity"]
    have = c["dr_nodes"] * c["rps_per_node"]
    print(f"CAP  DR capacity {have} rps vs peak {c['peak_load_rps']} rps   {'OK' if have >= c['peak_load_rps'] else 'SHORTFALL'}")
    pw = p["power"]
    ok = pw["ups_runtime_min"] > pw["generator_start_min"]
    print(f"PWR  UPS {pw['ups_runtime_min']} min vs generator start {pw['generator_start_min']} min   {'OK' if ok else 'GAP'}")
    ppl = p["people"]["runbook_trained"]
    print(f"PPL  trained staff: {len(ppl)}   {'OK' if len(ppl) >= 2 else 'SINGLE POINT OF FAILURE'}")
    print(f"SITE {p['dr_site']['name']} ({p['dr_site']['type']}): {p['dr_site']['environmental']}")
    for i in issues:
        print(f"  ! {i}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
