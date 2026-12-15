#!/usr/bin/env python3
"""Question banks and mock exams: validation, statistics and simulator data.

Layout
  questions/<cert-id>/<topic-id>.yaml   original questions for one official topic (question-schema.json)
  questions/<cert-id>/_exam.yaml        mock exam definition and fixed forms (see EXAM keys below)
  exam/data/<cert-id>.js                compiled data for the browser simulator (generated, do not edit)

Checks (errors fail CI)
  - schema, file name = topic id, topic is a leaf of certifications/<cert-id>.yaml
  - unique question ids (prefix <cert-id>-<topic-id>-q), unique question text (normalised)
  - choice questions: unique choice ids/texts, every choice explained, answer ids exist,
    exactly one answer (two or more for type 'multiple'); config-task: model_answer, no choices
  - no placeholder text; official-sample questions carry source_url
  - mock exam forms reference existing questions of that certification
Statistics (reported, not errors): questions per topic (target >= 20), per domain (target >= 100),
mock exam forms per certification (target >= 3).

Usage
  python3 tools/questions.py                    # validate + print statistics
  python3 tools/questions.py --build            # also write exam/data/*.js
  python3 tools/questions.py --check            # CI: validate and verify exam/data is current
  python3 tools/questions.py --forms <cert-id>  # (re)generate 3 mock exam forms in _exam.yaml
"""
from __future__ import annotations

import argparse
import json
import random
import re
import sys
from collections import Counter, defaultdict
from pathlib import Path

import yaml
from jsonschema import Draft202012Validator

from common import REPO_ROOT

QDIR = REPO_ROOT / "questions"
DATA_DIR = REPO_ROOT / "exam" / "data"
SCHEMA = Draft202012Validator(json.loads((REPO_ROOT / "docs/conventions/question-schema.json").read_text()))
TOPIC_TARGET = 20
LENGTH_CUE_MIN = 5  # eligible questions needed before the length-cue rule applies
LENGTH_CUE_MAX = 0.40  # max share of questions where the correct choice is the unique longest
DOMAIN_TARGET = 100
FORMS_TARGET = 3
PLACEHOLDER = re.compile(r"(?i)\b(TBD|TODO|lorem ipsum|placeholder|to be written|add (details|content) later)\b")
EXAM_KEYS = {"certification", "duration_minutes", "duration_source", "question_count", "question_count_source",
             "passing_score", "practice_benchmark", "notes", "forms"}


def load_registries() -> dict[str, dict]:
    regs = {}
    for path in sorted((REPO_ROOT / "certifications").glob("*.yaml")):
        doc = yaml.safe_load(path.read_text(encoding="utf-8"))
        topics = {}
        for dom in doc["domains"]:
            for obj in dom["objectives"]:
                for item in obj.get("topics") or [obj]:
                    topics[item["id"]] = {"domain": dom["id"], "domain_title": dom["title"], "text": item["text"],
                                          "subdomain": obj["id"]}
        regs[doc["id"]] = {"doc": doc, "topics": topics}
    return regs


def norm(text: str) -> str:
    return re.sub(r"[^a-z0-9]+", " ", text.lower()).strip()


