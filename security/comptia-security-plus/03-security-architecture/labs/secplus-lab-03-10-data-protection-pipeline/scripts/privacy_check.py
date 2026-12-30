#!/usr/bin/env python3
"""Check a research extract (Security+ lab 03-10): direct identifiers, k-anonymity, pseudonym reversibility.

  privacy_check.py <extract.csv> <original.csv> --qi dob,sex,zip [--k 5]

  DIRECT   a column still contains names or e-mail addresses
  K-ANON   smallest group of rows sharing the same quasi-identifier values (must be >= k)
  REVERSE  pseudonyms that an attacker recomputes with plain SHA-256 of the known patient IDs
"""
from __future__ import annotations

import csv
import hashlib
import re
import sys
from collections import Counter


def read(path: str) -> list[dict]:
    with open(path, encoding="utf-8") as f:
        lines = [ln for ln in f if not ln.startswith("#")]
    return list(csv.DictReader(lines))


def main(argv: list[str]) -> int:
    ext, orig = read(argv[0]), read(argv[1])
    qi = argv[argv.index("--qi") + 1].split(",")
    k = int(argv[argv.index("--k") + 1]) if "--k" in argv else 5
    fails = 0
    email = re.compile(r"[\w.*]+@[\w.]+")
    names = {r["name"] for r in orig}
    for c in ext[0]:
        if any(email.fullmatch(r[c] or "") for r in ext) or any(r[c] in names for r in ext):
            print(f"FAIL DIRECT  column '{c}' contains direct identifiers (masked or not) - drop if not needed")
            fails += 1
    present = [q for q in qi if q in ext[0]]
    groups = Counter(tuple(r[q] for q in present) for r in ext)
    smallest = min(groups.values())
    print(f"{'PASS' if smallest >= k else 'FAIL'} K-ANON   quasi-identifiers {present}: smallest group {smallest} "
          f"(k={k}), {sum(1 for v in groups.values() if v < k)} group(s) below k")
    fails += smallest < k
    rainbow = {"R-" + hashlib.sha256(r["patient_id"].encode()).hexdigest()[:12]: r["patient_id"] for r in orig}
    hits = sum(1 for r in ext for v in r.values() if v in rainbow)
    print(f"{'PASS' if hits == 0 else 'FAIL'} REVERSE  {hits} pseudonym(s) recomputed from known patient IDs")
    fails += hits > 0
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
