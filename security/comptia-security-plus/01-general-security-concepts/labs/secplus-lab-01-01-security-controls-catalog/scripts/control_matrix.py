#!/usr/bin/env python3
"""Security control catalogue tool for Security+ lab 01-01.

Sub-commands
  matrix  <catalogue.csv>               category x type matrix, defense-in-depth layers, CIA and AAA coverage
  grade   <catalogue.csv> <answers.csv> compare a learner's classification with the reference catalogue
  blank   <catalogue.csv>               print a worksheet (id, control) with empty category/types columns

Catalogue columns: id, control, layer, category, types (|-separated), cia (|-separated), aaa
Only the standard library is used.
"""
from __future__ import annotations

import csv
import sys
from collections import Counter, defaultdict

CATEGORIES = ["technical", "managerial", "operational", "physical"]
TYPES = ["preventive", "deterring", "detective", "corrective", "compensating", "directive"]
LAYERS = ["policy", "people", "physical", "network", "host", "identity", "data"]


def load(path: str) -> list[dict]:
    with open(path, newline="", encoding="utf-8") as fh:
        rows = list(csv.DictReader(fh))
    for r in rows:
        r["types"] = {t.strip().lower() for t in (r.get("types") or "").split("|") if t.strip()}
        r["category"] = (r.get("category") or "").strip().lower()
        r["cia"] = {c.strip().upper() for c in (r.get("cia") or "").split("|") if c.strip()}
        bad = r["types"] - set(TYPES)
        if r["category"] and r["category"] not in CATEGORIES:
            sys.exit(f"{path}: {r['id']}: unknown category '{r['category']}'")
        if bad:
            sys.exit(f"{path}: {r['id']}: unknown type(s) {sorted(bad)}")
    return rows


def matrix(rows: list[dict]) -> int:
    cell = defaultdict(list)
    for r in rows:
        for t in r["types"]:
            cell[(r["category"], t)].append(r["id"])
    width = 14
    print("category".ljust(12) + "".join(t[:width - 1].ljust(width) for t in TYPES))
    for c in CATEGORIES:
        print(c.ljust(12) + "".join(str(len(cell[(c, t)]) or "-").ljust(width) for t in TYPES))
    print()
    layers = Counter(r["layer"] for r in rows)
    print("Defense-in-depth layers: " + ", ".join(f"{la}={layers.get(la, 0)}" for la in LAYERS))
    empty = [la for la in LAYERS if not layers.get(la)]
    print("Layers with no control: " + (", ".join(empty) if empty else "none"))
    cia = Counter(c for r in rows for c in r["cia"])
    print("CIA coverage: " + ", ".join(f"{k}={cia.get(k, 0)}" for k in "CIA"))
    aaa = Counter(r["aaa"] for r in rows if r.get("aaa"))
    print("AAA coverage: " + ", ".join(f"{k}={aaa.get(k, 0)}" for k in ("authentication", "authorization", "accounting")))
    gaps = [t for t in TYPES if not any(t in r["types"] for r in rows)]
    print("Control types never used: " + (", ".join(gaps) if gaps else "none"))
    return 0


def grade(ref: list[dict], ans: list[dict]) -> int:
    key = {r["id"]: r for r in ref}
    score = total = 0
    for a in ans:
        k = key.get(a["id"])
        if not k:
            print(f"{a['id']}: not in catalogue")
            continue
        total += 2
        cat_ok = a["category"] == k["category"]
        typ_ok = a["types"] == k["types"]
        score += cat_ok + typ_ok
        if not (cat_ok and typ_ok):
            msg = []
            if not cat_ok:
                msg.append(f"category {a['category'] or '?'} -> {k['category']}")
            if not typ_ok:
                missing, extra = k["types"] - a["types"], a["types"] - k["types"]
                if missing:
                    msg.append("missing type " + "|".join(sorted(missing)))
                if extra:
                    msg.append("extra type " + "|".join(sorted(extra)))
            print(f"{a['id']}  {k['control'][:52]:<52}  " + "; ".join(msg))
    pct = 100 * score / total if total else 0
    print(f"\nScore: {score}/{total} ({pct:.0f}%) - target 90%")
    return 0 if pct >= 90 else 1


def blank(rows: list[dict]) -> int:
    w = csv.writer(sys.stdout)
    w.writerow(["id", "control", "category", "types"])
    for r in rows:
        w.writerow([r["id"], r["control"], "", ""])
    return 0


def main(argv: list[str]) -> int:
    if len(argv) < 2 or argv[0] not in ("matrix", "grade", "blank"):
        print(__doc__)
        return 2
    ref = load(argv[1])
    if argv[0] == "matrix":
        return matrix(ref)
    if argv[0] == "blank":
        return blank(ref)
    if len(argv) < 3:
        print("grade needs <catalogue.csv> <answers.csv>")
        return 2
    return grade(ref, load(argv[2]))


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
