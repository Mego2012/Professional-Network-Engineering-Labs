#!/usr/bin/env python3
"""SOAR-style Wazuh integration for lab ccnacbr-lab-01-06 (standard library only).

Wazuh integratord calls:  custom-soar <alert-file> [api_key] [hook_url]
For each alert (level >= the <level> in ossec.conf) the script:
  1. extracts the 5-tuple and identities the rule exposes,
  2. enriches with the lab asset table and a tiny local TI list,
  3. decides a playbook and the actions it proposes (containment needs a human: approval gate),
  4. appends one JSON case line to the case log.
It never changes the network: real containment stays with Wazuh active response or a human.

Test without Wazuh:  python3 custom-soar.py ../data/sample-alert-100200.json --case-log /tmp/cases.log
"""
from __future__ import annotations

import argparse
import json
from datetime import datetime, timezone
from pathlib import Path

ASSETS = {"10.0.10.23": ("CL01", "finance laptop (agent)", "high"),
          "10.0.10.24": ("CL02", "kiosk PC (no agent)", "low")}
TI_BAD = {"198.51.100.77": "listed in sector feed as exfiltration drop / C2 (fictional)"}
PLAYBOOKS = {
    "100200": ("data-loss", ["confirm volume with NetFlow/Zeek history", "identify process on host",
                             "APPROVAL: isolate host", "APPROVAL: block destination at edge"]),
    "100202": ("c2-beacon", ["collect triage package", "APPROVAL: block destination at edge",
                             "APPROVAL: reimage if no agent coverage"]),
    "100203": ("brute-force", ["confirm active response blocked source", "check for any success after failures"]),
}


def five_tuple(alert: dict) -> dict:
    """Zeek fields arrive nested in Wazuh alerts (data.id.orig_h); sshd alerts use data.srcip."""
    d = alert.get("data", {})
    zid = d.get("id") if isinstance(d.get("id"), dict) else None
    if zid:
        return {"src": zid.get("orig_h"), "sport": zid.get("orig_p"), "dst": zid.get("resp_h"),
                "dport": zid.get("resp_p"), "proto": d.get("proto")}
    return {"src": d.get("srcip"), "sport": d.get("srcport"), "dst": alert.get("agent", {}).get("ip"),
            "dport": d.get("dstport") or "22", "proto": "tcp" if d.get("srcip") else None}


def handle(alert: dict) -> dict:
    rule = alert.get("rule", {})
    rid = str(rule.get("id"))
    tup = five_tuple(alert)
    host = ASSETS.get(tup.get("src") or "", ("unknown", "unmanaged or external", "high"))
    playbook, steps = PLAYBOOKS.get(rid, ("generic-triage", ["analyst review"]))
    return {
        "case_time": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "alert_time": alert.get("timestamp"),
        "rule": rid,
        "level": rule.get("level"),
        "description": rule.get("description"),
        "reported_by_agent": alert.get("agent", {}).get("name"),
        "five_tuple": tup,
        "source_asset": {"name": host[0], "role": host[1], "criticality": host[2]},
        "ti": TI_BAD.get(tup.get("dst") or "", "no match"),
        "playbook": playbook,
        "proposed_steps": steps,
        "auto_executed": [],
    }


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("alert_file")
    ap.add_argument("api_key", nargs="?")
    ap.add_argument("hook_url", nargs="?")
    ap.add_argument("--case-log", default="/var/ossec/logs/soar-cases.log")
    args = ap.parse_args()
    alert = json.loads(Path(args.alert_file).read_text(encoding="utf-8"))
    case = handle(alert)
    with open(args.case_log, "a", encoding="utf-8") as fh:
        fh.write(json.dumps(case, sort_keys=True) + "\n")
    print(json.dumps(case, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
