#!/usr/bin/env python3
"""Build the certificate cases for lab 02-10 with the 'cryptography' package (pip install cryptography).

OUTDIR receives a lab root CA, an issuing CA, a CRL and ten server certificates, each with private key:
  case01 good            valid chain, SAN web1.corp.example.com
  case02 expired         notAfter in the past
  case03 notyet          notBefore in the future
  case04 wrongname       SAN intranet.corp.example.com only
  case05 selfsigned      signed by its own key
  case06 clientauth      EKU clientAuth only
  case07 weakkey         RSA 1024-bit key
  case08 nochain         valid certificate, but the server is configured without the issuing CA (leaf only)
  case09 revoked         listed in issuing.crl
  case10 cnonly          no subjectAltName, name only in the CN
All names are corp.example.com lab names. The keys are throw-away lab keys; never reuse them.
Usage: python3 make_cert_cases.py OUTDIR
"""
from __future__ import annotations

import datetime as dt
import sys
from pathlib import Path

from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec, rsa
from cryptography.x509.oid import ExtendedKeyUsageOID, NameOID

NOW = dt.datetime.now(dt.timezone.utc).replace(microsecond=0)
HOST = "web1.corp.example.com"


def name(cn: str) -> x509.Name:
    return x509.Name([x509.NameAttribute(NameOID.ORGANIZATION_NAME, "Corp Example Lab"), x509.NameAttribute(NameOID.COMMON_NAME, cn)])


def save(out: Path, stem: str, cert: x509.Certificate, key) -> None:
    (out / f"{stem}.pem").write_bytes(cert.public_bytes(serialization.Encoding.PEM))
    (out / f"{stem}.key").write_bytes(key.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8,
                                                        serialization.NoEncryption()))
    (out / f"{stem}.key").chmod(0o600)


def ca(subject: str, issuer_name: x509.Name | None, issuer_key, key, pathlen: int | None) -> x509.Certificate:
    b = (x509.CertificateBuilder().subject_name(name(subject)).issuer_name(issuer_name or name(subject))
         .public_key(key.public_key()).serial_number(x509.random_serial_number())
         .not_valid_before(NOW - dt.timedelta(days=30)).not_valid_after(NOW + dt.timedelta(days=3650))
         .add_extension(x509.BasicConstraints(ca=True, path_length=pathlen), critical=True)
         .add_extension(x509.KeyUsage(False, False, False, False, False, True, True, False, False), critical=True)
         .add_extension(x509.SubjectKeyIdentifier.from_public_key(key.public_key()), critical=False))
    return b.sign(issuer_key or key, hashes.SHA256())


def leaf(issuer: x509.Certificate, issuer_key, key, *, sans=(HOST,), cn=HOST, nb=-1, na=365, eku=ExtendedKeyUsageOID.SERVER_AUTH,
         serial=None, self_signed=False) -> x509.Certificate:
    b = (x509.CertificateBuilder().subject_name(name(cn)).issuer_name(name(cn) if self_signed else issuer.subject)
         .public_key(key.public_key()).serial_number(serial or x509.random_serial_number())
         .not_valid_before(NOW + dt.timedelta(days=nb)).not_valid_after(NOW + dt.timedelta(days=na))
         .add_extension(x509.BasicConstraints(ca=False, path_length=None), critical=True)
         .add_extension(x509.KeyUsage(True, True, False, False, False, False, False, False, False), critical=True)
         .add_extension(x509.ExtendedKeyUsage([eku]), critical=False))
    if sans:
        b = b.add_extension(x509.SubjectAlternativeName([x509.DNSName(s) for s in sans]), critical=False)
    return b.sign(key if self_signed else issuer_key, hashes.SHA256())


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    root_key = ec.generate_private_key(ec.SECP384R1())
    root = ca("Corp Example Lab Root CA", None, None, root_key, 1)
    iss_key = ec.generate_private_key(ec.SECP256R1())
    iss = ca("Corp Example Lab Issuing CA 1", root.subject, root_key, iss_key, 0)
    save(out, "root", root, root_key)
    save(out, "issuing", iss, iss_key)

    def rsa_key(bits: int = 2048):
        return rsa.generate_private_key(public_exponent=65537, key_size=bits)

    revoked_serial = x509.random_serial_number()
    cases = {
        "case01-good": {},
        "case02-expired": {"nb": -400, "na": -5},
        "case03-notyet": {"nb": 10, "na": 400},
        "case04-wrongname": {"sans": ("intranet.corp.example.com",), "cn": "intranet.corp.example.com"},
        "case05-selfsigned": {"self_signed": True},
        "case06-clientauth": {"eku": ExtendedKeyUsageOID.CLIENT_AUTH},
        "case07-weakkey": {"bits": 1024},
        "case08-nochain": {},
        "case09-revoked": {"serial": revoked_serial},
        "case10-cnonly": {"sans": ()},
    }
    for stem, kw in cases.items():
        key = rsa_key(kw.pop("bits", 2048))
        cert = leaf(iss, iss_key, key, **kw)
        save(out, stem, cert, key)
        chain = cert.public_bytes(serialization.Encoding.PEM)
        if "nochain" not in stem:
            chain += iss.public_bytes(serialization.Encoding.PEM)
        (out / f"{stem}-chain.pem").write_bytes(chain)
    crl = (x509.CertificateRevocationListBuilder().issuer_name(iss.subject).last_update(NOW - dt.timedelta(hours=1))
           .next_update(NOW + dt.timedelta(days=7))
           .add_revoked_certificate(x509.RevokedCertificateBuilder().serial_number(revoked_serial)
                                    .revocation_date(NOW - dt.timedelta(hours=1))
                                    .add_extension(x509.CRLReason(x509.ReasonFlags.key_compromise), critical=False).build())
           .sign(iss_key, hashes.SHA256()))
    (out / "issuing.crl").write_bytes(crl.public_bytes(serialization.Encoding.PEM))
    print(f"wrote root, issuing CA, CRL and {len(cases)} server certificate cases to {out}")


if __name__ == "__main__":
    main()
