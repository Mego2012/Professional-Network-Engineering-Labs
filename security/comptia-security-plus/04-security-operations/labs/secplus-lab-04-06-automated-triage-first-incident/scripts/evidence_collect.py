#!/usr/bin/env python3
"""Lab 04-06: preserve evidence files - SHA-256 manifest plus a chain-of-custody entry; verify later.

  evidence_collect.py collect <evidence-dir> --case INC-... --by "<name>" [--reason "..."]
  evidence_collect.py verify  <evidence-dir>
'collect' writes MANIFEST.sha256 (sha256sum-compatible) and appends to custody.csv. 'verify' re-hashes every file.
"""
import argparse
import csv
import hashlib
import os
import sys
from datetime import datetime, timezone

SKIP = {"MANIFEST.sha256", "custody.csv"}


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def files(d):
    return sorted(f for f in os.listdir(d) if f not in SKIP and os.path.isfile(os.path.join(d, f)))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("mode", choices=["collect", "verify"])
    ap.add_argument("dir")
    ap.add_argument("--case")
    ap.add_argument("--by")
    ap.add_argument("--reason", default="initial collection")
    a = ap.parse_args()
    manifest = os.path.join(a.dir, "MANIFEST.sha256")
    if a.mode == "collect":
        now = datetime.now(timezone.utc).isoformat(timespec="seconds")
        with open(manifest, "w", encoding="utf-8") as fh:
            for f in files(a.dir):
                fh.write(f"{sha256(os.path.join(a.dir, f))}  {f}\n")
        new = not os.path.exists(os.path.join(a.dir, "custody.csv"))
        with open(os.path.join(a.dir, "custody.csv"), "a", newline="", encoding="utf-8") as fh:
            w = csv.writer(fh)
            if new:
                w.writerow(["utc_time", "case", "action", "item", "sha256", "by", "reason"])
            for line in open(manifest, encoding="utf-8"):
                digest, name = line.split()
                w.writerow([now, a.case, "collected", name, digest, a.by, a.reason])
        print(open(manifest, encoding="utf-8").read(), end="")
        print(f"custody entries appended for case {a.case}")
        return 0
    bad = 0
    for line in open(manifest, encoding="utf-8"):
        digest, name = line.split()
        ok = sha256(os.path.join(a.dir, name)) == digest
        bad += not ok
        print(f"{name}: {'OK' if ok else 'FAILED - evidence changed'}")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
