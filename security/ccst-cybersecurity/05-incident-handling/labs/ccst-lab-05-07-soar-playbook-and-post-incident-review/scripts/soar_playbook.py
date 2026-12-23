#!/usr/bin/env python3
"""Minimal SOAR-style playbook for Wazuh alerts (lab 05-07). Training tool - DRY-RUN by default.

Steps per alert: ingest -> enrich (asset inventory, local IOC list) -> score -> decide severity
(S1-S4) -> choose actions (escalate, contain, notify privacy officer) -> write a case record.
Containment is only printed as the command an analyst would run (or that Wazuh active response
runs); nothing is executed by this script.

Input: Wazuh alerts in JSON-lines (e.g. /var/ossec/logs/alerts/alerts.json or data/sample-alerts.jsonl)

Usage:
    soar_playbook.py --alerts ../data/sample-alerts.jsonl --assets ../data/assets.csv \
        --iocs ../data/ioc-list.txt --cases cases.jsonl [--min-level 5]
"""
from __future__ import annotations

import argparse
import csv
import json
import sys
from pathlib import Path

REGULATED = {  # data class -> framework hint (see module README section 6)
    "phi": "HIPAA",
    "eu-personal": "GDPR",
    "cardholder": "PCI DSS",
    "student": "FERPA",
    "federal": "FISMA",
}
CRIT_POINTS = {"low": 0, "medium": 10, "high": 25}


def load_assets(path: str) -> dict[str, dict]:
    with open(path, newline="") as fh:
        return {r["agent"]: r for r in csv.DictReader(fh)}


def load_iocs(path: str) -> dict[str, str]:
    iocs = {}
    for line in Path(path).read_text().splitlines():
        if line.strip() and not line.startswith("#"):
            value, _type, source, conf = (p.strip() for p in line.split(","))
            iocs[value] = f"{source} ({conf})"
    return iocs


def ips_in(alert: dict) -> list[str]:
    data = alert.get("data", {})
    return [data[k] for k in ("srcip", "dstip") if k in data]


def triage(alert: dict, assets: dict, iocs: dict) -> dict:
    rule, agent = alert["rule"], alert["agent"]["name"]
    asset = assets.get(agent, {"criticality": "medium", "data_classes": "unknown", "containment_allowed": "approval", "owner": "unknown"})
    ioc_hits = {ip: iocs[ip] for ip in ips_in(alert) if ip in iocs}
    classes = [c for c in asset["data_classes"].split(";") if c]
    regulated = sorted({REGULATED[c] for c in classes if c in REGULATED})

    score = int(rule["level"]) * 5 + CRIT_POINTS.get(asset["criticality"], 10)
    score += 25 if ioc_hits else 0
    score += 15 if regulated and int(rule["level"]) >= 7 else 0
    severity = "S1" if score >= 90 else "S2" if score >= 70 else "S3" if score >= 45 else "S4"

    actions = []
    if severity in ("S1", "S2"):
        actions.append("escalate: page IR lead (S1/S2 per escalation matrix)")
    src = alert.get("data", {}).get("srcip")
    dst = alert.get("data", {}).get("dstip")
    block = src if src in ioc_hits else dst if dst in ioc_hits else None
    if block or rule["id"] == "5763":
        if block and block == dst:
            cmd = f"sudo nft add rule inet filter output ip daddr {dst} drop   # on {agent}"
        else:
            cmd = f"sudo nft add rule inet filter input ip saddr {block or src} drop   # on {agent}"
        if asset["containment_allowed"] == "yes":
            actions.append(f"contain (DRY-RUN, auto-approved): {cmd}")
        else:
            actions.append(f"contain (DRY-RUN, needs owner approval: {asset['owner']}): {cmd}")
    if regulated and severity in ("S1", "S2"):
        actions.append(f"notify privacy officer: possible {', '.join(regulated)} data - record discovery time")
    if not actions:
        actions.append("document and close or monitor (Tier 1)")
    return {
        "alert_time": alert["timestamp"], "agent": agent, "rule_id": rule["id"], "level": rule["level"],
        "description": rule["description"], "mitre": rule.get("mitre", {}).get("id", []),
        "ioc_hits": ioc_hits, "data_classes": classes, "frameworks": regulated,
        "score": score, "severity": severity, "actions": actions,
    }


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--alerts", required=True)
    ap.add_argument("--assets", required=True)
    ap.add_argument("--iocs", required=True)
    ap.add_argument("--cases", help="append case records (JSON lines) here")
    ap.add_argument("--min-level", type=int, default=5, help="ignore alerts below this Wazuh level")
    args = ap.parse_args(argv)
    assets, iocs = load_assets(args.assets), load_iocs(args.iocs)
    out = open(args.cases, "a", encoding="utf-8") if args.cases else None  # noqa: SIM115
    counts: dict[str, int] = {}
    for line in Path(args.alerts).read_text().splitlines():
        if not line.strip():
            continue
        alert = json.loads(line)
        if int(alert["rule"]["level"]) < args.min_level:
            print(f"skip  {alert['timestamp'][:19]} {alert['agent']['name']:6} rule {alert['rule']['id']} level {alert['rule']['level']} (< {args.min_level})")
            continue
        case = triage(alert, assets, iocs)
        counts[case["severity"]] = counts.get(case["severity"], 0) + 1
        print(f"{case['severity']}    {case['alert_time'][:19]} {case['agent']:6} rule {case['rule_id']:6} score {case['score']:3}  {case['description']}")
        for a in case["actions"]:
            print(f"        -> {a}")
        if out:
            out.write(json.dumps(case) + "\n")
    if out:
        out.close()
    print("summary:", ", ".join(f"{k}={v}" for k, v in sorted(counts.items())))
    return 0


if __name__ == "__main__":
    sys.exit(main())
