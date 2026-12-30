#!/usr/bin/env python3
"""Lab 04-17: list every file in an ext4 image with its timestamps WITHOUT mounting it (debugfs in read-only mode).

  fs_timeline.py web01.img [--since 2026-12-27T00:00]
Uses 'debugfs -c' (catastrophic/read-only open) so the evidence image is never modified. Prints a body-file-like
timeline sorted by modification time. Note which timestamps survived the acquisition and which did not.
"""
import argparse
import os
import re
import subprocess
from datetime import datetime


def dbg(img, cmd):
    r = subprocess.run(["debugfs", "-c", "-R", cmd, img], capture_output=True, text=True, check=True,
                       env=dict(os.environ, TZ="UTC"))
    return r.stdout


def walk(img, path="/"):
    for line in dbg(img, f"ls -p {path}").splitlines():
        parts = line.strip().split("/")
        if len(parts) < 7 or parts[5] in (".", "..", "lost+found", ""):
            continue
        mode, name, size = parts[2], parts[5], parts[6]
        full = path.rstrip("/") + "/" + name
        if mode.lstrip("0").startswith("4"):
            yield from walk(img, full)
        else:
            yield full, size


def times(img, path):
    out = dbg(img, f"stat {path}")
    get = {k: re.search(rf"\b{k}:\s*0x[0-9a-f]+(?::[0-9a-f]+)? -- (.+)$", out, re.M) for k in ("mtime", "crtime")}
    return {k: datetime.strptime(m.group(1).strip(), "%a %b %d %H:%M:%S %Y") if m else None for k, m in get.items()}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("image")
    ap.add_argument("--since")
    a = ap.parse_args()
    since = datetime.fromisoformat(a.since) if a.since else None
    rows = []
    for path, size in walk(a.image):
        t = times(a.image, path)
        if since and t["mtime"] < since:
            continue
        rows.append((t["mtime"], t["crtime"], size, path))
    print(f"{'mtime (UTC)':19}  {'crtime (in image)':19}  {'size':>5}  path")
    for m, c, size, path in sorted(rows):
        print(f"{m:%Y-%m-%d %H:%M:%S}  {c:%Y-%m-%d %H:%M:%S}  {size:>5}  {path}")


if __name__ == "__main__":
    main()
