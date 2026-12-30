#!/usr/bin/env python3
"""Turn Secure Endpoint-style events into per-host outcomes and next actions (lab 05-03).

Outcome logic:
  prevented      Threat Detected followed by Threat Quarantined for the same SHA-256 on the same host
  NOT prevented  Threat Detected without quarantine (audit policy, quarantine failure) or Executed Malware
  retrospective  file was allowed earlier and became malicious later -> scope with file/device trajectory
  vulnerability  vulnerable application present -> patch / block with application control
Usage: python3 interpret_events.py ../data/events-export.json
"""
from __future__ import annotations

import json
import sys
from collections import defaultdict


def outcomes(events: list[dict]) -> dict[str, list[str]]:
    by_host: dict[str, list[dict]] = defaultdict(list)
    for e in sorted(events, key=lambda x: (x["date"], x["id"])):
        by_host[e["computer"]["hostname"]].append(e)
    report: dict[str, list[str]] = {}
    for host, evs in by_host.items():
        lines: list[str] = []
        quarantined = {e["file"]["identity"]["sha256"] for e in evs if e["event_type"] == "Threat Quarantined"}
        for e in evs:
            sha = e["file"]["identity"]["sha256"]
            name, mode = e["file"]["file_name"], e.get("policy_mode", "?")
            parent = e["file"].get("parent", {}).get("file_name", "?")
            if e["event_type"] == "Threat Detected":
                if sha in quarantined:
                    lines.append(f"PREVENTED   {name} ({e['detection']}) via {parent}, policy {mode}")
                else:
                    lines.append(f"NOT PREVENTED {name}: detected only (policy {mode}) -> move group to a Protect policy, "
                                 "quarantine manually, review trajectory")
            elif e["event_type"] == "Executed Malware":
                lines.append(f"EXECUTED    {name} run by {parent} -> isolate host, check trajectory for child activity")
            elif e["event_type"] == "Retrospective Detection":
                lines.append(f"RETROSPECTIVE {name} now {e['file']['disposition']} -> file trajectory: which other hosts "
                             f"have {sha[:12]}..., add to simple custom detection if not yet convicted everywhere")
            elif e["event_type"] == "Vulnerable Application Detected":
                cves = ", ".join(f"{v['cve']} ({v['score']})" for v in e.get("vulnerabilities", []))
                lines.append(f"VULNERABLE  {name}: {cves} -> patch, or block with application control until patched")
        report[host] = lines
    return report


def main() -> int:
    data = json.load(open(sys.argv[1], encoding="utf-8"))
    for host, lines in outcomes(data["data"]).items():
        print(host)
        for ln in lines:
            print(f"  {ln}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
