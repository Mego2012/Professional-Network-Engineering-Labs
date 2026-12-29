"""Crypto helpers used by the invoice portal (version 2, reviewed). Security+ lab 01-11 reference fix.

Keys are supplied by the caller (from a KMS/secret store or environment), never stored in source code.
"""
from __future__ import annotations

import hashlib
import hmac
import os
import secrets

from cryptography.hazmat.primitives.ciphers.aead import AESGCM

PBKDF2_ITERATIONS = 600_000


def hash_password(pw: str) -> str:
    salt = os.urandom(16)
    dk = hashlib.pbkdf2_hmac("sha256", pw.encode(), salt, PBKDF2_ITERATIONS)
    return f"pbkdf2_sha256${PBKDF2_ITERATIONS}${salt.hex()}${dk.hex()}"


def check_password(pw: str, stored: str) -> bool:
    _, iters, salt, dk = stored.split("$")
    cand = hashlib.pbkdf2_hmac("sha256", pw.encode(), bytes.fromhex(salt), int(iters))
    return hmac.compare_digest(cand.hex(), dk)


def encrypt_field(key: bytes, value: str, context: str) -> bytes:
    """AES-256-GCM with a fresh 96-bit nonce per message; context (e.g. 'customer:42:iban') is authenticated."""
    nonce = os.urandom(12)
    return nonce + AESGCM(key).encrypt(nonce, value.encode(), context.encode())


def decrypt_field(key: bytes, blob: bytes, context: str) -> str:
    return AESGCM(key).decrypt(blob[:12], blob[12:], context.encode()).decode()


def protect_api_token(key: bytes, token: str, owner: str) -> bytes:
    return encrypt_field(key, token, f"api-token:{owner}")


def reset_token() -> str:
    return secrets.token_urlsafe(32)          # 256 bits from the OS CSPRNG


def verify_webhook(secret: bytes, body: bytes, signature_hex: str | None) -> bool:
    if not signature_hex:
        return False                          # unsigned requests are rejected (no fail-open)
    expected = hmac.new(secret, body, hashlib.sha256).hexdigest()
    return hmac.compare_digest(expected, signature_hex)
