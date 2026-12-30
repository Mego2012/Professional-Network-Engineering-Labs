#!/usr/bin/env python3
"""Scope an exposed storage bucket for Security+ lab 03-14: what data, how many people, which categories.

  incident_triage.py <evidence-dir> [--as-of 2026-11-29]

Per file: data type, label, categories found, records. Then: unique data subjects, card numbers (Luhn-valid),
minors, health records, whether tokens can be reversed with material in the same bucket, and retention breaches.
"""
from __future__ import annotations

import csv
import json
import re
import sys
from datetime import date
from pathlib import Path

LABEL = re.compile(r"\b(PUBLIC|INTERNAL|CONFIDENTIAL|RESTRICTED)\b")


def luhn(n: str) -> bool:
    ds = [int(c) for c in n][::-1]
    return sum(d if i % 2 == 0 else (d * 2 - 9 if d * 2 > 9 else d * 2) for i, d in enumerate(ds)) % 10 == 0


def main(argv: list[str]) -> int:
    root = Path(argv[0])
    as_of = date.fromisoformat(argv[argv.index("--as-of") + 1]) if "--as-of" in argv else date(2026, 11, 29)
    subjects, cards, minors, health = set(), 0, set(), 0
    reversible, findings = 0, []
    vault = {}
    for f in sorted((root / "bucket").iterdir()):
        text = f.read_text()
        kind = "structured" if f.suffix in (".csv", ".json") else "unstructured"
        label = (LABEL.search(text.splitlines()[0]) or [None])[0] if text else None
        cats: list[str] = []
        rows = 0
        if f.suffix == ".csv":
            data = list(csv.DictReader(text.splitlines()))
            rows = len(data)
            for r in data:
                if "customer_id" in r:
                    subjects.add(r["customer_id"])
                if r.get("card_number") and luhn(r["card_number"]):
                    cards += 1
                if r.get("dob"):
                    born = date.fromisoformat(r["dob"])
                    if (as_of - born).days / 365.25 < 18:
                        minors.add(r["customer_id"])
                if r.get("diagnosis"):
                    health += 1
            cols = set(data[0]) if data else set()
            cats += ["personal information"] if {"name", "email"} & cols or "customer_id" in cols else []
            cats += ["financial"] if {"card_number", "amount", "iban_token"} & cols else []
            cats += ["health data"] if "diagnosis" in cols else []
            cats += ["child/minor data"] if any(r.get("dob") and r["customer_id"] in minors for r in data) else []
            if "closed" in cols:
                closed = min(date.fromisoformat(r["closed"]) for r in data)
                findings.append(f"retention: {f.name} closed {closed}, 6-year retention ended "
                                f"{closed.replace(year=closed.year + 6)} - should have been disposed")
        elif f.suffix == ".json":
            j = json.loads(text)
            if "key_b64" in j:
                vault = j.get("map", {})
                cats.append("key material (tokenization vault)")
        else:
            low = text.lower()
            cats += ["intellectual property"] if "roadmap" in low or "trade secret" in low else []
            cats += ["legal data"] if "legal" in low or "case" in low else []
        print(f"{f.name:<32} {kind:<12} label={label or 'NONE':<12} rows={rows:<4} {', '.join(cats) or '-'}")
    tok_file = root / "bucket" / "loyalty-tokens.csv"
    if tok_file.exists() and vault:
        reversible = sum(1 for r in csv.DictReader(tok_file.open()) if r["iban_token"] in vault)
        findings.append(f"tokenization defeated: {reversible} IBAN tokens reversible with the vault backup in the same bucket")
    print("\nSCOPE")
    print(f"  unique data subjects (customer_id): {len(subjects)}")
    print(f"  full card numbers (Luhn-valid):     {cards}")
    print(f"  minors (< 18 at {as_of}):        {len(minors)}")
    print(f"  health records:                     {health}")
    print(f"  reversible tokens:                  {reversible}")
    print("FINDINGS")
    for x in findings:
        print(f"  - {x}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
