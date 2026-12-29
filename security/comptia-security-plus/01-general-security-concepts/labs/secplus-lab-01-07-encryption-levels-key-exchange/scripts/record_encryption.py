#!/usr/bin/env python3
"""Security+ lab 01-07: record- and field-level encryption in a database (SQLite).

  record_encryption.py init <db>        create the table and a random KDF salt
  record_encryption.py load <db>        insert synthetic customers; the 'iban' and 'notes' fields are encrypted
  record_encryption.py show <db>        decrypt and print (needs the passphrase)
  record_encryption.py raw  <db>        print what the database administrator / a stolen backup sees

The passphrase comes from LAB_DB_PASSPHRASE or a getpass prompt. Key = scrypt(passphrase, salt); fields are
encrypted with AES-256-GCM and the row id as associated data (a ciphertext copied to another row fails).
Requires the 'cryptography' package (pip install cryptography / apt install python3-cryptography).
"""
from __future__ import annotations

import getpass
import os
import sqlite3
import sys

from cryptography.exceptions import InvalidTag
from cryptography.hazmat.primitives.ciphers.aead import AESGCM
from cryptography.hazmat.primitives.kdf.scrypt import Scrypt

CUSTOMERS = [
    ("Lena Ortiz", "lena@example.com", "XX00LAB0000000000000001", "prefers e-mail"),
    ("Sam Okafor", "sam@example.com", "XX00LAB0000000000000002", "VIP - call before delivery"),
    ("Mei Tanaka", "mei@example.com", "XX00LAB0000000000000003", "disputed invoice 2026-118"),
]


def key_for(db: sqlite3.Connection) -> bytes:
    salt = db.execute("SELECT v FROM meta WHERE k='kdf_salt'").fetchone()[0]
    pw = os.environ.get("LAB_DB_PASSPHRASE") or getpass.getpass("Database field passphrase: ")
    return Scrypt(salt=salt, length=32, n=2**15, r=8, p=1).derive(pw.encode())


def enc(key: bytes, rowid: int, field: str, value: str) -> bytes:
    nonce = os.urandom(12)
    return nonce + AESGCM(key).encrypt(nonce, value.encode(), f"{rowid}:{field}".encode())


def dec(key: bytes, rowid: int, field: str, blob: bytes) -> str:
    try:
        return AESGCM(key).decrypt(blob[:12], blob[12:], f"{rowid}:{field}".encode()).decode()
    except InvalidTag:
        return "<integrity check failed>"


def main(argv: list[str]) -> int:
    if len(argv) != 2 or argv[0] not in ("init", "load", "show", "raw"):
        print(__doc__)
        return 2
    cmd, path = argv
    db = sqlite3.connect(path)
    if cmd == "init":
        db.executescript("CREATE TABLE meta(k TEXT PRIMARY KEY, v BLOB);"
                         "CREATE TABLE customer(id INTEGER PRIMARY KEY, name TEXT, email TEXT, iban BLOB, notes BLOB);")
        db.execute("INSERT INTO meta VALUES('kdf_salt', ?)", (os.urandom(16),))
        db.commit()
        print(f"initialised {path}")
    elif cmd == "load":
        key = key_for(db)
        for i, (n, e, iban, notes) in enumerate(CUSTOMERS, 1):
            db.execute("INSERT INTO customer VALUES(?,?,?,?,?)",
                       (i, n, e, enc(key, i, "iban", iban), enc(key, i, "notes", notes)))
        db.commit()
        print(f"loaded {len(CUSTOMERS)} customers (iban, notes encrypted)")
    elif cmd == "raw":
        for row in db.execute("SELECT id, name, email, hex(substr(iban,1,10)), length(iban) FROM customer"):
            print(f"{row[0]} {row[1]:<11} {row[2]:<17} iban=0x{row[3]}... ({row[4]} bytes)")
    else:
        key = key_for(db)
        for rid, n, iban, notes in db.execute("SELECT id, name, iban, notes FROM customer"):
            print(f"{rid} {n:<11} {dec(key, rid, 'iban', iban):<24} {dec(key, rid, 'notes', notes)}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
