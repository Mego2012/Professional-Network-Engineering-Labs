#!/usr/bin/env python3
"""Third-party risk monitoring helpers.

Subcommands:
    sla --month YYYY-MM --ours OUTAGES.csv --vendor VENDOR_REPORT.csv [--sla 99.9] [--slo 99.95] [--fee 10000]
        Availability by the contract's rules from our own monitoring vs the vendor's report, error budget,
        service credits. Maintenance is excluded only if announced >= 5 days ahead and inside the window
        Sunday 01:00-05:00 UTC (MSA schedule 2 of the lab).
    registry REGISTRY.csv [--today YYYY-MM-DD]
        Vendor registry hygiene: owner, tier-based assessment cycle, attestation age, pentest evidence,
        right to audit, contract end, exit plan.
    questionnaire RESPONSES.csv
        Weighted vendor-assessment questionnaire score per domain.
Standard library only.
"""
from __future__ import annotations

import argparse
import calendar
import csv
import datetime as dt
import sys
from collections import defaultdict
from pathlib import Path

CREDITS = [(99.0, 50), (99.5, 25), (99.9, 10)]  # availability below X% -> credit Y% of monthly fee
ASSESS_DAYS = {"1": 366, "2": 731, "3": 1096}


def read(path: Path) -> list[dict[str, str]]:
    with path.open(newline="", encoding="utf-8") as fh:
        return [{k.strip(): (v or "").strip() for k, v in r.items() if k} for r in csv.DictReader(fh)]


def ts(text: str) -> dt.datetime:
    return dt.datetime.fromisoformat(text.replace("Z", "+00:00"))


def merge(intervals: list[tuple[dt.datetime, dt.datetime]]) -> list[tuple[dt.datetime, dt.datetime]]:
    out: list[tuple[dt.datetime, dt.datetime]] = []
    for s, e in sorted(intervals):
        if out and s <= out[-1][1]:
            out[-1] = (out[-1][0], max(out[-1][1], e))
        else:
            out.append((s, e))
    return out


def minutes(iv: list[tuple[dt.datetime, dt.datetime]]) -> float:
    return sum((e - s).total_seconds() for s, e in iv) / 60


def excluded_maintenance(row: dict[str, str]) -> tuple[bool, str]:
    start, end = ts(row["start"]), ts(row["end"])
    announced = ts(row["announced_on"]) if row.get("announced_on") else None
    if announced is None or (start - announced).days < 5:
        return False, "not announced 5 days ahead"
    in_window = start.weekday() == 6 and start.hour >= 1 and end <= start.replace(hour=5, minute=0, second=0)
    return (True, "valid maintenance") if in_window else (False, "outside the Sunday 01:00-05:00 window")


def cmd_sla(a: argparse.Namespace) -> int:
    year, month = map(int, a.month.split("-"))
    total = calendar.monthrange(year, month)[1] * 24 * 60
    vendor = read(a.vendor)
    ours = merge([(ts(r["start"]), ts(r["end"])) for r in read(a.ours)])
    valid_maint = []
    print("Vendor-classified maintenance:")
    for r in vendor:
        if r["classification"] == "maintenance":
            ok, why = excluded_maintenance(r)
            print(f"  {r['start']} -> {r['end']}: {why}")
            if ok:
                valid_maint.append((ts(r["start"]), ts(r["end"])))
    valid_maint = merge(valid_maint)
    # downtime we observed minus valid maintenance
    down = []
    for s, e in ours:
        pieces = [(s, e)]
        for ms, me in valid_maint:
            nxt = []
            for ps, pe in pieces:
                if me <= ps or ms >= pe:
                    nxt.append((ps, pe))
                    continue
                if ps < ms:
                    nxt.append((ps, ms))
                if me < pe:
                    nxt.append((me, pe))
            pieces = nxt
        down += pieces
    eligible = total - minutes(valid_maint)
    ours_av = 100 * (1 - minutes(down) / eligible)
    vendor_inc = merge([(ts(r["start"]), ts(r["end"])) for r in vendor if r["classification"] == "incident"])
    vendor_maint_all = merge([(ts(r["start"]), ts(r["end"])) for r in vendor if r["classification"] == "maintenance"])
    vendor_av = 100 * (1 - minutes(vendor_inc) / (total - minutes(vendor_maint_all)))
    budget = eligible * (1 - a.slo / 100)
    credit = next((c for limit, c in CREDITS if ours_av < limit), 0)
    print(f"Month {a.month}: {total} minutes, valid maintenance {minutes(valid_maint):.0f} min")
    print(f"Vendor report : downtime {minutes(vendor_inc):6.0f} min, availability {vendor_av:.3f}%")
    print(f"Our monitoring: downtime {minutes(down):6.0f} min, availability {ours_av:.3f}%")
    print(f"SLA {a.sla}% -> {'MET' if ours_av >= a.sla else 'BREACHED'}; "
          f"SLO {a.slo}% error budget {budget:.0f} min, used {minutes(down):.0f} min "
          f"({minutes(down) / budget:.0%})")
    print(f"Service credit: {credit}% of fee = {a.fee * credit / 100:,.0f}")
    return 0 if ours_av >= a.sla else 1


