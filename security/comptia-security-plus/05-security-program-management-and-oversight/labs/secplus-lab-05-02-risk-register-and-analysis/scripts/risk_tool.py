#!/usr/bin/env python3
"""Risk register, quantitative risk (SLE/ALE/ARO) and BIA checks for the Security+ 5.2 labs.

Subcommands:
    register REGISTER.csv [--assets ASSETS.csv] [--appetite APPETITE.csv] [--today YYYY-MM-DD] [--heatmap]
    ale QUANT.csv
    bia BIA.csv

Scoring model (the lab's risk methodology): likelihood and impact on a 1-5 scale, score = L x I.
Bands: 1-4 Low, 5-9 Medium, 10-15 High, 16-25 Critical. Standard library only.
"""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import sys
from pathlib import Path

CATEGORIES = {"operational", "technical", "compliance", "financial", "strategic", "reputational", "third-party"}
TREATMENTS = {"mitigate", "transfer", "accept", "avoid"}


def band(score: int) -> str:
    if score >= 16:
        return "Critical"
    if score >= 10:
        return "High"
    if score >= 5:
        return "Medium"
    return "Low"


def read(path: Path) -> list[dict[str, str]]:
    with path.open(newline="", encoding="utf-8") as fh:
        return [{k.strip(): (v or "").strip() for k, v in row.items()} for row in csv.DictReader(fh)]


def as_int(row: dict[str, str], key: str) -> int | None:
    try:
        value = int(row.get(key, ""))
    except ValueError:
        return None
    return value if 1 <= value <= 5 else None


def cmd_register(args: argparse.Namespace) -> int:
    rows = read(args.register)
    assets = {a["asset_id"]: a for a in read(args.assets)} if args.assets else {}
    appetite = {a["category"]: int(a["max_residual_score"]) for a in read(args.appetite)} if args.appetite else {}
    findings: list[str] = []
    heat = [[0] * 5 for _ in range(5)]
    print(f"{'ID':6} {'Category':13} {'Owner':22} {'Inh':>3} {'Band':8} {'Res':>3} {'Band':8} Treatment")
    for r in rows:
        rid = r.get("risk_id", "?")
        li, im = as_int(r, "likelihood"), as_int(r, "impact")
        rl, ri = as_int(r, "residual_likelihood"), as_int(r, "residual_impact")
        if None in (li, im, rl, ri):
            findings.append(f"ERROR {rid}: likelihood/impact values must be integers 1-5")
            continue
        inherent, residual = li * im, rl * ri
        heat[5 - li][im - 1] += 1
        owner = r.get("owner", "")
        print(f"{rid:6} {r.get('category', ''):13} {owner or '-':22} {inherent:>3} {band(inherent):8} "
              f"{residual:>3} {band(residual):8} {r.get('treatment', '')}")
        if not owner:
            findings.append(f"ERROR {rid}: no risk owner — nobody is accountable for treatment")
        elif assets and r.get("asset_id") in assets and assets[r["asset_id"]].get("owner") != owner:
            findings.append(f"WARN  {rid}: owner '{owner}' differs from asset owner "
                            f"'{assets[r['asset_id']].get('owner')}' — confirm stakeholder ownership")
        if assets and r.get("asset_id") not in assets:
            findings.append(f"ERROR {rid}: asset {r.get('asset_id')} is not in the asset inventory")
        if r.get("category") not in CATEGORIES:
            findings.append(f"ERROR {rid}: category '{r.get('category')}' not in {sorted(CATEGORIES)}")
        if r.get("treatment") not in TREATMENTS:
            findings.append(f"ERROR {rid}: treatment '{r.get('treatment')}' not in {sorted(TREATMENTS)}")
        if residual > inherent:
            findings.append(f"ERROR {rid}: residual score {residual} is higher than inherent {inherent}")
        if r.get("treatment") == "mitigate" and residual == inherent:
            findings.append(f"WARN  {rid}: 'mitigate' but residual equals inherent — no control effect recorded")
        if not r.get("current_mitigations"):
            findings.append(f"WARN  {rid}: current mitigations not recorded")
        limit = appetite.get(r.get("category", ""))
        if limit is not None and residual > limit:
            approver = r.get("accepted_by", "")
            if r.get("treatment") == "accept" and approver in {"Executive Committee", "Board"}:
                findings.append(f"INFO  {rid}: residual {residual} above appetite {limit}, formally accepted by {approver}")
            else:
                findings.append(f"ERROR {rid}: residual {residual} exceeds {r.get('category')} appetite {limit} — "
                                "treat further or escalate for executive acceptance")
        if r.get("treatment") == "accept" and not r.get("accepted_by"):
            findings.append(f"ERROR {rid}: risk accepted but no acceptance authority recorded")
        try:
            due = dt.date.fromisoformat(r.get("next_review", ""))
            if due < args.today:
                findings.append(f"ERROR {rid}: review overdue since {due}")
        except ValueError:
            findings.append(f"ERROR {rid}: next_review missing or not ISO 8601")
    if args.heatmap:
        print("\nInherent heat map (rows = likelihood 5..1, columns = impact 1..5)")
        for i, line in enumerate(heat):
            print(f"  L{5 - i} | " + " ".join(f"{n:>2}" if n else " ." for n in line))
        print("       " + " ".join(f"I{c}" for c in range(1, 6)))
    print()
    for f in findings:
        print(f)
    errors = sum(1 for f in findings if f.startswith("ERROR"))
    print(f"Result: {len(rows)} risk(s), {errors} error(s), {sum(1 for f in findings if f.startswith('WARN'))} warning(s)")
    return 1 if errors else 0


