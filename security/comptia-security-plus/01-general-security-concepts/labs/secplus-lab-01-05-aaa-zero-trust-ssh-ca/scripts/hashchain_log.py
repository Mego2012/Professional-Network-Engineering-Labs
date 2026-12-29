#!/usr/bin/env python3
"""Tamper-evident (hash-chained) accounting log for Security+ lab 01-05.

  hashchain_log.py append <log> <json-record>   append a record linked to the previous one
  hashchain_log.py verify <log>                 recompute the chain; report the first broken line
  hashchain_log.py head <log>                   print the hash of the last record (to be signed)

Every line is JSON: {"seq", "ts", "prev", "rec", "hash"} with hash = SHA-256(prev || canonical(rec) || seq || ts).
Changing, deleting or reordering any earlier line breaks every later hash. Signing the head hash with the
log server's private key (openssl pkeyutl -sign) adds origin authentication and non-repudiation.
"""
from __future__ import annotations

import datetime as dt
import hashlib
import json
import sys
from pathlib import Path

GENESIS = "0" * 64


def digest(prev: str, rec: dict, seq: int, ts: str) -> str:
    body = prev + json.dumps(rec, sort_keys=True, separators=(",", ":")) + str(seq) + ts
    return hashlib.sha256(body.encode()).hexdigest()


def lines(log: Path) -> list[dict]:
    return [json.loads(x) for x in log.read_text(encoding="utf-8").splitlines() if x.strip()] if log.exists() else []


def append(log: Path, rec: dict, ts: str | None = None) -> dict:
    old = lines(log)
    prev = old[-1]["hash"] if old else GENESIS
    seq = len(old) + 1
    ts = ts or dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    entry = {"seq": seq, "ts": ts, "prev": prev, "rec": rec, "hash": digest(prev, rec, seq, ts)}
    with log.open("a", encoding="utf-8") as fh:
        fh.write(json.dumps(entry, sort_keys=True) + "\n")
    return entry


def verify(log: Path) -> int:
    prev = GENESIS
    for n, e in enumerate(lines(log), 1):
        if e["seq"] != n or e["prev"] != prev or digest(prev, e["rec"], e["seq"], e["ts"]) != e["hash"]:
            print(f"BROKEN at line {n} (seq {e.get('seq')}): record or chain was modified")
            return 1
        prev = e["hash"]
    print(f"OK: {n if lines(log) else 0} records, head {prev[:16]}...")
    return 0


def main(argv: list[str]) -> int:
    if len(argv) >= 3 and argv[0] == "append":
        print(append(Path(argv[1]), json.loads(argv[2]))["hash"])
        return 0
    if len(argv) == 2 and argv[0] == "verify":
        return verify(Path(argv[1]))
    if len(argv) == 2 and argv[0] == "head":
        ls = lines(Path(argv[1]))
        print(ls[-1]["hash"] if ls else GENESIS)
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
