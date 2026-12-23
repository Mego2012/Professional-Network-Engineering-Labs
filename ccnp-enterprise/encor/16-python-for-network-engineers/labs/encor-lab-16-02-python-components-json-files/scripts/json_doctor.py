#!/usr/bin/env python3
"""Explain why a file is not valid JSON, with line, column and a caret (encor-lab-16-02).

Usage: python3 json_doctor.py FILE [FILE ...]
Exit code 0 when every file parses, 1 otherwise.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

HINTS = {
    "Expecting property name enclosed in double quotes": "keys must be in double quotes; also check for a "
                                                         "trailing comma before } or a // comment",
    "Expecting value": "a value is missing or is not JSON (true/false/null are lower case, no trailing comma "
                       "before ], no comments)",
    "Illegal trailing comma before end of array": "remove the comma after the last array element",
    "Illegal trailing comma before end of object": "remove the comma after the last object member",
    "Expecting ',' delimiter": "two members are not separated by a comma, or a string is not closed",
}


def diagnose(path: Path) -> str | None:
    """Return None when *path* parses, otherwise a multi-line explanation."""
    text = path.read_text(encoding="utf-8")
    try:
        json.loads(text)
    except json.JSONDecodeError as exc:
        line = text.splitlines()[exc.lineno - 1] if text else ""
        hint = HINTS.get(exc.msg, "see the JSON grammar in RFC 8259")
        return (f"{path}: line {exc.lineno}, column {exc.colno}: {exc.msg}\n"
                f"    {line}\n    {' ' * (exc.colno - 1)}^\n    hint: {hint}")
    return None


def main(argv: list[str]) -> int:
    if not argv:
        print(__doc__)
        return 2
    status = 0
    for name in argv:
        result = diagnose(Path(name))
        if result:
            print(result)
            status = 1
        else:
            print(f"{name}: valid JSON")
    return status


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
