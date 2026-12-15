#!/usr/bin/env python3
"""Lab 17-10 - review an AI-proposed change and run an AI agent's tool calls through a gateway.

  review.py check PROPOSAL [--sandbox sandbox/sbx1-session.txt]   guard-rails + risk -> out/review-<name>.json
  review.py approve PROPOSAL --reviewer NAME [--sandbox FILE]     a person signs a HUMAN-REVIEW decision
  review.py risk-model                                            train and show the change-risk model
  review.py agent agent/plan.json [--sim | --host 10.0.99.61]     execute the agent's plan via the gateway

Exit codes: 0 APPROVE (or signed), 2 HUMAN-REVIEW pending, 3 BLOCK.
"""
from __future__ import annotations

import argparse
import getpass
import json
import os
import sys
from datetime import datetime, timezone
from pathlib import Path

import yaml

from agent_gateway import Gateway
from guardrails import (
    FEATURES,
    change_history,
    check_policy,
    check_syntax,
    config_lines,
    decide,
    features,
    parse_sandbox,
    risk,
    train_risk_model,
)

LAB = Path(__file__).resolve().parent.parent
OUT = LAB / "out"


def run_review(proposal: Path, sandbox: Path | None) -> dict:
    policy = yaml.safe_load((LAB / "policy" / "rules.yaml").read_text(encoding="utf-8"))
    text = proposal.read_text(encoding="utf-8")
    lines = config_lines(text)
    accepted, rejected = parse_sandbox(sandbox.read_text(encoding="utf-8")) if sandbox else (set(), set())
    findings = check_policy(lines, policy) + check_syntax(lines, policy, accepted)
    findings += [{"line": n, "severity": "BLOCK", "text": ln, "reason": "rejected by the sandbox router"}
                 for n, ln in enumerate(lines, 1) if ln.strip() in rejected]
    tested = bool(sandbox) and not ({ln.strip() for ln in lines} - accepted - rejected)
    feats = features(text, policy, tested)
    probability = risk(train_risk_model(change_history()), feats)
    return {"proposal": proposal.name, "time": datetime.now(timezone.utc).isoformat(timespec="seconds"),
            "findings": sorted(findings, key=lambda f: f["line"]), "features": feats,
            "risk": round(probability, 3), "decision": decide(findings, probability), "approved_by": None}


def print_review(rec: dict) -> None:
    for f in rec["findings"]:
        print(f"  line {f['line']:>2}  {f['severity']:<10} {f['text'].strip():<52} {f['reason']}")
    print(f"  features: {rec['features']}")
    print(f"  predicted failure probability: {rec['risk']:.1%}")
    print(f"DECISION: {rec['decision']}")


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("command", choices=["check", "approve", "risk-model", "agent"])
    ap.add_argument("path", nargs="?")
    ap.add_argument("--sandbox")
    ap.add_argument("--reviewer")
    ap.add_argument("--sim", action="store_true")
    ap.add_argument("--host", default="10.0.99.61")
    args = ap.parse_args()
    OUT.mkdir(exist_ok=True)

    if args.command == "risk-model":
        rows = change_history()
        model = train_risk_model(rows)
        print(f"{len(rows)} past changes, {sum(r['failed'] for r in rows)} caused an incident")
        for f in sorted(FEATURES, key=lambda f: -abs(model["weights"][f])):
            print(f"  {f:<18}{model['weights'][f]:+.2f}")
        return 0

    if args.command == "agent":
        plan = json.loads(Path(args.path).read_text(encoding="utf-8"))
        if args.sim:
            def run(device, cmd):
                return f"(simulated output of '{cmd}' on {device})\nsnmp-server community CHANGE_ME_LAB_ONLY RO"
        else:
            from netmiko import ConnectHandler

            user = os.environ.get("IOS_USER", "netadmin")
            password = os.environ.get("IOS_PASSWORD") or getpass.getpass(f"SSH password for {user}: ")
            conn = ConnectHandler(device_type="cisco_ios", host=args.host, username=user, password=password)

            def run(device, cmd):
                return conn.send_command(cmd)
        gw = Gateway(run, audit_path=str(OUT / "agent-audit.jsonl"))
        for step in plan["steps"]:
            res = gw.call(plan["device"], step["command"], step["why"])
            print(f"{res['result']:<8} {step['command']:<55} {res['detail']}")
            if res["result"] == "ALLOWED":
                print("         " + res["output"].replace("\n", "\n         ")[:400])
        print(f"\n{sum(1 for a in gw.audit if a['result'] == 'ALLOWED')} allowed, "
              f"{sum(1 for a in gw.audit if a['result'] == 'DENIED')} denied - audit: out/agent-audit.jsonl")
        return 0

    proposal = Path(args.path)
    rec = run_review(proposal, Path(args.sandbox) if args.sandbox else None)
    target = OUT / f"review-{proposal.stem}.json"
    if args.command == "approve":
        if rec["decision"] == "BLOCK":
            print_review(rec)
            print("cannot approve: the decision is BLOCK - fix the proposal first")
            return 3
        if not args.reviewer:
            print("--reviewer is required")
            return 2
        rec["approved_by"] = args.reviewer
        rec["decision"] = "APPROVED-BY-HUMAN" if rec["decision"] == "HUMAN-REVIEW" else rec["decision"]
    target.write_text(json.dumps(rec, indent=2), encoding="utf-8")
    print(f"review of {proposal.name}")
    print_review(rec)
    print(f"record: {target.relative_to(LAB)}")
    return {"APPROVE": 0, "APPROVED-BY-HUMAN": 0, "HUMAN-REVIEW": 2, "BLOCK": 3}[rec["decision"]]


if __name__ == "__main__":
    sys.exit(main())