def load_banks(regs: dict, errors: list[str]) -> dict[str, list[dict]]:
    banks: dict[str, list[dict]] = defaultdict(list)
    seen_ids: dict[str, str] = {}
    seen_text: dict[str, str] = {}
    if not QDIR.is_dir():
        return banks
    for path in sorted(QDIR.glob("*/*.yaml")):
        if path.name == "_exam.yaml":
            continue
        rel = path.relative_to(REPO_ROOT).as_posix()
        cert = path.parent.name
        try:
            doc = yaml.safe_load(path.read_text(encoding="utf-8"))
        except yaml.YAMLError as exc:
            errors.append(f"{rel}: invalid YAML: {exc}")
            continue
        schema_errors = list(SCHEMA.iter_errors(doc))
        for e in schema_errors:
            errors.append(f"{rel}: {'/'.join(map(str, e.path)) or '<root>'}: {e.message}")
        if schema_errors:
            continue
        if cert not in regs:
            errors.append(f"{rel}: unknown certification directory '{cert}'")
            continue
        if doc["certification"] != cert:
            errors.append(f"{rel}: certification '{doc['certification']}' does not match directory '{cert}'")
        topic = doc["topic"]
        if path.stem != topic:
            errors.append(f"{rel}: file name must be the topic id '{topic}'")
        if topic not in regs[cert]["topics"]:
            errors.append(f"{rel}: '{topic}' is not a leaf topic of {cert}")
            continue
        for q in doc["questions"]:
            where = f"{rel}: {q['id']}"
            if not q["id"].startswith(f"{cert}-{topic}-q"):
                errors.append(f"{where}: id must start with '{cert}-{topic}-q'")
            if q["id"] in seen_ids:
                errors.append(f"{where}: duplicate id (also in {seen_ids[q['id']]})")
            seen_ids[q["id"]] = rel
            key = norm(q["question"] + q.get("exhibit", ""))
            if key in seen_text:
                errors.append(f"{where}: duplicate question text (also {seen_text[key]})")
            seen_text[key] = q["id"]
            blob = " ".join([q["question"], q["explanation"], q.get("model_answer", "")]
                            + [c["text"] + " " + c["explanation"] for c in q.get("choices", [])])
            if PLACEHOLDER.search(blob):
                errors.append(f"{where}: placeholder text")
            if q["source"] == "official-sample" and not q.get("source_url"):
                errors.append(f"{where}: official-sample questions need source_url")
            if q["type"] == "config-task":
                if q.get("choices") or q.get("answer"):
                    errors.append(f"{where}: config-task uses model_answer, not choices/answer")
                if not q.get("model_answer"):
                    errors.append(f"{where}: config-task needs model_answer")
            else:
                choices = q.get("choices") or []
                answer = q.get("answer") or []
                ids = [c["id"] for c in choices]
                if len(choices) < 2:
                    errors.append(f"{where}: needs at least 2 choices")
                if len(set(ids)) != len(ids) or len({norm(c['text']) for c in choices}) != len(choices):
                    errors.append(f"{where}: duplicate choice ids or texts")
                if not answer or any(a not in ids for a in answer) or len(set(answer)) != len(answer):
                    errors.append(f"{where}: answer must list existing choice ids")
                if q["type"] == "multiple" and len(answer) < 2:
                    errors.append(f"{where}: type 'multiple' needs two or more correct answers")
                if q["type"] != "multiple" and len(answer) != 1:
                    errors.append(f"{where}: exactly one answer expected (use type 'multiple' otherwise)")
                if q["type"] == "true-false" and len(choices) != 2:
                    errors.append(f"{where}: true-false needs exactly 2 choices")
            q = dict(q)
            q["topic"] = topic
            q["domain"] = regs[cert]["topics"][topic]["domain"]
            banks[cert].append(q)
        cued, eligible = length_cue(doc["questions"])
        if eligible >= LENGTH_CUE_MIN and cued / eligible > LENGTH_CUE_MAX:
            errors.append(f"{rel}: answer-length cue: the correct choice is the longest in {cued} of {eligible} "
                          f"single-answer questions (limit {LENGTH_CUE_MAX:.0%}); make distractors as specific as the answer")
    return banks


def length_cue(questions: list[dict]) -> tuple[int, int]:
    """Count single-answer questions (3+ choices) whose correct choice is the unique longest.

    Test-wise learners pick the longest option; with 4 choices chance is about 25%.
    """
    cued = eligible = 0
    for q in questions:
        choices = q.get("choices") or []
        answer = q.get("answer") or []
        if q["type"] in ("true-false", "multiple", "config-task") or len(choices) < 3 or len(answer) != 1:
            continue
        lengths = {c["id"]: len(c["text"]) for c in choices}
        longest = max(lengths.values())
        eligible += 1
        cued += lengths.get(answer[0]) == longest and list(lengths.values()).count(longest) == 1
    return cued, eligible


def load_exams(regs: dict, banks: dict, errors: list[str]) -> dict[str, dict]:
    exams = {}
    for path in sorted(QDIR.glob("*/_exam.yaml")) if QDIR.is_dir() else []:
        rel = path.relative_to(REPO_ROOT).as_posix()
        doc = yaml.safe_load(path.read_text(encoding="utf-8")) or {}
        cert = path.parent.name
        unknown = set(doc) - EXAM_KEYS
        if unknown:
            errors.append(f"{rel}: unknown keys {sorted(unknown)}")
        for key in ("duration_minutes", "duration_source", "question_count", "question_count_source"):
            if key not in doc:
                errors.append(f"{rel}: '{key}' is required")
        for key in ("duration_source", "question_count_source"):
            if doc.get(key) not in ("official", "project"):
                errors.append(f"{rel}: {key} must be 'official' or 'project'")
        if doc.get("passing_score") is not None and doc.get("practice_benchmark") is not None:
            errors.append(f"{rel}: use passing_score only for an officially published score")
        ids = {q["id"] for q in banks.get(cert, [])}
        for form in doc.get("forms", []):
            missing = [i for i in form.get("questions", []) if i not in ids]
            if missing:
                errors.append(f"{rel}: form {form.get('id')} references unknown questions {missing[:3]}")
            if len(set(form.get("questions", []))) != len(form.get("questions", [])):
                errors.append(f"{rel}: form {form.get('id')} repeats a question")
        exams[cert] = doc
    return exams


