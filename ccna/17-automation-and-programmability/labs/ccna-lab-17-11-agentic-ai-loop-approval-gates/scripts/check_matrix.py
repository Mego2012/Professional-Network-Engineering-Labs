#!/usr/bin/env python3
"""Lab 17-11 - check an autonomy matrix (design/autonomy-matrix.yaml) against the team's criteria.

C1  every task has level 0-3, approval none|human and a justification
C2  disruptive tasks are never autonomous: level <= 2 and human approval
C3  site- or fleet-wide disruptive tasks are suggest-only (level 0)
C4  security-sensitive changes need human approval and level <= 2
C5  any config change has a rollback written down
C6  level 3 (autonomous change) only for non-disruptive, non-security changes with blast radius cosmetic or link
C7  read-only tasks should not waste a human: level >= 1 and approval none (warning, not failure)
"""
from __future__ import annotations

import sys
from pathlib import Path

import yaml


def check(tasks: list[dict]) -> tuple[list[str], list[str]]:
    errors, warnings = [], []
    for t in tasks:
        tid, level, appr = t.get("id", "?"), t.get("level"), t.get("approval")
        if level not in (0, 1, 2, 3) or appr not in ("none", "human") or str(t.get("justification", "TODO")) in (
                "", "TODO"):
            errors.append(f"{tid} C1: level, approval and justification must be filled in")
            continue
        changes = t.get("changes_config") or t.get("disruptive")
        if t.get("disruptive") and (level == 3 or appr != "human"):
            errors.append(f"{tid} C2: disruptive task needs human approval and level <= 2")
        if t.get("disruptive") and t.get("blast_radius") in ("site", "fleet") and level != 0:
            errors.append(f"{tid} C3: site/fleet-wide disruptive task must be suggest-only (level 0)")
        if t.get("security_sensitive") and changes and (level == 3 or appr != "human"):
            errors.append(f"{tid} C4: security-sensitive change needs human approval and level <= 2")
        if t.get("changes_config") and str(t.get("rollback", "")).strip() in ("", "TODO"):
            errors.append(f"{tid} C5: config change without a rollback")
        if level == 3 and (t.get("disruptive") or t.get("security_sensitive")
                           or t.get("blast_radius") not in ("cosmetic", "link")):
            errors.append(f"{tid} C6: level 3 only for small, non-disruptive, non-security changes")
        if t.get("reads_only") and (level == 0 or appr == "human"):
            warnings.append(f"{tid} C7: read-only task - a human gate adds delay but no safety")
    return errors, warnings


def main(argv: list[str]) -> int:
    path = Path(argv[1] if len(argv) > 1 else "design/autonomy-matrix.yaml")
    tasks = yaml.safe_load(path.read_text(encoding="utf-8"))["tasks"]
    errors, warnings = check(tasks)
    for w in warnings:
        print(f"WARN  {w}")
    for e in errors:
        print(f"FAIL  {e}")
    print(f"{len(tasks)} tasks, {len(errors)} failure(s), {len(warnings)} warning(s)")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
