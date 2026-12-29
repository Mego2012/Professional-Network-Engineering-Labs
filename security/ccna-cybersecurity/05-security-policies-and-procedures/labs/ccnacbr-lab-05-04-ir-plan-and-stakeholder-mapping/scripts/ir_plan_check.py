#!/usr/bin/env python3
"""Lab 05-04: check an incident response plan, a stakeholder RACI and a phase card sort.

  plan   every NIST SP 800-61 Rev. 2 section 2.3.2 plan element has a heading and no TODO remains
  raci   every stakeholder has a role in every phase; each phase has exactly one A and at least one R
  cards  learner phase for each card compared with the answer key

Standard library only.
  python3 scripts/ir_plan_check.py --plan data/ir-plan-template.md --raci data/raci-matrix.csv \
      --cards data/phase-cards.csv --key data/answer-key/phase-cards-solution.csv
"""
from __future__ import annotations

import argparse
import csv
import re
import sys
from pathlib import Path

PLAN_ELEMENTS = [
    "Mission", "Strategies and Goals", "Senior Management Approval",
    "Organizational Approach to Incident Response",
    "Communication with the Organization and Other Organizations",
    "Metrics for Measuring Incident Response Capability",
    "Roadmap for Maturing the Capability", "How the Program Fits into the Overall Organization",
]
PHASES = ["preparation", "detection_and_analysis", "containment_eradication_recovery", "post_incident"]
VALID_RACI = {"R", "A", "C", "I"}


def check_plan(path: Path) -> int:
    text = path.read_text(encoding="utf-8")
    errors = 0
    sections = dict(re.findall(r"^## (.+?)\n(.*?)(?=^## |\Z)", text, flags=re.M | re.S))
    for element in PLAN_ELEMENTS:
        body = sections.get(element)
        if body is None:
            print(f"  plan: MISSING element '{element}'")
            errors += 1
        elif "TODO" in body or len(body.split()) < 12:
            print(f"  plan: INCOMPLETE '{element}' ({len(body.split())} words, TODO={'TODO' in body})")
            errors += 1
    print(f"plan {path.name}: {len(PLAN_ELEMENTS) - errors}/{len(PLAN_ELEMENTS)} elements complete")
    return errors


def check_raci(path: Path) -> int:
    with path.open(newline="", encoding="utf-8") as fh:
        rows = list(csv.DictReader(fh))
    errors = 0
    for phase in PHASES:
        roles = [(r["stakeholder"], (r[phase] or "").strip().upper()) for r in rows]
        blanks = [s for s, v in roles if not v]
        bad = [f"{s}={v}" for s, v in roles if v and v not in VALID_RACI]
        accountable = [s for s, v in roles if v == "A"]
        responsible = [s for s, v in roles if v == "R"]
        problems = []
        if blanks:
            problems.append(f"no role for: {'; '.join(blanks)}")
        if bad:
            problems.append(f"invalid codes: {', '.join(bad)}")
        if len(accountable) != 1:
            problems.append(f"{len(accountable)} Accountable (need exactly 1)")
        if not responsible:
            problems.append("no Responsible")
        print(f"  raci {phase:<33} {'OK' if not problems else ' | '.join(problems)}")
        errors += bool(problems)
    return errors


def check_cards(path: Path, key: Path) -> int:
    def load(p: Path) -> dict[str, str]:
        with p.open(newline="", encoding="utf-8") as fh:
            return {r["card"]: (r["your_phase"] or "").strip() for r in csv.DictReader(fh)}
    mine, sol = load(path), load(key)
    right = 0
    for card, want in sol.items():
        got = mine.get(card, "")
        if got == want:
            right += 1
        else:
            print(f"  card: '{card}' -> '{got or '(blank)'}' (expected {want})")
    print(f"cards: {right}/{len(sol)} correct")
    return len(sol) - right


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--plan", type=Path)
    ap.add_argument("--raci", type=Path)
    ap.add_argument("--cards", type=Path)
    ap.add_argument("--key", type=Path, help="answer key for --cards")
    a = ap.parse_args()
    errors = 0
    if a.plan:
        errors += check_plan(a.plan)
    if a.raci:
        errors += check_raci(a.raci)
    if a.cards and a.key:
        errors += check_cards(a.cards, a.key)
    print("RESULT:", "PASS" if errors == 0 else f"{errors} problem(s)")
    sys.exit(1 if errors else 0)


if __name__ == "__main__":
    main()
