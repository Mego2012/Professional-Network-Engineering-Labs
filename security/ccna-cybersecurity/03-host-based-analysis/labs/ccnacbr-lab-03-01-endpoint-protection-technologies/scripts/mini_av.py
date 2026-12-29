#!/usr/bin/env python3
"""Teaching antimalware engine for lab 03-01: three detection methods side by side.

  1. signature  - exact hash match against a hash list (like ClamAV .hsb/.hdb databases)
  2. rule       - YARA rules (strings + conditions), requires yara-python
  3. predictive - a toy feature score (entropy, double extension, PE header, script keywords) standing in for
                  the machine-learning models of modern products. Weights are illustrative, not from any vendor.
Usage: python3 mini_av.py SAMPLES_DIR --hashes lab.hsb --yara lab.yar [--threshold 0.6]
"""
from __future__ import annotations

import argparse
import hashlib
import math
from collections import Counter
from pathlib import Path


def entropy(b: bytes) -> float:
    if not b:
        return 0.0
    c = Counter(b)
    return abs(sum(n / len(b) * math.log2(n / len(b)) for n in c.values()))


def predictive(p: Path, data: bytes) -> tuple[float, list[str]]:
    feats, score = [], 0.0
    e = entropy(data)
    if e > 7.2:
        score += 0.45
        feats.append(f"entropy {e:.2f}")
    if len(p.suffixes) >= 2 and p.suffix in (".exe", ".scr", ".js", ".vbs"):
        score += 0.35
        feats.append("double extension")
    if data[:2] == b"MZ":
        score += 0.15
        feats.append("PE header")
    kw = [k for k in (b"DownloadFile", b"-enc", b"-w hidden", b"Start-Process") if k in data]
    if kw:
        score += 0.12 * len(kw)
        feats.append("keywords " + ",".join(k.decode() for k in kw))
    return min(score, 1.0), feats


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("dir", type=Path)
    ap.add_argument("--hashes", type=Path, help="ClamAV-style sha256 list: hash:size:name")
    ap.add_argument("--yara", type=Path)
    ap.add_argument("--threshold", type=float, default=0.6)
    a = ap.parse_args()
    sigs = {}
    if a.hashes:
        for line in a.hashes.read_text().splitlines():
            if line and not line.startswith("#"):
                h, _, name = line.split(":", 2)
                sigs[h.lower()] = name
    rules = None
    if a.yara:
        import yara
        rules = yara.compile(filepath=str(a.yara))
    print(f"{'file':18} {'signature':22} {'yara':31} {'predictive':10} verdict")
    for p in sorted(a.dir.iterdir()):
        data = p.read_bytes()
        sig = sigs.get(hashlib.sha256(data).hexdigest(), "-")
        yr = ",".join(m.rule for m in rules.match(data=data)) if rules else "-"
        score, feats = predictive(p, data)
        hit = sig != "-" or (yr and yr != "-") or score >= a.threshold
        print(f"{p.name:18} {sig:22} {yr or '-':31} {score:4.2f}       {'DETECT' if hit else 'clean'}"
              + (f"   ({'; '.join(feats)})" if feats else ""))


if __name__ == "__main__":
    main()
