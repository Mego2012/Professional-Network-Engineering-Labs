#!/usr/bin/env python3
"""Build the as-found (faulty) PKI estate for Security+ lab 01-10.

  build_faulty_pki.py <out-dir>              build the estate
  build_faulty_pki.py --renew-crl <out-dir>  re-sign issuing.crl with the issuing CA key (keeps revoked entries)
  build_faulty_pki.py --reissue <out-dir> <host>...  new P-256 key + 397-day certificate with the right SAN and chain

Creates a root CA, an issuing CA, a misconfigured second "CA", nine server certificate bundles as deployed on
the web farm (leaf + chain file + key), and the published CRL. Several deliberate faults are planted; the
answer key is in the lab README. Lab-only keys, written unencrypted. Requires the 'cryptography' package.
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
DAY = dt.timedelta(days=1)


def name(cn: str) -> x509.Name:
    return x509.Name([x509.NameAttribute(NameOID.ORGANIZATION_NAME, "Corp Example Lab"),
                      x509.NameAttribute(NameOID.COMMON_NAME, cn)])


def key(kind: str = "ec"):
    if kind == "rsa1024":
        return rsa.generate_private_key(public_exponent=65537, key_size=1024)  # noqa: S505 - planted weak key (fault)
    if kind == "rsa3072":
        return rsa.generate_private_key(public_exponent=65537, key_size=3072)
    return ec.generate_private_key(ec.SECP256R1())


def cert(subject, pub, issuer_name, issuer_key, *, ca=False, pathlen=None, sans=None, start=None, days=397,
         algo=None, eku=True, serial=None, issuer_ski=None):
    b = (x509.CertificateBuilder().subject_name(subject).issuer_name(issuer_name).public_key(pub)
         .serial_number(serial or x509.random_serial_number())
         .not_valid_before(start or NOW - DAY).not_valid_after((start or NOW - DAY) + dt.timedelta(days=days))
         .add_extension(x509.BasicConstraints(ca=ca, path_length=pathlen), critical=True)
         .add_extension(x509.SubjectKeyIdentifier.from_public_key(pub), critical=False))
    if issuer_ski is not None:
        b = b.add_extension(x509.AuthorityKeyIdentifier.from_issuer_public_key(issuer_ski), critical=False)
    if ca:
        b = b.add_extension(x509.KeyUsage(True, False, False, False, False, True, True, False, False), critical=True)
    else:
        b = b.add_extension(x509.KeyUsage(True, True, False, False, False, False, False, False, False), critical=True)
        if eku:
            b = b.add_extension(x509.ExtendedKeyUsage([ExtendedKeyUsageOID.SERVER_AUTH]), critical=False)
        b = b.add_extension(x509.CRLDistributionPoints([x509.DistributionPoint(
            [x509.UniformResourceIdentifier("http://pki.corp.example.com/issuing.crl")], None, None, None)]), False)
    if sans:
        b = b.add_extension(x509.SubjectAlternativeName([x509.DNSName(s) for s in sans]), critical=False)
    return b.sign(issuer_key, algo or hashes.SHA256())


def pem(obj) -> bytes:
    if isinstance(obj, x509.Certificate):
        return obj.public_bytes(serialization.Encoding.PEM)
    return obj.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8,
                             serialization.NoEncryption())


def renew_crl(out: Path) -> int:
    from cryptography.hazmat.primitives.serialization import load_pem_private_key
    ik = load_pem_private_key((out / "private" / "issuing.key").read_bytes(), None)
    old = x509.load_pem_x509_crl((out / "issuing.crl").read_bytes())
    b = (x509.CertificateRevocationListBuilder().issuer_name(old.issuer)
         .last_update(NOW).next_update(NOW + 7 * DAY))
    for r in old:
        b = b.add_revoked_certificate(r)
    (out / "issuing.crl").write_bytes(b.sign(ik, hashes.SHA256()).public_bytes(serialization.Encoding.PEM))
    print(f"issuing.crl renewed: {len(list(old))} revoked entr(y/ies), next update {NOW + 7 * DAY:%Y-%m-%d}")
    return 0


def reissue(out: Path, hosts: list[str]) -> int:
    from cryptography.hazmat.primitives.serialization import load_pem_private_key
    ik = load_pem_private_key((out / "private" / "issuing.key").read_bytes(), None)
    issuing = x509.load_pem_x509_certificate((out / "issuing.crt").read_bytes())
    for host in hosts:
        fqdn = f"{host}.corp.example.com"
        k = key()
        c = cert(name(fqdn), k.public_key(), issuing.subject, ik, sans=[fqdn], start=NOW, days=397,
                 issuer_ski=ik.public_key())
        d = out / "sites" / host
        d.mkdir(parents=True, exist_ok=True)
        (d / "server.crt").write_bytes(pem(c))
        (d / "chain.crt").write_bytes(pem(issuing))
        (d / "server.key").write_bytes(pem(k))
        print(f"reissued {fqdn} serial {c.serial_number:x}, valid to {c.not_valid_after_utc:%Y-%m-%d}")
    return 0


def main(argv: list[str]) -> int:
    if len(argv) >= 3 and argv[0] == "--reissue":
        return reissue(Path(argv[1]), argv[2:])
    if len(argv) == 2 and argv[0] == "--renew-crl":
        return renew_crl(Path(argv[1]))
    if len(argv) != 1:
        print(__doc__)
        return 2
    out = Path(argv[0])
    (out / "sites").mkdir(parents=True, exist_ok=True)
    rk = key("rsa3072")
    root = cert(name("Corp Example Root CA R1"), rk.public_key(), name("Corp Example Root CA R1"), rk, ca=True,
                days=7300, start=NOW - 400 * DAY, issuer_ski=rk.public_key())
    ik = key()
    issuing = cert(name("Corp Example Issuing CA 1"), ik.public_key(), root.subject, rk, ca=True, pathlen=0,
                   days=1825, start=NOW - 400 * DAY, issuer_ski=rk.public_key())
    bk = key()   # a "CA" someone made from a server profile: CA:FALSE
    badca = cert(name("Corp Example Dev CA"), bk.public_key(), root.subject, rk, ca=False, days=1825,
                 start=NOW - 100 * DAY, eku=False, issuer_ski=rk.public_key())
    (out / "private").mkdir(exist_ok=True)
    (out / "private" / "issuing.key").write_bytes(pem(ik))
    (out / "root.crt").write_bytes(pem(root))
    (out / "issuing.crt").write_bytes(pem(issuing))
    (out / "devca.crt").write_bytes(pem(badca))
    chain = pem(issuing)
    revoked_serial = 0x5A17
    sites = {
        # host: (key kind, SANs, issuer, issuer key, start, days, algo, chain-file content, key-mismatch, serial)
        "www":     ("ec", ["www.corp.example.com"], issuing, ik, None, 397, None, chain, False, None),
        "shop":    ("ec", ["shop.corp.example.com"], issuing, ik, NOW - 420 * DAY, 397, None, chain, False, None),
        "mail":    ("ec", [], issuing, ik, None, 397, None, chain, False, None),
        "vpn":     ("ec", ["vpn.corp.example.com"], issuing, ik, None, 397, None, b"", False, None),
        "legacy":  ("rsa1024", ["legacy.corp.example.com"], issuing, ik, None, 397, None, chain, False, None),
        "api":     ("ec", ["*.corp.example.com"], issuing, ik, None, 397, None, chain, False, None),
        "dev":     ("ec", ["dev.corp.example.com"], badca, bk, None, 397, None, pem(badca), False, None),
        "portal":  ("ec", ["portal.corp.example.com"], issuing, ik, None, 397, None, chain, True, None),
        "hr":      ("ec", ["hr.corp.example.com"], issuing, ik, None, 397, None, chain, False, revoked_serial),
        "intranet": ("ec", ["intranet.corp.example.com"], issuing, ik, None, 825, None, chain, False, None),
    }
    for host, (kk, sans, iss, isk, start, days, algo, ch, mismatch, serial) in sites.items():
        k = key(kk)
        subj = name(sans[0] if sans else f"{host}.corp.example.com")
        c = cert(subj, k.public_key(), iss.subject, isk, sans=sans, start=start, days=days, algo=algo, serial=serial,
                 issuer_ski=isk.public_key())
        d = out / "sites" / host
        d.mkdir(exist_ok=True)
        (d / "server.crt").write_bytes(pem(c))
        (d / "chain.crt").write_bytes(ch)
        (d / "server.key").write_bytes(pem(key() if mismatch else k))
    crl = (x509.CertificateRevocationListBuilder().issuer_name(issuing.subject)
           .last_update(NOW - 10 * DAY).next_update(NOW - 3 * DAY)
           .add_revoked_certificate(x509.RevokedCertificateBuilder().serial_number(revoked_serial)
                                    .revocation_date(NOW - 10 * DAY).build())
           .sign(ik, hashes.SHA256()))
    (out / "issuing.crl").write_bytes(crl.public_bytes(serialization.Encoding.PEM))
    print(f"built {len(sites)} site bundles, root, issuing CA, dev CA and CRL in {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
