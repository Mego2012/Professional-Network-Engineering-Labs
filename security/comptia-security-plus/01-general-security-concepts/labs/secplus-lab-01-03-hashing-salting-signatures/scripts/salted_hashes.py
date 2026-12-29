#!/usr/bin/env python3
"""Security+ lab 01-03: why passwords are salted and stretched.

  python3 salted_hashes.py demo                 unsalted vs salted hashes of the same passwords
  python3 salted_hashes.py crack <wordlist>     dictionary attack against the unsalted and salted tables
  python3 salted_hashes.py hash                 hash a password typed at a getpass prompt (PBKDF2-SHA256)

All passwords are synthetic lab values. Standard library only.
"""
from __future__ import annotations

import getpass
import hashlib
import hmac
import os
import sys
import time

USERS = {"alice": "Summer2026!", "bob": "letmein", "carol": "letmein", "dave": "Tr0ub4dor&3"}
ITERATIONS = 600_000          # PBKDF2-SHA256 work factor (OWASP guidance at time of writing)


def unsalted(pw: str) -> str:
    return hashlib.sha256(pw.encode()).hexdigest()


def salted(pw: str, salt: bytes, iterations: int = ITERATIONS) -> str:
    return hashlib.pbkdf2_hmac("sha256", pw.encode(), salt, iterations).hex()


def build_tables(iterations: int = ITERATIONS):
    plain = {u: unsalted(p) for u, p in USERS.items()}
    salts = {u: hashlib.sha256(b"fixed-demo-salt-" + u.encode()).digest()[:16] for u in USERS}  # deterministic for the demo
    strong = {u: (salts[u], salted(p, salts[u], iterations)) for u, p in USERS.items()}
    return plain, strong


def demo() -> int:
    plain, strong = build_tables()
    print("Unsalted SHA-256 (identical passwords -> identical hashes):")
    for u, h in plain.items():
        print(f"  {u:<6} {h[:32]}...")
    print(f"\nPBKDF2-SHA256, 16-byte salt, {ITERATIONS} iterations:")
    for u, (s, h) in strong.items():
        print(f"  {u:<6} salt={s.hex()[:12]}... hash={h[:32]}...")
    t = time.perf_counter()
    for _ in range(100_000):
        unsalted("guess")
    fast = (time.perf_counter() - t) / 100_000
    t = time.perf_counter()
    salted("guess", b"0" * 16)
    slow = time.perf_counter() - t
    print(f"\nCost per guess: SHA-256 {fast * 1e6:.2f} us, PBKDF2 {slow * 1e3:.0f} ms -> {slow / fast:,.0f}x slower")
    return 0


def crack(wordlist: str) -> int:
    words = [w.strip() for w in open(wordlist, encoding="utf-8") if w.strip()]
    plain, strong = build_tables(iterations=10_000)   # reduced work factor so the lab finishes quickly
    rainbow = {unsalted(w): w for w in words}          # ONE precomputed table cracks every unsalted hash
    print(f"Precomputed table: {len(rainbow)} hashes")
    for u, h in plain.items():
        print(f"  unsalted {u:<6} -> {rainbow.get(h, 'not found')}")
    t = time.perf_counter()
    computed = 0
    for u, (s, h) in strong.items():                  # salted: one full dictionary pass PER USER
        hit = "not found"
        for w in words:
            computed += 1
            if hmac.compare_digest(salted(w, s, 10_000), h):
                hit = w
                break
        print(f"  salted   {u:<6} -> {hit}")
    print(f"Salted attack computed {computed} PBKDF2 hashes in {time.perf_counter() - t:.2f} s "
          "(at 10,000 iterations; production uses 600,000)")
    return 0


def interactive() -> int:
    pw = getpass.getpass("Password to hash (not echoed): ")
    salt = os.urandom(16)
    print(f"pbkdf2_sha256${ITERATIONS}${salt.hex()}${salted(pw, salt)}")
    return 0


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "demo":
        sys.exit(demo())
    if cmd == "crack" and len(sys.argv) > 2:
        sys.exit(crack(sys.argv[2]))
    if cmd == "hash":
        sys.exit(interactive())
    print(__doc__)
    sys.exit(2)