def build_forms(cert: str, regs: dict, banks: dict) -> None:
    """Three fixed forms, weighted by official domain weights, without overlap where the pool allows."""
    path = QDIR / cert / "_exam.yaml"
    doc = yaml.safe_load(path.read_text(encoding="utf-8"))
    count = int(doc["question_count"])
    weights = {d["id"]: d.get("weight", 0) for d in regs[cert]["doc"]["domains"]}
    total_w = sum(weights.values()) or len(weights)
    pool = defaultdict(list)
    for q in banks.get(cert, []):
        if q["type"] != "config-task":
            pool[q["domain"]].append(q["id"])
    rng = random.Random(f"{cert}-forms")  # noqa: S311 - deterministic shuffle, not security
    for ids in pool.values():
        rng.shuffle(ids)
    forms = []
    for n, letter in enumerate("ABC"):
        chosen = []
        for dom, w in weights.items():
            want = round(count * ((w or 1) / total_w))
            ids = pool.get(dom, [])
            if not ids:
                continue
            start = (n * want) % len(ids)
            chosen += [ids[(start + i) % len(ids)] for i in range(min(want, len(ids)))]
        forms.append({"id": f"form-{letter.lower()}", "title": f"Mock exam {letter}", "questions": chosen})
    doc["forms"] = forms
    path.write_text(yaml.safe_dump(doc, sort_keys=False, allow_unicode=True, width=200), encoding="utf-8")
    print(f"wrote {len(forms)} forms to {path.relative_to(REPO_ROOT)}")


def compile_data(regs: dict, banks: dict, exams: dict) -> dict[Path, str]:
    out = {}
    for cert, reg in regs.items():
        if cert not in banks:
            continue
        doc = reg["doc"]
        data = {
            "id": cert, "certification": doc["certification"], "exam": doc["exam"], "version": doc["version"],
            "status": doc["status"],
            "domains": [{"id": d["id"], "title": d["title"], "weight": d.get("weight")} for d in doc["domains"]],
            "topics": {tid: {"text": t["text"], "domain": t["domain"]} for tid, t in reg["topics"].items()},
            "exam_rules": exams.get(cert, {}),
            "questions": banks[cert],
        }
        body = json.dumps(data, ensure_ascii=False, sort_keys=True, indent=1)
        out[DATA_DIR / f"{cert}.js"] = ("// Generated by tools/questions.py --build. Do not edit.\n"
                                        "window.ACADEMY_BANKS = window.ACADEMY_BANKS || {};\n"
                                        f"window.ACADEMY_BANKS[{json.dumps(cert)}] = {body};\n")
    index = sorted(p.stem for p in out)
    out[DATA_DIR / "index.js"] = ("// Generated by tools/questions.py --build. Do not edit.\n"
                                  f"window.ACADEMY_BANK_LIST = {json.dumps(index)};\n")
    return out


def stats(regs: dict, banks: dict, exams: dict) -> list[str]:
    lines = []
    for cert, reg in regs.items():
        if reg["doc"]["status"] == "retired":
            continue
        per_topic = Counter(q["topic"] for q in banks.get(cert, []))
        per_domain = Counter(q["domain"] for q in banks.get(cert, []))
        topics = reg["topics"]
        at_target = sum(per_topic[t] >= TOPIC_TARGET for t in topics)
        domains_ok = sum(per_domain[d["id"]] >= DOMAIN_TARGET for d in reg["doc"]["domains"])
        forms = len(exams.get(cert, {}).get("forms", []))
        lines.append(f"{cert:34} questions={sum(per_topic.values()):5} topics>={TOPIC_TARGET}: {at_target}/{len(topics)} "
                     f"domains>={DOMAIN_TARGET}: {domains_ok}/{len(reg['doc']['domains'])} mock-forms={forms}/{FORMS_TARGET}")
    return lines


def question_counts() -> dict[str, Counter]:
    """Per certification, number of valid questions per topic (used by coverage.py)."""
    regs = load_registries()
    banks = load_banks(regs, [])
    return {cert: Counter(q["topic"] for q in qs) for cert, qs in banks.items()}


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--build", action="store_true")
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--forms", metavar="CERT_ID")
    args = ap.parse_args(argv)
    errors: list[str] = []
    regs = load_registries()
    banks = load_banks(regs, errors)
    exams = load_exams(regs, banks, errors)
    if args.forms:
        build_forms(args.forms, regs, banks)
        exams = load_exams(regs, banks, errors)
    for e in errors:
        print(f"ERROR {e}")
    for line in stats(regs, banks, exams):
        print(line)
    files = compile_data(regs, banks, exams)
    if args.build:
        DATA_DIR.mkdir(parents=True, exist_ok=True)
        for p in DATA_DIR.glob("*.js"):
            if p not in files:
                p.unlink()
        for p, content in files.items():
            p.write_text(content, encoding="utf-8")
        print(f"wrote {len(files)} file(s) to {DATA_DIR.relative_to(REPO_ROOT)}")
    if args.check:
        existing = {p for p in DATA_DIR.glob("*.js")} if DATA_DIR.is_dir() else set()
        stale = [p for p, c in files.items() if not p.is_file() or p.read_text(encoding="utf-8") != c]
        stale += [p for p in existing if p not in files]
        if stale:
            errors.append("exam/data is stale: run python3 tools/questions.py --build")
            print("STALE exam/data: run python3 tools/questions.py --build")
    total = sum(len(v) for v in banks.values())
    print(f"[questions] {'FAILED' if errors else 'OK'}: {total} questions, {len(errors)} error(s)")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
