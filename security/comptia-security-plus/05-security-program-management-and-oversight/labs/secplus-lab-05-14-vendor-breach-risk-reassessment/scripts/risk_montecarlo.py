#!/usr/bin/env python3
"""Monte Carlo comparison of risk treatment options (accept, mitigate, transfer, avoid).

Usage:
    python3 risk_montecarlo.py OPTIONS.json [--trials 20000] [--seed 42] [--appetite-p90 600000]

Each option in OPTIONS.json:
    {"name": "...", "treatment": "accept|mitigate|transfer|avoid", "annual_cost": 0,
     "frequency": 0.3,                                  # expected events per year (Poisson)
     "loss": {"min": 100000, "mode": 400000, "max": 2500000},   # triangular loss per event
     "insurance": {"deductible": 100000, "limit": 1000000}}      # only for transfer (annual aggregate limit)
Annual cost = retained losses + annual_cost (premium, control or switching cost).
The single-point ALE (frequency x mode loss) is printed next to the simulated mean to show why ranges matter.
Standard library only.
"""
from __future__ import annotations

import argparse
import json
import random
import statistics
import sys
from pathlib import Path


def poisson(rng: random.Random, lam: float) -> int:
    n, t = 0, rng.expovariate(lam) if lam > 0 else 2.0
    while t < 1.0:
        n += 1
        t += rng.expovariate(lam)
    return n


def simulate(opt: dict, trials: int, rng: random.Random) -> list[float]:
    lo = opt["loss"]
    ins = opt.get("insurance")
    out = []
    for _ in range(trials):
        retained, recovered = 0.0, 0.0
        for _ in range(poisson(rng, opt["frequency"])):
            loss = rng.triangular(lo["min"], lo["max"], lo["mode"])
            if ins:
                claim = min(max(loss - ins["deductible"], 0.0), max(ins["limit"] - recovered, 0.0))
                recovered += claim
                loss -= claim
            retained += loss
        out.append(retained + opt.get("annual_cost", 0))
    return out


def pct(values: list[float], p: float) -> float:
    s = sorted(values)
    return s[min(len(s) - 1, int(p * len(s)))]


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    ap.add_argument("options", type=Path)
    ap.add_argument("--trials", type=int, default=20000)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--appetite-p90", type=float, default=600000)
    a = ap.parse_args()
    opts = json.loads(a.options.read_text(encoding="utf-8"))
    print(f"{a.trials} simulated years per option, seed {a.seed}; appetite: P90 annual cost <= {a.appetite_p90:,.0f}")
    print(f"{'Option':28} {'Treatment':9} {'Point ALE':>10} {'Mean':>10} {'P90':>10} {'P99':>11}  Within appetite")
    for opt in opts:
        rng = random.Random(a.seed)  # noqa: S311 — same random stream per option for a fair comparison
        sims = simulate(opt, a.trials, rng)
        point = opt["frequency"] * opt["loss"]["mode"] + opt.get("annual_cost", 0)
        p90 = pct(sims, 0.90)
        print(f"{opt['name'][:28]:28} {opt['treatment']:9} {point:>10,.0f} {statistics.mean(sims):>10,.0f} "
              f"{p90:>10,.0f} {pct(sims, 0.99):>11,.0f}  {'yes' if p90 <= a.appetite_p90 else 'NO'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
