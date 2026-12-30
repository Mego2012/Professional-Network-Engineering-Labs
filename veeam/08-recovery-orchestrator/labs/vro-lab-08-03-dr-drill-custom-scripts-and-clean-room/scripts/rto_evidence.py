#!/usr/bin/env python3
"""Compute achieved RTO and RPO for a DR drill from step timings and compare them with the plan targets.

Orchestrator's Plan Execution and DataLab Test reports list every step with its start/end time and result. Copy those
rows (or your own stopwatch log) into a CSV with the columns

    plan,group,machine,step,start,end,result,critical

(times as YYYY-MM-DD HH:MM:SS; result Success | Warning | Error | Skipped; critical yes/no) and run:

    python3 rto_evidence.py drill.csv --rto 60 --rpo 60 --incident "2026-12-30 09:00:00" \
        --restore-point "2026-12-30 08:15:00" [--declared "2026-12-30 09:12:00"]

Achieved RTO = last step end - --declared (the moment the plan was started) or, if omitted, the first step start.
Achieved RPO = --incident - --restore-point (data written after the restore point is lost).
The script also lists the five slowest steps and every failed critical step, and exits 1 if a target is missed or a
critical step failed - so it can gate a "drill passed" record.
"""
from __future__ import annotations

import argparse
import csv
import sys
from datetime import datetime
from pathlib import Path

FMT = "%Y-%m-%d %H:%M:%S"


def ts(text: str) -> datetime:
    return datetime.strptime(text.strip(), FMT)


def load(path: Path) -> list[dict]:
    with path.open(newline="", encoding="utf-8-sig") as fh:
        rows = list(csv.DictReader(fh))
    needed = {"plan", "group", "machine", "step", "start", "end", "result", "critical"}
    if not rows or not needed <= set(rows[0]):
        raise ValueError(f"CSV needs columns {sorted(needed)}")
    for r in rows:
        r["_start"], r["_end"] = ts(r["start"]), ts(r["end"])
        if r["_end"] < r["_start"]:
            raise ValueError(f"step '{r['step']}' on {r['machine']} ends before it starts")
        r["_min"] = (r["_end"] - r["_start"]).total_seconds() / 60
    return rows


def evaluate(rows: list[dict], rto: float, rpo: float | None, incident: str | None, restore_point: str | None,
             declared: str | None) -> dict:
    start = ts(declared) if declared else min(r["_start"] for r in rows)
    end = max(r["_end"] for r in rows)
    achieved_rto = (end - start).total_seconds() / 60
    groups: dict[str, list[datetime]] = {}
    for r in rows:
        g = groups.setdefault(r["group"], [r["_start"], r["_end"]])
        g[0], g[1] = min(g[0], r["_start"]), max(g[1], r["_end"])
    failed_critical = [r for r in rows if r["critical"].strip().lower() == "yes" and r["result"].strip() == "Error"]
    res = {
        "plans": sorted({r["plan"] for r in rows}),
        "achieved_rto_min": round(achieved_rto, 1), "rto_target_min": rto, "rto_met": achieved_rto <= rto,
        "groups": {g: round((v[1] - v[0]).total_seconds() / 60, 1) for g, v in sorted(groups.items(), key=lambda x: x[1][0])},
        "slowest_steps": [(r["machine"], r["step"], round(r["_min"], 1)) for r in sorted(rows, key=lambda r: -r["_min"])[:5]],
        "failed_critical": [(r["machine"], r["step"]) for r in failed_critical],
        "warnings": sum(1 for r in rows if r["result"].strip() == "Warning"),
    }
    if incident and restore_point:
        achieved_rpo = (ts(incident) - ts(restore_point)).total_seconds() / 60
        res.update(achieved_rpo_min=round(achieved_rpo, 1), rpo_target_min=rpo,
                   rpo_met=None if rpo is None else achieved_rpo <= rpo)
    return res


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("csv", type=Path)
    ap.add_argument("--rto", type=float, required=True, help="RTO target in minutes")
    ap.add_argument("--rpo", type=float, help="RPO target in minutes")
    ap.add_argument("--incident", help="time the incident happened (data loss boundary)")
    ap.add_argument("--restore-point", help="time of the restore point / replica point used")
    ap.add_argument("--declared", help="time the plan was started (RTO clock start)")
    args = ap.parse_args(argv)

    res = evaluate(load(args.csv), args.rto, args.rpo, args.incident, args.restore_point, args.declared)
    print(f"plan(s): {', '.join(res['plans'])}")
    print(f"achieved RTO {res['achieved_rto_min']} min / target {res['rto_target_min']} min -> "
          f"{'MET' if res['rto_met'] else 'MISSED'}")
    if "achieved_rpo_min" in res:
        verdict = "n/a" if res["rpo_met"] is None else ("MET" if res["rpo_met"] else "MISSED")
        print(f"achieved RPO {res['achieved_rpo_min']} min / target {res['rpo_target_min']} min -> {verdict}")
    print("group durations (min): " + ", ".join(f"{g} {m}" for g, m in res["groups"].items()))
    print("slowest steps: " + "; ".join(f"{m} {s} {d} min" for m, s, d in res["slowest_steps"]))
    print(f"warnings: {res['warnings']}; failed critical steps: "
          + (", ".join(f"{m}/{s}" for m, s in res["failed_critical"]) or "none"))
    ok = res["rto_met"] and not res["failed_critical"] and res.get("rpo_met") is not False
    print("DRILL PASSED" if ok else "DRILL FAILED")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
