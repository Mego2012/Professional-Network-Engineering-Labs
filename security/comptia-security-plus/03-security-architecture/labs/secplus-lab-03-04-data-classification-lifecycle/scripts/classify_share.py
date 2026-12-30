#!/usr/bin/env python3
"""Discover, classify and check retention for files on a share (Security+ lab 03-04).

  classify_share.py <policy.yaml> <share-dir> [--location share|share-encrypted|cloud-us|...]

For each file: data type (structured = CSV/TSV/JSON/DB, unstructured = text/documents), detected sensitive
content, resulting classification (highest level of any detector, default sensitive; files under public/ start
public), compliance tags, a label to apply, whether the current location is allowed, and whether the retention
period has passed (disposal candidate). Requires PyYAML.
"""
from __future__ import annotations

import re
import sys
import time
from pathlib import Path

import yaml

PATTERNS = {
    "card_number": re.compile(r"\b(?:\d[ -]?){13,19}\b"),
    "email": re.compile(r"[\w.+-]+@[\w-]+\.[\w.]+"),
    "iban": re.compile(r"\b[A-Z]{2}\d{2}[A-Z0-9]{11,30}\b"),
    "health_term": re.compile(r"\b(diagnosis|prescription|patient)\b", re.I),
    "minor_dob": re.compile(r"\b(20(1[2-9]|2\d))-\d{2}-\d{2}\b"),
    "legal_marker": re.compile(r"attorney-client|privileged", re.I),
    "ip_marker": re.compile(r"trade secret", re.I),
}
STRUCTURED = {".csv", ".tsv", ".json", ".db", ".sqlite", ".xlsx"}


def luhn(num: str) -> bool:
    digits = [int(c) for c in num if c.isdigit()][::-1]
    return sum(d if i % 2 == 0 else (d * 2 - 9 if d * 2 > 9 else d * 2) for i, d in enumerate(digits)) % 10 == 0


def detect(text: str) -> set[str]:
    hits = set()
    for name, rx in PATTERNS.items():
        for m in rx.finditer(text):
            if name == "card_number" and not luhn(m.group()):
                continue
            hits.add(name)
    return hits


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        print(__doc__)
        return 2
    pol = yaml.safe_load(open(argv[0], encoding="utf-8"))
    root = Path(argv[1])
    location = argv[3] if len(argv) > 3 and argv[2] == "--location" else "share"
    levels = pol["levels"]
    issues = 0
    print(f"{'file':<32} {'type':<12} {'class':<12} {'tags':<44} findings")
    for p in sorted(root.rglob("*")):
        if not p.is_file():
            continue
        rel = p.relative_to(root).as_posix()
        hits = detect(p.read_text(encoding="utf-8", errors="ignore"))
        level = "public" if rel.startswith("public/") and not hits else "sensitive"
        tags = []
        for h in sorted(hits):
            d = pol["detectors"][h]
            tags.append(d["tag"])
            if levels.index(d["level"]) > levels.index(level):
                level = d["level"]
        kind = "structured" if p.suffix.lower() in STRUCTURED else "unstructured"
        findings = []
        if location not in pol["locations"][level]:
            findings.append(f"not allowed in '{location}'")
        rtype = rel.split("/")[0]
        age = (time.time() - p.stat().st_mtime) / (365.25 * 86400)
        if rtype in pol["retention"] and age > pol["retention"][rtype]:
            findings.append(f"retention {pol['retention'][rtype]}y passed ({age:.0f}y) -> dispose")
        issues += bool(findings)
        print(f"{rel:<32} {kind:<12} {level:<12} {', '.join(sorted(set(tags))) or '-':<44} "
              f"{'; '.join(findings) or 'ok'}  [label: {level.upper()}]")
    print(f"\n{issues} file(s) need action")
    return 1 if issues else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
