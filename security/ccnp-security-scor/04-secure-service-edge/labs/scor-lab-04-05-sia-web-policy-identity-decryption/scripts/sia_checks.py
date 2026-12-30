#!/usr/bin/env python3
"""Run the SIA test matrix through the SWG and score it (measurable success criteria for lab 04-05).

Passwords are read with getpass (never stored). Run from CL1:
  python3 sia_checks.py --proxy http://10.0.10.3:3128 --ca /usr/local/share/ca-certificates/lab-swg.crt
"""
from __future__ import annotations

import argparse
import getpass
import sys

import requests

# (user, url, expected) - expected is "allow" or "block"
MATRIX = [
    ("alice", "https://www.example.com/", "allow"),
    ("alice", "https://gambling.example.org/", "block"),
    ("alice", "https://phish.example.org/login", "block"),
    ("alice", "https://chat.ai.example.net/", "block"),
    ("ivan", "https://chat.ai.example.net/", "allow"),
    ("alice", "https://www.example.com/tools/setup.exe", "block"),
    ("ivan", "https://www.example.com/tools/setup.exe", "allow"),
    ("alice", "https://bank.example.com/", "allow"),
]


def classify(resp: requests.Response | None, err: Exception | None) -> str:
    if err is not None:
        # a CONNECT refused by the proxy surfaces as a ProxyError: that is a block
        return "block" if isinstance(err, requests.exceptions.ProxyError) else f"error:{type(err).__name__}"
    assert resp is not None
    return "block" if resp.status_code in (403, 407) else "allow"


def run(proxy: str, ca: str, passwords: dict[str, str]) -> int:
    failures = 0
    for user, url, expected in MATRIX:
        p = proxy.replace("://", f"://{user}:{passwords[user]}@", 1)
        resp, err = None, None
        try:
            resp = requests.get(url, proxies={"http": p, "https": p}, verify=ca, timeout=10, allow_redirects=False)
        except requests.RequestException as exc:
            err = exc
        got = classify(resp, err)
        ok = got == expected
        failures += not ok
        print(f"{'PASS' if ok else 'FAIL'}  {user:<6} {url:<45} expected={expected:<5} got={got}")
    print(f"\n{len(MATRIX) - failures}/{len(MATRIX)} checks passed")
    return 1 if failures else 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--proxy", default="http://10.0.10.3:3128")
    ap.add_argument("--ca", required=True, help="SWG root CA file (decryption)")
    a = ap.parse_args()
    users = sorted({u for u, _, _ in MATRIX})
    passwords = {u: getpass.getpass(f"password for {u}: ") for u in users}
    return run(a.proxy, a.ca, passwords)


if __name__ == "__main__":
    sys.exit(main())
