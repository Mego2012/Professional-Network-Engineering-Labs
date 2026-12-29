#!/usr/bin/env python3
"""Qualitative risk register: score = likelihood x impact, heat map, CIA and treatment summary.

Lab ccnacbr-lab-01-01. Standard library only.

Usage:
  python3 risk_register.py ../data/risk-register.csv
  python3 risk_register.py ../data/risk-register.csv --after R02:2:5 --after R08:1:4   # residual risk
Each --after ID:L:I replaces likelihood/impact after a control is applied.
"""
from __future__ import annotations

import argparse
import csv
import sys

BANDS = [(15, "HIGH"), (8, "MEDIUM"), (1, "LOW")]
TREATMENTS = {"mitigate", "transfer", "avoid", "accept"}


def band(score: int) -> str:
    return next(name for floor, name in BANDS if score >= floor)


def load(path: str) -> list[dict]:
    with open(path, newline="", encoding="utf-8") as fh:
        rows = list(csv.DictReader(fh))
    errors = []
    for r in rows:
        for key in ("likelihood", "impact"):
            if not r[key].isdigit() or not 1 <= int(r[key]) <= 5:
                errors.append(f"{r['id']}: {key} must be 1-5, got {r[key]!r}")
        if r["treatment"] not in TREATMENTS:
            errors.append(f"{r['id']}: treatment must be one of {sorted(TREATMENTS)}, got {r['treatment']!r}")
        if not r["cia"] or set(r["cia"]) - set("CIA"):
            errors.append(f"{r['id']}: cia must use only the letters C, I, A")
        if r["treatment"] == "accept" and int(r.get("impact") or 0) >= 4:
            errors.append(f"{r['id']}: accepting an impact-{r['impact']} risk needs a risk owner sign-off")
    if errors:
        print("\n".join("error: " + e for e in errors), file=sys.stderr)
        sys.exit(1)
    return rows


def heat_map(rows: list[dict]) -> None:
    grid = {(int(r["likelihood"]), int(r["impact"])): [] for r in rows}
    for r in rows:
        grid[(int(r["likelihood"]), int(r["impact"]))].append(r["id"])
    print("\nHeat map (rows = likelihood, columns = impact)")
    print("     " + "".join(f"{i:^10}" for i in range(1, 6)))
    for lik in range(5, 0, -1):
        cells = [",".join(grid.get((lik, imp), [])) or "." for imp in range(1, 6)]
        print(f"  {lik}  " + "".join(f"{c:^10}" for c in cells))


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("csv")
    ap.add_argument("--after", action="append", default=[], help="ID:likelihood:impact after controls")
    args = ap.parse_args()
    rows = load(args.csv)
    after = {}
    for item in args.after:
        rid, lik, imp = item.split(":")
        after[rid] = (int(lik), int(imp))
    print(f"{'id':4} {'score':>5} {'band':7} {'CIA':4} {'treatment':9} asset")
    for r in sorted(rows, key=lambda r: int(r["likelihood"]) * int(r["impact"]), reverse=True):
        s = int(r["likelihood"]) * int(r["impact"])
        line = f"{r['id']:4} {s:>5} {band(s):7} {r['cia']:4} {r['treatment']:9} {r['asset']}"
        if r["id"] in after:
            lik, imp = after[r["id"]]
            line += f"   -> residual {lik * imp} {band(lik * imp)}"
        print(line)
    heat_map(rows)
    for letter, name in (("C", "confidentiality"), ("I", "integrity"), ("A", "availability")):
        ids = [r["id"] for r in rows if letter in r["cia"]]
        print(f"{name:16} {len(ids)} risks: {', '.join(ids)}")


if __name__ == "__main__":
    main()
