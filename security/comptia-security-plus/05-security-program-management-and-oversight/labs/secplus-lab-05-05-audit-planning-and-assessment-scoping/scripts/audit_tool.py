#!/usr/bin/env python3
"""Audit helpers: reproducible sampling and control gap analysis.

Subcommands:
    sample POPULATION.csv --method random|systematic|stratified [--size N | --frequency F]
           [--seed S] [--stratum COLUMN] [--id-column COLUMN]
    gap CONTROLS.csv [--by function|theme]
    test CHANGES.csv            (100% population test of the change-management attributes)

Sample-size rule of thumb (--frequency): many audit teams use a table like the one below for tests of
operating effectiveness of manual controls. It is a team convention, not a published standard.
    annual 1, quarterly 2, monthly 3, weekly 10, daily 25, multiple-daily 40
Standard library only.
"""
from __future__ import annotations

import argparse
import csv
import random
import sys
from collections import defaultdict
from pathlib import Path

SIZE_BY_FREQUENCY = {"annual": 1, "quarterly": 2, "monthly": 3, "weekly": 10, "daily": 25, "multiple-daily": 40}


def read(path: Path) -> list[dict[str, str]]:
    with path.open(newline="", encoding="utf-8") as fh:
        return [{k.strip(): (v or "").strip() for k, v in r.items() if k} for r in csv.DictReader(fh)]


def cmd_sample(a: argparse.Namespace) -> int:
    pop = read(a.population)
    size = a.size or SIZE_BY_FREQUENCY[a.frequency]
    size = min(size, len(pop))
    rng = random.Random(a.seed)  # noqa: S311 — reproducible audit sample, not cryptography
    if a.method == "random":
        picked = rng.sample(pop, size)
    elif a.method == "systematic":
        step = len(pop) / size
        start = rng.random() * step
        picked = [pop[int(start + i * step)] for i in range(size)]
    else:
        if not a.stratum:
            print("--stratum COLUMN is required for stratified sampling", file=sys.stderr)
            return 2
        groups: dict[str, list[dict[str, str]]] = defaultdict(list)
        for row in pop:
            groups[row[a.stratum]].append(row)
        picked = []
        for _name, rows in sorted(groups.items()):
            # proportional allocation, at least one item per stratum
            n = max(1, round(size * len(rows) / len(pop)))
            picked += rng.sample(rows, min(n, len(rows)))
    picked.sort(key=lambda r: r[a.id_column])
    print(f"# population={len(pop)} method={a.method} size={len(picked)} seed={a.seed}")
    w = csv.DictWriter(sys.stdout, fieldnames=list(pop[0].keys()))
    w.writeheader()
    w.writerows(picked)
    return 0


def cmd_gap(a: argparse.Namespace) -> int:
    rows = read(a.controls)
    key = "csf_function" if a.by == "function" else "iso_theme"
    agg: dict[str, list[int]] = defaultdict(list)
    print(f"{'Control':8} {'Cur':>3} {'Tgt':>3} {'Gap':>3}  Priority  Title")
    for r in sorted(rows, key=lambda r: -(int(r["target"]) - int(r["current"])) * int(r["risk_weight"])):
        cur, tgt, wt = int(r["current"]), int(r["target"]), int(r["risk_weight"])
        gap = max(0, tgt - cur)
        prio = "HIGH" if gap * wt >= 6 else "MEDIUM" if gap * wt >= 3 else "LOW" if gap else "-"
        agg[r[key]].append(gap)
        print(f"{r['control_id']:8} {cur:>3} {tgt:>3} {gap:>3}  {prio:8}  {r['title']}")
    print(f"\nAverage gap by {key}:")
    for name, gaps in sorted(agg.items()):
        print(f"  {name:16} {sum(gaps) / len(gaps):.2f}  ({len(gaps)} controls)")
    return 0


def change_exceptions(r: dict[str, str]) -> list[str]:
    out = []
    if r["type"] != "standard":
        if not r["approved_by"]:
            out.append("no approval")
        elif r["approved_by"] == r["requested_by"]:
            out.append("self-approved (no segregation of duties)")
        if r["approved_on"] and r["approved_on"] > r["implemented_on"]:
            out.append("approved after implementation")
    if r["tested"] != "yes":
        out.append("not tested")
    if r["backout_plan"] != "yes":
        out.append("no back-out plan")
    return out


def cmd_test(a: argparse.Namespace) -> int:
    rows = read(a.changes)
    bad = [(r, change_exceptions(r)) for r in rows]
    bad = [(r, e) for r, e in bad if e]
    for r, e in bad:
        print(f"{r['change_id']} {r['type']:9} {r['system']:18} {'; '.join(e)}")
    print(f"Exceptions: {len(bad)} of {len(rows)} changes ({len(bad) / len(rows):.1%})")
    return 1 if bad else 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    sub = ap.add_subparsers(dest="cmd", required=True)
    s = sub.add_parser("sample")
    s.add_argument("population", type=Path)
    s.add_argument("--method", choices=["random", "systematic", "stratified"], default="random")
    g = s.add_mutually_exclusive_group(required=True)
    g.add_argument("--size", type=int)
    g.add_argument("--frequency", choices=sorted(SIZE_BY_FREQUENCY))
    s.add_argument("--seed", type=int, default=2026)
    s.add_argument("--stratum")
    s.add_argument("--id-column", default="change_id")
    s.set_defaults(func=cmd_sample)
    gp = sub.add_parser("gap")
    gp.add_argument("controls", type=Path)
    gp.add_argument("--by", choices=["function", "theme"], default="function")
    gp.set_defaults(func=cmd_gap)
    t = sub.add_parser("test")
    t.add_argument("changes", type=Path)
    t.set_defaults(func=cmd_test)
    a = ap.parse_args()
    return a.func(a)


if __name__ == "__main__":
    sys.exit(main())
