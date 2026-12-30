#!/usr/bin/env python3
"""Weighted architecture decision matrix for Security+ lab 03-01.

  arch_matrix.py <models.yaml> <workloads.yaml> [--explain <workload>]

For each workload, models that violate a hard requirement are excluded (air-gapped needs no internet;
serverless needs no long-running state; data residency 'in-country' excludes models scored < 4 on sovereignty).
The remaining models are ranked by sum(weight x score) normalised to 100. Requires PyYAML.
"""
from __future__ import annotations

import sys

import yaml


def excluded(model: str, prof: dict, cons: dict, hard: dict) -> str | None:
    for k, v in cons.get(model, {}).items():
        if k in hard and hard[k] != v:
            return f"needs {k}={v}"
    if hard.get("data_residency") == "in-country" and prof["sovereignty"] < 4:
        return "data residency not assured"
    if hard.get("internet") is False and model != "air-gapped" and model not in ("on-premises", "private-cloud"):
        return "requires internet-connected provider"
    return None


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        print(__doc__)
        return 2
    m = yaml.safe_load(open(argv[0], encoding="utf-8"))
    wl = yaml.safe_load(open(argv[1], encoding="utf-8"))["workloads"]
    explain = argv[3] if len(argv) > 3 and argv[2] == "--explain" else None
    for w in wl:
        if explain and w["name"] != explain:
            continue
        wsum = sum(w["weights"].values())
        rows, out = [], []
        for name, prof in m["models"].items():
            why = excluded(name, prof, m.get("constraints", {}), w["hard"])
            if why:
                out.append(f"{name} ({why})")
                continue
            score = sum(wt * prof[k] for k, wt in w["weights"].items()) / (5 * wsum) * 100
            rows.append((score, name))
        rows.sort(reverse=True)
        print(f"{w['name']} [{w['classification']}]")
        for s, n in rows[:3]:
            print(f"   {s:5.1f}  {n}")
        if out:
            print("   excluded: " + "; ".join(out))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
