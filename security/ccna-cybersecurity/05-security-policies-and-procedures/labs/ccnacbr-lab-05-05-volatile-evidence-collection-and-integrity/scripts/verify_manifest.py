#!/usr/bin/env python3
"""Lab 05-05: verify a live-response collection (integrity, preservation and collection order).

Checks a folder produced by collect_volatile.sh:
  integrity     every artefact still matches its SHA-256 in manifest.csv; the manifest matches manifest.csv.sha256
  preservation  artefacts are read-only; no unlisted files were added to the case folder
  order         artefacts were collected in the case policy's order of volatility and times never go backwards

Standard library only.  python3 scripts/verify_manifest.py data/sample-case/web01-20261228T101500Z
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import stat
import sys
from pathlib import Path

# Case policy: most volatile first (system time is taken first only as a reference point, see README)
POLICY_ORDER = ["system-time", "memory", "network-connections", "arp-neighbour-cache", "routing-table",
                "logged-in-users", "processes", "open-files", "process-exe-links", "network-config",
                "kernel-modules", "mounts", "scheduled-tasks", "recent-logins"]


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("case", type=Path)
    case = ap.parse_args().case
    problems = []
    manifest = case / "manifest.csv"
    recorded = (case / "manifest.csv.sha256").read_text(encoding="utf-8").split()[0]
    if sha256(manifest) != recorded:
        problems.append("INTEGRITY manifest.csv does not match manifest.csv.sha256 (manifest edited?)")
    with manifest.open(newline="", encoding="utf-8") as fh:
        rows = list(csv.DictReader(fh))
    listed = {"manifest.csv", "manifest.csv.sha256"}
    last_end, last_rank = "", -1
    for r in rows:
        matches = sorted(case.glob(f"{int(r['seq']):02d}-{r['artefact']}.*"))
        if not matches:
            problems.append(f"MISSING   {r['seq']} {r['artefact']}")
            continue
        f = matches[0]
        listed.add(f.name)
        ok = sha256(f) == r["sha256"]
        mode = stat.S_IMODE(f.stat().st_mode)
        print(f"  {r['seq']:>2} {r['artefact']:<20} sha256 {'OK ' if ok else 'BAD'}  mode {oct(mode)}  {r['start_utc']}")
        if not ok:
            problems.append(f"INTEGRITY {f.name} hash differs from manifest (altered after collection)")
        if mode & 0o222:
            problems.append(f"PRESERVE  {f.name} is writable ({oct(mode)})")
        rank = POLICY_ORDER.index(r["artefact"]) if r["artefact"] in POLICY_ORDER else len(POLICY_ORDER)
        if rank < last_rank:
            problems.append(f"ORDER     {r['artefact']} collected after a less volatile artefact")
        if r["start_utc"] < last_end:
            problems.append(f"ORDER     {r['artefact']} starts before the previous artefact ended (clock or edit?)")
        last_rank, last_end = rank, r["end_utc"]
    for extra in sorted(p.name for p in case.iterdir() if p.name not in listed):
        problems.append(f"PRESERVE  unlisted file in case folder: {extra}")
    print("\n".join(problems) if problems else "all checks passed")
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main()
