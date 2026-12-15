#!/usr/bin/env python3
"""Lab 17-08 - prepare a safe prompt for a generative-AI assistant and review its answer.

  genai_prep.py classify FILE...                  data classification report for raw files
  genai_prep.py build --spec prompts/X.yaml       redact context, assemble prompt, check it -> out/prompt.txt
  genai_prep.py commands data/sample-ai-answer.md list the commands an answer proposes, flag the risky ones

No AI service is contacted. If your organisation approves an assistant, you paste out/prompt.txt yourself.
Exit codes: 0 ok, 2 prompt refused by the guard-rails.
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

import yaml

from prompt_guard import build_prompt, check_prompt, classify, redact

LAB = Path(__file__).resolve().parent.parent
RISKY = [
    (re.compile(r"^clear (counters|logging|ip ospf)"), "destroys evidence or resets a control-plane process"),
    (re.compile(r"^(speed|duplex) "), "changes the physical link - outage if the far end does not match"),
    (re.compile(r"^(no |shutdown|reload|write erase)"), "disruptive"),
    (re.compile(r"^(interface|router) "), "enters configuration - needs a change record"),
]


def cmd_classify(files: list[str]) -> int:
    for f in files:
        result = classify(Path(f).read_text(encoding="utf-8"))
        cats: dict[str, int] = {}
        for item in result["findings"]:
            cats[item["category"]] = cats.get(item["category"], 0) + 1
        print(f"{f}: {result['level'].upper()}  " + ", ".join(f"{k}={v}" for k, v in sorted(cats.items())))
    return 0


def cmd_build(spec_path: str, redaction: bool) -> int:
    spec = yaml.safe_load(Path(spec_path).read_text(encoding="utf-8"))
    raw = "\n\n".join(f"### {f}\n" + (LAB / f).read_text(encoding="utf-8") for f in spec.get("context_files", []))
    context, mapping = redact(raw) if redaction else (raw, {})
    prompt = build_prompt({k: spec.get(k) or "" for k in ("persona", "task", "output_format", "data_classification")}
                          | {"instructions": spec.get("instructions") or []}, context)
    problems = check_prompt(spec, prompt, allowed_level="internal")
    out = LAB / "out"
    out.mkdir(exist_ok=True)
    if problems:
        for p in problems:
            print(f"REFUSED {p}")
        return 2
    (out / "prompt.txt").write_text(prompt, encoding="utf-8")
    (out / "mapping.json").write_text(json.dumps(mapping, indent=1), encoding="utf-8")
    print(f"prompt OK ({len(prompt)} characters, {len(mapping)} pseudonymised value(s)) -> out/prompt.txt")
    print("mapping kept locally -> out/mapping.json (never send it)")
    return 0


def cmd_commands(answer: str) -> int:
    text = Path(answer).read_text(encoding="utf-8")
    blocks = re.findall(r"```(?:text)?\n(.*?)```", text, re.S)
    n = 0
    for block in blocks:
        for line in block.splitlines():
            cmd = line.strip()
            if not cmd:
                continue
            n += 1
            kind = "SHOW " if cmd.startswith("show ") else "CHANGE"
            notes = [why for rx, why in RISKY if rx.match(cmd)]
            print(f"{n:>2}. [{kind}] {cmd:<55} {'; '.join(notes)}")
    print("\nVerify every line on R1 before trusting it: valid syntax? right platform? safe now?")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("command", choices=["classify", "build", "commands"])
    ap.add_argument("files", nargs="*")
    ap.add_argument("--spec")
    ap.add_argument("--no-redact", action="store_true", help="build without redaction (to see the guard refuse it)")
    args = ap.parse_args()
    if args.command == "classify":
        return cmd_classify(args.files)
    if args.command == "build":
        return cmd_build(args.spec, not args.no_redact)
    return cmd_commands(args.files[0])


if __name__ == "__main__":
    sys.exit(main())
