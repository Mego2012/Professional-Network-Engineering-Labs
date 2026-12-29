#!/usr/bin/env python3
"""Lab 04-04: check candidate passwords against a NIST SP 800-63B-style policy.

  password_policy_check.py --user jdoe [--mfa] < candidates.txt
Rules: minimum length 15 when the password is the only factor, 8 when MFA is enforced; maximum 64;
no composition rules; reject block-listed values (case-insensitive), values containing the user name or
company words, long single-character runs, and values found in a breach corpus (k-anonymity SHA-1 prefix check
against a local file, the same idea a range API uses).
"""
import argparse
import hashlib
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "..", "data")
CONTEXT_WORDS = ("corp", "example", "company")


def load_blocklist():
    with open(os.path.join(DATA, "blocklist.txt"), encoding="utf-8") as fh:
        return {ln.strip().lower() for ln in fh if ln.strip()}


def breached(pw, corpus):
    digest = hashlib.sha1(pw.encode()).hexdigest().upper()  # noqa: S324 - same format as breach range APIs
    prefix, suffix = digest[:5], digest[5:]
    return suffix in corpus.get(prefix, set())   # only the 5-char prefix would leave the host


def build_corpus(blocklist):
    corpus = {}
    for word in blocklist:
        for variant in (word, word.capitalize()):
            d = hashlib.sha1(variant.encode()).hexdigest().upper()  # noqa: S324
            corpus.setdefault(d[:5], set()).add(d[5:])
    return corpus


def check(pw, user, mfa, blocklist, corpus):
    problems = []
    minimum = 8 if mfa else 15
    if len(pw) < minimum:
        problems.append(f"shorter than {minimum}")
    if len(pw) > 64:
        problems.append("longer than 64")
    if pw.lower() in blocklist:
        problems.append("block-listed")
    if user.lower() in pw.lower():
        problems.append("contains user name")
    if any(w in pw.lower() for w in CONTEXT_WORDS):
        problems.append("contains company word")
    if re.search(r"(.)\1{5,}", pw):
        problems.append("repeated character run")
    if breached(pw, corpus):
        problems.append("found in breach corpus")
    return problems


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--user", required=True)
    ap.add_argument("--mfa", action="store_true")
    args = ap.parse_args()
    blocklist = load_blocklist()
    corpus = build_corpus(blocklist)
    rejected = 0
    for line in sys.stdin:
        pw = line.rstrip("\n")
        if not pw or pw.startswith("#"):
            continue
        problems = check(pw, args.user, args.mfa, blocklist, corpus)
        rejected += bool(problems)
        shown = pw[:2] + "*" * (len(pw) - 2)
        print(f"{'REJECT' if problems else 'ACCEPT'}  len={len(pw):<3} {shown:34} {', '.join(problems)}")
    print(f"policy: min length {8 if args.mfa else 15} ({'MFA enforced' if args.mfa else 'password only'}); "
          f"{rejected} rejected")


if __name__ == "__main__":
    main()
