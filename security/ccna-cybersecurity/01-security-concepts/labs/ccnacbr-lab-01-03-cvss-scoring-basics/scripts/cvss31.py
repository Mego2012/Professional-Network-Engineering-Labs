#!/usr/bin/env python3
"""CVSS v3.1 calculator (base, temporal, environmental) - standard library only.

Written for the academy lab ccnacbr-lab-01-03 to show every intermediate value of the
FIRST CVSS v3.1 equations (specification section 7). It is a teaching tool: compare its results
with the official FIRST calculator (https://www.first.org/cvss/calculator/3.1).

Usage:
  python3 cvss31.py 'CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H'
  python3 cvss31.py --explain 'CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H/E:P/RL:O/RC:C'
  python3 cvss31.py --csv register.csv      # columns: id,vector[,...]; prints a scored table
"""
from __future__ import annotations

import argparse
import csv
import math
import sys

BASE_ORDER = ["AV", "AC", "PR", "UI", "S", "C", "I", "A"]
WEIGHTS = {
    "AV": {"N": 0.85, "A": 0.62, "L": 0.55, "P": 0.2},
    "AC": {"L": 0.77, "H": 0.44},
    "UI": {"N": 0.85, "R": 0.62},
    "CIA": {"H": 0.56, "L": 0.22, "N": 0.0},
    "E": {"X": 1.0, "H": 1.0, "F": 0.97, "P": 0.94, "U": 0.91},
    "RL": {"X": 1.0, "U": 1.0, "W": 0.97, "T": 0.96, "O": 0.95},
    "RC": {"X": 1.0, "C": 1.0, "R": 0.96, "U": 0.92},
    "REQ": {"X": 1.0, "H": 1.5, "M": 1.0, "L": 0.5},
}
ALLOWED = {
    "AV": "NALP", "AC": "LH", "PR": "NLH", "UI": "NR", "S": "UC", "C": "HLN", "I": "HLN", "A": "HLN",
    "E": "XHFPU", "RL": "XUWTO", "RC": "XCRU", "CR": "XHML", "IR": "XHML", "AR": "XHML",
    "MAV": "XNALP", "MAC": "XLH", "MPR": "XNLH", "MUI": "XNR", "MS": "XUC", "MC": "XHLN", "MI": "XHLN",
    "MA": "XHLN",
}


def roundup(value: float) -> float:
    """CVSS v3.1 Roundup: smallest number with one decimal place >= value (spec Appendix A)."""
    int_input = round(value * 100000)
    if int_input % 10000 == 0:
        return int_input / 100000.0
    return (math.floor(int_input / 10000) + 1) / 10.0


def pr_weight(pr: str, scope: str) -> float:
    if pr == "N":
        return 0.85
    if pr == "L":
        return 0.68 if scope == "C" else 0.62
    return 0.5 if scope == "C" else 0.27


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


def parse(vector: str) -> dict[str, str]:
    parts = vector.strip().split("/")
    if not parts or parts[0] not in ("CVSS:3.1", "CVSS:3.0"):
        raise ValueError(f"vector must start with CVSS:3.1/ (got {parts[0]!r})")
    metrics: dict[str, str] = {}
    for part in parts[1:]:
        key, _, val = part.partition(":")
        if key not in ALLOWED or len(val) != 1 or val not in ALLOWED[key]:
            raise ValueError(f"invalid metric {part!r}")
        if key in metrics:
            raise ValueError(f"metric {key} given twice")
        metrics[key] = val
    missing = [m for m in BASE_ORDER if m not in metrics]
    if missing:
        raise ValueError(f"missing base metric(s): {', '.join(missing)}")
    return metrics


