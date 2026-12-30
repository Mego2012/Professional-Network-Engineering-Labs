#!/usr/bin/env python3
"""Toy identity provider for Security+ lab 03-08: issues short-lived signed tokens after authentication.

  ZT_SIGNING_KEY=... idp.py issue <user> [--mfa] [--age-minutes N]

The token is base64url(JSON claims) + "." + base64url(HMAC-SHA256). The signing key comes from the environment
(never hard-coded). Real deployments use OIDC/SAML with asymmetric signatures (RS256/ES256) and a JWKS endpoint.
"""
from __future__ import annotations

import base64
import hashlib
import hmac
import json
import os
import sys
import time


def b64(b: bytes) -> str:
    return base64.urlsafe_b64encode(b).rstrip(b"=").decode()


def sign(claims: dict, key: bytes) -> str:
    body = b64(json.dumps(claims, separators=(",", ":")).encode())
    mac = hmac.new(key, body.encode(), hashlib.sha256).digest()
    return f"{body}.{b64(mac)}"


def verify(token: str, key: bytes) -> dict | None:
    try:
        body, mac = token.split(".")
        good = b64(hmac.new(key, body.encode(), hashlib.sha256).digest())
        if not hmac.compare_digest(good, mac):
            return None
        return json.loads(base64.urlsafe_b64decode(body + "=" * (-len(body) % 4)))
    except (ValueError, json.JSONDecodeError):
        return None


def main(argv: list[str]) -> int:
    if len(argv) < 2 or argv[0] != "issue":
        print(__doc__)
        return 2
    key = os.environ.get("ZT_SIGNING_KEY", "").encode()
    if len(key) < 32:
        print("set ZT_SIGNING_KEY (>= 32 characters), e.g. export ZT_SIGNING_KEY=$(openssl rand -hex 32)", file=sys.stderr)
        return 1
    age = int(argv[argv.index("--age-minutes") + 1]) if "--age-minutes" in argv else 0
    claims = {"sub": argv[1], "mfa": "--mfa" in argv, "iat": int(time.time()) - age * 60}
    print(sign(claims, key))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
