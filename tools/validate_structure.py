#!/usr/bin/env python3
"""Validate the academy's structural contracts.

Checks
- Module READMEs (any directory that contains a `labs/` directory) have the
  required headings from docs/conventions/STYLE-GUIDE.md.
- Labs (directories with `lab.yaml`) have a schema-valid lab.yaml, the 13 lab
  README sections in order (or the 12 project sections for track=project),
  existing config paths, consistent link endpoints, and final configs.
- Tickets (directories with `ticket.yaml`) have schema-valid metadata, the
  required README headings, and non-empty broken/ and fixed/ directories.
- Automation projects (automation/NN-*) document purpose, requirements, sample
  input/output and safe execution.
- No empty files and no empty directories.

Usage: python3 tools/validate_structure.py [paths...]
"""
from __future__ import annotations

import json
import os
import re
from pathlib import Path

import yaml
from jsonschema import Draft202012Validator

from common import REPO_ROOT, SKIP_DIRS, Reporter, headings, main_guard, rel, roots_from_argv

CONV = REPO_ROOT / "docs" / "conventions"
LAB_SCHEMA = Draft202012Validator(json.loads((CONV / "lab-schema.json").read_text()))
TICKET_SCHEMA = Draft202012Validator(json.loads((CONV / "ticket-schema.json").read_text()))

MODULE_HEADINGS = ["Learning Objectives", "Exam Mapping", "Key Concepts", "Configuration Reference",
                   "Verification Commands", "Troubleshooting", "Knowledge Check", "Labs", "ملخص بالعربية"]
LAB_SECTIONS = ["Objective", "Scenario", "Required Devices", "Topology", "IP Addressing Table",
                "VLAN Table", "Configuration Files", "Implementation Steps", "Verification",
                "Expected Output", "Troubleshooting Scenarios", "Final Solution", "Lessons Learned"]
PROJECT_SECTIONS = ["Business Requirements", "Architecture", "Physical Topology", "Logical Topology",
                    "Addressing Plan", "Device Configurations", "Server Configurations",
                    "Implementation Procedure", "Failure Scenarios", "Troubleshooting",
                    "Testing and Validation", "Final Documentation"]
TICKET_HEADINGS = ["Scenario", "Symptoms", "Diagnostic Commands", "Root Cause Analysis",
                   "Correction", "Verification", "Lessons Learned"]
AUTOMATION_HEADINGS = ["Purpose", "Requirements", "Usage", "Sample Input", "Sample Output", "Safe Execution"]
LAB_SECTIONS_V2 = LAB_SECTIONS + ["Cleanup and Reset"]
NETWORK_TRACKS = {"ccna", "ccnp-encor", "ccnp-enarsi"}

# Permanent repository rule: every topic (module) has at least MIN_LABS practical labs that
# progress fundamentals -> intermediate -> advanced, and every lab documents cleanup/reset and
# its external requirements. Modules listed in PENDING_FILE are being upgraded to the rule:
# they only produce warnings. The file is temporary and is deleted when it is empty.
MIN_LABS = 3
LEVELS = ["fundamentals", "intermediate", "advanced"]
PENDING_FILE = REPO_ROOT / "tools" / "lab-rule-pending.txt"


def load_pending() -> set[str]:
    # LAB_RULE_STRICT=1 checks every module against the full rule (used while upgrading modules)
    if os.environ.get("LAB_RULE_STRICT") == "1" or not PENDING_FILE.is_file():
        return set()
    return {ln.strip() for ln in PENDING_FILE.read_text(encoding="utf-8").splitlines()
            if ln.strip() and not ln.startswith("#")}


PENDING = load_pending()


def module_of(lab: Path) -> Path | None:
    """The module directory of a lab (<module>/labs/<lab-id>), or None for projects."""
    return lab.parent.parent if lab.parent.name == "labs" else None


def is_pending(module: Path | None) -> bool:
    return module is not None and rel(module) in PENDING
ALLOWED_EMPTY = {"__init__.py"}


def h2(md: str) -> list[str]:
    return [t for lvl, t in headings(md) if lvl == 2]


