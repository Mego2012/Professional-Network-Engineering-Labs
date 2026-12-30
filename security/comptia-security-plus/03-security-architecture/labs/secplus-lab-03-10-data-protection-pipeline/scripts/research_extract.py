#!/usr/bin/env python3
"""De-identify a patient table for research (Security+ lab 03-10).

  RESEARCH_PEPPER=... research_extract.py <config.yaml> <in.csv> <out.csv>

Per column the config chooses one action:
  keep | drop | pseudonymize_hmac (keyed, needs RESEARCH_PEPPER) | pseudonymize_sha256 (unkeyed)
  generalize_year (YYYY-MM-DD -> decade, e.g. 1980s) | generalize_zip (keep first N digits) | mask_email
The config can also 'transpose' (shuffle) listed columns independently across rows, which breaks the link between
those values and the rest of the row. The output starts with a marking line for labeling. Requires PyYAML.
"""
from __future__ import annotations

import csv
import hashlib
import hmac
import os
import random
import sys

import yaml


def apply(action: str, value: str, cfg: dict) -> str | None:
    if action == "keep":
        return value
    if action == "drop":
        return None
    if action == "pseudonymize_hmac":
        key = os.environ.get("RESEARCH_PEPPER", "").encode()
        if len(key) < 16:
            raise SystemExit("set RESEARCH_PEPPER (>= 16 characters) for keyed pseudonyms")
        return "R-" + hmac.new(key, value.encode(), hashlib.sha256).hexdigest()[:12]
    if action == "pseudonymize_sha256":
        return "R-" + hashlib.sha256(value.encode()).hexdigest()[:12]
    if action == "generalize_year":
        return f"{value[:3]}0s"
    if action == "generalize_zip":
        n = cfg.get("zip_digits", 3)
        return value[:n] + "*" * (len(value) - n)
    if action == "mask_email":
        user, _, dom = value.partition("@")
        return user[0] + "***@" + dom
    raise SystemExit(f"unknown action {action}")


def main(argv: list[str]) -> int:
    if len(argv) != 3:
        print(__doc__)
        return 2
    cfg = yaml.safe_load(open(argv[0], encoding="utf-8"))
    rows = list(csv.DictReader(open(argv[1], encoding="utf-8")))
    cols = [c for c in rows[0] if cfg["columns"].get(c, "drop") != "drop"]
    out = [{c: apply(cfg["columns"][c], r[c], cfg) for c in cols} for r in rows]
    rnd = random.Random(cfg.get("transpose_seed"))  # noqa: S311 - shuffling for de-linking, not key material
    for c in cfg.get("transpose", []):
        vals = [r[c] for r in out]
        rnd.shuffle(vals)
        for r, v in zip(out, vals, strict=True):
            r[c] = v
    with open(argv[2], "w", newline="", encoding="utf-8") as f:
        f.write(f"# MARKING: {cfg['marking']}\n")
        w = csv.DictWriter(f, fieldnames=cols)
        w.writeheader()
        w.writerows(out)
    print(f"{len(out)} rows, columns {cols} -> {argv[2]}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
