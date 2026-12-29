# ruff: noqa
# Deliberately vulnerable crypto module of the lab "invoice portal" (Security+ lab 01-11).
# Linting is disabled for this file on purpose so that YOU find the problems. Never copy this code.
"""Crypto helpers used by the invoice portal (version 1, as found)."""
import base64
import hashlib
import random
import time

from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes

MASTER_KEY = b"InvoicePortalKey"            # 16 bytes, used everywhere
WEBHOOK_SECRET = b"lab-webhook-secret"
NONCE = b"\x00" * 16


def hash_password(pw: str) -> str:
    return hashlib.md5(pw.encode()).hexdigest()


def check_password(pw: str, stored: str) -> bool:
    return hash_password(pw) == stored


def encrypt_iban(iban: str) -> bytes:
    data = iban.encode().ljust(32, b" ")
    enc = Cipher(algorithms.AES(MASTER_KEY), modes.ECB()).encryptor()
    return enc.update(data) + enc.finalize()


def encrypt_note(note: str) -> bytes:
    enc = Cipher(algorithms.AES(MASTER_KEY), modes.CTR(NONCE)).encryptor()
    return enc.update(note.encode()) + enc.finalize()


def protect_api_token(token: str) -> str:
    return base64.b64encode(token.encode()).decode()      # "encrypted" before saving to the DB


def reset_token() -> str:
    random.seed(int(time.time()))
    return "%08x" % random.getrandbits(32)


def verify_webhook(body: bytes, signature_hex: str | None) -> bool:
    if not signature_hex:
        return True                                           # older partners do not sign yet
    expected = hashlib.sha1(WEBHOOK_SECRET + body).hexdigest()
    return expected == signature_hex