def check_ordered_numbered(readme: Path, expected: list[str], rep: Reporter) -> None:
    numbered = []
    for t in h2(readme.read_text(encoding="utf-8")):
        m = re.match(r"^(\d+)\.\s+(.*)$", t)
        if m:
            numbered.append((int(m.group(1)), m.group(2).strip()))
    want = list(enumerate(expected, 1))
    if numbered != want:
        got = [f"{n}. {t}" for n, t in numbered]
        missing = [f"{n}. {t}" for n, t in want if (n, t) not in numbered]
        rep.error(f"{rel(readme)}: numbered sections mismatch; missing/misordered: {missing or got}")


def check_contains_headings(readme: Path, expected: list[str], rep: Reporter, ordered: bool = False) -> None:
    found = h2(readme.read_text(encoding="utf-8"))
    idx = []
    for want in expected:
        hits = [i for i, t in enumerate(found) if re.sub(r"^\d+\.\s*", "", t).lower().startswith(want.lower())]
        if not hits:
            rep.error(f"{rel(readme)}: missing heading '## {want}'")
        else:
            idx.append(hits[0])
    if ordered and idx != sorted(idx):
        rep.error(f"{rel(readme)}: headings out of order (expected {expected})")


def check_lab(lab: Path, rep: Reporter) -> None:
    readme = lab / "README.md"
    try:
        meta = yaml.safe_load((lab / "lab.yaml").read_text(encoding="utf-8"))
    except yaml.YAMLError as exc:
        rep.error(f"{rel(lab)}/lab.yaml: invalid YAML: {exc}")
        return
    errs = sorted(LAB_SCHEMA.iter_errors(meta), key=lambda e: list(e.path))
    for e in errs:
        rep.error(f"{rel(lab)}/lab.yaml: {'/'.join(map(str, e.path)) or '<root>'}: {e.message}")
    if errs:
        return
    if meta["id"] != lab.name:
        rep.error(f"{rel(lab)}/lab.yaml: id '{meta['id']}' must equal directory name '{lab.name}'")
    if not readme.exists():
        rep.error(f"{rel(lab)}: README.md missing")
        return
    text = readme.read_text(encoding="utf-8")
    module = module_of(lab)
    if meta["track"] == "project":
        check_ordered_numbered(readme, PROJECT_SECTIONS, rep)
    elif is_pending(module):
        # module being upgraded: legacy 13-section labs and already-upgraded 14-section labs are both fine
        sections = [h for lvl, h in headings(text) if lvl == 2 and re.match(r"^\d+\.", h)]
        check_ordered_numbered(readme, LAB_SECTIONS_V2 if len(sections) >= 14 else LAB_SECTIONS, rep)
    else:
        check_ordered_numbered(readme, LAB_SECTIONS_V2, rep)
        for field in ("level", "requirements"):
            if field not in meta:
                rep.error(f"{rel(lab)}/lab.yaml: '{field}' is required (lab rule, see docs/conventions/STYLE-GUIDE.md)")
    if "validation status" not in text.lower():
        rep.error(f"{rel(readme)}: header table must state 'Validation status'")
    if meta["validation_status"] == "static-review" and re.search(r"(?i)\bemulator-tested\b|tested (?:in|on) (?:gns3|eve-ng|cml)", text):
        rep.warn(f"{rel(readme)}: mentions emulator testing but lab.yaml says static-review")
    names = {n["name"] for n in meta["nodes"]}
    if len(names) != len(meta["nodes"]):
        rep.error(f"{rel(lab)}/lab.yaml: duplicate node names")
    for n in meta["nodes"]:
        if "config" in n and not (lab / n["config"]).is_file():
            rep.error(f"{rel(lab)}/lab.yaml: node {n['name']} config not found: {n['config']}")
    for link in meta["links"]:
        for end in (link["a"], link["b"]):
            node = end.split(":", 1)[0]
            if node not in names:
                rep.error(f"{rel(lab)}/lab.yaml: link endpoint '{end}' references unknown node")
    if meta["track"] in NETWORK_TRACKS:
        final = lab / "configs" / "final"
        if not final.is_dir() or not any(final.glob("*.cfg")):
            rep.error(f"{rel(lab)}: network labs need configs/final/*.cfg")