def cmd_registry(a: argparse.Namespace) -> int:
    issues = 0
    for v in read(a.registry):
        probs = []
        tier = v["tier"]
        if not v["owner"]:
            probs.append("no business owner")
        last = dt.date.fromisoformat(v["last_assessment"]) if v["last_assessment"] else None
        if last is None or (a.today - last).days > ASSESS_DAYS[tier]:
            probs.append(f"vendor assessment overdue for tier {tier}")
        soc2 = dt.date.fromisoformat(v["soc2_period_end"]) if v["soc2_period_end"] else None
        iso = dt.date.fromisoformat(v["iso27001_expiry"]) if v["iso27001_expiry"] else None
        if tier in "12" and not ((soc2 and (a.today - soc2).days <= 365) or (iso and iso >= a.today)):
            probs.append("no current compliance attestation")
        if tier == "1":
            pt = v["pentest_summary_date"]
            if not pt or (a.today - dt.date.fromisoformat(pt)).days > 365:
                probs.append("no penetration-test summary in the last 12 months")
            if v["right_to_audit"] != "yes":
                probs.append("tier 1 without right-to-audit clause")
            if v["exit_plan"] != "yes":
                probs.append("tier 1 without exit plan (lock-in)")
        end = dt.date.fromisoformat(v["contract_end"])
        if (end - a.today).days < 0:
            probs.append(f"contract expired {end} — service running without a contract")
        elif (end - a.today).days <= 90:
            probs.append(f"contract ends {end}: renew, re-tender or exit decision due")
        issues += len(probs)
        print(f"{v['vendor_id']} {v['vendor'][:22]:22} T{tier}  {'; '.join(probs) or 'ok'}")
    print(f"Result: {issues} issue(s)")
    return 1 if issues else 0


def cmd_questionnaire(a: argparse.Namespace) -> int:
    points = {"yes": 1.0, "partial": 0.5, "no": 0.0}
    agg: dict[str, list[float]] = defaultdict(lambda: [0.0, 0.0])
    critical = []
    for r in read(a.responses):
        w = float(r["weight"])
        agg[r["domain"]][0] += w * points[r["answer"]]
        agg[r["domain"]][1] += w
        if r["critical"] == "yes" and r["answer"] != "yes":
            critical.append(f"{r['question_id']} {r['question']} -> {r['answer']}")
    total_got = sum(v[0] for v in agg.values())
    total_max = sum(v[1] for v in agg.values())
    for d, (got, mx) in sorted(agg.items()):
        print(f"  {d:22} {got / mx:5.0%}")
    print(f"  {'OVERALL':22} {total_got / total_max:5.0%}")
    for c in critical:
        print(f"  CRITICAL GAP: {c}")
    return 1 if critical else 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    sub = ap.add_subparsers(dest="cmd", required=True)
    s = sub.add_parser("sla")
    s.add_argument("--month", required=True)
    s.add_argument("--ours", type=Path, required=True)
    s.add_argument("--vendor", type=Path, required=True)
    s.add_argument("--sla", type=float, default=99.9)
    s.add_argument("--slo", type=float, default=99.95)
    s.add_argument("--fee", type=float, default=10000)
    s.set_defaults(func=cmd_sla)
    r = sub.add_parser("registry")
    r.add_argument("registry", type=Path)
    r.add_argument("--today", type=dt.date.fromisoformat, default=dt.date.today())
    r.set_defaults(func=cmd_registry)
    q = sub.add_parser("questionnaire")
    q.add_argument("responses", type=Path)
    q.set_defaults(func=cmd_questionnaire)
    a = ap.parse_args()
    return a.func(a)


if __name__ == "__main__":
    sys.exit(main())
