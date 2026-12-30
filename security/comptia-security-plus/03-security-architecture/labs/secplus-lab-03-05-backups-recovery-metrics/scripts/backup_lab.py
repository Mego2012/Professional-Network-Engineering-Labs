#!/usr/bin/env python3
"""Teaching backup tool for Security+ lab 03-05: full, incremental and differential backups with a hash manifest,
optional age encryption, restore and verification.

  backup_lab.py backup <src> <repo> full|incr|diff [--encrypt <age-recipient-file>]
  backup_lab.py list <repo>
  backup_lab.py restore <repo> <backup-id> <dest> [--identity <age-key>]
  backup_lab.py verify <dest> <repo> <backup-id>

full = all files; incr = changed since the last backup of ANY type; diff = changed since the last FULL backup.
A restore of backup N applies the chain it needs: the last full, then (diff) the newest diff, or (incr) every
incremental after the full in order.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import subprocess
import sys
import tarfile
import time
from pathlib import Path


def sha256(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def catalog(repo: Path) -> list[dict]:
    f = repo / "catalog.json"
    return json.loads(f.read_text()) if f.exists() else []


def save_catalog(repo: Path, cat: list[dict]) -> None:
    (repo / "catalog.json").write_text(json.dumps(cat, indent=1))


def backup(src: Path, repo: Path, kind: str, recipient: str | None) -> int:
    repo.mkdir(parents=True, exist_ok=True)
    cat = catalog(repo)
    if kind != "full" and not any(b["kind"] == "full" for b in cat):
        print("no full backup yet - run a full first", file=sys.stderr)
        return 1
    if kind == "full":
        since = 0.0
    elif kind == "incr":
        since = cat[-1]["time"]
    else:
        since = [b for b in cat if b["kind"] == "full"][-1]["time"]
    now = time.time()
    files = {p.relative_to(src).as_posix(): p for p in sorted(src.rglob("*")) if p.is_file()}
    changed = {r: p for r, p in files.items() if p.stat().st_mtime > since}
    bid = f"{len(cat) + 1:03d}-{kind}"
    buf = io.BytesIO()
    with tarfile.open(fileobj=buf, mode="w:gz") as tar:
        for r, p in changed.items():
            tar.add(p, arcname=r)
    data = buf.getvalue()
    name = f"{bid}.tar.gz"
    if recipient:
        data = subprocess.run(["age", "-R", recipient], input=data, capture_output=True, check=True).stdout
        name += ".age"
    (repo / name).write_bytes(data)
    manifest = {r: sha256(p) for r, p in files.items()}          # full state at backup time, for verification
    cat.append({"id": bid, "kind": kind, "time": now, "file": name, "files": len(changed),
                "bytes": len(data), "manifest": manifest, "encrypted": bool(recipient)})
    save_catalog(repo, cat)
    print(f"{bid}: {len(changed)} file(s), {len(data)} bytes -> {name}")
    return 0


def chain(cat: list[dict], bid: str) -> list[dict]:
    idx = next(i for i, b in enumerate(cat) if b["id"] == bid)
    full = max(i for i in range(idx + 1) if cat[i]["kind"] == "full")
    target = cat[idx]
    if target["kind"] == "full":
        return [cat[full]]
    if target["kind"] == "diff":
        return [cat[full], target]
    # incremental: every incr after the full up to the target, plus the newest diff before them if any
    steps = [cat[full]]
    for b in cat[full + 1: idx + 1]:
        if b["kind"] == "diff":
            steps = [cat[full], b]
        else:
            steps.append(b)
    return steps


def restore(repo: Path, bid: str, dest: Path, identity: str | None) -> int:
    cat = catalog(repo)
    t0 = time.perf_counter()
    steps = chain(cat, bid)
    dest.mkdir(parents=True, exist_ok=True)
    for b in steps:
        data = (repo / b["file"]).read_bytes()
        if b["encrypted"]:
            if not identity:
                print(f"{b['id']} is encrypted: --identity required", file=sys.stderr)
                return 1
            data = subprocess.run(["age", "-d", "-i", identity], input=data, capture_output=True, check=True).stdout
        with tarfile.open(fileobj=io.BytesIO(data), mode="r:gz") as tar:
            tar.extractall(dest, filter="data")
    print(f"restored {bid} using chain {' + '.join(b['id'] for b in steps)} in {time.perf_counter() - t0:.2f}s")
    return 0


def verify(dest: Path, repo: Path, bid: str) -> int:
    b = next(x for x in catalog(repo) if x["id"] == bid)
    bad = 0
    for r, h in b["manifest"].items():
        p = dest / r
        if not p.exists():
            print(f"MISSING  {r}")
            bad += 1
        elif sha256(p) != h:
            print(f"CHANGED  {r}")
            bad += 1
    print(f"verify {bid}: {len(b['manifest']) - bad}/{len(b['manifest'])} files match")
    return 1 if bad else 0



def main() -> int:
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)
    b = sub.add_parser("backup")
    b.add_argument("src", type=Path)
    b.add_argument("repo", type=Path)
    b.add_argument("kind", choices=["full", "incr", "diff"])
    b.add_argument("--encrypt")
    sub.add_parser("list").add_argument("repo", type=Path)
    r = sub.add_parser("restore")
    r.add_argument("repo", type=Path)
    r.add_argument("bid")
    r.add_argument("dest", type=Path)
    r.add_argument("--identity")
    v = sub.add_parser("verify")
    v.add_argument("dest", type=Path)
    v.add_argument("repo", type=Path)
    v.add_argument("bid")
    a = ap.parse_args()
    if a.cmd == "backup":
        return backup(a.src, a.repo, a.kind, a.encrypt)
    if a.cmd == "list":
        for x in catalog(a.repo):
            print(f"{x['id']:<10} {x['kind']:<5} {x['files']:>3} file(s) {x['bytes']:>7} B "
                  f"{'encrypted' if x['encrypted'] else 'plain'}")
        return 0
    if a.cmd == "restore":
        return restore(a.repo, a.bid, a.dest, a.identity)
    return verify(a.dest, a.repo, a.bid)


if __name__ == "__main__":
    sys.exit(main())
