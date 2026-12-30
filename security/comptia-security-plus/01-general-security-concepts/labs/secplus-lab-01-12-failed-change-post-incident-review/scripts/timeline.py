#!/usr/bin/env python3
"""Merge incident evidence into one timeline (Security+ lab 01-12).

  timeline.py <log-dir>

Reads every *.log / *.txt file in <log-dir>; lines must start with an ISO 8601 timestamp (lines starting with '#'
are ignored; git log lines carry the timestamp in the second field). Prints a sorted timeline with the source
and the minutes relative to the first change-tool event (the RFC), and marks key phases.
"""
from __future__ import annotations

import datetime as dt
import re
import sys
from pathlib import Path

TS = re.compile(r"(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2})")


def main(argv: list[str]) -> int:
    if len(argv) != 1:
        print(__doc__)
        return 2
    events = []
    for f in sorted(Path(argv[0]).glob("*")):
        if f.suffix not in (".log", ".txt"):
            continue
        for line in f.read_text(encoding="utf-8").splitlines():
            if not line.strip() or line.startswith("#"):
                continue
            m = TS.search(line)
            if m:
                text = line.replace(m.group(1), "").strip()
                events.append((dt.datetime.fromisoformat(m.group(1)), f.stem, text))
    events.sort()
    t0 = next((t for t, s, x in events if s == "change-tool"), events[0][0])   # clock starts at the RFC
    for t, src, text in events:
        print(f"{t:%m-%d %H:%M:%S} {int((t - t0).total_seconds() // 60):>+5}m  {src:<14} {text[:110]}")
    first_fail = next((t for t, s, x in events if "failure" in x or "ALERT" in x), None)
    resolved = [t for t, s, x in events if "RESOLVED" in x]
    if first_fail and resolved:
        print(f"\nFirst failure {first_fail:%H:%M}, last RESOLVED {max(resolved):%H:%M} "
              f"-> {int((max(resolved) - first_fail).total_seconds() // 60)} minutes of impact")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
