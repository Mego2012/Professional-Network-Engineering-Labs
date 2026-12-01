#!/usr/bin/env python3
"""Parse 'show ip interface brief' text into JSON with a regular expression (offline).

Works without any device: feed it a saved output file (a sample is in samples/).
Use it to practise regex parsing and to compare with TextFSM results.

Examples
  python3 parse_ip_brief.py samples/show_ip_int_brief.txt
  python3 parse_ip_brief.py samples/show_ip_int_brief.txt --only-down
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

LINE_RE = re.compile(
    r"^(?P<interface>\S+)\s+"
    r"(?P<ip>\d{1,3}(?:\.\d{1,3}){3}|unassigned)\s+"
    r"(?P<ok>YES|NO)\s+"
    r"(?P<method>\S+)\s+"
    r"(?P<status>administratively down|up|down)\s+"
    r"(?P<protocol>up|down)\s*$"
)


def parse(text: str) -> list[dict]:
    rows = []
    for line in text.splitlines():
        m = LINE_RE.match(line.strip())
        if m:
            row = m.groupdict()
            row["ip"] = None if row["ip"] == "unassigned" else row["ip"]
            row["healthy"] = row["status"] == "up" and row["protocol"] == "up"
            rows.append(row)
    return rows


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("file", type=Path, help="saved 'show ip interface brief' output")
    p.add_argument("--only-down", action="store_true", help="show only interfaces that are not up/up")
    args = p.parse_args(argv)
    try:
        rows = parse(args.file.read_text(encoding="utf-8"))
    except OSError as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 2
    if args.only_down:
        rows = [r for r in rows if not r["healthy"]]
    print(json.dumps(rows, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
