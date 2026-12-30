#!/usr/bin/env python3
"""Lab 04-12: evidence acquisition record — hash every file, write a manifest and a chain-of-custody entry.

  custody.py acquire <evidence_dir> --case IR-2026-031 --handler "analyst name" --out manifest.sha256
  custody.py verify  <evidence_dir> --manifest manifest.sha256
  custody.py transfer --case IR-2026-031 --from "analyst" --to "legal" --reason "legal hold"
The custody log (CUSTODY_LOG env or ./custody-log.csv) is append-only by convention; keep it with the evidence.
"""
import argparse
import csv
import hashlib
import os
from datetime import datetime, timezone

LOG = os.environ.get("CUSTODY_LOG", "custody-log.csv")


def sha256(p):
    h = hashlib.sha256()
    with open(p, "rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 16), b""):
            h.update(chunk)
    return h.hexdigest()


def log(row):
    new = not os.path.exists(LOG)
    with open(LOG, "a", newline="", encoding="utf-8") as fh:
        w = csv.writer(fh)
        if new:
            w.writerow(["utc", "case", "action", "from", "to", "detail"])
        w.writerow([datetime.now(timezone.utc).isoformat(timespec="seconds"), *row])


def files(d):
    for root, _, fs in os.walk(d):
        for f in sorted(fs):
            yield os.path.relpath(os.path.join(root, f), d)


def main():
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)
    a1 = sub.add_parser("acquire")
    a1.add_argument("dir")
    a1.add_argument("--case", required=True)
    a1.add_argument("--handler", required=True)
    a1.add_argument("--out", required=True)
    a2 = sub.add_parser("verify")
    a2.add_argument("dir")
    a2.add_argument("--manifest", required=True)
    a3 = sub.add_parser("transfer")
    a3.add_argument("--case", required=True)
    a3.add_argument("--from", dest="src", required=True)
    a3.add_argument("--to", required=True)
    a3.add_argument("--reason", required=True)
    a = ap.parse_args()
    if a.cmd == "acquire":
        lines = [f"{sha256(os.path.join(a.dir, f))}  {f}" for f in files(a.dir)]
        with open(a.out, "w", encoding="utf-8") as fh:
            fh.write("\n".join(lines) + "\n")
        top = hashlib.sha256(("\n".join(lines) + "\n").encode()).hexdigest()
        log([a.case, "acquire", a.handler, a.handler, f"{len(lines)} files, manifest sha256 {top}"])
        print(f"{len(lines)} files hashed; manifest {a.out} sha256 {top}")
    elif a.cmd == "verify":
        bad = 0
        for line in open(a.manifest, encoding="utf-8"):
            digest, name = line.rstrip("\n").split("  ", 1)
            p = os.path.join(a.dir, name)
            ok = os.path.exists(p) and sha256(p) == digest
            bad += not ok
            if not ok:
                print(f"MISMATCH {name}")
        print("integrity OK" if not bad else f"{bad} file(s) changed or missing")
    else:
        log([a.case, "transfer", a.src, a.to, a.reason])
        print(f"custody transferred {a.src} -> {a.to} ({a.reason})")


if __name__ == "__main__":
    main()
