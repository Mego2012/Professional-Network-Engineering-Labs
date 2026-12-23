#!/usr/bin/env python3
"""Hash-chained chain-of-custody log (labs 05-03, 05-06).

Each entry records item, action, person, location, reason and the SHA-256 of the evidence file,
plus the hash of the previous entry. Editing or deleting an earlier entry breaks the chain, and
'verify' also re-hashes the evidence files. A paper form signed by hand is still the legal
record in most organisations; this log is the digital companion.

Usage:
    coc_log.py add   --log coc.jsonl --item E01 --file disk.img --action collected --person "A. Analyst" \
                     --location "FOR01 /cases/2026-001" --reason "Imaged seized USB"
    coc_log.py show  --log coc.jsonl
    coc_log.py verify --log coc.jsonl
"""
from __future__ import annotations

import argparse
import hashlib
import json
import sys
from datetime import datetime, timezone
from pathlib import Path

GENESIS = "0" * 64


def sha256_file(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def entry_hash(entry: dict) -> str:
    body = {k: v for k, v in entry.items() if k != "entry_hash"}
    return hashlib.sha256(json.dumps(body, sort_keys=True).encode()).hexdigest()


def read_log(path: str) -> list[dict]:
    p = Path(path)
    if not p.exists():
        return []
    return [json.loads(line) for line in p.read_text(encoding="utf-8").splitlines() if line.strip()]


def cmd_add(args: argparse.Namespace) -> int:
    entries = read_log(args.log)
    entry = {
        "seq": len(entries) + 1,
        "time_utc": datetime.now(timezone.utc).replace(microsecond=0).isoformat(),
        "item": args.item, "file": args.file, "sha256": sha256_file(args.file),
        "action": args.action, "person": args.person, "location": args.location, "reason": args.reason,
        "prev_hash": entries[-1]["entry_hash"] if entries else GENESIS,
    }
    entry["entry_hash"] = entry_hash(entry)
    with open(args.log, "a", encoding="utf-8") as fh:
        fh.write(json.dumps(entry, sort_keys=True) + "\n")
    print(f"#{entry['seq']} {entry['item']} {entry['action']} sha256={entry['sha256'][:16]}...")
    return 0


def cmd_show(args: argparse.Namespace) -> int:
    for e in read_log(args.log):
        print(f"#{e['seq']:<3} {e['time_utc']} {e['item']:5} {e['action']:12} {e['person']:15} "
              f"{e['location']} | {e['reason']} | {e['sha256'][:16]}...")
    return 0


def cmd_verify(args: argparse.Namespace) -> int:
    entries = read_log(args.log)
    ok = True
    prev = GENESIS
    latest: dict[str, dict] = {}
    for e in entries:
        if e["prev_hash"] != prev:
            print(f"CHAIN BROKEN before entry #{e['seq']} (previous entry changed or removed)")
            ok = False
        if entry_hash(e) != e["entry_hash"]:
            print(f"ENTRY #{e['seq']} MODIFIED after it was written")
            ok = False
        prev = e["entry_hash"]
        latest[e["file"]] = e
    for f, e in latest.items():
        if not Path(f).exists():
            print(f"MISSING evidence file {f} (item {e['item']})")
            ok = False
        elif sha256_file(f) != e["sha256"]:
            print(f"HASH MISMATCH {f} (item {e['item']}): evidence changed since entry #{e['seq']}")
            ok = False
    print("VERIFIED: chain intact and all evidence hashes match" if ok else "VERIFICATION FAILED")
    return 0 if ok else 1


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    sub = ap.add_subparsers(dest="cmd", required=True)
    a = sub.add_parser("add")
    for name in ("--log", "--item", "--file", "--action", "--person", "--location", "--reason"):
        a.add_argument(name, required=True)
    for name in ("show", "verify"):
        sub.add_parser(name).add_argument("--log", required=True)
    args = ap.parse_args(argv)
    return {"add": cmd_add, "show": cmd_show, "verify": cmd_verify}[args.cmd](args)


if __name__ == "__main__":
    sys.exit(main())
