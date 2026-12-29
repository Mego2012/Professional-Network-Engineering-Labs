#!/usr/bin/env python3
"""Minimal file integrity monitor (the 'syscheck' part of a HIDS) for lab 03-01.

  baseline  record sha256, size, mode and owner of every file under the watched paths into a JSON database
  check     compare the current state with the database and report added / deleted / modified files
Usage: python3 fim.py baseline DB PATH [PATH ...]      python3 fim.py check DB
"""
from __future__ import annotations

import hashlib
import json
import sys
from pathlib import Path


def snapshot(paths: list[str]) -> dict:
    snap = {}
    for root in paths:
        for p in sorted(Path(root).rglob("*")):
            if p.is_file():
                st = p.stat()
                snap[str(p)] = {"sha256": hashlib.sha256(p.read_bytes()).hexdigest(), "size": st.st_size,
                                "mode": oct(st.st_mode & 0o7777), "uid": st.st_uid}
    return snap


def main() -> None:
    if len(sys.argv) < 3 or sys.argv[1] not in ("baseline", "check"):
        sys.exit(__doc__)
    db = Path(sys.argv[2])
    if sys.argv[1] == "baseline":
        paths = sys.argv[3:]
        db.write_text(json.dumps({"paths": paths, "files": snapshot(paths)}, indent=1))
        print(f"baseline: {len(json.loads(db.read_text())['files'])} files under {', '.join(paths)}")
        return
    old = json.loads(db.read_text())
    new = snapshot(old["paths"])
    for f in sorted(set(new) - set(old["files"])):
        print(f"ADDED     {f}  mode={new[f]['mode']}")
    for f in sorted(set(old["files"]) - set(new)):
        print(f"DELETED   {f}")
    for f in sorted(set(new) & set(old["files"])):
        diffs = [k for k in ("sha256", "size", "mode", "uid") if new[f][k] != old["files"][f][k]]
        if diffs:
            print(f"MODIFIED  {f}  changed: {', '.join(diffs)}"
                  + (f"  mode {old['files'][f]['mode']} -> {new[f]['mode']}" if "mode" in diffs else ""))


if __name__ == "__main__":
    main()
