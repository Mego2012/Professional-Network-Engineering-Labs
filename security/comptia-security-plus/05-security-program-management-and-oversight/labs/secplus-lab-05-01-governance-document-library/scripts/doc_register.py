#!/usr/bin/env python3
"""Build a governance document register from Markdown files with front matter and lint it.

Each document starts with a front-matter block:

    ---
    id: STD-001
    type: standard            # policy | standard | procedure | guideline | plan
    title: Password Standard
    owner: IAM Lead
    approver: CISO
    version: 1.2
    status: approved          # draft | approved | retired
    effective: 2026-01-15
    next_review: 2027-01-15
    classification: internal
    parent: POL-003           # comma-separated ids of the documents this one implements
    covers: access-control    # optional comma-separated tags (required policy set, plan types)
    ---

Usage:
    python3 doc_register.py LIBRARY_DIR [--today YYYY-MM-DD] [--register out.csv] [--tree]

Exit code 0 when no ERROR findings, 1 otherwise. Standard library only.
"""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import sys
from pathlib import Path

REQUIRED = ["id", "type", "title", "owner", "approver", "version", "status", "effective", "next_review",
            "classification"]
TYPES = ["policy", "standard", "procedure", "guideline", "plan"]
# Which document types may sit above each type in the hierarchy.
ALLOWED_PARENTS = {
    "policy": set(),
    "standard": {"policy"},
    "procedure": {"policy", "standard"},
    "guideline": {"policy", "standard"},
    "plan": {"policy"},
}
# Approval authority per type (the lab's governance charter, data/templates/governance-charter.md).
APPROVERS = {
    "policy": {"Executive Committee", "Board"},
    "standard": {"CISO", "Executive Committee"},
    "procedure": {"CISO", "IT Operations Manager", "Process Owner", "HR Director", "Privacy Officer"},
    "guideline": {"CISO", "Security Architect", "IT Operations Manager"},
    "plan": {"Executive Committee", "CISO"},
}
MAX_REVIEW_DAYS = {"policy": 366, "standard": 366, "procedure": 366, "guideline": 731, "plan": 366}
REQUIRED_POLICY_SET = ["information-security", "aup", "byod", "clean-desk", "incident-response",
                       "data-classification-retention", "access-control", "data-disposal",
                       "vulnerability-disclosure", "privacy"]
REQUIRED_PLANS = ["business-continuity", "disaster-recovery"]
CLASSIFICATIONS = {"public", "internal", "confidential", "restricted"}


def parse_front_matter(path: Path) -> dict[str, str]:
    lines = path.read_text(encoding="utf-8").splitlines()
    if not lines or lines[0].strip() != "---":
        return {}
    meta: dict[str, str] = {}
    for line in lines[1:]:
        if line.strip() == "---":
            break
        if ":" in line:
            key, value = line.split(":", 1)
            value = value.split(" #", 1)[0].strip()
            meta[key.strip()] = value
    meta["_file"] = path.name
    return meta


def as_date(text: str) -> dt.date | None:
    try:
        return dt.date.fromisoformat(text)
    except ValueError:
        return None


