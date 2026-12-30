#!/usr/bin/env python3
"""Build and validate a Veeam ONE Business View categorisation CSV.

Veeam ONE imports Business View categories from a CSV file (Server, ObjectType, MoRef, then one column per category;
a cell holds a group name, is empty, or says "Excluded"). See the Veeam ONE 13 User Guide, "Importing and Exporting
Categorization Data", CSV File Structure.

    build     inventory CSV + JSON rules  ->  Business View CSV
    validate  Business View CSV           ->  list of problems (exit 1 if any)

Inventory CSV columns: Server, ObjectType, MoRef, Name, and any extra attributes (e.g. Owner, Notes).
Rules JSON: {"categories": {"<Category>": [{"field": "Name", "op": "startswith", "value": "ERP-", "group": "ERP"}, ...]},
             "exclude": [{"field": "Name", "op": "contains", "value": "-tmpl"}]}
Ops: equals, startswith, endswith, contains, regex. First matching rule wins per category; no match = empty cell.

Usage:
    python3 bv_csv.py build --inventory inventory.csv --rules rules.json --out business-view.csv
    python3 bv_csv.py validate business-view.csv
"""
from __future__ import annotations

import argparse
import csv
import json
import re
import sys
from pathlib import Path

REQUIRED = ["Server", "ObjectType", "MoRef"]
# Object types accepted by the Veeam ONE 13 CSV import (user guide, CSV File Structure).
OBJECT_TYPES = {"VirtualMachine", "HostSystem", "Storage", "ClusterComputerResource", "HvCluster", "HvCsvDisk",
                "HvHost", "HvPhysicalDisk", "HvVirtualMachine", "VeeamBpAgent", "SMBShare"}
EXCLUDED = "Excluded"
OPS = {
    "equals": lambda a, b: a.lower() == b.lower(),
    "startswith": lambda a, b: a.lower().startswith(b.lower()),
    "endswith": lambda a, b: a.lower().endswith(b.lower()),
    "contains": lambda a, b: b.lower() in a.lower(),
    "regex": lambda a, b: re.search(b, a) is not None,
}


def matches(row: dict, rule: dict) -> bool:
    op = OPS.get(rule.get("op", "equals"))
    if op is None:
        raise ValueError(f"unknown op {rule.get('op')!r}")
    return op(row.get(rule["field"], "") or "", str(rule["value"]))


def build(inventory: list[dict], rules: dict) -> tuple[list[str], list[dict]]:
    categories = list(rules.get("categories", {}))
    header = REQUIRED + categories
    out = []
    for row in inventory:
        excluded = any(matches(row, r) for r in rules.get("exclude", []))
        rec = {k: row[k] for k in REQUIRED}
        for cat in categories:
            if excluded:
                rec[cat] = EXCLUDED
                continue
            rec[cat] = next((r["group"] for r in rules["categories"][cat] if matches(row, r)), "")
        out.append(rec)
    return header, out


def validate(header: list[str], rows: list[dict]) -> list[str]:
    problems = []
    for col in REQUIRED:
        if col not in header:
            problems.append(f"missing mandatory column '{col}'")
    if problems:
        return problems
    categories = header[len(REQUIRED):]
    if header[:len(REQUIRED)] != REQUIRED:
        problems.append("the first columns must be Server, ObjectType, MoRef")
    if not categories:
        problems.append("no category columns after Server, ObjectType, MoRef")
    if len(set(categories)) != len(categories):
        problems.append("duplicate category column names")
    seen = set()
    for n, row in enumerate(rows, start=2):  # line 1 is the header
        key = (row["Server"].lower(), row["MoRef"])
        if not row["Server"] or not row["MoRef"]:
            problems.append(f"line {n}: Server and MoRef must not be empty")
        if row["ObjectType"] not in OBJECT_TYPES:
            problems.append(f"line {n}: unknown ObjectType '{row['ObjectType']}'")
        if key in seen:
            problems.append(f"line {n}: duplicate object {key[0]}/{key[1]}")
        seen.add(key)
        values = [row.get(c) or "" for c in categories]
        if EXCLUDED in values and any(v not in ("", EXCLUDED) for v in values):
            problems.append(f"line {n}: object is Excluded in one category but grouped in another - check the intent")
        for c, v in zip(categories, values, strict=True):
            if v != v.strip():
                problems.append(f"line {n}: leading/trailing spaces in {c} value '{v}'")
    return problems


def read_csv(path: Path) -> tuple[list[str], list[dict]]:
    with path.open(newline="", encoding="utf-8-sig") as fh:
        reader = csv.DictReader(fh)
        return list(reader.fieldnames or []), list(reader)


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    sub = ap.add_subparsers(dest="cmd", required=True)
    b = sub.add_parser("build")
    b.add_argument("--inventory", type=Path, required=True)
    b.add_argument("--rules", type=Path, required=True)
    b.add_argument("--out", type=Path, required=True)
    v = sub.add_parser("validate")
    v.add_argument("csv", type=Path)
    args = ap.parse_args(argv)

    if args.cmd == "build":
        _, inventory = read_csv(args.inventory)
        rules = json.loads(args.rules.read_text(encoding="utf-8"))
        header, rows = build(inventory, rules)
        problems = validate(header, rows)
        with args.out.open("w", newline="", encoding="utf-8") as fh:
            writer = csv.DictWriter(fh, fieldnames=header)
            writer.writeheader()
            writer.writerows(rows)
        summary: dict[str, dict[str, int]] = {}
        for cat in header[len(REQUIRED):]:
            counts: dict[str, int] = {}
            for r in rows:
                counts[r[cat] or "(ungrouped)"] = counts.get(r[cat] or "(ungrouped)", 0) + 1
            summary[cat] = counts
        print(f"wrote {args.out} - {len(rows)} objects, categories: {json.dumps(summary)}")
    else:
        header, rows = read_csv(args.csv)
        problems = validate(header, rows)
        print(f"{args.csv}: {len(rows)} objects checked")
    for p in problems:
        print(f"PROBLEM: {p}")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
