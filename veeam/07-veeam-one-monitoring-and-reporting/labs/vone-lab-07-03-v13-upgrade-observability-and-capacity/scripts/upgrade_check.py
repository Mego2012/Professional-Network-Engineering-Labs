#!/usr/bin/env python3
"""Compare Veeam ONE evidence captured before and after an upgrade and list regressions.

You record the same evidence twice (before the v12 -> v13 upgrade and after it) in a small JSON file - by reading
the Web Client screens, or by exporting reports - and the script tells you what got worse. Format:

    {
      "version": "12.3.0.4180",
      "collection": {"VBR01": "Success", "HV01": "Success"},          # last data collection result per server
      "analytics_service": {"VBR01": "12.3.0.4180"},                   # Analytics Service / agent version per VBR
      "reports": {"Protected VMs": 6, "Backup Job History": 140},      # row counts of reports you rely on
      "alarms_test": {"BV - Tier 1 job failed": "delivered"},          # test alarm -> delivered | missing
      "schedules": {"Tier 1 monthly pack": "Success"}                  # last delivery result per schedule
    }

Rules: a server or schedule that disappears is an error; any collection/schedule result other than Success is an
error; Analytics Service versions must share the major version of Veeam ONE; a report whose row count drops by more
than --max-drop percent is an error (history lost or scope broken); a test alarm that is not delivered is an error.

    python3 upgrade_check.py before.json after.json
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path


def major(version: str) -> str:
    return version.split(".", 1)[0]


def compare(before: dict, after: dict, max_drop: float) -> tuple[list[str], list[str]]:
    errors, notes = [], []
    notes.append(f"version {before.get('version')} -> {after.get('version')}")
    for server in before.get("collection", {}):
        if server not in after.get("collection", {}):
            errors.append(f"collection: {server} missing after upgrade")
    for server, state in after.get("collection", {}).items():
        if state != "Success":
            errors.append(f"collection: {server} last session {state}")
    target = major(after.get("version", "0"))
    for server, ver in after.get("analytics_service", {}).items():
        if major(ver) != target:
            errors.append(f"analytics service on {server} is {ver}, Veeam ONE is {after.get('version')} - upgrade it")
    for name, rows in before.get("reports", {}).items():
        new = after.get("reports", {}).get(name)
        if new is None:
            errors.append(f"report '{name}' not captured after upgrade")
        elif rows and (rows - new) / rows * 100 > max_drop:
            errors.append(f"report '{name}' rows {rows} -> {new} (drop > {max_drop:.0f} %)")
        else:
            notes.append(f"report '{name}' rows {rows} -> {new}")
    for name, state in after.get("alarms_test", {}).items():
        if state != "delivered":
            errors.append(f"test alarm '{name}' {state}")
    for name in before.get("schedules", {}):
        state = after.get("schedules", {}).get(name)
        if state is None:
            errors.append(f"schedule '{name}' missing after upgrade")
        elif state != "Success":
            errors.append(f"schedule '{name}' last delivery {state}")
    return errors, notes


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("before", type=Path)
    ap.add_argument("after", type=Path)
    ap.add_argument("--max-drop", type=float, default=10.0, help="allowed report row drop in percent (default 10)")
    args = ap.parse_args(argv)
    before = json.loads(args.before.read_text(encoding="utf-8"))
    after = json.loads(args.after.read_text(encoding="utf-8"))
    errors, notes = compare(before, after, args.max_drop)
    for n in notes:
        print(f"ok    {n}")
    for e in errors:
        print(f"FAIL  {e}")
    print(f"{'UPGRADE NOT VALIDATED' if errors else 'UPGRADE VALIDATED'}: {len(errors)} problem(s)")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
