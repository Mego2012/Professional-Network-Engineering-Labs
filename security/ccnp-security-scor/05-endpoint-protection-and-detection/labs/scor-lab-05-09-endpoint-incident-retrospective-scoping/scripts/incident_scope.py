#!/usr/bin/env python3
"""Endpoint incident scoping and policy review (lab 05-09).

1. Timeline + per-hash prevalence (which computers saw each SHA-256, and what happened there).
2. Host state: executed? still present (no successful quarantine)? -> isolate / clean / monitor.
3. Policy review: settings that let the incident happen (audit modes, broad exclusions, missing lists, no isolation).
Usage: python3 incident_scope.py ../data/events.json ../configs/policies.yaml
"""
from __future__ import annotations

import fnmatch
import json
import sys
from collections import defaultdict

import yaml

EXECUTION = {"Executed Malware", "Network connection"}


def load(events_path: str, pol_path: str) -> tuple[list[dict], dict]:
    with open(events_path, encoding="utf-8") as fh:
        ev = sorted(json.load(fh)["data"], key=lambda e: (e["date"], e["id"]))
    with open(pol_path, encoding="utf-8") as fh:
        return ev, yaml.safe_load(fh)


def prevalence(ev: list[dict]) -> dict[str, set[str]]:
    seen: dict[str, set[str]] = defaultdict(set)
    for e in ev:
        seen[e["file"]["sha256"]].add(e["computer"])
    return seen


def host_state(ev: list[dict]) -> dict[str, dict]:
    st: dict[str, dict] = defaultdict(lambda: {"executed": False, "present": set(), "quarantined": set(),
                                               "malicious": set(), "remote": set()})
    for e in ev:
        h, sha = st[e["computer"]], e["file"]["sha256"]
        if e["event_type"] in ("Created file", "Threat Detected", "Executed Malware", "Quarantine Failure"):
            h["present"].add(sha)
        if e["event_type"] in EXECUTION:
            h["executed"] = True
        if e.get("remote"):
            h["remote"].add(e["remote"])
        if e["event_type"] == "Threat Quarantined":
            h["quarantined"].add(sha)
            h["present"].discard(sha)
        if e["file"].get("disposition") == "Malicious" or e["event_type"] in ("Executed Malware", "Threat Detected"):
            h["malicious"].add(sha)
    return st


def action(h: dict, related: set[str]) -> str:
    remaining = h["present"] & related
    if h["executed"] and remaining:
        return "ISOLATE + forensic triage (executed, artefacts still present, C2 seen)" if h["remote"] else \
            "ISOLATE + forensic triage (executed, artefacts still present)"
    if remaining:
        return "REMOVE file + scan (present, not executed)"
    return "MONITOR (quarantined / no artefact left)"


def review(pol: dict, ev: list[dict]) -> list[str]:
    out = []
    used = {e["policy"] for e in ev}
    for name in sorted(used):
        p = pol["policies"][name]
        audit = [k for k in ("file_conviction_mode", "process_protection", "malicious_activity_protection",
                             "script_protection", "exploit_prevention") if p[k] == "audit"]
        if audit:
            out.append(f"{name}: engines in audit mode: {', '.join(audit)}")
        for s in p["exclusion_sets"]:
            for ex in pol["exclusion_sets"][s]:
                hits = [e["file"].get("path", "") for e in ev if e["policy"] == name and (
                    (ex["type"] == "path" and fnmatch.fnmatch(e["file"].get("path", "").lower(), ex["value"].lower() + "\\*"))
                    or (ex["type"] == "process" and e["file"]["name"].lower() == ex["value"].lower()))]
                if hits:
                    out.append(f"{name}: exclusion {s} {ex['type']} '{ex['value']}' covers incident files ({len(hits)} events)")
        if not p["simple_custom_detections"]:
            out.append(f"{name}: no simple custom detection list attached - SOC hash blocks never reach this group")
        if not p["isolation_enabled"]:
            out.append(f"{name}: endpoint isolation disabled - cannot contain from the console")
    return out


def main() -> int:
    ev, pol = load(sys.argv[1], sys.argv[2])
    prev = prevalence(ev)
    print("TIMELINE")
    for e in ev:
        extra = e.get("remote") or e.get("detection") or e["file"].get("path", "")
        print(f"  {e['date'][5:16]} {e['computer']:<10} {e['event_type']:<23} {e['file']['name']:<17} {extra}")
    print("PREVALENCE")
    for sha, hosts in sorted(prev.items()):
        print(f"  {sha[:12]}... on {len(hosts)} host(s): {', '.join(sorted(hosts))}")
    related = set(prev)
    print("HOST ACTIONS")
    for host, h in sorted(host_state(ev).items()):
        print(f"  {host:<10} {action(h, related)}")
    print("POLICY FINDINGS")
    for f in review(pol, ev):
        print(f"  - {f}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
