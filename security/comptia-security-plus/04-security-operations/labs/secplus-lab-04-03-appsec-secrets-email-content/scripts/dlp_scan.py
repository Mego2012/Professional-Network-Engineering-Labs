#!/usr/bin/env python3
"""Lab 04-03: agent-style DLP check — find payment card numbers (with Luhn validation) and labelled documents.

  dlp_scan.py <file-or-directory> [...]
A 13-19 digit sequence is reported only if it passes the Luhn checksum, which removes most false positives
(order numbers, phone numbers). Files carrying the label 'CORP-CONFIDENTIAL' are reported as well.
"""
import os
import re
import sys

CARD = re.compile(r"\b(?:\d[ -]?){13,19}\b")
LABEL = re.compile(r"CORP-CONFIDENTIAL")


def luhn_ok(digits):
    total, alt = 0, False
    for ch in reversed(digits):
        d = int(ch)
        if alt:
            d = d * 2 - 9 if d > 4 else d * 2
        total += d
        alt = not alt
    return total % 10 == 0


def scan_file(path):
    hits = []
    try:
        with open(path, encoding="utf-8", errors="ignore") as fh:
            for n, line in enumerate(fh, 1):
                for m in CARD.finditer(line):
                    digits = re.sub(r"\D", "", m.group(0))
                    if 13 <= len(digits) <= 19:
                        kind = "PAN (Luhn valid)" if luhn_ok(digits) else None
                        if kind:
                            hits.append((n, kind, digits[:6] + "******" + digits[-4:]))
                if LABEL.search(line):
                    hits.append((n, "classification label", "CORP-CONFIDENTIAL"))
    except OSError:
        pass
    return hits


def main(paths):
    blocked = 0
    for p in paths:
        files = [os.path.join(r, f) for r, _, fs in os.walk(p) for f in fs] if os.path.isdir(p) else [p]
        for f in sorted(files):
            hits = scan_file(f)
            action = "BLOCK" if hits else "allow"
            blocked += bool(hits)
            print(f"{action:5} {f}")
            for n, kind, value in hits:
                print(f"      line {n}: {kind}: {value}")
    return 1 if blocked else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:] or ["."]))
