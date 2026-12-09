#!/usr/bin/env python3
"""Convert an official Cisco exam-topics PDF (as text) into a certification registry YAML.

The blueprint PDF is the source of truth. Extract it with `pdftotext -layout` and run:

  python3 tools/import_cisco_blueprint.py 200-301-CCNA-v1.1.txt --id ccna-200-301-v1.1 \\
      --certification CCNA --exam "200-301 CCNA" --version 1.1 --status current \\
      --url https://learningcontent.cisco.com/documents/marketing/exam-topics/200-301-CCNA-v1.1.pdf \\
      --track ccna > certifications/ccna-200-301-v1.1.yaml

Parsing rules: "NN% N.0 Title" starts a domain, "N.N text" an objective (subdomain),
"N.N.x text" a topic. Wrapped lines are joined to the previous item. Page footers and
the exam description are ignored. Existing `modules:` mappings are preserved with --merge.
"""
from __future__ import annotations

import argparse
import datetime as dt
import re
import sys
from pathlib import Path

import yaml

DOMAIN = re.compile(r"^(\d+)%\s+(\d+)\.0\s+(.+)$")
OBJECTIVE = re.compile(r"^(\d+\.\d+)\s+(.+)$")
TOPIC = re.compile(r"^(\d+\.\d+\.[a-z])\s+(.+)$")
SUBTOPIC = re.compile(r"^(\d+\.\d+\.[a-z]\.[ivx]+)\s+(.+)$")
FOOTER = re.compile(r"(Cisco Systems, Inc\.|This document is Cisco Public|^Page \d+$)")


def parse(text: str) -> list[dict]:
    domains: list[dict] = []
    last: dict | None = None
    for raw in text.splitlines():
        line = re.sub(r"\s+", " ", raw).strip()
        if not line or FOOTER.search(line):
            continue
        if m := DOMAIN.match(line):
            domains.append({"id": f"{m.group(2)}.0", "title": m.group(3), "weight": int(m.group(1)), "objectives": []})
            last = domains[-1]
            continue
        if not domains:
            continue                      # title and exam description before the first domain
        if m := SUBTOPIC.match(line):
            # rare fourth level: keep it inside the topic text so every leaf stays a topic
            last["text"] += f"; {m.group(1).rsplit('.', 1)[1]}) {m.group(2)}"
            continue
        if m := TOPIC.match(line):
            obj = domains[-1]["objectives"][-1]
            obj.setdefault("topics", []).append({"id": m.group(1), "text": m.group(2)})
            last = obj["topics"][-1]
            continue
        if m := OBJECTIVE.match(line):
            domains[-1]["objectives"].append({"id": m.group(1), "text": m.group(2)})
            last = domains[-1]["objectives"][-1]
            continue
        key = "title" if "title" in last and "text" not in last else "text"
        last[key] = f"{last[key]} {line}"   # wrapped line
    return domains


def merge_modules(new: list[dict], old_doc: dict) -> None:
    """Keep existing `modules:` mappings for objectives/topics with the same id."""
    old: dict[str, list[str]] = {}

    def walk(items):
        for it in items:
            if it.get("modules"):
                old[it["id"]] = it["modules"]
            walk(it.get("topics", []))

    for d in old_doc.get("domains", []):
        walk(d["objectives"])

    def apply(items):
        for it in items:
            if it["id"] in old:
                it["modules"] = old[it["id"]]
            apply(it.get("topics", []))

    for d in new:
        apply(d["objectives"])


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("text", type=Path)
    for opt in ("id", "certification", "exam", "version", "url", "track"):
        ap.add_argument(f"--{opt}", required=True)
    ap.add_argument("--status", default="current", choices=["current", "upcoming", "retired"])
    ap.add_argument("--valid-from")
    ap.add_argument("--valid-until")
    ap.add_argument("--merge", type=Path, help="existing registry whose module mappings are kept")
    args = ap.parse_args(argv)
    domains = parse(args.text.read_text(encoding="utf-8"))
    if not domains:
        print("no domains found", file=sys.stderr)
        return 1
    if args.merge and args.merge.is_file():
        merge_modules(domains, yaml.safe_load(args.merge.read_text(encoding="utf-8")))
    doc = {"id": args.id, "vendor": "Cisco", "certification": args.certification, "exam": args.exam,
           "version": args.version, "status": args.status}
    if args.valid_from:
        doc["valid_from"] = args.valid_from
    if args.valid_until:
        doc["valid_until"] = args.valid_until
    doc.update({"source": {"url": args.url, "retrieved": dt.date.today().isoformat(),
                           "note": "Objective wording copied from the official Cisco exam topics document (Cisco Public)."},
                "tracks": [args.track], "coverage_claim": "in-progress", "domains": domains})
    sys.stdout.write(yaml.safe_dump(doc, sort_keys=False, allow_unicode=True, width=200))
    return 0


if __name__ == "__main__":
    sys.exit(main())
