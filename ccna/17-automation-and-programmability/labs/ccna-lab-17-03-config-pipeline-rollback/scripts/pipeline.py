#!/usr/bin/env python3
"""Intent-based configuration pipeline for IOS XE over RESTCONF, with rollback.

Stages: validate -> backup -> plan (diff) -> apply (PUT) -> verify -> idempotency check.
Any failure after the first change triggers an automatic rollback of every interface
the run touched (PUT of the saved state, or DELETE of interfaces the run created).

Commands:
    validate  offline checks of the intent file (no device contact)
    plan      show what would change; exit code 2 if the device drifted from the intent
    apply     run the full pipeline
    rollback  restore the managed interfaces from a backup file

Exit codes: 0 ok / no changes, 2 changes pending (plan), 3 invalid intent,
            4 failed and rolled back, 5 not idempotent, 6 rollback failed (manual action!)

Examples:
    python3 pipeline.py validate --intent ../intent/R1.yaml
    python3 pipeline.py plan     --intent ../intent/R1.yaml
    python3 pipeline.py apply    --intent ../intent/R1.yaml
    python3 pipeline.py rollback --intent ../intent/R1.yaml --backup ../backups/R1-20261209T101500Z.json

Credentials and TLS settings come from environment variables, see rc_client.py.
"""
from __future__ import annotations

import argparse
import json
import sys
from datetime import datetime, timezone
from pathlib import Path

from intent import diff, load_intent, normalise, render, validate_intent
from rc_client import RestconfClient, RestconfError

BACKUP_DIR = Path(__file__).resolve().parent.parent / "backups"
KEEP_LEAVES = ("name", "description", "type", "enabled", "ietf-ip:ipv4", "ietf-ip:ipv6")


def restore_body(device_body: dict) -> dict:
    """Turn a GET response into a PUT body that recreates the saved state."""
    data = device_body.get("ietf-interfaces:interface", device_body)
    if isinstance(data, list):
        data = data[0]
    return {"ietf-interfaces:interface": {k: v for k, v in data.items() if k in KEEP_LEAVES}}


def stage(name: str) -> None:
    print(f"\n=== {name} ===")


def do_validate(intent: dict) -> bool:
    errors = validate_intent(intent)
    for err in errors:
        print(f"  INVALID  {err}")
    print(f"  {len(intent['interfaces'])} interface(s), {len(errors)} problem(s)")
    return not errors


def make_plan(rc: RestconfClient, intent: dict) -> tuple[list[dict], dict]:
    """Return (changes, before) where before maps name -> current device body or None."""
    plan, before = [], {}
    for item in intent["interfaces"]:
        current = rc.get_interface(item["name"])
        before[item["name"]] = current
        d = diff(current, render(item))
        if d["action"] != "none":
            plan.append({"item": item, **d})
    return plan, before


def print_plan(plan: list[dict]) -> None:
    if not plan:
        print("  No changes: device already matches the intent.")
    for p in plan:
        print(f"  {p['action'].upper():<7} {p['item']['name']}")
        for leaf, (old, new) in p["changes"].items():
            print(f"            {leaf}: {old!r} -> {new!r}")


def write_backup(rc: RestconfClient, device: str) -> Path:
    BACKUP_DIR.mkdir(exist_ok=True)
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    path = BACKUP_DIR / f"{device}-{stamp}.json"
    n = 1
    while path.exists():  # never overwrite an earlier backup taken in the same second
        path = BACKUP_DIR / f"{device}-{stamp}-{n}.json"
        n += 1
    path.write_text(json.dumps(rc.get_all_interfaces(), indent=2), encoding="utf-8")
    return path


def verify(rc: RestconfClient, intent: dict) -> list[str]:
    problems = []
    for item in intent["interfaces"]:
        d = diff(rc.get_interface(item["name"]), render(item))
        if d["action"] != "none":
            problems.append(f"{item['name']}: still differs {d['changes']}")
        if item["name"].startswith("Loopback") and item.get("enabled", True):
            oper = rc.get_oper_status(item["name"])
            if oper is not None and oper != "up":
                problems.append(f"{item['name']}: oper-status {oper}")
    return problems


