#!/usr/bin/env python3
"""Build a VLAN plan JSON file from a CSV sheet and validate it (encor-lab-16-02).

CSV cells are always text. JSON has real types, so the builder converts each column:
vlan_id -> integer, dhcp yes/no -> true/false, and keeps addresses as strings. The result
is checked twice: against schemas/vlan-plan.schema.json (structure and types) and with
the ipaddress module (the gateway must be inside its subnet; subnets must not overlap).
"""
from __future__ import annotations

import argparse
import csv
import ipaddress
import json
import sys
from pathlib import Path

from jsonschema import Draft202012Validator

HERE = Path(__file__).resolve().parent
SCHEMA_FILE = HERE / "schemas" / "vlan-plan.schema.json"
YES = {"yes", "y", "true", "1"}


def row_to_vlan(row: dict[str, str]) -> dict:
    """Convert one CSV row (all strings) into a typed JSON object."""
    return {
        "id": int(row["vlan_id"]),
        "name": row["name"].strip().upper(),
        "subnet": row["subnet"].strip(),
        "gateway": row["gateway"].strip(),
        "dhcp": row["dhcp"].strip().lower() in YES,
    }


def build_plan(csv_path: Path, site: str) -> dict:
    with csv_path.open(newline="", encoding="utf-8") as handle:
        vlans = [row_to_vlan(row) for row in csv.DictReader(handle)]
    return {"site": site, "schema_version": 1, "vlans": sorted(vlans, key=lambda v: v["id"])}


def schema_errors(plan: dict, schema_file: Path = SCHEMA_FILE) -> list[str]:
    schema = json.loads(schema_file.read_text(encoding="utf-8"))
    validator = Draft202012Validator(schema, format_checker=Draft202012Validator.FORMAT_CHECKER)
    return [f"{'/'.join(str(p) for p in err.absolute_path) or '<root>'}: {err.message}"
            for err in sorted(validator.iter_errors(plan), key=lambda e: list(e.absolute_path))]


def address_errors(plan: dict) -> list[str]:
    errors, seen = [], []
    for vlan in plan.get("vlans", []):
        try:
            net = ipaddress.ip_network(vlan["subnet"])
            gw = ipaddress.ip_address(vlan["gateway"])
        except (KeyError, ValueError) as exc:
            errors.append(f"VLAN {vlan.get('id')}: {exc}")
            continue
        if gw not in net:
            errors.append(f"VLAN {vlan['id']}: gateway {gw} is not inside {net}")
        for other_id, other in seen:
            if net.overlaps(other):
                errors.append(f"VLAN {vlan['id']}: {net} overlaps VLAN {other_id} {other}")
        seen.append((vlan["id"], net))
    return errors


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("csv", type=Path, nargs="?", default=HERE / "fixtures" / "vlan_plan.csv")
    parser.add_argument("--site", default="HQ")
    parser.add_argument("--check", type=Path, help="validate an existing JSON file instead of building one")
    parser.add_argument("-o", "--output", type=Path, help="write the plan here (default: print)")
    args = parser.parse_args(argv)

    if args.check:
        try:
            plan = json.loads(args.check.read_text(encoding="utf-8"))
        except json.JSONDecodeError as exc:
            print(f"{args.check}: not valid JSON: {exc.msg} (line {exc.lineno}, column {exc.colno})")
            return 1
    else:
        plan = build_plan(args.csv, args.site)

    problems = schema_errors(plan) + address_errors(plan)
    for problem in problems:
        print(f"INVALID {problem}")
    if problems:
        return 1

    text = json.dumps(plan, indent=2) + "\n"
    if args.output:
        args.output.write_text(text, encoding="utf-8")
        print(f"valid plan with {len(plan['vlans'])} VLANs written to {args.output}")
    elif not args.check:
        print(text, end="")
    else:
        print(f"{args.check}: valid ({len(plan['vlans'])} VLANs)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
