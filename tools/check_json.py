#!/usr/bin/env python3
"""Validate that every *.json file parses. Usage: python3 tools/check_json.py [paths...]"""
from __future__ import annotations

import json

from common import Reporter, iter_files, main_guard, rel, roots_from_argv


def run(argv: list[str]) -> int:
    rep = Reporter("json")
    count = 0
    for path in iter_files(roots_from_argv(argv), (".json",)):
        count += 1
        try:
            json.loads(path.read_text(encoding="utf-8"))
        except (json.JSONDecodeError, UnicodeDecodeError) as exc:
            rep.error(f"{rel(path)}: {exc}")
    return rep.finish(count, "JSON files")


if __name__ == "__main__":
    main_guard(run)
