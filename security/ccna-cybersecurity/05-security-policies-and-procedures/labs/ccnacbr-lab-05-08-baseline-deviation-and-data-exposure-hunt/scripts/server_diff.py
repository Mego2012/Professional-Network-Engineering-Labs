#!/usr/bin/env python3
"""Lab 05-08: section-aware comparison of two server profiles (CCNA Cybersecurity 5.8).

Profiles are the text files written by server_profile.sh / Get-ServerProfile.ps1 (lab 05-02).
For every "### section" it prints lines ADDED and REMOVED, and flags high-signal patterns
(a second uid 0 account, processes running from temporary folders, listeners on all addresses).
Standard library only.

  python3 scripts/server_diff.py data/server-baseline-ehr-db01.txt data/server-day2-ehr-db01.txt
"""
from __future__ import annotations

import argparse
import re
from pathlib import Path

FLAGS = [
    (re.compile(r"uid=0\b"), "uid 0 = root-equivalent account"),
    (re.compile(r"/(var/)?tmp/|/dev/shm/"), "runs from a temporary/hidden folder"),
    (re.compile(r"0\.0\.0\.0:|\[::\]:"), "listens on all addresses"),
    (re.compile(r"https?://"), "contacts a URL"),
]


def sections(path: Path) -> dict[str, set[str]]:
    out: dict[str, set[str]] = {}
    current = None
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.startswith("### "):
            current = line[4:].strip()
            out[current] = set()
        elif current and line.strip() and not line.startswith("#"):
            out[current].add(line.strip())
    return out


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("baseline", type=Path)
    ap.add_argument("current", type=Path)
    a = ap.parse_args()
    base, cur = sections(a.baseline), sections(a.current)
    changes = 0
    for name in cur:
        added = sorted(cur[name] - base.get(name, set()))
        removed = sorted(base.get(name, set()) - cur[name])
        if not added and not removed:
            continue
        print(f"### {name}")
        for line in added:
            notes = [why for rx, why in FLAGS if rx.search(line)]
            print(f"  + {line}" + (f"   <-- {'; '.join(notes)}" if notes else ""))
        for line in removed:
            print(f"  - {line}")
        changes += len(added) + len(removed)
    print(f"{changes} change(s) against the baseline")


if __name__ == "__main__":
    main()
