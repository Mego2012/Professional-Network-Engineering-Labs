#!/usr/bin/env python3
"""Run book automation (RBA) demo: "suspected C2 beacon from a workstation" (lab ccnacbr-lab-01-04).

The run book is a fixed, ordered list of steps. Enrichment and evidence steps always run;
containment steps are *simulated* (written to an actions file) and the disruptive ones need an
explicit --approve, as a SOAR approval gate would. Standard library only; nothing on the network
is touched.

Usage:
  python3 runbook.py ../data/alert-1042.json                 # dry run: enrich + proposed actions
  python3 runbook.py ../data/alert-1042.json --approve isolate-host --approve block-ip
"""
from __future__ import annotations

import argparse
import csv
import json
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
DATA = HERE.parent / "data"
DISRUPTIVE = {"isolate-host", "disable-user"}


def step(n: int, name: str):
    print(f"[step {n}] {name}")
    return time.perf_counter()


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("alert")
    ap.add_argument("--approve", action="append", default=[], help="approve an action by name")
    ap.add_argument("--actions-log", default="actions.log")
    args = ap.parse_args()
    t0 = time.perf_counter()

    step(1, "validate alert")
    alert = json.loads(Path(args.alert).read_text(encoding="utf-8"))
    missing = [k for k in ("alert_id", "src_ip", "dest", "user") if not alert.get(k)]
    if missing:
        print(f"         STOP: alert lacks {missing}; route to analyst queue")
        return 2
    print(f"         {alert['alert_id']}: {alert['rule']} ({alert['src_ip']} -> {alert['dest']})")

    step(2, "enrich destination with threat intelligence")
    bundle = json.loads((DATA / "ti-bundle.json").read_text(encoding="utf-8"))
    ti = [o["name"] for o in bundle["objects"] if o["type"] == "indicator" and f"'{alert['dest']}'" in o["pattern"]]
    print(f"         TI match: {ti or 'none'}")

    step(3, "enrich source with asset and owner")
    with open(DATA / "assets.csv", newline="", encoding="utf-8") as fh:
        asset = next((r for r in csv.DictReader(fh) if r["ip"] == alert["src_ip"]), None)
    if asset is None:
        print("         unknown asset - unmanaged device? escalate")
        asset = {"hostname": "UNKNOWN", "criticality": "high", "vip": "no", "owner": alert["user"]}
    print(f"         {asset['hostname']} owner={asset['owner']} criticality={asset['criticality']} vip={asset['vip']}")

    step(4, "score and decide")
    score = 50 + (30 if ti else 0) + (10 if asset["criticality"] == "high" else 0) + (10 if alert["count"] >= 10 else 0)
    severity = "critical" if score >= 90 else "high" if score >= 70 else "medium"
    actions = ["block-ip", "collect-triage"] if score >= 70 else ["collect-triage"]
    if score >= 90:
        actions += ["isolate-host", "disable-user"]
    print(f"         score={score} severity={severity} proposed={actions}")

    step(5, "execute (simulated) with approval gate")
    with open(args.actions_log, "a", encoding="utf-8") as log:
        for action in actions:
            needs = action in DISRUPTIVE or (action == "disable-user" and asset["vip"] == "yes")
            if needs and action not in args.approve:
                print(f"         PENDING  {action:15} needs --approve {action}")
                continue
            target = alert["dest"] if action == "block-ip" else asset["hostname"] if action != "disable-user" \
                else alert["user"]
            log.write(f"{alert['alert_id']} {action} {target}\n")
            print(f"         DONE     {action:15} target={target}")

    step(6, "write case record")
    case = {"case": alert["alert_id"], "severity": severity, "score": score, "ti": ti, "asset": asset,
            "actions_requested": actions, "approved": args.approve}
    out = Path(f"case-{alert['alert_id']}.json")
    out.write_text(json.dumps(case, indent=2) + "\n", encoding="utf-8")
    print(f"         {out} written; run book finished in {time.perf_counter() - t0:.3f} s")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
