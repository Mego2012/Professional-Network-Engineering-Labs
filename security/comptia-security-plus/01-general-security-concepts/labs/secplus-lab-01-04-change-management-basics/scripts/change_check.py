#!/usr/bin/env python3
"""Change request linter for Security+ labs 01-04, 01-08 and 01-11.

  python3 change_check.py <change.yaml> [--policy policy.yaml] [--now 2026-12-29T21:00]

Checks a change request (RFC) against the change policy: required fields, ownership and stakeholders,
impact analysis, test evidence, backout plan or an approved fail-forward decision, maintenance window,
CAB approval for normal/major changes, technical implications (restarts, dependencies, allow/deny lists,
legacy systems, restricted activities) and documentation updates (diagrams, policies/procedures, version
control). Exit code 0 = ready for implementation, 1 = blocking findings.
Requires PyYAML (python3-yaml).
"""
from __future__ import annotations

import argparse
import datetime as dt
import sys
from pathlib import Path

import yaml

DEFAULT_POLICY = {
    "maintenance_windows": [{"days": ["Sat", "Sun"], "start": "22:00", "end": "04:00"},
                            {"days": ["Wed"], "start": "21:00", "end": "23:00"}],
    "cab_required_for": ["normal", "major"],
    "min_cab_approvers": {"normal": 2, "major": 3},
    "restricted_activities": ["disable logging", "disable edr", "flush firewall", "change root ca"],
    "freeze_periods": [{"from": "2026-12-20", "to": "2027-01-03", "except": ["emergency"]}],
}
REQUIRED = ["id", "title", "type", "owner", "stakeholders", "description", "impact_analysis", "risk",
            "implementation_plan", "test_results", "backout_plan", "schedule", "technical", "documentation"]
DAYS = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]


def in_window(start: dt.datetime, end: dt.datetime, windows: list[dict]) -> bool:
    for w in windows:
        for offset in (0, -1):                       # a window may start the previous evening
            day = (start + dt.timedelta(days=offset)).date()
            if DAYS[day.weekday()] not in w["days"]:
                continue
            ws = dt.datetime.combine(day, dt.time.fromisoformat(w["start"]))
            we = dt.datetime.combine(day, dt.time.fromisoformat(w["end"]))
            if we <= ws:
                we += dt.timedelta(days=1)
            if ws <= start and end <= we:
                return True
    return False


