#!/usr/bin/env python3
"""Lab 04-03: tiny secrets scanner (patterns + entropy) for the working tree and the full Git history.

  secrets_scan.py <repo> [--history]
Exit code 1 when anything is found, so it can fail a CI job or a pre-commit hook. Values are masked in the output.
For production use gitleaks, trufflehog or your platform's secret scanning; this script shows how they work.
"""
import argparse
import math
import os
import re
import subprocess
import sys

PATTERNS = {
    "aws-access-key-id": re.compile(r"\b(AKIA|ASIA)[0-9A-Z]{16}\b"),
    "private-key": re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY-----"),
    "password-assignment": re.compile(r"(?i)(pass(word)?|pwd|secret)\s*[:=]\s*['\"]([^'\"$]{6,})['\"]"),
    "generic-token": re.compile(r"(?i)(token|api[_-]?key)\s*[:=]\s*['\"]([A-Za-z0-9_\-]{20,})['\"]"),
}
HIGH_ENTROPY = re.compile(r"['\"]([A-Za-z0-9+/=_\-]{32,})['\"]")


def entropy(s):
    return -sum(s.count(c) / len(s) * math.log2(s.count(c) / len(s)) for c in set(s))


def mask(s):
    return s[:4] + "*" * max(0, len(s) - 8) + s[-4:] if len(s) > 8 else "****"


def scan_text(text, where):
    found = []
    for lineno, line in enumerate(text.splitlines(), 1):
        for rule, rx in PATTERNS.items():
            m = rx.search(line)
            if m:
                found.append((where, lineno, rule, mask(m.group(0))))
        for m in HIGH_ENTROPY.finditer(line):
            if entropy(m.group(1)) > 4.5:
                found.append((where, lineno, "high-entropy-string", mask(m.group(1))))
    return found


def scan_tree(repo):
    found = []
    for root, dirs, files in os.walk(repo):
        dirs[:] = [d for d in dirs if d != ".git"]
        for name in files:
            path = os.path.join(root, name)
            try:
                with open(path, encoding="utf-8") as fh:
                    found += scan_text(fh.read(), os.path.relpath(path, repo))
            except (UnicodeDecodeError, OSError):
                continue
    return found


def scan_history(repo):
    log = subprocess.run(["git", "-C", repo, "log", "-p", "--all", "--format=commit %h"],  # noqa: S603,S607
                         capture_output=True, text=True, check=True).stdout
    found, commit = [], "?"
    for line in log.splitlines():
        if line.startswith("commit "):
            commit = line.split()[1]
        elif line.startswith("+") and not line.startswith("+++"):
            found += [(f"history:{commit}", 0, r, v) for _, _, r, v in scan_text(line[1:], "")]
    return found


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("repo")
    ap.add_argument("--history", action="store_true", help="also scan every added line in git history")
    args = ap.parse_args()
    findings = scan_tree(args.repo) + (scan_history(args.repo) if args.history else [])
    for where, lineno, rule, value in findings:
        loc = f"{where}:{lineno}" if lineno else where
        print(f"FINDING {rule:22} {loc:28} {value}")
    print(f"{len(findings)} finding(s)")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main())
