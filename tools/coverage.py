#!/usr/bin/env python3
"""Certification coverage checker: Certification -> Exam -> Domain -> Subdomain -> Topic -> labs.

Inputs
  certifications/*.yaml   official blueprints (docs/conventions/certification-schema.json)
  **/lab.yaml             each lab lists the topics it practises in `objectives`
                          (e.g. "ccna-200-301-v1.1:2.2.c")

A *topic* is a leaf of the blueprint: an objective's sub-item (e.g. 1.1.a), or the objective
itself when it has no sub-items (e.g. 1.5). A topic is COMPLETE when it has theory (a module
mapped in the registry with `modules:`) and at least 3 practical labs that cover the levels
fundamentals, intermediate and advanced.

Errors (exit code 1, fail CI):
  - registry not valid against the schema, duplicate ids
  - a lab references an unknown certification or objective, or a parent objective that has topics
  - a registry `modules:` path that does not exist
  - a lab whose "8. Implementation Steps" section has no real instructions
  - a certification with coverage_claim: complete that is below 100%
Gaps (reported, not errors): topics without theory, topics with fewer than 3 labs.

Usage
  python3 tools/coverage.py                 # print summary, write COVERAGE.md
  python3 tools/coverage.py --check         # CI: errors + COVERAGE.md must be current
  python3 tools/coverage.py --gaps ccna-200-301-v1.1   # list every gap of one certification
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path

import yaml
from jsonschema import Draft202012Validator

from common import REPO_ROOT, iter_files

SCHEMA = Draft202012Validator(json.loads((REPO_ROOT / "docs/conventions/certification-schema.json").read_text()))
REPORT = REPO_ROOT / "COVERAGE.md"
LEVELS = ("fundamentals", "intermediate", "advanced")
MIN_LABS = 3
QUESTION_TARGET = 20
IMPL_MIN_LINES = 6


@dataclass
class Topic:
    cert: str
    id: str
    text: str
    domain: str
    subdomain: str
    subdomain_text: str
    status: str = "current"
    modules: list[str] = field(default_factory=list)
    labs: list[dict] = field(default_factory=list)
    questions: int = 0

    @property
    def levels(self) -> set[str]:
        return {lab["level"] for lab in self.labs if lab.get("level")}

    @property
    def missing_parts(self) -> list[str]:
        parts = []
        if not self.modules:
            parts.append("theory")
        if len(self.labs) < MIN_LABS or not set(LEVELS) <= self.levels:
            parts.append("labs")
        if self.questions < QUESTION_TARGET:
            parts.append("questions")
        return parts

    @property
    def state(self) -> str:
        if self.status == "retired":
            return "retired"
        if not self.missing_parts:
            return "complete"
        if self.modules or self.labs or self.questions:
            return "partial"
        return "missing"


def load_registries(errors: list[str]) -> dict[str, dict]:
    regs = {}
    for path in sorted((REPO_ROOT / "certifications").glob("*.yaml")):
        doc = yaml.safe_load(path.read_text(encoding="utf-8"))
        for e in SCHEMA.iter_errors(doc):
            errors.append(f"{path.relative_to(REPO_ROOT)}: {'/'.join(map(str, e.path)) or '<root>'}: {e.message}")
        if isinstance(doc, dict) and "id" in doc:
            if doc["id"] in regs:
                errors.append(f"{path.name}: duplicate certification id {doc['id']}")
            doc["_path"] = path
            regs[doc["id"]] = doc
    return regs


def leaf_topics(reg: dict, errors: list[str]) -> tuple[dict[str, Topic], set[str]]:
    topics: dict[str, Topic] = {}
    parents: set[str] = set()
    for dom in reg["domains"]:
        for obj in dom["objectives"]:
            subs = obj.get("topics") or []
            if subs:
                parents.add(obj["id"])
            for item in subs or [obj]:
                mods = item.get("modules") or obj.get("modules") or []
                for m in mods:
                    if not (REPO_ROOT / m / "README.md").is_file():
                        errors.append(f"{reg['_path'].name}: {item['id']}: module '{m}' not found")
                if item["id"] in topics:
                    errors.append(f"{reg['_path'].name}: duplicate objective id {item['id']}")
                topics[item["id"]] = Topic(reg["id"], item["id"], item["text"], f"{dom['id']} {dom['title']}",
                                           obj["id"], obj["text"], item.get("status", obj.get("status", "current")),
                                           mods)
    return topics, parents


def implementation_ok(readme: Path) -> bool:
    lines = readme.read_text(encoding="utf-8").splitlines()
    body, inside = [], False
    for line in lines:
        if re.match(r"^##\s+8\.\s+Implementation Steps", line):
            inside = True
            continue
        if inside and re.match(r"^##\s+\d+\.", line):
            break
        if inside and line.strip():
            body.append(line)
    return len(body) >= IMPL_MIN_LINES


def analyse() -> tuple[dict, dict[str, dict[str, Topic]], list[str], list[dict]]:
    errors: list[str] = []
    regs = load_registries(errors)
    all_topics: dict[str, dict[str, Topic]] = {}
    parents: dict[str, set[str]] = {}
    for cid, reg in regs.items():
        all_topics[cid], parents[cid] = leaf_topics(reg, errors)
        if reg.get("status") == "retired":          # kept for reference only, not a coverage target
            for t in all_topics[cid].values():
                t.status = "retired"
    labs = []
    for path in iter_files([REPO_ROOT], (".yaml",)):
        if path.name != "lab.yaml":
            continue
        meta = yaml.safe_load(path.read_text(encoding="utf-8")) or {}
        lab = {"id": meta.get("id"), "title": meta.get("title", ""), "level": meta.get("level"),
               "status": meta.get("validation_status"), "path": path.parent.relative_to(REPO_ROOT).as_posix(),
               "track": meta.get("track")}
        labs.append(lab)
        readme = path.parent / "README.md"
        if readme.is_file() and meta.get("track") != "project" and not implementation_ok(readme):
            errors.append(f"{lab['path']}: section '8. Implementation Steps' has no real instructions")
        for ref in meta.get("objectives") or []:
            cid, _, oid = ref.partition(":")
            if cid not in regs:
                errors.append(f"{lab['path']}/lab.yaml: unknown certification '{cid}' in objectives")
            elif oid in parents[cid]:
                errors.append(f"{lab['path']}/lab.yaml: '{ref}' has sub-topics; map the lab to the specific topics")
            elif oid not in all_topics[cid]:
                errors.append(f"{lab['path']}/lab.yaml: unknown objective '{ref}'")
            else:
                all_topics[cid][oid].labs.append(lab)
    from questions import question_counts
    for cid, counts in question_counts().items():
        for tid, n in counts.items():
            if tid in all_topics.get(cid, {}):
                all_topics[cid][tid].questions = n
    for cid, reg in regs.items():
        if reg.get("coverage_claim") == "complete":
            gaps = [t for t in all_topics[cid].values() if t.state not in ("complete", "retired")]
            if gaps:
                errors.append(f"{reg['_path'].name}: coverage_claim is 'complete' but {len(gaps)} topic(s) are not")
    return regs, all_topics, errors, labs


def summary_row(reg: dict, topics: dict[str, Topic]) -> dict:
    active = [t for t in topics.values() if t.state != "retired"]
    complete = sum(t.state == "complete" for t in active)
    labs = {lab["path"]: lab for t in active for lab in t.labs}
    return {
        "subdomains": len({t.subdomain for t in active}),
        "topics": len(active),
        "theory": sum(bool(t.modules) for t in active),
        "with_labs": sum(bool(t.labs) for t in active),
        "labs3": sum(len(t.labs) >= MIN_LABS and set(LEVELS) <= t.levels for t in active),
        "questions": sum(t.questions for t in active),
        "q_ok": sum(t.questions >= QUESTION_TARGET for t in active),
        "complete": complete,
        "missing": sum(t.state == "missing" for t in active),
        "labs": len(labs),
        "tested": sum(lab["status"] == "emulator-tested" for lab in labs.values()),
        "pct": round(100 * complete / len(active), 1) if active else 0.0,
    }


def render(regs: dict, all_topics: dict[str, dict[str, Topic]]) -> str:
    out = ["# Certification Coverage Report", "",
           "> Generated by `tools/coverage.py` from `certifications/*.yaml` and the `objectives` of every `lab.yaml`. "
           "Do not edit by hand.", "",
           "A **topic** is a leaf of the official blueprint (for example CCNA 1.1.a). It is **complete** when it has "
           "theory (a mapped module), **at least 3 practical labs** covering fundamentals, intermediate and advanced, "
           f"**and at least {QUESTION_TARGET} original questions**. "
           "No certification is marked complete until every topic is complete.", "",
           "| Certification | Exam | Version | Status | Topics | Theory | ≥3 levelled labs | ≥20 questions | Complete "
           "| Missing entirely | Labs mapped | Questions | Completion | Practical testing |",
           "|---|---|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for cid, reg in regs.items():
        r = summary_row(reg, all_topics[cid])
        testing = f"{r['tested']} of {r['labs']} labs emulator-tested" if r["labs"] else "-"
        out.append(f"| [{reg['certification']}](#{cid.replace('.', '')}) | {reg['exam']} | {reg['version']} | {reg['status']} | "
                   f"{r['topics']} | {r['theory']} | {r['labs3']} | {r['q_ok']} | {r['complete']} | "
                   f"{r['missing']} | {r['labs']} | {r['questions']} | **{r['pct']}%** | {testing} |")
    out += ["", "Legend: ✅ complete · 🟡 partial (the State column lists what is missing: theory, labs, questions) · "
            "❌ nothing yet · ⛔ retired", ""]
    for cid, reg in regs.items():
        topics = all_topics[cid]
        out += [f'<a id="{cid.replace(".", "")}"></a>', "", f"## {reg['certification']} — {reg['exam']} ({reg['version']})", "",
                f"Status: **{reg['status']}** · Source: [{reg['source']['url']}]({reg['source']['url']}) "
                f"(retrieved {reg['source']['retrieved']}) · Registry: "
                f"[{reg['_path'].relative_to(REPO_ROOT).as_posix()}]({reg['_path'].relative_to(REPO_ROOT).as_posix()})", ""]
        if reg.get("notes"):
            out += [f"> {reg['notes']}", ""]
        current_domain = None
        for t in topics.values():
            if t.domain != current_domain:
                current_domain = t.domain
                out += ["", f"### {t.domain}", "", "| Topic | Theory | Labs (levels) | Questions | State |", "|---|---|---|---|---|"]
            icon = {"complete": "✅", "partial": "🟡", "missing": "❌", "retired": "⛔"}[t.state]
            label = t.id if t.id == t.subdomain else f"{t.id} ({t.subdomain})"
            theory = ", ".join(f"[{Path(m).name}]({m}/README.md)" for m in t.modules) or "—"
            lv = "".join(x[0].upper() for x in LEVELS if x in t.levels)
            labs = f"{len(t.labs)}" + (f" ({lv})" if lv else "")
            text = t.text.replace("|", "/")
            todo = "" if t.state in ("complete", "retired") else " needs " + ", ".join(t.missing_parts)
            out.append(f"| **{label}** {text} | {theory} | {labs} | {t.questions} | {icon}{todo} |")
        out.append("")
    return "\n".join(out) + "\n"


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--check", action="store_true", help="fail on errors or a stale COVERAGE.md")
    ap.add_argument("--gaps", metavar="CERT_ID", help="list the gaps of one certification")
    args = ap.parse_args(argv)
    regs, all_topics, errors, _ = analyse()
    for e in errors:
        print(f"ERROR {e}")
    if args.gaps:
        for t in all_topics.get(args.gaps, {}).values():
            if t.state not in ("complete", "retired"):
                need = []
                if not t.modules:
                    need.append("theory")
                if len(t.labs) < MIN_LABS:
                    need.append(f"{MIN_LABS - len(t.labs)} lab(s)")
                missing_lv = [lv for lv in LEVELS if lv not in t.levels]
                if missing_lv:
                    need.append("levels: " + "/".join(missing_lv))
                print(f"{t.id:10} {t.state:8} needs {', '.join(need):40} {t.text[:70]}")
        return 1 if errors else 0
    for cid, reg in regs.items():
        r = summary_row(reg, all_topics[cid])
        print(f"{cid:34} topics={r['topics']:3} theory={r['theory']:3} labs-mapped={r['labs']:3} "
              f"complete={r['complete']:3} missing={r['missing']:3} completion={r['pct']}%")
    content = render(regs, all_topics)
    if args.check:
        if not REPORT.is_file() or REPORT.read_text(encoding="utf-8") != content:
            print("STALE COVERAGE.md: run python3 tools/coverage.py")
            errors.append("stale report")
    else:
        REPORT.write_text(content, encoding="utf-8")
    print(f"[coverage] {'FAILED' if errors else 'OK'}: {len(regs)} certifications, "
          f"{sum(len(t) for t in all_topics.values())} topics, {len(errors)} error(s)")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
