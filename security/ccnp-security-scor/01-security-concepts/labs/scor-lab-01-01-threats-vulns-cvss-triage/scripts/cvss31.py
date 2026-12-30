#!/usr/bin/env python3
"""CVSS v3.1 base-score calculator (FIRST specification, section 7 formulas).

Usage:
    python3 cvss31.py "CVSS:3.1/AV:N/AC:L/PR:N/UI:N/S:U/C:H/I:H/A:H"
    python3 cvss31.py --explain "CVSS:3.1/AV:A/AC:H/PR:L/UI:R/S:C/C:L/I:L/A:N"

Only the eight base metrics are evaluated. Lab use only.
"""
from __future__ import annotations

import argparse
import math
import sys

WEIGHTS = {
    "AV": {"N": 0.85, "A": 0.62, "L": 0.55, "P": 0.2},
    "AC": {"L": 0.77, "H": 0.44},
    "UI": {"N": 0.85, "R": 0.62},
    "C": {"H": 0.56, "L": 0.22, "N": 0.0},
    "I": {"H": 0.56, "L": 0.22, "N": 0.0},
    "A": {"H": 0.56, "L": 0.22, "N": 0.0},
}
# Privileges Required depends on Scope
PR = {"U": {"N": 0.85, "L": 0.62, "H": 0.27}, "C": {"N": 0.85, "L": 0.68, "H": 0.5}}
REQUIRED = ("AV", "AC", "PR", "UI", "S", "C", "I", "A")


def roundup(value: float) -> float:
    """Round up to one decimal as defined in CVSS v3.1 Appendix A (avoids float artefacts)."""
    as_int = round(value * 100000)
    if as_int % 10000 == 0:
        return as_int / 100000.0
    return (math.floor(as_int / 10000) + 1) / 10.0


def parse(vector: str) -> dict[str, str]:
    parts = vector.strip().split("/")
    if not parts or parts[0] != "CVSS:3.1":
        raise ValueError("vector must start with CVSS:3.1/")
    metrics = {}
    for p in parts[1:]:
        key, _, val = p.partition(":")
        metrics[key] = val
    missing = [m for m in REQUIRED if m not in metrics]
    if missing:
        raise ValueError(f"missing base metric(s): {', '.join(missing)}")
    return metrics


def base_score(vector: str) -> tuple[float, dict[str, float]]:
    m = parse(vector)
    scope = m["S"]
    if scope not in ("U", "C"):
        raise ValueError("S must be U or C")
    iss = 1 - (1 - WEIGHTS["C"][m["C"]]) * (1 - WEIGHTS["I"][m["I"]]) * (1 - WEIGHTS["A"][m["A"]])
    if scope == "U":
        impact = 6.42 * iss
    else:
        impact = 7.52 * (iss - 0.029) - 3.25 * (iss - 0.02) ** 15
    exploitability = 8.22 * WEIGHTS["AV"][m["AV"]] * WEIGHTS["AC"][m["AC"]] * PR[scope][m["PR"]] * WEIGHTS["UI"][m["UI"]]
    if impact <= 0:
        score = 0.0
    elif scope == "U":
        score = roundup(min(impact + exploitability, 10))
    else:
        score = roundup(min(1.08 * (impact + exploitability), 10))
    return score, {"ISS": iss, "Impact": impact, "Exploitability": exploitability}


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


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("vectors", nargs="+")
    ap.add_argument("--explain", action="store_true", help="print ISS, impact and exploitability sub-scores")
    args = ap.parse_args(argv)
    rc = 0
    for v in args.vectors:
        try:
            score, parts = base_score(v)
        except (ValueError, KeyError) as exc:
            print(f"ERROR {v}: {exc}", file=sys.stderr)
            rc = 1
            continue
        line = f"{score:4.1f} {severity(score):8} {v}"
        if args.explain:
            line += "  (ISS={ISS:.4f} impact={Impact:.4f} exploitability={Exploitability:.4f})".format(**parts)
        print(line)
    return rc


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
