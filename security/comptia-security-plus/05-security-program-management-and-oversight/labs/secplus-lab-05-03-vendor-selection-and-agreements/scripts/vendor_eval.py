#!/usr/bin/env python3
"""Evaluate RFP responses: knock-out due diligence, conflict-of-interest recusal, weighted scoring,
3-year total cost of ownership (TCO), ROI and vendor lock-in flags.

Usage:
    python3 vendor_eval.py DATA_DIR [--benefit USD_PER_YEAR] [--today YYYY-MM-DD]

DATA_DIR must contain criteria.csv, scores.csv, facts.csv and coi.csv (see the lab README).
Standard library only.
"""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import sys
from pathlib import Path

ALLOWED_REGIONS = {"EU", "UK"}  # geography/jurisdiction rule from the procurement policy
ATTESTATION_MAX_AGE_DAYS = 365


def read(path: Path) -> list[dict[str, str]]:
    with path.open(newline="", encoding="utf-8") as fh:
        return [{k.strip(): (v or "").strip() for k, v in r.items()} for r in csv.DictReader(fh)]


def knockouts(f: dict[str, str], today: dt.date) -> list[str]:
    fails = []
    if f["monitoring_24x7"].lower() != "yes":
        fails.append("no 24x7 monitoring")
    if f["data_region"] not in ALLOWED_REGIONS:
        fails.append(f"data stored in {f['data_region']} (allowed: {', '.join(sorted(ALLOWED_REGIONS))})")
    att_ok = False
    if f.get("soc2_type2_period_end"):
        age = (today - dt.date.fromisoformat(f["soc2_type2_period_end"])).days
        att_ok = age <= ATTESTATION_MAX_AGE_DAYS
    if f.get("iso27001_expiry") and dt.date.fromisoformat(f["iso27001_expiry"]) >= today:
        att_ok = True
    if not att_ok:
        fails.append("no current independent attestation (SOC 2 Type II <= 12 months old or valid ISO/IEC 27001)")
    if f["right_to_audit"].lower() != "yes":
        fails.append("refuses right-to-audit clause")
    return fails


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    ap.add_argument("data", type=Path)
    ap.add_argument("--benefit", type=float, default=200000.0,
                    help="expected annual benefit (e.g. ALE reduction) in USD, for ROI")
    ap.add_argument("--today", type=dt.date.fromisoformat, default=dt.date.today())
    args = ap.parse_args()

    criteria = {c["criterion"]: float(c["weight"]) for c in read(args.data / "criteria.csv")}
    if abs(sum(criteria.values()) - 100) > 0.01:
        print(f"ERROR: criteria weights add up to {sum(criteria.values())}, not 100")
        return 2
    facts = {f["vendor"]: f for f in read(args.data / "facts.csv")}
    coi = {(c["evaluator"], c["vendor"]): c["relationship"] for c in read(args.data / "coi.csv")}
    scores = read(args.data / "scores.csv")

    print("== Conflict of interest")
    for (ev, ven), rel in sorted(coi.items()):
        print(f"   {ev} recused from scoring {ven}: {rel}")
    if not coi:
        print("   none declared")

    print("== Due diligence knock-outs")
    eligible = []
    for ven, f in facts.items():
        fails = knockouts(f, args.today)
        print(f"   {ven:14} {'FAIL: ' + '; '.join(fails) if fails else 'pass'}")
        if not fails:
            eligible.append(ven)

    print("== Weighted score (0-5 scale -> 0-100), recused evaluators excluded")
    totals: dict[str, float] = {}
    for ven in facts:
        total = 0.0
        for crit, weight in criteria.items():
            vals = [float(s["score"]) for s in scores if s["vendor"] == ven and s["criterion"] == crit
                    and (s["evaluator"], ven) not in coi]
            if not vals:
                print(f"   WARN {ven}: no valid scores for {crit}")
                continue
            total += weight * (sum(vals) / len(vals)) / 5
        totals[ven] = total

    print(f"   {'Vendor':14} {'Score':>6} {'3y TCO':>10} {'ROI':>7}  Lock-in  Eligible")
    for ven in sorted(facts, key=lambda v: -totals[v]):
        f = facts[ven]
        tco = sum(float(f[k]) for k in ("price_y1", "price_y2", "price_y3", "onboarding", "exit_cost"))
        tco += float(f["internal_fte"]) * float(f["fte_cost"]) * 3
        roi = (args.benefit * 3 - tco) / tco
        lock = []
        if f["proprietary_format"].lower() == "yes":
            lock.append("proprietary data")
        if float(f["exit_cost"]) > 0.25 * float(f["price_y1"]):
            lock.append("high exit cost")
        if int(f["min_term_years"]) > 3:
            lock.append(f"{f['min_term_years']}-year term")
        print(f"   {ven:14} {totals[ven]:>6.1f} {tco:>10,.0f} {roi:>7.0%}  {', '.join(lock) or 'low':7}  "
              f"{'yes' if ven in eligible else 'no'}")
    if eligible:
        best = max(eligible, key=lambda v: totals[v])
        print(f"== Recommendation: {best} (highest weighted score among vendors that passed due diligence)")
    else:
        print("== Recommendation: none — no vendor passed due diligence; re-tender")
    return 0


if __name__ == "__main__":
    sys.exit(main())
