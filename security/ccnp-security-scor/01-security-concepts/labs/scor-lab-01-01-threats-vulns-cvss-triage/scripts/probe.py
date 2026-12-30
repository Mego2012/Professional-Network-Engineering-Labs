#!/usr/bin/env python3
"""Send the lab's exploit test cases to the local lab portal and report VULNERABLE or BLOCKED.

Usage: python3 probe.py [http://127.0.0.1:8081]
Run only against scripts/vuln_app.py on your own machine.
"""
from __future__ import annotations

import base64
import sys
import urllib.error
import urllib.parse
import urllib.request


def fetch(url: str, data: bytes | None = None, headers: dict | None = None) -> tuple[int, str]:
    if not url.startswith(("http://127.0.0.1", "http://localhost")):
        raise SystemExit("refusing: probe only the local lab portal")
    req = urllib.request.Request(url, data=data, headers=headers or {})  # noqa: S310 - localhost only (checked above)
    try:
        with urllib.request.urlopen(req, timeout=5) as resp:  # noqa: S310
            return resp.status, resp.read().decode()
    except urllib.error.HTTPError as exc:
        return exc.code, exc.read().decode()


def main(base: str) -> int:
    q = urllib.parse.quote
    tests = [  # deliberately malicious payloads for the lab portal
        ("A03 SQL injection (tautology)", f"{base}/search?q={q(chr(39) + ' OR 1=1 --')}",  # noqa: S608
         None, None, lambda c, b: "prototype-firewall" in b),
        ("A03 SQL injection (UNION)", f"{base}/search?q={q(chr(39) + ' UNION SELECT name||char(58)||role FROM users --')}",  # noqa: S608
         None, None, lambda c, b: "alice:admin" in b),
        ("A01 path traversal", f"{base}/file?name={q('../config.ini')}",
         None, None, lambda c, b: "password=" in b),
        ("A03 reflected XSS", f"{base}/greet?name={q('<script>alert(1)</script>')}",
         None, None, lambda c, b: "<script>" in b),
        ("A01 CSRF state change", f"{base}/transfer", b"to=attacker&amount=500",
         {"Content-Type": "application/x-www-form-urlencoded"}, lambda c, b: c == 200),
        ("A07 hard-coded credential", f"{base}/admin", None,
         {"Authorization": "Basic " + base64.b64encode(b"admin:admin").decode()}, lambda c, b: c == 200),
    ]
    vulnerable = 0
    for name, url, data, headers, check in tests:
        code, body = fetch(url, data, headers)
        hit = check(code, body)
        vulnerable += hit
        print(f"{'VULNERABLE' if hit else 'BLOCKED   '} {code} {name}")
    print(f"{vulnerable}/{len(tests)} test(s) succeeded against the app")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "http://127.0.0.1:8081"))
