#!/usr/bin/env python3
"""Security+ lab 01-09: obfuscation techniques for a synthetic customer file.

  data_obfuscation.py mask        <in.csv>            masking for the call-centre screen
  data_obfuscation.py tokenize    <in.csv> <vault.db> tokens for the payment-analytics team (vault keeps the mapping)
  data_obfuscation.py detokenize  <token> <vault.db>  authorised reverse lookup
  data_obfuscation.py pseudonymize <in.csv>           keyed hash (HMAC-SHA256) - joinable, not reversible
  data_obfuscation.py deidentify  <in.csv>            generalise quasi-identifiers for an open-data extract

The HMAC key comes from LAB_PSEUDO_KEY (or a getpass prompt). All data is synthetic. Standard library only.
"""
from __future__ import annotations

import csv
import getpass
import hashlib
import hmac
import os
import secrets
import sqlite3
import sys


def rows(path: str) -> list[dict]:
    with open(path, newline="", encoding="utf-8") as fh:
        return list(csv.DictReader(fh))


def out(rs: list[dict], cols: list[str]) -> None:
    w = csv.DictWriter(sys.stdout, fieldnames=cols, extrasaction="ignore", lineterminator="\n")
    w.writeheader()
    w.writerows(rs)


def mask(path: str) -> None:
    rs = rows(path)
    for r in rs:
        r["card_number"] = "*" * (len(r["card_number"]) - 4) + r["card_number"][-4:]
        user, dom = r["email"].split("@")
        r["email"] = user[0] + "***@" + dom
        r["birth_date"] = "****-**-" + r["birth_date"][-2:]
    out(rs, ["customer_id", "name", "email", "card_number", "birth_date"])


def vault(path: str) -> sqlite3.Connection:
    db = sqlite3.connect(path)
    db.execute("CREATE TABLE IF NOT EXISTS vault(token TEXT PRIMARY KEY, pan TEXT UNIQUE)")
    return db


def tokenize(path: str, vpath: str) -> None:
    db, rs = vault(vpath), rows(path)
    for r in rs:
        hit = db.execute("SELECT token FROM vault WHERE pan=?", (r["card_number"],)).fetchone()
        if hit:
            tok = hit[0]
        else:   # random token, same length, keeps last 4 for usability, never derived from the PAN
            tok = "9" + "".join(secrets.choice("0123456789") for _ in range(len(r["card_number"]) - 5)) + r["card_number"][-4:]
            db.execute("INSERT INTO vault VALUES(?,?)", (tok, r["card_number"]))
        r["card_number"] = tok
    db.commit()
    out(rs, ["customer_id", "card_number", "city", "balance"])


def detokenize(tok: str, vpath: str) -> None:
    hit = vault(vpath).execute("SELECT pan FROM vault WHERE token=?", (tok,)).fetchone()
    print(hit[0] if hit else "unknown token")


def pseudonymize(path: str) -> None:
    key = (os.environ.get("LAB_PSEUDO_KEY") or getpass.getpass("HMAC key: ")).encode()
    rs = rows(path)
    for r in rs:
        r["pseudonym"] = hmac.new(key, r["email"].lower().encode(), hashlib.sha256).hexdigest()[:16]
    out(rs, ["pseudonym", "city", "balance"])


def deidentify(path: str) -> None:
    rs = rows(path)
    for r in rs:
        year = int(r["birth_date"][:4])
        age = 2026 - year
        r["age_band"] = f"{age // 10 * 10}-{age // 10 * 10 + 9}"
        r["postcode3"] = r["postcode"][:3] + "**"
        r["balance_band"] = "0" if float(r["balance"]) == 0 else ("<500" if float(r["balance"]) < 500 else ">=500")
    out(rs, ["age_band", "postcode3", "balance_band"])


def main(argv: list[str]) -> int:
    cmds = {"mask": (mask, 1), "tokenize": (tokenize, 2), "detokenize": (detokenize, 2),
            "pseudonymize": (pseudonymize, 1), "deidentify": (deidentify, 1)}
    if not argv or argv[0] not in cmds or len(argv) - 1 != cmds[argv[0]][1]:
        print(__doc__)
        return 2
    cmds[argv[0]][0](*argv[1:])
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
