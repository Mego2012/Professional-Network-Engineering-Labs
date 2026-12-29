#!/usr/bin/env python3
"""Check a Linux host (or a copy of its /etc) against a baseline written as JSON, and emit audit evidence.

Usage:
    python3 baseline_check.py BASELINE.json [--root /] [--evidence evidence.json] [--exceptions exceptions.csv]

Check types in the baseline:
    sshd   {"key": "PermitRootLogin", "expect": "no"}
           Effective value with OpenSSH first-match semantics: files in etc/ssh/sshd_config.d/*.conf (sorted)
           are read before etc/ssh/sshd_config, as with the "Include" line at the top of Ubuntu's sshd_config.
    kv     {"file": "...", "key": "minlen", "op": "ge|le|eq", "value": "15"}   key = value or key value
    regex  {"file": "...", "pattern": "...", "must": "present|absent"}

--root lets you audit an offline copy (for example a tar of /etc from the server).
Exceptions (control_id,approved_by,expires) turn a FAIL into an EXCEPTION until the expiry date.
Standard library only.
"""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import hashlib
import json
import re
import socket
import sys
from pathlib import Path


def sshd_effective(root: Path, key: str) -> tuple[str | None, str | None]:
    files = sorted((root / "etc/ssh/sshd_config.d").glob("*.conf")) + [root / "etc/ssh/sshd_config"]
    for f in files:
        if not f.is_file():
            continue
        for line in f.read_text(encoding="utf-8", errors="replace").splitlines():
            parts = line.split("#", 1)[0].split()
            if len(parts) >= 2 and parts[0].lower() == key.lower():
                return parts[1], str(f.relative_to(root))
    return None, None


def kv_value(path: Path, key: str) -> str | None:
    if not path.is_file():
        return None
    value = None
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        line = line.split("#", 1)[0].strip()
        m = re.match(rf"^{re.escape(key)}\s*(?:=\s*|\s+)(.+)$", line)
        if m:
            value = m.group(1).strip().strip('"')  # last occurrence wins for these files
    return value


def evaluate(check: dict, root: Path) -> tuple[bool, str, list[str]]:
    kind = check["type"]
    if kind == "sshd":
        val, src = sshd_effective(root, check["key"])
        ok = val is not None and val.lower() == check["expect"].lower()
        return ok, f"{check['key']}={val} (from {src})" if src else f"{check['key']} not set", [src] if src else []
    path = root / check["file"]
    if kind == "kv":
        val = kv_value(path, check["key"])
        if val is None:
            return False, f"{check['key']} not set in {check['file']}", []
        try:
            a, b = float(val), float(check["value"])
            ok = {"ge": a >= b, "le": a <= b, "eq": a == b}[check["op"]]
        except ValueError:
            ok = check["op"] == "eq" and val == check["value"]
        return ok, f"{check['key']}={val} (need {check['op']} {check['value']})", [check["file"]]
    if kind == "regex":
        text = path.read_text(encoding="utf-8", errors="replace") if path.is_file() else ""
        found = re.search(check["pattern"], text, re.M) is not None
        ok = found if check["must"] == "present" else not found
        state = "found" if found else "not found"
        return ok, f"/{check['pattern']}/ {state} in {check['file']}", [check["file"]] if path.is_file() else []
    raise ValueError(f"unknown check type {kind}")


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    ap.add_argument("baseline", type=Path)
    ap.add_argument("--root", type=Path, default=Path("/"))
    ap.add_argument("--evidence", type=Path)
    ap.add_argument("--exceptions", type=Path)
    ap.add_argument("--today", type=dt.date.fromisoformat, default=dt.date.today())
    a = ap.parse_args()
    base = json.loads(a.baseline.read_text(encoding="utf-8"))
    exc = {}
    if a.exceptions:
        with a.exceptions.open(newline="", encoding="utf-8") as fh:
            exc = {r["control_id"]: r for r in csv.DictReader(fh)}

    results, files = [], set()
    print(f"Baseline {base['id']} v{base['version']} ({base['standard']}) against root {a.root}")
    for c in base["controls"]:
        ok, detail, used = evaluate(c, a.root)
        files.update(used)
        status = "PASS" if ok else "FAIL"
        if not ok and c["id"] in exc and dt.date.fromisoformat(exc[c["id"]]["expires"]) >= a.today:
            status = "EXCEPTION"
            detail += f" — approved by {exc[c['id']]['approved_by']} until {exc[c['id']]['expires']}"
        results.append({"id": c["id"], "title": c["title"], "status": status, "detail": detail})
        print(f"  {status:9} {c['id']:8} {c['title'][:44]:44} {detail}")
    passed = sum(r["status"] == "PASS" for r in results)
    failed = sum(r["status"] == "FAIL" for r in results)
    print(f"Score: {passed}/{len(results)} pass, {failed} fail, {len(results) - passed - failed} exception(s)")
    if a.evidence:
        hashes = {f: hashlib.sha256((a.root / f).read_bytes()).hexdigest() for f in sorted(files) if f}
        a.evidence.write_text(json.dumps({
            "baseline": base["id"], "version": base["version"], "host": socket.gethostname(),
            "root": str(a.root), "collected_utc": dt.datetime.now(dt.timezone.utc).isoformat(timespec="seconds"),
            "results": results, "file_sha256": hashes}, indent=2), encoding="utf-8")
        print(f"Evidence written to {a.evidence}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
