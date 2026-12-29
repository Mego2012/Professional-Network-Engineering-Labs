#!/usr/bin/env python3
"""Evidence intake and chain-of-custody register for lab 03-04 (standard library only).

  acquire  ITEM_ID SOURCE_FILE --by NAME --from HOST --method TEXT   copy into the evidence store read-only, hash it, log it
  transfer ITEM_ID --from NAME --to NAME --purpose TEXT               record a hand-over
  verify   [ITEM_ID]                                                  re-hash and compare with the intake hash
  show                                                                print the register
The register is STORE/custody.jsonl (append-only by convention); STORE defaults to ./evidence.
Usage: python3 custody.py [--store DIR] COMMAND ...
"""
from __future__ import annotations

import argparse
import hashlib
import json
import shutil
from datetime import datetime, timezone
from pathlib import Path


def now() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def digests(p: Path) -> dict:
    data = p.read_bytes()
    return {"md5": hashlib.md5(data).hexdigest(), "sha256": hashlib.sha256(data).hexdigest(), "bytes": len(data)}  # noqa: S324


def log(store: Path, rec: dict) -> None:
    with open(store / "custody.jsonl", "a") as f:
        f.write(json.dumps(rec) + "\n")


def records(store: Path) -> list[dict]:
    f = store / "custody.jsonl"
    return [json.loads(x) for x in f.read_text().splitlines()] if f.exists() else []


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--store", type=Path, default=Path("evidence"))
    sub = ap.add_subparsers(dest="cmd", required=True)
    a = sub.add_parser("acquire")
    a.add_argument("item")
    a.add_argument("source", type=Path)
    a.add_argument("--by", required=True)
    a.add_argument("--from", dest="host", required=True)
    a.add_argument("--method", required=True)
    t = sub.add_parser("transfer")
    t.add_argument("item")
    t.add_argument("--from", dest="frm", required=True)
    t.add_argument("--to", required=True)
    t.add_argument("--purpose", required=True)
    v = sub.add_parser("verify")
    v.add_argument("item", nargs="?")
    sub.add_parser("show")
    o = ap.parse_args()
    o.store.mkdir(parents=True, exist_ok=True)
    if o.cmd == "acquire":
        dst = o.store / f"{o.item}{o.source.suffix}"
        if dst.exists():
            raise SystemExit(f"{dst} already exists - evidence items are never overwritten")
        shutil.copy2(o.source, dst)
        dst.chmod(0o444)
        d = digests(dst)
        if d["sha256"] != digests(o.source)["sha256"]:
            raise SystemExit("copy does not match source")
        log(o.store, {"time": now(), "action": "acquire", "item": o.item, "file": dst.name, "source_host": o.host,
                      "source_path": str(o.source), "method": o.method, "by": o.by, **d})
        print(f"{o.item}: acquired {dst} sha256={d['sha256']}")
    elif o.cmd == "transfer":
        if not any(r["item"] == o.item for r in records(o.store)):
            raise SystemExit(f"unknown item {o.item}")
        log(o.store, {"time": now(), "action": "transfer", "item": o.item, "from": o.frm, "to": o.to, "purpose": o.purpose})
        print(f"{o.item}: {o.frm} -> {o.to} ({o.purpose})")
    elif o.cmd == "verify":
        for r in records(o.store):
            if r["action"] == "acquire" and (not o.item or r["item"] == o.item):
                cur = digests(o.store / r["file"])["sha256"]
                ok = "OK      " if cur == r["sha256"] else "MISMATCH"
                print(f"{ok} {r['item']:8} {r['file']:28} intake={r['sha256'][:16]}... now={cur[:16]}...")
    else:
        for r in records(o.store):
            who = r.get("by") or f"{r['from']} -> {r['to']}"
            print(f"{r['time']} {r['action']:8} {r['item']:8} {who:28} {r.get('method') or r.get('purpose')}")


if __name__ == "__main__":
    main()
