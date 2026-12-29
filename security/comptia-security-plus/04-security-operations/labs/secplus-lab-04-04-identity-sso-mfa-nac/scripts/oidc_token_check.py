#!/usr/bin/env python3
"""Lab 04-04: validate an OpenID Connect ID token the way a relying party (application) must.

  oidc_token_check.py --demo
      Creates a local RSA key, issues tokens like an IdP would, and shows which ones a correct relying party
      accepts or rejects (good token, wrong audience, expired, wrong issuer, unsigned 'alg: none').
  oidc_token_check.py --token <jwt> --jwks-file jwks.json --issuer http://10.0.110.30:8080/realms/corp --audience shop
      Validates a real token from Keycloak with a downloaded JWKS (curl <issuer>/protocol/openid-connect/certs).
Requires PyJWT and cryptography (pip install pyjwt cryptography).
"""
import argparse
import base64
import json
import time

import jwt
from cryptography.hazmat.primitives.asymmetric import rsa

ISSUER = "http://10.0.110.30:8080/realms/corp"
AUDIENCE = "shop"


def validate(token, key, issuer, audience):
    try:
        claims = jwt.decode(token, key=key, algorithms=["RS256"], audience=audience, issuer=issuer,
                            options={"require": ["exp", "iat", "iss", "aud", "sub"]})
        return f"ACCEPT sub={claims['sub']} acr={claims.get('acr')} amr={claims.get('amr')}"
    except jwt.PyJWTError as exc:
        return f"REJECT {type(exc).__name__}: {exc}"


def demo():
    private = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    public = private.public_key()
    now = int(time.time())
    base = {"iss": ISSUER, "aud": AUDIENCE, "sub": "8f0c-jdoe", "iat": now, "exp": now + 300,
            "preferred_username": "jdoe", "acr": "mfa", "amr": ["pwd", "otp"]}
    cases = {
        "valid token": base,
        "token for another app": {**base, "aud": "payroll"},
        "expired token": {**base, "iat": now - 3600, "exp": now - 3000},
        "token from another issuer": {**base, "iss": "http://203.0.113.50/realms/evil"},
    }
    for name, claims in cases.items():
        token = jwt.encode(claims, private, algorithm="RS256", headers={"kid": "lab-key-1"})
        print(f"{name:28} -> {validate(token, public, ISSUER, AUDIENCE)}")
    # Forged unsigned token ("alg": "none") — must never be accepted
    def b64(d):
        return base64.urlsafe_b64encode(json.dumps(d).encode()).rstrip(b"=").decode()
    forged = f"{b64({'alg': 'none', 'typ': 'JWT'})}.{b64({**base, 'sub': 'admin'})}."
    print(f"{'unsigned alg=none forgery':28} -> {validate(forged, public, ISSUER, AUDIENCE)}")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--demo", action="store_true")
    ap.add_argument("--token")
    ap.add_argument("--jwks-file")
    ap.add_argument("--issuer", default=ISSUER)
    ap.add_argument("--audience", default=AUDIENCE)
    args = ap.parse_args()
    if args.demo or not args.token:
        return demo()
    with open(args.jwks_file, encoding="utf-8") as fh:
        jwks = jwt.PyJWKSet.from_dict(json.load(fh))
    kid = jwt.get_unverified_header(args.token)["kid"]
    key = next(k.key for k in jwks.keys if k.key_id == kid)
    print(validate(args.token, key, args.issuer, args.audience))


if __name__ == "__main__":
    main()
