#!/usr/bin/env python3
"""Run the eight lab attacks against a copy of the orders service and report VULNERABLE / BLOCKED.

The app is imported from a file and started on 127.0.0.1 on a random port inside this process,
so nothing is exposed to the network. LAB USE ONLY - never point these tests at systems you do not own.

Usage: python3 attack_suite.py ../app/app_vuln.py
"""
from __future__ import annotations

import hashlib
import hmac
import importlib.util
import json
import logging
import sys
import threading
import time
import urllib.error
import urllib.request


def load(path: str):
    spec = importlib.util.spec_from_file_location("labapp", path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def req(base: str, path: str, data: str | None = None, headers: dict | None = None) -> tuple[int, str]:
    r = urllib.request.Request(base + path, data=data.encode() if data is not None else None, headers=headers or {})  # noqa: S310
    try:
        with urllib.request.urlopen(r, timeout=10) as resp:   # noqa: S310 - localhost lab app only
            return resp.status, resp.read().decode()
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()


def main() -> int:
    app = load(sys.argv[1])
    srv_log = logging.getLogger("orders")          # the fixed app logs details server-side; keep them in a file
    srv_log.addHandler(logging.FileHandler("server-errors.log"))
    srv_log.propagate = False
    srv = app.serve(0)
    base = f"http://127.0.0.1:{srv.server_address[1]}"
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    results = []

    def record(topic: str, name: str, vulnerable: bool, evidence: str) -> None:
        results.append(vulnerable)
        print(f"{'VULNERABLE' if vulnerable else 'BLOCKED   '} {topic:<6} {name:<34} {evidence[:70]}")

    c, b = req(base, "/product?id=0%20UNION%20SELECT%20username,%20pw_hash%20FROM%20users")
    record("2.5.f", "SQL injection", "pbkdf2" in b, f"{c} {b}")
    c, b = req(base, "/download?file=../secret.txt")
    record("2.5.f", "directory traversal", "LAB-SECRET" in b, f"{c} {b.strip()}")
    c, b = req(base, "/qty?n=abc")
    record("2.4.g", "unsafe exception handling", "Traceback" in b or "API_KEY" in b, f"{c} {b.splitlines()[0] if b else ''}"
           + (" ... DB path and API key leaked" if "DB=" in b else ""))
    out: list[int] = []
    ths = [threading.Thread(target=lambda u=u: out.append(req(base, "/redeem", f"code=WELCOME50&user={u}")[0])) for u in ("anna", "omar")]
    for t in ths:
        t.start()
    for t in ths:
        t.join()
    record("2.4.f", "race condition (TOC/TOU coupon)", out.count(200) > 1, f"status codes {sorted(out)}")
    c, b = req(base, "/email", "email=attacker@evil.example.net",
               {"Cookie": "session=anna", "Origin": "https://evil.example.net"})
    record("2.5.f", "forgery (CSRF, foreign Origin)", c == 200, f"{c} {b}")
    c, b = req(base, "/role", "username=anna&role=admin", {"Cookie": "session=anna"})
    record("2.5.f", "privilege escalation", c == 200, f"{c} {b}")
    body = f"user=anna&amount=500&ts={int(time.time())}&nonce=n-1"
    sig = hmac.new(app.WEBHOOK_KEY, body.encode(), hashlib.sha256).hexdigest()
    c1, _ = req(base, "/webhook", body, {"X-Signature": sig})
    c2, b2 = req(base, "/webhook", body, {"X-Signature": sig})
    record("2.5.f", "replay (captured webhook resent)", c2 == 200, f"first={c1} replay={c2} {b2}")
    none_tok = app.b64(json.dumps({"alg": "none"}).encode()) + "." + app.b64(json.dumps({"sub": "admin", "exp": 4102444800, "aud": "orders"}).encode()) + "."
    c, b = req(base, "/me", headers={"Authorization": f"Bearer {none_tok}"})
    record("2.4.q", "token alg=none accepted", c == 200, f"{c} {b}")
    expired = app.make_token("anna", int(time.time()) - 86400)
    c, b = req(base, "/me", headers={"Authorization": f"Bearer {expired}"})
    record("2.4.q", "expired token accepted", c == 200, f"{c} {b}")
    srv.shutdown()
    print(f"\n{sum(results)} of {len(results)} attacks succeeded")
    return 0


if __name__ == "__main__":
    sys.exit(main())
