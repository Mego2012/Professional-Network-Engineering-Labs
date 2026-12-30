#!/usr/bin/env python3
"""Post-quantum readiness triage for a cryptographic inventory (CSV).

Rules (lab policy, aligned with the "harvest now, decrypt later" threat model):
  * Asymmetric key exchange / key transport (RSA, DH, ECDH, X25519) is broken by a large quantum computer
    (Shor). If the protected data must stay confidential for >= HORIZON years -> HNDL risk now: P1.
  * Asymmetric signatures (RSA, ECDSA) are also broken, but only forgeries made *after* a quantum computer
    exists matter: plan migration (P2), longest-lived trust anchors first.
  * Symmetric ciphers and hashes are weakened (Grover) but AES-256 / SHA-384 remain adequate; AES-128: P3.
  * Legacy constructions (RSA key transport, no forward secrecy) are flagged regardless of quantum.
Usage: python3 pqc_readiness.py data/crypto-inventory.csv [--horizon 7]
"""
from __future__ import annotations

import argparse
import csv
import re

QV_KEX = re.compile(r"(?i)\b(RSA key transport|ECDH|X25519|curve25519|DH group|P-256|P-384)\b")
QV_SIG = re.compile(r"(?i)\b(RSA-\d+ signatures|ECDSA)\b")


def assess(row: dict[str, str], horizon: int) -> tuple[str, str]:
    alg, kex, life = row["algorithm"], row["key_exchange"], int(row["data_lifetime_years"])
    notes = []
    pri = "P4"
    if QV_KEX.search(kex):
        if life >= horizon:
            pri = "P1"
            notes.append(f"HNDL: quantum-vulnerable key exchange protects data for {life}y >= {horizon}y "
                         "-> hybrid ML-KEM (TLS 1.3 X25519MLKEM768 / IKEv2 RFC 9370) or IKEv2 PPK (RFC 8784)")
        else:
            pri = "P3"
            notes.append("quantum-vulnerable key exchange, short data lifetime -> migrate with vendor support")
    if QV_SIG.search(alg):
        pri = min(pri, "P2")
        notes.append("quantum-vulnerable signatures -> plan ML-DSA/SLH-DSA PKI, trust anchors first")
    if "RSA key transport" in kex or "TLS 1.2" in alg:
        notes.append("no forward secrecy / legacy TLS -> move to TLS 1.3 now")
    if "AES-128" in alg:
        pri = min(pri, "P3")
        notes.append("AES-128 -> prefer AES-256 for long-lived data")
    if not notes:
        notes.append("symmetric 256-bit / no public-key dependency: adequate")
    return pri, "; ".join(notes)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("inventory")
    ap.add_argument("--horizon", type=int, default=7, help="years until a cryptographically relevant quantum computer is assumed")
    a = ap.parse_args()
    with open(a.inventory, newline="", encoding="utf-8") as fh:
        rows = [(*assess(r, a.horizon), r) for r in csv.DictReader(fh)]
    for pri, note, r in sorted(rows, key=lambda x: x[0]):
        print(f"{pri}  {r['system'][:28]:28} {note}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
