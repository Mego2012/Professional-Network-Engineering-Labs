#!/usr/bin/env python3
"""Security+ lab 01-07: why key length matters - brute-force time and comparable strengths.

Prints the time to try half of all keys at a given guess rate, and the commonly cited comparable
strengths of symmetric, RSA/DH and ECC key sizes (NIST SP 800-57 Part 1 Rev. 5, Table 2).
"""
from __future__ import annotations

import sys

YEAR = 365.25 * 24 * 3600
COMPARABLE = [  # security bits, symmetric, RSA/DH modulus, ECC key size  (NIST SP 800-57 Pt1 R5 Table 2)
    (80, "2TDEA (retired)", 1024, "160-223"),
    (112, "3TDEA (deprecated)", 2048, "224-255"),
    (128, "AES-128", 3072, "256-383"),
    (192, "AES-192", 7680, "384-511"),
    (256, "AES-256", 15360, "512+"),
]


def human(seconds: float) -> str:
    if seconds < 1:
        return f"{seconds * 1e3:.1f} ms"
    if seconds < 3600:
        return f"{seconds:.0f} s"
    if seconds < YEAR:
        return f"{seconds / 86400:.1f} days"
    return f"{seconds / YEAR:.2e} years"


def main(argv: list[str]) -> int:
    rate = float(argv[0]) if argv else 1e12          # guesses per second (a large GPU cluster ~1e12)
    print(f"Average brute-force time at {rate:.0e} guesses/s (half the key space):")
    for bits in (40, 56, 64, 80, 112, 128, 256):
        print(f"  {bits:>3}-bit key  {human(2 ** (bits - 1) / rate)}")
    print("\nComparable strengths (security bits / symmetric / RSA-DH modulus / ECC):")
    for row in COMPARABLE:
        print(f"  {row[0]:>3}  {row[1]:<20} RSA {row[2]:>5}  ECC {row[3]}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
