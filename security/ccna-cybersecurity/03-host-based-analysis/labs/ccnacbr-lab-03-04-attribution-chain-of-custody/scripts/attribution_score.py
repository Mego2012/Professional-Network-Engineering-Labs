#!/usr/bin/env python3
"""Compare a case's observed TTPs, infrastructure and tool marks with threat-actor profiles (lab 03-04).

Prints overlap per profile and a qualitative confidence band. This is a teaching aid: real attribution weighs
source reliability, exclusivity of each indicator and the possibility of shared tools or false flags.
Usage: python3 attribution_score.py case-ttps.json actor-profiles.json
"""
from __future__ import annotations

import ipaddress
import json
import sys


def infra_hit(item: str, profile: list[str]) -> bool:
    for p in profile:
        if "/" in p:
            try:
                if ipaddress.ip_address(item) in ipaddress.ip_network(p):
                    return True
            except ValueError:
                continue
        elif item == p:
            return True
    return False


def main() -> None:
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    case = json.load(open(sys.argv[1]))
    actors = {k: v for k, v in json.load(open(sys.argv[2])).items() if not k.startswith("_")}
    obs = set(case["observed_ttps"])
    for name, p in actors.items():
        shared = sorted(obs & set(p["ttps"]))
        jacc = len(shared) / len(obs | set(p["ttps"]))
        infra = [i for i in case["infrastructure"] if infra_hit(i, p["infrastructure"])]
        marks = sorted(set(case["tool_marks"]) & set(p["tool_marks"]))
        score = jacc + 0.25 * bool(infra) + 0.25 * bool(marks)
        band = "moderate" if score >= 0.6 else "low" if score >= 0.3 else "very low"
        print(f"{name:10} TTP overlap {len(shared)}/{len(obs)} (Jaccard {jacc:.2f}) {shared}")
        print(f"{'':10} infrastructure {infra or '-'}  tool marks {marks or '-'}  -> score {score:.2f} confidence {band}")
    unexplained = sorted(obs - set().union(*(set(p["ttps"]) for p in actors.values())))
    print(f"TTPs matching no profile: {unexplained or '-'}")


if __name__ == "__main__":
    main()