def lint(docs: list[dict[str, str]], today: dt.date) -> list[tuple[str, str, str]]:
    findings: list[tuple[str, str, str]] = []
    by_id: dict[str, dict[str, str]] = {}
    for d in docs:
        did = d.get("id", d["_file"])
        if did in by_id:
            findings.append(("ERROR", did, f"duplicate id (also in {by_id[did]['_file']})"))
        by_id[did] = d
    for d in docs:
        did = d.get("id", d["_file"])
        missing = [f for f in REQUIRED if not d.get(f)]
        if missing:
            findings.append(("ERROR", did, "missing field(s): " + ", ".join(missing)))
        dtype = d.get("type", "")
        if dtype not in TYPES:
            findings.append(("ERROR", did, f"unknown type '{dtype}'"))
            continue
        if d.get("approver") and d["approver"] not in APPROVERS[dtype]:
            findings.append(("ERROR", did, f"approver '{d['approver']}' lacks authority for a {dtype} "
                             f"(allowed: {', '.join(sorted(APPROVERS[dtype]))})"))
        if d.get("classification") and d["classification"] not in CLASSIFICATIONS:
            findings.append(("WARN", did, f"classification '{d['classification']}' is not in the scheme"))
        parents = [p.strip() for p in d.get("parent", "").split(",") if p.strip()]
        if dtype != "policy" and not parents:
            findings.append(("ERROR", did, f"a {dtype} must name the parent document it implements"))
        for p in parents:
            if p not in by_id:
                findings.append(("ERROR", did, f"parent {p} does not exist in the library"))
            elif by_id[p].get("type") not in ALLOWED_PARENTS[dtype]:
                findings.append(("ERROR", did, f"parent {p} is a {by_id[p].get('type')}; a {dtype} may only "
                                 f"implement: {', '.join(sorted(ALLOWED_PARENTS[dtype])) or 'nothing'}"))
            elif by_id[p].get("status") == "retired":
                findings.append(("WARN", did, f"parent {p} is retired"))
        eff, nxt = as_date(d.get("effective", "")), as_date(d.get("next_review", ""))
        if d.get("effective") and eff is None or d.get("next_review") and nxt is None:
            findings.append(("ERROR", did, "dates must be ISO 8601 (YYYY-MM-DD)"))
        if eff and nxt:
            if (nxt - eff).days > MAX_REVIEW_DAYS[dtype]:
                findings.append(("WARN", did, f"review cycle {(nxt - eff).days} days exceeds "
                                 f"{MAX_REVIEW_DAYS[dtype]} for a {dtype}"))
            if nxt < today and d.get("status") != "retired":
                findings.append(("ERROR", did, f"review overdue since {nxt} ({(today - nxt).days} days)"))
        if d.get("status") == "draft" and eff and eff <= today:
            findings.append(("WARN", did, "draft document already has an effective date in the past"))
    covered = {t.strip() for d in docs if d.get("status") == "approved"
               for t in d.get("covers", "").split(",") if t.strip()}
    for tag in REQUIRED_POLICY_SET:
        if tag not in covered:
            findings.append(("ERROR", "LIBRARY", f"required policy area not covered by an approved document: {tag}"))
    for tag in REQUIRED_PLANS:
        if tag not in covered:
            findings.append(("ERROR", "LIBRARY", f"required plan missing: {tag}"))
    return findings


def print_tree(docs: list[dict[str, str]]) -> None:
    children: dict[str, list[dict[str, str]]] = {}
    for d in docs:
        for p in [x.strip() for x in d.get("parent", "").split(",") if x.strip()]:
            children.setdefault(p, []).append(d)

    def walk(d: dict[str, str], depth: int, seen: set[str]) -> None:
        print(f"{'  ' * depth}- {d.get('id')} [{d.get('type')}] {d.get('title')}")
        if d.get("id") in seen:
            return
        for c in sorted(children.get(d.get("id", ""), []), key=lambda x: x.get("id", "")):
            walk(c, depth + 1, seen | {d.get("id", "")})

    for d in sorted((d for d in docs if d.get("type") == "policy"), key=lambda x: x.get("id", "")):
        walk(d, 0, set())


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    ap.add_argument("library", type=Path)
    ap.add_argument("--today", type=dt.date.fromisoformat, default=dt.date.today())
    ap.add_argument("--register", type=Path, help="write the document register as CSV")
    ap.add_argument("--tree", action="store_true", help="print the policy hierarchy")
    args = ap.parse_args()

    docs = [m for m in (parse_front_matter(p) for p in sorted(args.library.glob("*.md"))) if m]
    if not docs:
        print(f"no documents with front matter in {args.library}", file=sys.stderr)
        return 2
    if args.register:
        with args.register.open("w", newline="", encoding="utf-8") as fh:
            w = csv.DictWriter(fh, fieldnames=REQUIRED + ["parent", "covers", "_file"], extrasaction="ignore")
            w.writeheader()
            w.writerows(docs)
    counts: dict[str, int] = {}
    for d in docs:
        counts[d.get("type", "?")] = counts.get(d.get("type", "?"), 0) + 1
    print(f"Documents: {len(docs)} (" + ", ".join(f"{k} {v}" for k, v in sorted(counts.items())) + ")")
    if args.tree:
        print_tree(docs)
    findings = lint(docs, args.today)
    for level, did, msg in sorted(findings, key=lambda f: (f[0] != "ERROR", f[1])):
        print(f"{level:5} {did:8} {msg}")
    errors = sum(1 for f in findings if f[0] == "ERROR")
    print(f"Result: {errors} error(s), {len(findings) - errors} warning(s)")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
