#!/usr/bin/env python3
"""Ransomware BEHAVIOUR simulator for detection practice - touches only its own dummy files.

  setup   DIR   create DIR with 20 dummy office files, a backup copy and a marker file
  run     DIR   overwrite each dummy file with random bytes of the same size, rename it *.locked and drop
                a note - the behaviour EDR/FIM tools look for. Nothing is really encrypted: no key exists,
                and the files are restored from the backup copy.
  detect  DIR   baseline comparison: new extensions, entropy jump, ransom-note names
  restore DIR   put the originals back from the backup copy

Safety: run/detect/restore refuse to work on a directory that setup did not create (marker file check),
and the script never follows paths outside DIR.
"""
from __future__ import annotations

import hashlib
import json
import math
import os
import shutil
import sys
from collections import Counter
from pathlib import Path

MARKER = ".lab-ransim-marker"
WORDS = b"quarterly report budget invoice customer meeting minutes project plan summary "


def entropy(data: bytes) -> float:
    if not data:
        return 0.0
    counts = Counter(data)
    return -sum(c / len(data) * math.log2(c / len(data)) for c in counts.values())


def guard(d: Path) -> None:
    if not (d / MARKER).is_file():
        sys.exit(f"refusing: {d} was not created by 'ransim.py setup'")


def setup(d: Path) -> None:
    if d.exists():
        sys.exit(f"refusing: {d} already exists - choose a new, empty path")
    (d / "docs").mkdir(parents=True)
    baseline = {}
    for i in range(20):
        p = d / "docs" / f"file{i:02d}{['.docx', '.xlsx', '.pdf', '.txt'][i % 4]}"
        data = (WORDS * (40 + i * 7))[: 2000 + i * 150]
        p.write_bytes(data)
        baseline[p.name] = {"sha256": hashlib.sha256(data).hexdigest(), "entropy": round(entropy(data), 2)}
    shutil.copytree(d / "docs", d / "backup")
    (d / "baseline.json").write_text(json.dumps(baseline, indent=1))
    (d / MARKER).write_text("created by ransim.py setup\n")
    print(f"created 20 dummy files in {d / 'docs'} (backup in {d / 'backup'})")


def run(d: Path) -> None:
    guard(d)
    for p in sorted((d / "docs").iterdir()):
        if p.suffix == ".locked" or not p.is_file():
            continue
        size = p.stat().st_size
        p.write_bytes(os.urandom(size))  # random bytes stand in for ciphertext; no key exists
        p.rename(p.with_name(p.name + ".locked"))
    (d / "docs" / "README-RESTORE-FILES.txt").write_text("LAB SIMULATION - files can be restored with: ransim.py restore\n")
    print("simulation done: files overwritten with random bytes, renamed *.locked, note dropped")


def detect(d: Path) -> None:
    guard(d)
    baseline = json.loads((d / "baseline.json").read_text())
    locked = high = 0
    for p in sorted((d / "docs").iterdir()):
        data = p.read_bytes()
        e = entropy(data)
        orig = p.name.removesuffix(".locked")
        if p.name.lower().startswith(("readme", "how_to", "restore")):
            print(f"NOTE        {p.name}")
            continue
        if p.suffix == ".locked":
            locked += 1
        if orig in baseline and e - baseline[orig]["entropy"] > 2:
            high += 1
            print(f"ENTROPY     {p.name:22} {baseline[orig]['entropy']:.2f} -> {e:.2f} bits/byte")
    print(f"summary: {locked} renamed to .locked, {high} with entropy jump > 2 bits/byte")


def restore(d: Path) -> None:
    guard(d)
    shutil.rmtree(d / "docs")
    shutil.copytree(d / "backup", d / "docs")
    print("originals restored from backup")


def main() -> None:
    if len(sys.argv) != 3 or sys.argv[1] not in ("setup", "run", "detect", "restore"):
        sys.exit(__doc__)
    d = Path(sys.argv[2]).resolve()
    {"setup": setup, "run": run, "detect": detect, "restore": restore}[sys.argv[1]](d)


if __name__ == "__main__":
    main()