def check(rfc: dict, pol: dict) -> list[tuple[str, str]]:
    f: list[tuple[str, str]] = []

    def add(sev: str, msg: str) -> None:
        f.append((sev, msg))

    for k in REQUIRED:
        if not rfc.get(k):
            add("BLOCK", f"missing field '{k}'")
    ctype = rfc.get("type", "")
    if ctype not in ("standard", "normal", "major", "emergency"):
        add("BLOCK", f"type '{ctype}' must be standard, normal, major or emergency")
    if isinstance(rfc.get("owner"), str) and "team" in rfc["owner"].lower():
        add("WARN", "owner should be a named person, not a team")
    sh = rfc.get("stakeholders") or []
    if sh and not any("service owner" in s.lower() or "business" in s.lower() for s in sh):
        add("WARN", "no business/service-owner stakeholder listed")
    ia = rfc.get("impact_analysis") or {}
    for k in ("affected_services", "users_affected", "expected_downtime_min", "security_impact"):
        if k not in ia:
            add("BLOCK", f"impact_analysis.{k} missing")
    tr = rfc.get("test_results") or {}
    if tr and tr.get("environment") in (None, "", "production"):
        add("BLOCK", "test_results must come from a non-production environment")
    if tr and tr.get("result") != "pass":
        add("BLOCK", f"test result is '{tr.get('result')}', not 'pass'")
    bp = rfc.get("backout_plan") or {}
    if bp:
        if bp.get("strategy") == "fail-forward":
            if not bp.get("fail_forward_approved_by"):
                add("BLOCK", "fail-forward chosen without a documented approval")
        elif not bp.get("steps"):
            add("BLOCK", "backout plan has no steps")
        if not bp.get("trigger"):
            add("WARN", "backout plan has no decision trigger (when do we roll back?)")
        if not bp.get("tested"):
            add("WARN", "backout plan not tested")
    sch = rfc.get("schedule") or {}
    try:
        start = dt.datetime.fromisoformat(str(sch["start"]))
        end = dt.datetime.fromisoformat(str(sch["end"]))
    except (KeyError, ValueError):
        add("BLOCK", "schedule.start/end missing or not ISO 8601")
        start = end = None
    if start and end:
        if ctype != "emergency" and not in_window(start, end, pol["maintenance_windows"]):
            add("BLOCK", f"{start:%a %Y-%m-%d %H:%M}-{end:%H:%M} is outside every maintenance window")
        for fp in pol.get("freeze_periods", []):
            if dt.date.fromisoformat(fp["from"]) <= start.date() <= dt.date.fromisoformat(fp["to"]) \
                    and ctype not in fp.get("except", []):
                add("BLOCK", f"change freeze {fp['from']}..{fp['to']} (only {fp.get('except')} allowed)")
        dur = (end - start).total_seconds() / 60
        if ia.get("expected_downtime_min", 0) > dur:
            add("WARN", "expected downtime is longer than the scheduled slot")
    if ctype in pol["cab_required_for"]:
        appr = [a for a in (rfc.get("cab") or {}).get("approvals", []) if a.get("decision") == "approve"]
        need = pol["min_cab_approvers"].get(ctype, 1)
        if len(appr) < need:
            add("BLOCK", f"{ctype} change needs {need} CAB approvals, has {len(appr)}")
        if any(a.get("name") == rfc.get("owner") for a in appr):
            add("BLOCK", "change owner approved their own change (separation of duties)")
    if ctype == "emergency" and not (rfc.get("cab") or {}).get("ecab_retro_review"):
        add("WARN", "emergency change: schedule the retrospective ECAB review")
    if ctype == "standard" and not rfc.get("sop"):
        add("BLOCK", "standard (pre-approved) change must reference its SOP")
    tech = rfc.get("technical") or {}
    if tech:
        if tech.get("restart") not in ("none", "reload", "service", "application", "host"):
            add("BLOCK", "technical.restart must be none, reload, service, application or host")
        if tech.get("restart") in ("service", "application", "host") and not ia.get("expected_downtime_min"):
            add("BLOCK", f"a {tech['restart']} restart causes downtime but expected_downtime_min is 0")
        if not tech.get("dependencies"):
            add("WARN", "no dependencies listed (DNS, auth, database, upstream apps?)")
        if tech.get("legacy_systems") and not tech.get("legacy_mitigation"):
            add("BLOCK", "legacy systems affected but no legacy_mitigation documented")
        for lst in ("allow_list_changes", "deny_list_changes"):
            for entry in tech.get(lst) or []:
                if entry.strip() in ("0.0.0.0/0", "any", "*", "::/0"):
                    add("BLOCK", f"{lst} contains '{entry}' - an allow/deny list entry must be specific")
        text = (rfc.get("implementation_plan") or "") if isinstance(rfc.get("implementation_plan"), str) \
            else " ".join(rfc.get("implementation_plan") or [])
        for ra in pol["restricted_activities"]:
            if ra in text.lower() and not tech.get("restricted_activity_approval"):
                add("BLOCK", f"restricted activity '{ra}' without security approval")
    doc = rfc.get("documentation") or {}
    for k in ("diagrams_updated", "policies_procedures_updated", "version_control_ref"):
        if not doc.get(k):
            add("WARN" if k != "version_control_ref" else "BLOCK", f"documentation.{k} not set")
    return f


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("rfc")
    ap.add_argument("--policy")
    a = ap.parse_args(argv)
    pol = dict(DEFAULT_POLICY)
    if a.policy:
        pol.update(yaml.safe_load(Path(a.policy).read_text(encoding="utf-8")))
    rfc = yaml.safe_load(Path(a.rfc).read_text(encoding="utf-8"))
    findings = check(rfc, pol)
    print(f"{rfc.get('id', '?')}  {rfc.get('title', '')}  [{rfc.get('type', '?')}]")
    for sev, msg in findings:
        print(f"  {sev:<5} {msg}")
    blocks = sum(1 for s, _ in findings if s == "BLOCK")
    print(f"  => {'NOT READY' if blocks else 'READY'}: {blocks} blocking, {len(findings) - blocks} warning(s)")
    return 1 if blocks else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
