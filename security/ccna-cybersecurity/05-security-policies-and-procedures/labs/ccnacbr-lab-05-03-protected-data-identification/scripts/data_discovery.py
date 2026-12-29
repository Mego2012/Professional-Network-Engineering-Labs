#!/usr/bin/env python3
"""Lab 05-03: find protected data (PII, PSI, PHI, intellectual property) in a file tree.

A teaching-sized data-discovery scanner, the core idea of DLP tools: pattern detectors, validators
that remove false positives (Luhn check, never-issued SSN ranges) and context rules (health data is
PHI only when it is linked to an individual). Prints masked evidence only. Standard library only.

  python3 scripts/data_discovery.py data/share
  python3 scripts/data_discovery.py data/share --json > findings.json
"""
from __future__ import annotations

import argparse
import json
import re
from pathlib import Path

SSN_RE = re.compile(r"\b(\d{3})-(\d{2})-(\d{4})\b")
PAN_RE = re.compile(r"\b\d(?:[ -]?\d){12,18}\b")
EMAIL_RE = re.compile(r"\b[\w.+-]+@[\w-]+\.[\w.]+\b")
PHONE_RE = re.compile(r"\b\d{3}-\d{4}\b")
DATE_RE = re.compile(r"\b(?:19|20)\d\d-\d\d-\d\d\b")
MRN_RE = re.compile(r"\bMRN-\d{7}\b")
ICD10_RE = re.compile(r"\(([A-TV-Z]\d{2}(?:\.\d{1,4})?)\)")
PATIENT_RE = re.compile(r"(?i)\bpatient:\s*[A-Z][a-z]+ [A-Z][a-z]+")
PSI_KEYS = re.compile(r"(?i)\b(security_question|security_answer|temporary_pin|password|passphrase|pin code|account number)\b")
IP_MARKS = re.compile(r"(?i)\b(trade secret|confidential|patent|proprietary|formulation|source code)\b")

LABEL_ORDER = ["Public", "Internal", "Confidential", "Restricted"]


def luhn_ok(digits: str) -> bool:
    total, alt = 0, False
    for ch in reversed(digits):
        d = int(ch)
        if alt:
            d = d * 2 - 9 if d > 4 else d * 2
        total += d
        alt = not alt
    return total % 10 == 0


def mask(value: str, keep: int = 4) -> str:
    return "*" * max(0, len(value) - keep) + value[-keep:]


def scan_text(text: str) -> dict[str, list[str]]:
    hits: dict[str, list[str]] = {}

    def add(kind: str, sample: str) -> None:
        hits.setdefault(kind, []).append(sample)

    for m in SSN_RE.finditer(text):
        area, group, serial = m.groups()
        if area in ("000", "666") or group == "00" or serial == "0000":
            continue                                        # structurally impossible SSN
        add("PII:ssn-test-range" if area.startswith("9") else "PII:ssn", mask(m.group()))
    for m in PAN_RE.finditer(text):
        digits = re.sub(r"\D", "", m.group())
        if 13 <= len(digits) <= 19:
            add("PSI:payment-card(PCI)" if luhn_ok(digits) else "noise:pan-like-fails-luhn", mask(digits))
    for m in EMAIL_RE.finditer(text):
        add("PII:email", m.group().split("@")[0][:2] + "***@" + m.group().split("@")[1])
    for line in text.splitlines():
        if re.search(r"(?i)\bdob\b|date_of_birth", line):
            for m in DATE_RE.finditer(line):
                add("PII:date-of-birth", "****" + m.group()[4:])
    for m in PHONE_RE.finditer(text):
        add("PII:phone", m.group())
    for m in PSI_KEYS.finditer(text):
        add("PSI:credential-or-recovery-data", m.group().lower())
    identifiers = MRN_RE.findall(text) + PATIENT_RE.findall(text)
    health = ICD10_RE.findall(text)
    if identifiers and health:                              # PHI = health info linked to a person
        for h in health:
            add("PHI:diagnosis-linked-to-patient", h)
        for i in MRN_RE.findall(text):
            add("PHI:medical-record-number", mask(i))
    elif health:
        add("health-info-without-identifier", ",".join(health))
    for m in IP_MARKS.finditer(text):
        add("IP:marking-or-keyword", m.group().lower())
    return hits


def label_for(hits: dict[str, list[str]]) -> str:
    hits = {k: v for k, v in hits.items() if ":" in k and not k.startswith("noise:")}
    kinds = {k.split(":")[0] for k in hits}
    if kinds & {"PHI", "PSI"}:
        return "Restricted"
    if kinds & {"PII", "IP"}:
        # an e-mail address or phone number alone (public contact data) does not raise the label
        if kinds == {"PII"} and set(hits) <= {"PII:email", "PII:phone"}:
            return "Public"
        return "Confidential"
    return "Internal"


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("root", type=Path)
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args()
    report = []
    for path in sorted(p for p in args.root.rglob("*") if p.is_file()):
        hits = scan_text(path.read_text(encoding="utf-8", errors="replace"))
        report.append({"file": str(path.relative_to(args.root)), "label": label_for(hits),
                       "findings": {k: {"count": len(v), "samples": sorted(set(v))[:3]} for k, v in sorted(hits.items())}})
    if args.json:
        print(json.dumps(report, indent=1))
        return
    for item in report:
        print(f"{item['file']}  ->  {item['label']}")
        for kind, d in item["findings"].items():
            print(f"    {kind:<34} x{d['count']:<2} e.g. {', '.join(d['samples'])}")
    worst = max(LABEL_ORDER.index(i["label"]) for i in report)
    print(f"share classification (highest label found): {LABEL_ORDER[worst]}")


if __name__ == "__main__":
    main()
