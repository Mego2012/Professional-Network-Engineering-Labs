#!/usr/bin/env python3
"""Run a lab SOAR playbook (JSON) over SIEM alerts (JSON lines) with CSV enrichment tables (lab 03-08).

Prints one line per step per alert, then a case summary. Decision conditions understood:
  ti_hit, source_internal, level>=N, approved_test, privileged_user_or_high_asset
Usage: python3 soar_sim.py PLAYBOOK.json ALERTS.jsonl DATA_DIR
"""
from __future__ import annotations

import csv
import ipaddress
import json
import sys
from pathlib import Path


def table(d: Path, name: str, key: str) -> dict:
    return {r[key]: r for r in csv.DictReader(open(d / name))}


def internal(ip: str | None) -> bool:
    return bool(ip) and ipaddress.ip_address(ip).is_private


def ti_match(indicator: str, entry: str) -> bool:
    if "/" not in entry:
        return indicator == entry
    try:
        return ipaddress.ip_address(indicator) in ipaddress.ip_network(entry)
    except ValueError:
        return False


def main() -> None:
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    pb = json.loads(Path(sys.argv[1]).read_text())
    alerts = [json.loads(x) for x in Path(sys.argv[2]).read_text().splitlines()]
    d = Path(sys.argv[3])
    assets, users = table(d, "assets.csv", "ip"), table(d, "users.csv", "user")
    ti = [r["indicator"] for r in csv.DictReader(open(d / "threat-intel.csv"))]
    cases: dict[tuple, list] = {}
    for a in alerts:
        key = tuple(a["rule_id"] if k == "rule_id" else a["agent"]["name"] for k in pb["dedup_key"])
        cases.setdefault(key, []).append(a)
    summary = []
    for group in cases.values():
        a = group[0]
        ip = a["agent"]["ip"] if pb["asset_lookup_field"] == "agent" else a["data"].get(pb["asset_lookup_field"])
        asset = assets.get(ip, {"hostname": "?", "criticality": "unknown", "notes": ""})
        user = users.get(a["data"].get("user", ""), {"privileged": "no", "notes": ""})
        indicators = [a["data"].get(k) for k in ("srcip", "dstip", "domain") if a["data"].get(k)]
        hit = any(ti_match(i, t) for i in indicators for t in ti)
        ids = ",".join(x["id"] for x in group)
        print(f"[{ids}] {a['rule']} (level {a['level']}) agent={a['agent']['name']}")
        print(f"   enrich_asset via {pb['asset_lookup_field']}={ip}: {asset['hostname']} criticality={asset['criticality']} {asset['notes']}")
        print(f"   enrich_user {a['data'].get('user', '-')}: privileged={user['privileged']} {user['notes']}")
        print(f"   check_ti {indicators or '-'}: {'HIT' if hit else 'not listed'}")
        cond = {"ti_hit": hit, "source_internal": internal(a["data"].get("srcip") or a["agent"]["ip"]),
                "approved_test": "approved" in asset["notes"] and "EICAR" in a["rule"],
                "privileged_user_or_high_asset": user["privileged"] == "yes" or asset["criticality"] == "high"}
        verdict = None
        for r in next(s for s in pb["steps"] if s["do"] == "decide")["rules"]:
            if "else" in r:
                verdict = r["else"]
                break
            c = r["if"]
            ok = a["level"] >= int(c.split(">=")[1]) if c.startswith("level>=") else cond[c]
            if ok:
                verdict = r["then"]
                break
        print(f"   decide -> {verdict}")
        if "file" in a["data"] and verdict == "escalate":
            acts = next(s for s in pb["steps"] if s["do"] == "contain")["actions"]
            note = "" if acts.index("collect_file") < acts.index("quarantine_file") else "  !! file moved before it was collected and hashed"
            print(f"   contain {' -> '.join(acts)}{note}")
        summary.append((ids, verdict))
    print("== summary: " + "; ".join(f"{i}: {v}" for i, v in summary))


if __name__ == "__main__":
    main()