def cmd_ale(args: argparse.Namespace) -> int:
    print(f"{'ID':6} {'AV':>10} {'EF':>5} {'SLE':>10} {'ARO':>5} {'ALE':>10} | {'ALE after':>10} "
          f"{'Control/yr':>10} {'Net value':>10}  Decision")
    for r in read(args.quant):
        av, ef, aro = float(r["asset_value"]), float(r["exposure_factor"]), float(r["aro"])
        sle = av * ef
        ale = sle * aro
        ale_after = av * float(r.get("ef_after") or ef) * float(r.get("aro_after") or aro)
        cost = float(r.get("control_annual_cost") or 0)
        net = ale - ale_after - cost
        decision = "control pays off" if net > 0 else "control costs more than the risk it removes"
        print(f"{r['risk_id']:6} {av:>10,.0f} {ef:>5.2f} {sle:>10,.0f} {aro:>5.2f} {ale:>10,.0f} | "
              f"{ale_after:>10,.0f} {cost:>10,.0f} {net:>10,.0f}  {decision}")
    print("SLE = AV x EF; ALE = SLE x ARO; net value = ALE before - ALE after - annual control cost")
    return 0


def cmd_bia(args: argparse.Namespace) -> int:
    rows = read(args.bia)
    errors = 0
    rows.sort(key=lambda r: float(r["mtd_hours"]))
    print(f"{'Process':26} {'MTD':>5} {'RTO':>5} {'RPO':>5} {'Backup':>6}  Check")
    for r in rows:
        mtd, rto, rpo = float(r["mtd_hours"]), float(r["rto_hours"]), float(r["rpo_hours"])
        backup = float(r["backup_interval_hours"])
        issues = []
        if rto > mtd:
            issues.append("RTO exceeds MTD")
        if backup > rpo:
            issues.append(f"backup every {backup:g} h cannot meet RPO {rpo:g} h")
        if not r.get("owner"):
            issues.append("no process owner")
        errors += len(issues)
        print(f"{r['process']:26} {mtd:>5g} {rto:>5g} {rpo:>5g} {backup:>6g}  {'; '.join(issues) or 'ok'}")
    print(f"Result: {errors} issue(s); recovery priority = ascending MTD (top row first)")
    return 1 if errors else 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("register")
    p.add_argument("register", type=Path)
    p.add_argument("--assets", type=Path)
    p.add_argument("--appetite", type=Path)
    p.add_argument("--today", type=dt.date.fromisoformat, default=dt.date.today())
    p.add_argument("--heatmap", action="store_true")
    p.set_defaults(func=cmd_register)
    p = sub.add_parser("ale")
    p.add_argument("quant", type=Path)
    p.set_defaults(func=cmd_ale)
    p = sub.add_parser("bia")
    p.add_argument("bia", type=Path)
    p.set_defaults(func=cmd_bia)
    args = ap.parse_args()
    return args.func(args)


if __name__ == "__main__":
    sys.exit(main())
