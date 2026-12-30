#!/usr/bin/env python3
"""Zero Trust enforcement lab components (Security+ lab 03-13). Lab use only.

  ztlab.py token <user> <device>                      print a signed token (key from ZT_KEY)
  ztlab.py pep <pep.yaml> <posture.json> <app-url>    policy enforcement point on 0.0.0.0:8443 (HTTP for clarity)
  ztlab.py app <app.yaml>                             application that trusts the identity header from the PEP

The PEP verifies the token signature and age, checks the device in the posture feed, then forwards the request
to the application with X-ZT-User set. The application serves data to the user named in X-ZT-User.
"""
from __future__ import annotations

import base64
import hashlib
import hmac
import json
import os
import sys
import threading
import time
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import yaml

KEY = os.environ.get("ZT_KEY", "").encode()


def b64(b: bytes) -> str:
    return base64.urlsafe_b64encode(b).rstrip(b"=").decode()


def token(user: str, device: str) -> str:
    body = b64(json.dumps({"sub": user, "dev": device, "iat": int(time.time())}).encode())
    return body + "." + b64(hmac.new(KEY, body.encode(), hashlib.sha256).digest())


def check_token(tok: str) -> dict | None:
    try:
        body, mac = tok.split(".")
    except ValueError:
        return None
    if not hmac.compare_digest(mac, b64(hmac.new(KEY, body.encode(), hashlib.sha256).digest())):
        return None
    claims = json.loads(base64.urlsafe_b64decode(body + "=" * (-len(body) % 4)))
    return claims if time.time() - claims["iat"] < 3600 else None


def log(**kw) -> None:
    print(json.dumps({"t": time.strftime("%H:%M:%S"), **kw}), flush=True)


def run_pep(cfg_path: str, posture_path: str, app_url: str) -> None:
    cfg = yaml.safe_load(open(cfg_path, encoding="utf-8"))

    class PEP(BaseHTTPRequestHandler):
        def do_GET(self):  # noqa: N802 - http.server API
            auth = self.headers.get("Authorization", "")
            claims = check_token(auth[7:]) if auth.startswith("Bearer ") else None
            try:
                posture = json.load(open(posture_path, encoding="utf-8"))
                dev_ok = claims is not None and posture.get(claims["dev"], {}).get("compliant", False)
                reason = "ok" if dev_ok else "device not compliant or no valid token"
            except (OSError, json.JSONDecodeError):
                dev_ok = cfg["fail_mode"] == "open" and claims is not None
                reason = f"posture feed unavailable - fail {cfg['fail_mode']}"
            if claims is None:
                dev_ok, reason = False, "no valid token"
            if not dev_ok:
                log(component="pep", decision="DENY", reason=reason, path=self.path)
                self.send_response(403)
                self.end_headers()
                self.wfile.write(f"denied: {reason}\n".encode())
                return
            headers = {"X-ZT-User": claims["sub"]}
            if not cfg["strip_client_identity_headers"] and "X-ZT-User" in self.headers:
                headers["X-ZT-User"] = self.headers["X-ZT-User"]          # passes the client's value through
            req = urllib.request.Request(app_url + self.path, headers=headers)  # noqa: S310 - fixed lab URL
            try:
                body = urllib.request.urlopen(req, timeout=3).read()   # noqa: S310 - fixed lab URL
            except OSError as e:
                log(component="pep", decision="ERROR", reason=f"application unavailable: {e}")
                self.send_response(502)
                self.end_headers()
                self.wfile.write(b"application unavailable\n")
                return
            log(component="pep", decision="ALLOW", user=claims["sub"], forwarded_as=headers["X-ZT-User"], reason=reason)
            self.send_response(200)
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, *a):
            pass

    ThreadingHTTPServer(("0.0.0.0", 8443), PEP).serve_forever()  # noqa: S104 - lab namespace


def run_app(cfg_path: str) -> None:
    cfg = yaml.safe_load(open(cfg_path, encoding="utf-8"))
    records = {"amira": "payslip amira: 4,210.00 (synthetic)", "lena": "payslip lena: 5,030.00 (synthetic)",
               "ceo": "payslip ceo: 19,800.00 (synthetic)"}

    class App(BaseHTTPRequestHandler):
        def do_GET(self):  # noqa: N802 - http.server API
            src = self.client_address[0]
            user = self.headers.get("X-ZT-User")
            trusted = cfg["trust_identity_header_from"] == "any" or src == cfg["trust_identity_header_from"]
            if not user or not trusted:
                log(component="app", decision="DENY", src=src, user=user)
                self.send_response(401)
                self.end_headers()
                self.wfile.write(b"unauthenticated\n")
                return
            log(component="app", decision="SERVE", src=src, user=user)
            self.send_response(200)
            self.end_headers()
            self.wfile.write((records.get(user, "no record") + "\n").encode())

        def log_message(self, *a):
            pass

    for port in cfg["listen_ports"]:
        srv = ThreadingHTTPServer((cfg["bind"], port), App)
        if port == cfg["listen_ports"][-1]:
            srv.serve_forever()
        else:
            threading.Thread(target=srv.serve_forever, daemon=True).start()


def main(argv: list[str]) -> int:
    if len(KEY) < 32:
        print("set ZT_KEY (>= 32 characters)", file=sys.stderr)
        return 1
    if argv[:1] == ["token"] and len(argv) == 3:
        print(token(argv[1], argv[2]))
    elif argv[:1] == ["pep"] and len(argv) == 4:
        run_pep(argv[1], argv[2], argv[3])
    elif argv[:1] == ["app"] and len(argv) == 2:
        run_app(argv[1])
    else:
        print(__doc__)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
