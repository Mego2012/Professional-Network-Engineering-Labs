#!/usr/bin/env python3
"""Certificate estate audit for Security+ lab 01-10.

  pki_audit.py <estate-dir>

Expects <estate-dir>/root.crt, issuing.crl and sites/<host>/{server.crt,chain.crt,server.key}. For every site it
checks: chain to the root with `openssl verify` (with and without the CRL), validity dates, lifetime policy
(<= 398 days), SAN present and matching <host>.corp.example.com, wildcard policy, key strength, EKU serverAuth,
certificate/key pair, chain file present. It also checks CRL freshness. Requires OpenSSL 3 and 'cryptography'.
"""
from __future__ import annotations

import datetime as dt
import subprocess
import sys
from pathlib import Path

from cryptography import x509
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import ec, rsa
from cryptography.x509.oid import ExtendedKeyUsageOID

NOW = dt.datetime.now(dt.timezone.utc)
DOMAIN = "corp.example.com"


def verify(root: Path, chain: Path, leaf: Path, crl: Path | None = None) -> str:
    cmd = ["openssl", "verify", "-CAfile", str(root)]
    if chain.stat().st_size:
        cmd += ["-untrusted", str(chain)]
    if crl:
        cmd += ["-crl_check", "-CRLfile", str(crl)]
    r = subprocess.run(cmd + [str(leaf)], capture_output=True, text=True)
    if r.returncode == 0:
        return "OK"
    lines = [x for x in (r.stdout + r.stderr).splitlines() if x.startswith("error ") and " at " in x]
    return lines[0].split("lookup: ")[-1] if lines else "failed"


def spki(obj) -> bytes:
    return obj.public_key().public_bytes(serialization.Encoding.DER, serialization.PublicFormat.SubjectPublicKeyInfo)


def audit_site(est: Path, host: str) -> list[str]:
    d = est / "sites" / host
    c = x509.load_pem_x509_certificate((d / "server.crt").read_bytes())
    k = serialization.load_pem_private_key((d / "server.key").read_bytes(), None)
    f: list[str] = []
    v = verify(est / "root.crt", d / "chain.crt", d / "server.crt")
    if v != "OK":
        f.append(f"chain: {v}")
    elif (vc := verify(est / "root.crt", d / "chain.crt", d / "server.crt", est / "issuing.crl")) != "OK":
        f.append(f"revocation check: {vc}")
    if not (d / "chain.crt").stat().st_size:
        f.append("chain file empty - server will not send the intermediate")
    if c.not_valid_after_utc < NOW:
        f.append(f"expired {c.not_valid_after_utc:%Y-%m-%d}")
    elif (c.not_valid_after_utc - NOW).days < 30:
        f.append(f"expires in {(c.not_valid_after_utc - NOW).days} days")
    life = (c.not_valid_after_utc - c.not_valid_before_utc).days
    if life > 398:
        f.append(f"lifetime {life} days > 398-day policy")
    try:
        sans = c.extensions.get_extension_for_class(x509.SubjectAlternativeName).value.get_values_for_type(x509.DNSName)
    except x509.ExtensionNotFound:
        sans = []
    fqdn = f"{host}.{DOMAIN}"
    if not sans:
        f.append("no SAN - modern clients ignore the CN")
    elif fqdn not in sans:
        wild = [s for s in sans if s.startswith("*.")]
        if wild and fqdn.endswith(wild[0][1:]) and fqdn.count(".") == wild[0].count("."):
            f.append(f"wildcard {wild[0]} used - forbidden for the {DOMAIN} zone by PKI policy")
        else:
            f.append(f"SAN {sans} does not cover {fqdn}")
    pub = c.public_key()
    if isinstance(pub, rsa.RSAPublicKey) and pub.key_size < 2048:
        f.append(f"RSA {pub.key_size}-bit key (< 2048)")
    if isinstance(pub, ec.EllipticCurvePublicKey) and pub.curve.key_size < 256:
        f.append(f"EC {pub.curve.key_size}-bit key")
    try:
        eku = c.extensions.get_extension_for_class(x509.ExtendedKeyUsage).value
        if ExtendedKeyUsageOID.SERVER_AUTH not in eku:
            f.append("EKU lacks serverAuth")
    except x509.ExtensionNotFound:
        f.append("no EKU")
    if spki(c) != spki(k):
        f.append("server.key does not match server.crt")
    return f


def main(argv: list[str]) -> int:
    if len(argv) != 1:
        print(__doc__)
        return 2
    est = Path(argv[0])
    bad = 0
    for host in sorted(p.name for p in (est / "sites").iterdir()):
        f = audit_site(est, host)
        bad += bool(f)
        print(f"{'FAIL' if f else 'PASS'}  {host:<9} " + ("; ".join(f) if f else "ok"))
    crl = x509.load_pem_x509_crl((est / "issuing.crl").read_bytes())
    if crl.next_update_utc and crl.next_update_utc < NOW:
        print(f"FAIL  CRL       issuing.crl expired {crl.next_update_utc:%Y-%m-%d} - fail-closed clients reject ALL certificates")
        bad += 1
    print(f"\n{bad} finding group(s)")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
