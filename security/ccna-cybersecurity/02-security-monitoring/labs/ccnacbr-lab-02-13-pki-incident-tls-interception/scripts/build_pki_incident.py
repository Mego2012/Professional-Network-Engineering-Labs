#!/usr/bin/env python3
"""Build the PKI incident material for lab 02-13 (pip install cryptography).

OUTDIR receives four server identities for the same name, web1.corp.example.com:
  direct      the real server: corporate Root CA -> Issuing CA 1 -> web1 (the known-good key)
  inspect     the approved TLS inspection proxy: Root CA -> "TLS Inspection CA" (subordinate) -> re-signed web1
  rogue       an attacker's MITM: a self-made root whose name is IDENTICAL to the corporate root -> lookalike issuing CA -> web1
  misissued   a certificate from the REAL Issuing CA 1 whose key the attacker holds (stolen CSR approval) - later revoked
plus trust/corp-trust.pem (what managed clients trust), evidence/pc-fin07-trust.pem (a tampered client store), the CRLs of both subordinate CAs and inventory.csv
(known-good SPKI pins and the real Issuing CA 1 key identifier).
Lab keys only - delete them after the lab.     Usage: python3 build_pki_incident.py OUTDIR
"""
from __future__ import annotations

import base64
import datetime as dt
import hashlib
import sys
from pathlib import Path

from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.x509.oid import ExtendedKeyUsageOID, NameOID

NOW = dt.datetime.now(dt.timezone.utc).replace(microsecond=0)
HOST = "web1.corp.example.com"
PEM = serialization.Encoding.PEM


def nm(cn: str) -> x509.Name:
    return x509.Name([x509.NameAttribute(NameOID.COUNTRY_NAME, "AE"), x509.NameAttribute(NameOID.ORGANIZATION_NAME, "Corp Example"),
                      x509.NameAttribute(NameOID.COMMON_NAME, cn)])


def key():
    return ec.generate_private_key(ec.SECP256R1())


def cert(subject, subj_key, issuer, issuer_key, *, ca_pathlen=None, is_ca=False, days=(-30, 365), san=None):
    pub = subj_key.public_key()
    b = (x509.CertificateBuilder().subject_name(subject).issuer_name(issuer.subject if issuer else subject).public_key(pub)
         .serial_number(x509.random_serial_number())
         .not_valid_before(NOW + dt.timedelta(days=days[0])).not_valid_after(NOW + dt.timedelta(days=days[1]))
         .add_extension(x509.BasicConstraints(ca=is_ca, path_length=ca_pathlen if is_ca else None), critical=True)
         .add_extension(x509.SubjectKeyIdentifier.from_public_key(pub), critical=False))
    ik = issuer_key.public_key() if issuer else pub
    b = b.add_extension(x509.AuthorityKeyIdentifier.from_issuer_public_key(ik), critical=False)
    if is_ca:
        b = b.add_extension(x509.KeyUsage(False, False, False, False, False, True, True, False, False), critical=True)
    else:
        b = (b.add_extension(x509.KeyUsage(True, False, False, False, False, False, False, False, False), critical=True)
             .add_extension(x509.ExtendedKeyUsage([ExtendedKeyUsageOID.SERVER_AUTH]), critical=False)
             .add_extension(x509.SubjectAlternativeName([x509.DNSName(s) for s in san or [HOST]]), critical=False))
    return b.sign(issuer_key if issuer else subj_key, hashes.SHA256())


def spki_pin(c: x509.Certificate) -> str:
    der = c.public_key().public_bytes(serialization.Encoding.DER, serialization.PublicFormat.SubjectPublicKeyInfo)
    return base64.b64encode(hashlib.sha256(der).digest()).decode()


