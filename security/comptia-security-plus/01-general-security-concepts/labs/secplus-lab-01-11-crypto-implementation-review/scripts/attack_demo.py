#!/usr/bin/env python3
"""Security+ lab 01-11: demonstrate why each finding in portal_crypto_v1 matters (lab-owned data only).

  attack_demo.py            run all five demonstrations against app/portal_crypto_v1.py
"""
from __future__ import annotations

import hashlib
import random
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "app"))
import portal_crypto_v1 as v1  # noqa: E402

WORDS = ["123456", "password", "invoice2026", "Summer2026!", "letmein", "welcome1"]


def ecb() -> None:
    a, b = v1.encrypt_iban("XX00LAB0000000000000001"), v1.encrypt_iban("XX00LAB0000000000000002")
    print("1 ECB: block 1 of two different IBANs:", a[:16].hex()[:16], b[:16].hex()[:16],
          "-> identical" if a[:16] == b[:16] else "-> differ")


def ctr_reuse() -> None:
    known = "Payment approved for customer 1001"
    c1, c2 = v1.encrypt_note(known), v1.encrypt_note("Customer 1002 disputes invoice 118")
    ks = bytes(x ^ y for x, y in zip(c1, known.encode(), strict=False))
    print("2 CTR nonce reuse: recovered second note ->", bytes(x ^ y for x, y in zip(c2, ks, strict=False)).decode())


def md5_crack() -> None:
    stored = v1.hash_password("invoice2026")
    table = {hashlib.md5(w.encode()).hexdigest(): w for w in WORDS}  # noqa: S324 - attacking the weak scheme
    print("3 unsalted MD5: stored", stored[:12] + "...", "-> cracked:", table.get(stored, "not found"))


def predictable_token() -> None:
    issued = v1.reset_token()
    now = int(time.time())
    for t in range(now - 5, now + 1):
        random.seed(t)  # noqa: S311 - reproducing the weak generator
        if "%08x" % random.getrandbits(32) == issued:  # noqa: S311
            print(f"4 reset token {issued} predicted from seed {t} (time-based seed, 32-bit token)")
            return
    print("4 token not predicted")


def webhook() -> None:
    forged = b'{"invoice": 118, "status": "paid"}'
    print("5 webhook without signature accepted:", v1.verify_webhook(forged, None))


if __name__ == "__main__":
    ecb()
    ctr_reuse()
    md5_crack()
    predictable_token()
    webhook()
