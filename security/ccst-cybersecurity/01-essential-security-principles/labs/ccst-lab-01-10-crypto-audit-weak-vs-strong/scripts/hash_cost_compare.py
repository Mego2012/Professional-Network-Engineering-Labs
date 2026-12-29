#!/usr/bin/env python3
"""Why password-storage algorithms matter: measure guesses per second for fast and slow hashes.

Everything is synthetic and local. The script
1. builds a "leaked" table of 6 lab accounts whose passwords come from a small built-in list of weak choices,
2. stores them with five schemes (unsalted MD5, unsalted SHA-256, salted SHA-256, PBKDF2-HMAC-SHA256, scrypt),
3. runs the same dictionary attack against each and reports guesses/second and how many accounts fell,
4. shows that unsalted hashes reveal which users share a password.

    python3 hash_cost_compare.py            # default: about 20-40 s on a laptop
    python3 hash_cost_compare.py --quick    # fewer KDF iterations, for slow VMs
"""
from __future__ import annotations

import argparse
import hashlib
import hmac
import os
import time

# Weak choices people really make (patterns, not anyone's real credentials) - the attacker's wordlist.
WORDLIST = [f"{w}{s}" for w in ("summer", "winter", "welcome", "letmein", "dragon", "monkey", "football",
                                 "company", "admin", "qwerty", "iloveyou", "sunshine")
            for s in ("", "1", "123", "2025", "2026", "!", "2026!", "@1")]
ACCOUNTS = {  # user -> chosen secret (index into WORDLIST, or a long passphrase not in the list)
    "alice": WORDLIST[5],
    "bob": WORDLIST[5],                       # same as alice
    "carol": WORDLIST[60],
    "dave": WORDLIST[90],
    "erin": "correct-horse-battery-staple-lab",   # long passphrase, not in the wordlist
    "frank": WORDLIST[33],
}


def schemes(quick: bool) -> dict:
    iters = 60_000 if quick else 600_000
    n = 2**13 if quick else 2**14
    return {
        "md5 (unsalted)": (lambda pw, salt: hashlib.md5(pw).digest(), False),  # noqa: S324 - demonstrating weakness
        "sha256 (unsalted)": (lambda pw, salt: hashlib.sha256(pw).digest(), False),
        "sha256 + salt": (lambda pw, salt: hashlib.sha256(salt + pw).digest(), True),
        f"pbkdf2-sha256 {iters} it": (lambda pw, salt: hashlib.pbkdf2_hmac("sha256", pw, salt, iters), True),
        f"scrypt n={n} r=8 p=1": (lambda pw, salt: hashlib.scrypt(pw, salt=salt, n=n, r=8, p=1), True),
    }


def attack(fn, salted: bool, table: dict, budget_s: float) -> tuple[int, float, int]:
    """Dictionary attack; returns (accounts cracked, guesses per second, guesses made)."""
    cracked, guesses, start = set(), 0, time.perf_counter()
    for word in WORDLIST:
        if time.perf_counter() - start > budget_s:
            break
        if salted:                       # salt forces one computation per (word, user)
            for user, (salt, digest) in table.items():
                guesses += 1
                if user not in cracked and hmac.compare_digest(fn(word.encode(), salt), digest):
                    cracked.add(user)
        else:                            # unsalted: one computation tests every user at once
            guesses += 1
            h = fn(word.encode(), b"")
            cracked.update(u for u, (_, d) in table.items() if hmac.compare_digest(h, d))
    elapsed = max(time.perf_counter() - start, 1e-9)
    return len(cracked), guesses / elapsed, guesses


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--quick", action="store_true")
    ap.add_argument("--budget", type=float, default=8.0, help="seconds of attack per scheme")
    args = ap.parse_args()
    print(f"wordlist: {len(WORDLIST)} words, accounts: {len(ACCOUNTS)} (one uses a long passphrase)\n")
    print(f"{'scheme':<28} {'guesses/s':>12} {'guesses':>8} {'cracked':>8}")
    for name, (fn, salted) in schemes(args.quick).items():
        table = {}
        for user, secret in ACCOUNTS.items():
            salt = os.urandom(16) if salted else b""
            table[user] = (salt, fn(secret.encode(), salt))
        if not salted:
            dupes = {d for _, d in table.values() if sum(1 for _, x in table.values() if x == d) > 1}
            if dupes:
                shared = [u for u, (_, d) in table.items() if d in dupes]
                print(f"  ! {name}: identical hashes reveal shared password: {', '.join(shared)}")
        n, rate, guesses = attack(fn, salted, table, args.budget)
        print(f"{name:<28} {rate:>12,.0f} {guesses:>8} {n:>5}/{len(ACCOUNTS)}")
    print("\nThe passphrase account is never cracked: it is not in the wordlist. Length beats complexity;")
    print("a slow, salted KDF turns every guess into real work for the attacker.")


if __name__ == "__main__":
    main()