def check_topic_labs(module: Path, labs: list[Path], rep: Reporter) -> None:
    """Every topic needs >= MIN_LABS labs covering the three levels."""
    report = rep.warn if is_pending(module) else rep.error
    if len(labs) < MIN_LABS:
        report(f"{rel(module)}: topic has {len(labs)} lab(s); the repository rule requires at least {MIN_LABS}")
    if is_pending(module):
        return
    levels = []
    for lab in labs:
        try:
            levels.append((yaml.safe_load((lab / "lab.yaml").read_text(encoding="utf-8")) or {}).get("level"))
        except (OSError, yaml.YAMLError):
            levels.append(None)
    missing = [lv for lv in LEVELS if lv not in levels]
    if missing:
        rep.error(f"{rel(module)}: labs must progress fundamentals -> intermediate -> advanced; missing level(s): "
                  + ", ".join(missing))


def check_ticket(t: Path, rep: Reporter) -> None:
    try:
        meta = yaml.safe_load((t / "ticket.yaml").read_text(encoding="utf-8"))
    except yaml.YAMLError as exc:
        rep.error(f"{rel(t)}/ticket.yaml: invalid YAML: {exc}")
        return
    for e in TICKET_SCHEMA.iter_errors(meta):
        rep.error(f"{rel(t)}/ticket.yaml: {'/'.join(map(str, e.path)) or '<root>'}: {e.message}")
    readme = t / "README.md"
    if not readme.exists():
        rep.error(f"{rel(t)}: README.md missing")
        return
    check_contains_headings(readme, TICKET_HEADINGS, rep, ordered=True)
    if isinstance(meta, dict) and "id" in meta:
        first = next((h for lvl, h in headings(readme.read_text(encoding="utf-8")) if lvl == 1), "")
        if not first.startswith(meta["id"]):
            rep.error(f"{rel(readme)}: H1 must start with ticket id {meta['id']}")
    for sub in ("broken", "fixed"):
        d = t / sub
        if not d.is_dir() or not any(p.is_file() for p in d.rglob("*")):
            rep.error(f"{rel(t)}: '{sub}/' directory missing or empty")


def run(argv: list[str]) -> int:
    rep = Reporter("structure")
    checked = 0
    for root in roots_from_argv(argv):
        root = root.resolve()
        for dirpath, dirnames, filenames in os.walk(root):
            dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS]
            d = Path(dirpath)
            if not dirnames and not filenames:
                rep.error(f"{rel(d)}: empty directory")
            for f in filenames:
                p = d / f
                if p.stat().st_size < 20 and f not in ALLOWED_EMPTY:
                    rep.error(f"{rel(p)}: empty or near-empty file ({p.stat().st_size} bytes)")
            if "lab.yaml" in filenames:
                checked += 1
                check_lab(d, rep)
            if "ticket.yaml" in filenames:
                checked += 1
                check_ticket(d, rep)
            if "labs" in dirnames and (d / "README.md").exists():
                checked += 1
                check_contains_headings(d / "README.md", MODULE_HEADINGS, rep)
                labs = [p for p in (d / "labs").iterdir() if p.is_dir()]
                check_topic_labs(d, labs, rep)
            if d.parent.name == "automation" and re.match(r"^\d\d-", d.name):
                checked += 1
                if not (d / "README.md").exists():
                    rep.error(f"{rel(d)}: README.md missing")
                else:
                    check_contains_headings(d / "README.md", AUTOMATION_HEADINGS, rep)
    stale = sorted(m for m in PENDING if not (REPO_ROOT / m / "labs").is_dir())
    for m in stale:
        rep.error(f"{rel(PENDING_FILE)}: '{m}' is not a module directory")
    return rep.finish(checked, "modules/labs/tickets/projects")


if __name__ == "__main__":
    main_guard(run)
