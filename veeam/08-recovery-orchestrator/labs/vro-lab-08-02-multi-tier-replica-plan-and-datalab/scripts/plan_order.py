#!/usr/bin/env python3
"""Turn an application dependency map into an ordered Orchestrator recovery-group design with an RTO estimate.

Input: a JSON file describing machines, the group each belongs to, how long each takes to recover and verify, and
which groups must be running before another group starts. Example (see app-map-sample.json):

    {"rto_target_minutes": 60,
     "groups": {
       "Infrastructure": {"depends_on": [], "mode": "sequence"},
       "Database": {"depends_on": ["Infrastructure"], "mode": "sequence", "critical": true},
       "Web": {"depends_on": ["Application"], "mode": "parallel", "max_parallel": 2}},
     "machines": [{"name": "DB01", "group": "Database", "minutes": 12}, ...]}

Output: groups in a valid processing order (Orchestrator processes groups top to bottom, one after another), the
estimated duration of each group (sequence = sum; parallel = machines packed into batches of max_parallel, longest
first), the estimated plan RTO versus the target, and errors for cycles, unknown groups or empty groups.

    python3 plan_order.py app-map.json
    python3 plan_order.py app-map.json --json
"""
from __future__ import annotations

import argparse
import heapq
import json
import sys
from pathlib import Path


class DesignError(Exception):
    pass


def order_groups(groups: dict[str, dict]) -> list[str]:
    """Kahn topological sort; ties broken alphabetically so the result is stable."""
    for g, spec in groups.items():
        for dep in spec.get("depends_on", []):
            if dep not in groups:
                raise DesignError(f"group '{g}' depends on unknown group '{dep}'")
    indeg = {g: len(spec.get("depends_on", [])) for g, spec in groups.items()}
    users: dict[str, list[str]] = {g: [] for g in groups}
    for g, spec in groups.items():
        for dep in spec.get("depends_on", []):
            users[dep].append(g)
    ready = [g for g, n in indeg.items() if n == 0]
    heapq.heapify(ready)
    order = []
    while ready:
        g = heapq.heappop(ready)
        order.append(g)
        for u in users[g]:
            indeg[u] -= 1
            if indeg[u] == 0:
                heapq.heappush(ready, u)
    if len(order) != len(groups):
        stuck = sorted(g for g, n in indeg.items() if n > 0)
        raise DesignError("dependency cycle between groups: " + ", ".join(stuck))
    return order


def group_minutes(durations: list[float], mode: str, max_parallel: int) -> float:
    if not durations:
        return 0.0
    if mode == "sequence":
        return float(sum(durations))
    # parallel: longest-processing-time-first onto max_parallel slots; makespan = group duration
    slots = [0.0] * max(1, max_parallel)
    for d in sorted(durations, reverse=True):
        i = slots.index(min(slots))
        slots[i] += d
    return max(slots)


def design(doc: dict) -> dict:
    groups = doc["groups"]
    machines = doc["machines"]
    for m in machines:
        if m["group"] not in groups:
            raise DesignError(f"machine '{m['name']}' is in unknown group '{m['group']}'")
    order = order_groups(groups)
    rows, total = [], float(doc.get("pre_post_minutes", 0))
    for pos, g in enumerate(order, start=1):
        spec = groups[g]
        members = [m for m in machines if m["group"] == g]
        if not members:
            raise DesignError(f"group '{g}' has no machines - remove it or add machines")
        mode = spec.get("mode", "sequence")
        mins = group_minutes([float(m["minutes"]) for m in members], mode, int(spec.get("max_parallel", 1)))
        total += mins
        rows.append({"position": pos, "group": g, "mode": mode, "max_parallel": spec.get("max_parallel"),
                     "critical": bool(spec.get("critical", False)), "machines": [m["name"] for m in members],
                     "minutes": round(mins, 1), "cumulative": round(total, 1)})
    target = doc.get("rto_target_minutes")
    return {"groups": rows, "estimated_rto_minutes": round(total, 1), "rto_target_minutes": target,
            "meets_target": None if target is None else total <= target}


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("map", type=Path)
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args(argv)
    try:
        res = design(json.loads(args.map.read_text(encoding="utf-8")))
    except DesignError as exc:
        print(f"DESIGN ERROR: {exc}")
        return 1
    if args.json:
        print(json.dumps(res, indent=2))
    else:
        print(f"{'#':>2}  {'group':16} {'mode':11} {'crit':5} {'min':>6} {'cum':>6}  machines")
        for r in res["groups"]:
            mode = r["mode"] + (f"/{r['max_parallel']}" if r["mode"] == "parallel" else "")
            print(f"{r['position']:>2}  {r['group']:16} {mode:11} {('yes' if r['critical'] else 'no'):5} "
                  f"{r['minutes']:>6} {r['cumulative']:>6}  {', '.join(r['machines'])}")
        verdict = "n/a" if res["meets_target"] is None else ("MEETS" if res["meets_target"] else "MISSES")
        print(f"estimated RTO {res['estimated_rto_minutes']} min, target {res['rto_target_minutes']} min: {verdict}")
    return 0 if res["meets_target"] in (True, None) else 2


if __name__ == "__main__":
    sys.exit(main())
