#!/usr/bin/env python3
"""Lab 04-12: find files that look encrypted (Shannon entropy close to 8 bits/byte) and ransom notes.

  entropy_scan.py <dir> [--threshold 7.5]
"""
import argparse
import math
import os
from collections import Counter


def entropy(data):
    if not data:
        return 0.0
    n = len(data)
    return -sum(c / n * math.log2(c / n) for c in Counter(data).values())


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("dir")
    ap.add_argument("--threshold", type=float, default=7.5)
    a = ap.parse_args()
    hits = total = 0
    for root, _, files in os.walk(a.dir):
        for f in sorted(files):
            p = os.path.join(root, f)
            with open(p, "rb") as fh:
                e = entropy(fh.read(1 << 20))
            total += 1
            flag = "ENCRYPTED?" if e >= a.threshold else ("NOTE?" if "restore" in f.lower() or "readme" in f.lower() else "")
            hits += flag == "ENCRYPTED?"
            print(f"{e:5.2f}  {flag:10} {os.path.relpath(p, a.dir)}")
    print(f"{hits}/{total} files above {a.threshold} bits/byte")


if __name__ == "__main__":
    main()