def rollback(rc: RestconfClient, touched: list[tuple[str, dict | None]]) -> bool:
    """Undo the run in reverse order; return True if every interface is back to its saved state."""
    ok = True
    for name, saved in reversed(touched):
        try:
            if saved is None:
                if rc.get_interface(name) is not None:  # the failed PUT may never have created it
                    rc.delete_interface(name)
                    print(f"  DELETE  {name} (created by this run)")
                else:
                    print(f"  SKIP    {name} (was never created)")
                restored = rc.get_interface(name) is None
            else:
                rc.put_interface(name, restore_body(saved))
                restored = normalise(rc.get_interface(name)) == normalise(saved)
                print(f"  RESTORE {name}")
        except RestconfError as exc:
            print(f"  FAILED  {name}: {exc}")
            restored = False
        if not restored:
            print(f"  WARNING {name} does not match the saved state - fix it manually")
            ok = False
    return ok


def cmd_apply(rc: RestconfClient, intent: dict, device: str) -> int:
    stage("backup")
    print(f"  saved {write_backup(rc, device)}")
    stage("plan")
    plan, before = make_plan(rc, intent)
    print_plan(plan)
    if not plan:
        return 0
    stage("apply")
    touched: list[tuple[str, dict | None]] = []
    try:
        for p in plan:
            name = p["item"]["name"]
            touched.append((name, before[name]))
            status = rc.put_interface(name, render(p["item"]))
            print(f"  PUT {name}: HTTP {status}")
        stage("verify")
        problems = verify(rc, intent)
        for prob in problems:
            print(f"  FAIL {prob}")
        if problems:
            raise RestconfError("verification failed")
        print("  all managed interfaces match the intent")
    except RestconfError as exc:
        print(f"  ERROR {exc}")
        stage("rollback")
        return 4 if rollback(rc, touched) else 6
    stage("idempotency check")
    replan, _ = make_plan(rc, intent)
    print_plan(replan)
    return 5 if replan else 0


def cmd_rollback(rc: RestconfClient, intent: dict, backup: Path) -> int:
    saved_list = json.loads(backup.read_text(encoding="utf-8"))["ietf-interfaces:interfaces"]["interface"]
    saved = {i["name"]: {"ietf-interfaces:interface": i} for i in saved_list}
    touched = []
    for item in intent["interfaces"]:
        name = item["name"]
        prior = saved.get(name)
        current = rc.get_interface(name)
        if prior is None and current is not None:
            touched.append((name, None))
        elif prior is not None and normalise(current) != normalise(prior):
            touched.append((name, prior))
    if not touched:
        print("  Nothing to restore: managed interfaces already match the backup.")
        return 0
    # rollback() walks the list in reverse; reverse here so the intent order is kept
    return 0 if rollback(rc, list(reversed(touched))) else 6


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("command", choices=["validate", "plan", "apply", "rollback"])
    parser.add_argument("--intent", type=Path, required=True)
    parser.add_argument("--backup", type=Path, help="backup file for the rollback command")
    args = parser.parse_args()

    try:
        intent = load_intent(args.intent)
    except (OSError, ValueError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 3
    device = intent.get("device", "device")
    stage(f"validate ({args.intent.name})")
    if not do_validate(intent):
        return 3
    if args.command == "validate":
        return 0
    if args.command == "rollback" and not args.backup:
        parser.error("rollback needs --backup")

    rc = RestconfClient()
    try:
        if args.command == "plan":
            stage("plan")
            plan, _ = make_plan(rc, intent)
            print_plan(plan)
            return 2 if plan else 0
        if args.command == "rollback":
            stage("rollback")
            return cmd_rollback(rc, intent, args.backup)
        return cmd_apply(rc, intent, device)
    except RestconfError as exc:
        print(f"ERROR before any change was made: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
