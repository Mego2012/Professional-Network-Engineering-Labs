#!/usr/bin/env python3
"""Lab 04-04: HOTP/TOTP (RFC 4226 / RFC 6238) and backup codes, standard library only.

  totp_tool.py selftest                 verify against the RFC 6238 SHA-1 test vectors
  totp_tool.py new                      create a random base32 secret and an otpauth:// URI for an authenticator app
  totp_tool.py code <base32-secret>     current 6-digit TOTP
  totp_tool.py verify <base32-secret> <code> [--window 1]
  totp_tool.py backup [n]               generate n single-use backup codes and their salted hashes
"""
import base64
import hashlib
import hmac
import secrets
import struct
import sys
import time


def hotp(key: bytes, counter: int, digits: int = 6, algo=hashlib.sha1) -> str:
    mac = hmac.new(key, struct.pack(">Q", counter), algo).digest()
    offset = mac[-1] & 0x0F
    value = struct.unpack(">I", mac[offset:offset + 4])[0] & 0x7FFFFFFF
    return str(value % 10 ** digits).zfill(digits)


def totp(key: bytes, at: float, step: int = 30, digits: int = 6, algo=hashlib.sha1) -> str:
    return hotp(key, int(at // step), digits, algo)


def b32(secret: str) -> bytes:
    secret = secret.upper().replace(" ", "")
    return base64.b32decode(secret + "=" * (-len(secret) % 8))


def selftest():
    key = b"12345678901234567890"  # RFC 6238 Appendix B SHA-1 seed
    vectors = {59: "94287082", 1111111109: "07081804", 1111111111: "14050471",
               1234567890: "89005924", 2000000000: "69279037", 20000000000: "65353130"}
    ok = True
    for t, want in vectors.items():
        got = totp(key, t, digits=8)
        ok &= got == want
        print(f"T={t:<12} expected {want} got {got} {'OK' if got == want else 'FAIL'}")
    return 0 if ok else 1


def main(argv):
    if not argv or argv[0] == "selftest":
        return selftest()
    cmd = argv[0]
    if cmd == "new":
        secret = base64.b32encode(secrets.token_bytes(20)).decode().rstrip("=")
        print("secret:", secret)
        print(f"uri:    otpauth://totp/CORP:jdoe@corp.example.com?secret={secret}&issuer=CORP&period=30&digits=6")
        return 0
    if cmd == "code":
        print(totp(b32(argv[1]), time.time()))
        return 0
    if cmd == "verify":
        window = int(argv[argv.index("--window") + 1]) if "--window" in argv else 1
        key, now = b32(argv[1]), time.time()
        for drift in range(-window, window + 1):
            if hmac.compare_digest(totp(key, now + drift * 30), argv[2]):
                print(f"valid (time step drift {drift:+d})")
                return 0
        print("invalid")
        return 1
    if cmd == "backup":
        n = int(argv[1]) if len(argv) > 1 else 10
        for _ in range(n):
            code = "-".join(secrets.token_hex(2) for _ in range(3))
            salt = secrets.token_hex(8)
            digest = hashlib.pbkdf2_hmac("sha256", code.encode(), bytes.fromhex(salt), 200_000).hex()
            print(f"{code}   store: pbkdf2_sha256$200000${salt}${digest[:24]}...")
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