def score(vector: str) -> dict[str, float | str]:
    m = parse(vector)
    w = WEIGHTS
    scope = m["S"]
    c, i, a = (w["CIA"][m[k]] for k in ("C", "I", "A"))
    iss = 1 - (1 - c) * (1 - i) * (1 - a)
    impact = 6.42 * iss if scope == "U" else 7.52 * (iss - 0.029) - 3.25 * (iss - 0.02) ** 15
    expl = 8.22 * w["AV"][m["AV"]] * w["AC"][m["AC"]] * pr_weight(m["PR"], scope) * w["UI"][m["UI"]]
    if impact <= 0:
        base = 0.0
    elif scope == "U":
        base = roundup(min(impact + expl, 10))
    else:
        base = roundup(min(1.08 * (impact + expl), 10))

    e, rl, rc = (w[k][m.get(k, "X")] for k in ("E", "RL", "RC"))
    temporal = roundup(base * e * rl * rc)

    def mod(key: str) -> str:
        val = m.get("M" + key, "X")
        return m[key] if val == "X" else val

    mscope = mod("S")
    cr, ir, ar = (w["REQ"][m.get(k, "X")] for k in ("CR", "IR", "AR"))
    mc, mi, ma = (w["CIA"][mod(k)] for k in ("C", "I", "A"))
    miss = min(1 - (1 - cr * mc) * (1 - ir * mi) * (1 - ar * ma), 0.915)
    if mscope == "U":
        mimpact = 6.42 * miss
    else:
        mimpact = 7.52 * (miss - 0.029) - 3.25 * (miss * 0.9731 - 0.02) ** 13
    mexpl = 8.22 * w["AV"][mod("AV")] * w["AC"][mod("AC")] * pr_weight(mod("PR"), mscope) * w["UI"][mod("UI")]
    if mimpact <= 0:
        env = 0.0
    elif mscope == "U":
        env = roundup(roundup(min(mimpact + mexpl, 10)) * e * rl * rc)
    else:
        env = roundup(roundup(min(1.08 * (mimpact + mexpl), 10)) * e * rl * rc)

    return {
        "iss": iss, "impact": impact, "exploitability": expl, "base": base, "base_severity": severity(base),
        "temporal": temporal, "temporal_severity": severity(temporal), "miss": miss, "modified_impact": mimpact,
        "modified_exploitability": mexpl, "environmental": env, "environmental_severity": severity(env),
    }


def explain(vector: str) -> None:
    r = score(vector)
    print(f"Vector                  {vector}")
    print(f"ISS                     {r['iss']:.4f}")
    print(f"Impact                  {r['impact']:.4f}")
    print(f"Exploitability          {r['exploitability']:.4f}")
    print(f"Base score              {r['base']:.1f} ({r['base_severity']})")
    print(f"Temporal score          {r['temporal']:.1f} ({r['temporal_severity']})")
    print(f"MISS                    {r['miss']:.4f}")
    print(f"Modified impact         {r['modified_impact']:.4f}")
    print(f"Modified exploitability {r['modified_exploitability']:.4f}")
    print(f"Environmental score     {r['environmental']:.1f} ({r['environmental_severity']})")


def score_csv(path: str) -> int:
    errors = 0
    with open(path, newline="", encoding="utf-8") as fh:
        rows = list(csv.DictReader(fh))
    width = max([14] + [len(r.get("id") or "") + 1 for r in rows])
    print(f"{'id':<{width}} {'base':>5} {'temp':>5} {'env':>5}  severity(env)  vector")
    for row in rows:
        try:
            r = score(row["vector"])
        except (ValueError, KeyError) as exc:
            errors += 1
            print(f"{row.get('id', '?'):<{width}} ERROR {exc}")
            continue
        print(f"{row['id']:<{width}} {r['base']:>5.1f} {r['temporal']:>5.1f} {r['environmental']:>5.1f}  "
              f"{r['environmental_severity']:<13}  {row['vector']}")
    return 1 if errors else 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("vector", nargs="?", help="CVSS:3.1 vector string")
    ap.add_argument("--explain", action="store_true", help="print every intermediate value")
    ap.add_argument("--csv", help="CSV file with columns id,vector")
    args = ap.parse_args()
    if args.csv:
        return score_csv(args.csv)
    if not args.vector:
        ap.error("give a vector or --csv")
    try:
        if args.explain:
            explain(args.vector)
        else:
            r = score(args.vector)
            print(f"base {r['base']:.1f} {r['base_severity']} | temporal {r['temporal']:.1f} | "
                  f"environmental {r['environmental']:.1f} {r['environmental_severity']}")
    except ValueError as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
