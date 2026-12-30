#!/usr/bin/env python3
"""Lab 04-15: deployment-side check (application control): signature valid AND hash on the allow list.

  deploy_check.py <artifact.tar.gz> --pubkey release.pub --allowlist allowlist.sha256
"""
import argparse
import hashlib
import os
import subprocess
import sys


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("artifact")
    ap.add_argument("--pubkey", required=True)
    ap.add_argument("--allowlist", required=True)
    a = ap.parse_args()
    digest = hashlib.sha256(open(a.artifact, "rb").read()).hexdigest()
    sig = a.artifact + ".sig"
    signed = os.path.exists(sig) and subprocess.run(
        ["openssl", "pkeyutl", "-verify", "-rawin", "-pubin", "-inkey", a.pubkey, "-in", a.artifact, "-sigfile", sig],
        capture_output=True).returncode == 0
    allowed = os.path.exists(a.allowlist) and any(line.split()[0] == digest for line in open(a.allowlist) if line.strip())
    print(f"signature: {'valid' if signed else 'INVALID or missing'}; allow list: {'listed' if allowed else 'NOT listed'}")
    print("DEPLOY" if signed and allowed else "REFUSE")
    sys.exit(0 if signed and allowed else 1)


if __name__ == "__main__":
    main()
