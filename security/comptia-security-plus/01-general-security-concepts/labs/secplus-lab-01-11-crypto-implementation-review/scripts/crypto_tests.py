#!/usr/bin/env python3
"""Security+ lab 01-11: security regression tests for the portal crypto module.

  crypto_tests.py v1|v2       run the same eight tests against the as-found or the reviewed module

v2 keys come from os.urandom in the test (in production: KMS / secret store / environment).
"""
from __future__ import annotations

import inspect
import os
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "app"))


def run(ver: str) -> int:
    mod = __import__(f"portal_crypto_{ver}")
    src = inspect.getsource(mod)
    key = os.urandom(32)
    is2 = ver == "v2"
    results = []

    def t(name: str, ok: bool) -> None:
        results.append(ok)
        print(f"{'PASS' if ok else 'FAIL'}  {name}")

    h1, h2 = mod.hash_password("same-pw"), mod.hash_password("same-pw")
    t("password hashes are salted (same password -> different hash)", h1 != h2)
    t("password check still works", mod.check_password("same-pw", h1) and not mod.check_password("x", h1))
    t("no hard-coded keys or secrets in source", not re.search(r"(KEY|SECRET)\s*=\s*b[\"']", src))
    if is2:
        a, b = mod.encrypt_field(key, "XX00LAB0000000000000001", "c:1:iban"), mod.encrypt_field(key, "XX00LAB0000000000000001", "c:1:iban")
    else:
        a, b = mod.encrypt_iban("XX00LAB0000000000000001"), mod.encrypt_iban("XX00LAB0000000000000001")
    t("same plaintext encrypts differently (no ECB / fixed nonce)", a != b)
    if is2:
        try:
            mod.decrypt_field(key, a, "c:2:iban")
            moved = True
        except Exception:  # noqa: BLE001 - any failure means the ciphertext was rejected
            moved = False
        t("ciphertext is authenticated and bound to its context", not moved)
        tok = mod.protect_api_token(key, "tok-123", "alice")
    else:
        t("ciphertext is authenticated and bound to its context", False)
        tok = mod.protect_api_token("tok-123").encode()
    t("API token not recoverable without a key", b"tok-123" not in tok and b"dG9rLTEyMw" not in tok)
    t("reset tokens are long and unpredictable", len(mod.reset_token()) >= 32 and "secrets" in src)
    unsigned = mod.verify_webhook(key, b"{}", None) if is2 else mod.verify_webhook(b"{}", None)
    t("unsigned webhooks are rejected", unsigned is False)
    print(f"\n{sum(results)}/{len(results)} passed")
    return 0 if all(results) else 1


if __name__ == "__main__":
    if len(sys.argv) != 2 or sys.argv[1] not in ("v1", "v2"):
        print(__doc__)
        sys.exit(2)
    sys.exit(run(sys.argv[1]))
