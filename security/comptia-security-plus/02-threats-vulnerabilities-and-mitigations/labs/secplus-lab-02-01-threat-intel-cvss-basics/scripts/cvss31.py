#!/usr/bin/env python3
"""CVSS v3.1 base-score calculator and finding prioritiser (lab tool, stdlib only).

Implements the base-metric equations of the FIRST CVSS v3.1 specification, including the
v3.1 Roundup function. Temporal and environmental metrics are deliberately left out.

Usage:
  python3 cvss31.py "CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H"
  python3 cvss31.py --csv ../data/findings.csv
"""
from __future__ import annotations

import argparse
import csv
import math
import sys

W = {
    "AV": {"N": 0.85, "A": 0.62, "L": 0.55, "P": 0.2},
    "AC": {"L": 0.77, "H": 0.44},
    "UI": {"N": 0.85, "R": 0.62},
    "C": {"H": 0.56, "L": 0.22, "N": 0.0},
    "I": {"H": 0.56, "L": 0.22, "N": 0.0},
    "A": {"H": 0.56, "L": 0.22, "N": 0.0},
}
PR_U = {"N": 0.85, "L": 0.62, "H": 0.27}
PR_C = {"N": 0.85, "L": 0.68, "H": 0.5}
REQUIRED = ("AV", "AC", "PR", "UI", "S", "C", "I", "A")


def roundup(value: float) -> float:
    """CVSS v3.1 Roundup: smallest number with one decimal >= value, float-safe."""
    int_input = round(value * 100000)
    if int_input % 10000 == 0:
        return int_input / 100000.0
    return (math.floor(int_input / 10000) + 1) / 10.0


def parse(vector: str) -> dict[str, str]:
    parts = vector.strip().split("/")
    if not parts or parts[0] != "CVSS:3.1":
        raise ValueError(f"not a CVSS:3.1 vector: {vector!r}")
    metrics = {}
    for p in parts[1:]:
        if ":" not in p:
            raise ValueError(f"malformed metric {p!r}")
        k, v = p.split(":", 1)
        if k in metrics:
            raise ValueError(f"metric {k} repeated")
        metrics[k] = v
    missing = [k for k in REQUIRED if k not in metrics]
    if missing:
        raise ValueError(f"missing base metric(s): {', '.join(missing)}")
    if metrics["S"] not in ("U", "C"):
        raise ValueError("S must be U or C")
    for k in ("AV", "AC", "UI", "C", "I", "A"):
        if metrics[k] not in W[k]:
            raise ValueError(f"invalid value {k}:{metrics[k]}")
    if metrics["PR"] not in PR_U:
        raise ValueError(f"invalid value PR:{metrics['PR']}")
    return metrics


def base_score(vector: str) -> tuple[float, float, float]:
    m = parse(vector)
    changed = m["S"] == "C"
    iss = 1 - (1 - W["C"][m["C"]]) * (1 - W["I"][m["I"]]) * (1 - W["A"][m["A"]])
    if changed:
        impact = 7.52 * (iss - 0.029) - 3.25 * (iss - 0.02) ** 15
    else:
        impact = 6.42 * iss
    pr = (PR_C if changed else PR_U)[m["PR"]]
    expl = 8.22 * W["AV"][m["AV"]] * W["AC"][m["AC"]] * pr * W["UI"][m["UI"]]
    if impact <= 0:
        score = 0.0
    elif changed:
        score = roundup(min(1.08 * (impact + expl), 10))
    else:
        score = roundup(min(impact + expl, 10))
    return score, round(impact, 1), round(expl, 1)


def severity(score: float) -> str:
    if score == 0:
        return "None"
    if score < 4.0:
        return "Low"
    if score < 7.0:
        return "Medium"
    if score < 9.0:
        return "High"
    return "Critical"


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("vector", nargs="?")
    ap.add_argument("--csv", help="CSV with columns id,asset,exposure,exploited,vector")
    args = ap.parse_args()
    if args.vector:
        s, imp, ex = base_score(args.vector)
        print(f"{args.vector}\n  base={s} severity={severity(s)} impact={imp} exploitability={ex}")
        return 0
    if not args.csv:
        ap.error("give a vector or --csv")
    rows, errors = [], 0
    with open(args.csv, newline="", encoding="utf-8") as fh:
        for r in csv.DictReader(fh):
            try:
                s, _, _ = base_score(r["vector"])
            except ValueError as exc:
                print(f"ERROR {r['id']}: {exc}", file=sys.stderr)
                errors += 1
                continue
            # Prioritisation: CVSS is severity, not risk. Known exploitation and exposure move a finding up.
            boost = (2.0 if r["exploited"] == "yes" else 0.0) + (1.0 if r["exposure"] == "internet" else 0.0)
            rows.append((s + boost, s, r))
    print(f"{'rank':<5}{'id':<16}{'asset':<10}{'base':>5} {'sev':<9}{'expl':<5}{'exposure':<10}priority")
    for i, (p, s, r) in enumerate(sorted(rows, key=lambda t: (-t[0], t[2]['id'])), 1):
        print(f"{i:<5}{r['id']:<16}{r['asset']:<10}{s:>5} {severity(s):<9}{r['exploited']:<5}{r['exposure']:<10}{p:.1f}")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
