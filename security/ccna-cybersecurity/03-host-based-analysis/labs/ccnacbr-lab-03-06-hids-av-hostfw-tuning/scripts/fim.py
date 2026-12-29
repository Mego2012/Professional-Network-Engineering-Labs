#!/usr/bin/env python3
"""File integrity monitor driven by a path list (lab 03-06). Paths in the list are relative to ROOT.

Usage: python3 fim.py baseline ROOT PATHS.txt DB      python3 fim.py check ROOT PATHS.txt DB
"""
from __future__ import annotations

import hashlib
import json
import sys
from pathlib import Path


def snap(root: Path, paths: list[str]) -> dict:
    out = {}
    for rel in paths:
        for p in sorted((root / rel).rglob("*")) if (root / rel).is_dir() else [root / rel]:
            if p.is_file():
                out[str(p.relative_to(root))] = hashlib.sha256(p.read_bytes()).hexdigest()
    return out


def main() -> None:
    if len(sys.argv) != 5 or sys.argv[1] not in ("baseline", "check"):
        sys.exit(__doc__)
    root, db = Path(sys.argv[2]), Path(sys.argv[4])
    paths = [x.strip() for x in Path(sys.argv[3]).read_text().splitlines() if x.strip() and not x.startswith("#")]
    cur = snap(root, paths)
    if sys.argv[1] == "baseline":
        db.write_text(json.dumps(cur))
        print(f"baseline {len(cur)} files from {len(paths)} watched paths")
        return
    old = json.loads(db.read_text())
    changes = [f"ADDED    {f}" for f in sorted(set(cur) - set(old))] + [f"DELETED  {f}" for f in sorted(set(old) - set(cur))]
    changes += [f"MODIFIED {f}" for f in sorted(set(cur) & set(old)) if cur[f] != old[f]]
    print("\n".join(changes) if changes else "no changes in watched paths")


if __name__ == "__main__":
    main()