def write(d: Path, stem: str, leaf, k, *chain) -> None:
    (d / f"{stem}.key").write_bytes(k.private_bytes(PEM, serialization.PrivateFormat.PKCS8, serialization.NoEncryption()))
    (d / f"{stem}.key").chmod(0o600)
    (d / f"{stem}-chain.pem").write_bytes(b"".join(c.public_bytes(PEM) for c in (leaf, *chain)))
    (d / f"{stem}-cas.pem").write_bytes(b"".join(c.public_bytes(PEM) for c in chain))


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    out = Path(sys.argv[1])
    (out / "trust").mkdir(parents=True, exist_ok=True)
    rk, ik, xk = key(), key(), key()
    root = cert(nm("Corp Example Root CA"), rk, None, None, is_ca=True, ca_pathlen=1, days=(-400, 3650))
    iss = cert(nm("Corp Example Issuing CA 1"), ik, root, rk, is_ca=True, ca_pathlen=0, days=(-300, 1800))
    insp = cert(nm("Corp Example TLS Inspection CA"), xk, root, rk, is_ca=True, ca_pathlen=0, days=(-200, 1800))
    # attacker: same DN as the corporate root and issuing CA, different keys
    ark, aik = key(), key()
    aroot = cert(nm("Corp Example Root CA"), ark, None, None, is_ca=True, ca_pathlen=1, days=(-2, 3650))
    aiss = cert(nm("Corp Example Issuing CA 1"), aik, aroot, ark, is_ca=True, ca_pathlen=0, days=(-2, 1800))

    dk, pk, gk, mk = key(), key(), key(), key()
    direct = cert(nm(HOST), dk, iss, ik, days=(-90, 300))
    proxied = cert(nm(HOST), pk, insp, xk, days=(-1, 30))
    rogue = cert(nm(HOST), gk, aiss, aik, days=(-1, 365))
    mis = cert(nm(HOST), mk, iss, ik, days=(-3, 365), san=[HOST, "login.corp.example.com"])
    write(out, "direct", direct, dk, iss)
    write(out, "inspect", proxied, pk, insp)
    write(out, "rogue", rogue, gk, aiss)
    write(out, "misissued", mis, mk, iss)
    (out / "trust" / "corp-trust.pem").write_bytes(root.public_bytes(PEM))
    # evidence: the extra root found in PC-FIN07's machine store (installed by the attacker's script)
    (out / "evidence").mkdir(exist_ok=True)
    (out / "evidence" / "pc-fin07-trust.pem").write_bytes(root.public_bytes(PEM) + aroot.public_bytes(PEM))
    (out / "trust" / "issuing1.pem").write_bytes(iss.public_bytes(PEM))
    (out / "trust" / "inspection-ca.pem").write_bytes(insp.public_bytes(PEM))
    crl = (x509.CertificateRevocationListBuilder().issuer_name(iss.subject).last_update(NOW).next_update(NOW + dt.timedelta(days=7))
           .add_revoked_certificate(x509.RevokedCertificateBuilder().serial_number(mis.serial_number).revocation_date(NOW)
                                    .add_extension(x509.CRLReason(x509.ReasonFlags.key_compromise), critical=False).build())
           .add_extension(x509.AuthorityKeyIdentifier.from_issuer_public_key(ik.public_key()), critical=False)
           .add_extension(x509.CRLNumber(7), critical=False)
           .sign(ik, hashes.SHA256()))
    (out / "trust" / "issuing1.crl").write_bytes(crl.public_bytes(PEM))
    icrl = (x509.CertificateRevocationListBuilder().issuer_name(insp.subject).last_update(NOW).next_update(NOW + dt.timedelta(days=7))
            .add_extension(x509.AuthorityKeyIdentifier.from_issuer_public_key(xk.public_key()), critical=False)
            .add_extension(x509.CRLNumber(1), critical=False).sign(xk, hashes.SHA256()))
    (out / "trust" / "inspection-ca.crl").write_bytes(icrl.public_bytes(PEM))
    (out / "inventory.csv").write_text(
        "name,role,spki_sha256_pin,issuer_key_id\n"
        f"{HOST},production server key,{spki_pin(direct)},{iss.extensions.get_extension_for_class(x509.SubjectKeyIdentifier).value.digest.hex()}\n"
        f"Corp Example Root CA,trust anchor,{spki_pin(root)},-\n"
        f"Corp Example Issuing CA 1,issuing CA,{spki_pin(iss)},-\n"
        f"Corp Example TLS Inspection CA,approved inspection CA (proxy only),{spki_pin(insp)},-\n")
    print(f"PKI incident material written to {out}")


if __name__ == "__main__":
    main()
