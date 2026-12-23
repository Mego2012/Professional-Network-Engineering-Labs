#!/usr/bin/env python3
"""Mock controller API for encor-lab-14-07: token authentication, RBAC, rate limiting, audit log.

It imitates the *pattern* of controller northbound APIs (obtain a token with HTTP Basic, then send it in
X-Auth-Token). It is a teaching tool, not a copy of any product API. Standard library only, Python 3.10+.

Environment (required):
  MOCK_ADMIN_PASS      password of user "netadmin" (role admin)
  MOCK_OBSERVER_PASS   password of user "noc" (role observer)
Optional:
  MOCK_TOKEN_TTL       token lifetime in seconds (default 120)
  MOCK_RATE            requests allowed per token per window (default 10)
  MOCK_WINDOW          rate-limit window in seconds (default 10)
  MOCK_CERT/MOCK_KEY   PEM certificate and key; without them the server refuses to start unless --plain-http
                       is given (only for the clear-text capture exercise, bind to 127.0.0.1)

Endpoints:
  POST   /api/system/v1/auth/token      Basic auth -> {"Token": ...}
  DELETE /api/system/v1/auth/token      revoke the token in X-Auth-Token
  GET    /api/v1/network-device         any valid token
  POST   /api/v1/network-device         admin role only (403 for observer)
"""
from __future__ import annotations

import argparse
import base64
import hashlib
import hmac
import json
import os
import secrets
import ssl
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

TOKEN_TTL = int(os.environ.get("MOCK_TOKEN_TTL", "120"))
RATE = int(os.environ.get("MOCK_RATE", "10"))
WINDOW = int(os.environ.get("MOCK_WINDOW", "10"))

DEVICES = [
    {"id": "dev-001", "hostname": "R1", "managementIpAddress": "10.0.99.1", "role": "BORDER"},
    {"id": "dev-002", "hostname": "SW1", "managementIpAddress": "10.0.99.11", "role": "ACCESS"},
]
LOCK = threading.Lock()
TOKENS: dict[str, dict] = {}        # token -> {"user", "role", "expires", "hits": [timestamps]}


def load_users() -> dict[str, dict]:
    users = {}
    for name, role, var in (("netadmin", "admin", "MOCK_ADMIN_PASS"), ("noc", "observer", "MOCK_OBSERVER_PASS")):
        pw = os.environ.get(var)
        if not pw:
            sys.exit(f"Set {var} before starting the mock controller")
        salt = secrets.token_bytes(16)
        users[name] = {"role": role, "salt": salt, "hash": hashlib.scrypt(pw.encode(), salt=salt, n=2**14, r=8, p=1)}
    return users


USERS: dict[str, dict] = {}


def fingerprint(token: str) -> str:
    """Audit logs never contain the token itself, only a short hash of it."""
    return hashlib.sha256(token.encode()).hexdigest()[:10]


class Handler(BaseHTTPRequestHandler):
    server_version = "MockController/1.0"

    def log_message(self, fmt: str, *args) -> None:  # silence default logging; we write our own audit line
        return

    def audit(self, status: int, user: str, note: str = "") -> None:
        print(f"{time.strftime('%Y-%m-%dT%H:%M:%S')} client={self.client_address[0]} user={user} "
              f"{self.command} {self.path} -> {status} {note}", flush=True)

    def reply(self, status: int, body: dict, user: str = "-", note: str = "", headers: dict | None = None) -> None:
        data = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        for k, v in (headers or {}).items():
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(data)
        self.audit(status, user, note)

    # ----------------------------------------------------------------- auth helpers
    def basic_user(self) -> str | None:
        hdr = self.headers.get("Authorization", "")
        if not hdr.startswith("Basic "):
            return None
        try:
            name, _, pw = base64.b64decode(hdr[6:]).decode().partition(":")
        except (ValueError, UnicodeDecodeError):
            return None
        rec = USERS.get(name)
        if rec is None:
            return None
        calc = hashlib.scrypt(pw.encode(), salt=rec["salt"], n=2**14, r=8, p=1)
        return name if hmac.compare_digest(calc, rec["hash"]) else None

    def token_session(self) -> tuple[str | None, dict | None, int, str]:
        token = self.headers.get("X-Auth-Token", "")
        with LOCK:
            sess = TOKENS.get(token)
            if not token or sess is None:
                return None, None, 401, "missing or unknown token"
            now = time.time()
            if now > sess["expires"]:
                del TOKENS[token]
                return None, None, 401, "token expired"
            sess["hits"] = [t for t in sess["hits"] if now - t < WINDOW]
            if len(sess["hits"]) >= RATE:
                retry = int(WINDOW - (now - sess["hits"][0])) + 1
                return token, sess, 429, str(retry)
            sess["hits"].append(now)
            return token, sess, 200, ""

    # ----------------------------------------------------------------- verbs
    def do_POST(self) -> None:  # noqa: N802 (http.server naming)
        if self.path == "/api/system/v1/auth/token":
            user = self.basic_user()
            if user is None:
                self.reply(401, {"error": "invalid credentials"}, note="login failed",
                           headers={"WWW-Authenticate": 'Basic realm="mock"'})
                return
            token = secrets.token_urlsafe(32)
            with LOCK:
                TOKENS[token] = {"user": user, "role": USERS[user]["role"], "expires": time.time() + TOKEN_TTL, "hits": []}
            self.reply(200, {"Token": token, "expiresIn": TOKEN_TTL}, user, f"token {fingerprint(token)} issued")
            return
        if self.path == "/api/v1/network-device":
            self.guarded(write=True)
            return
        self.reply(404, {"error": "not found"})

    def do_GET(self) -> None:  # noqa: N802
        if self.path == "/api/v1/network-device":
            self.guarded(write=False)
            return
        self.reply(404, {"error": "not found"})

    def do_DELETE(self) -> None:  # noqa: N802
        if self.path == "/api/system/v1/auth/token":
            token = self.headers.get("X-Auth-Token", "")
            with LOCK:
                sess = TOKENS.pop(token, None)
            if sess is None:
                self.reply(401, {"error": "unknown token"})
            else:
                self.reply(200, {"revoked": True}, sess["user"], f"token {fingerprint(token)} revoked")
            return
        self.reply(404, {"error": "not found"})

    def guarded(self, write: bool) -> None:
        token, sess, status, info = self.token_session()
        if status == 401:
            self.reply(401, {"error": info}, note=info)
            return
        user = sess["user"]
        if status == 429:
            self.reply(429, {"error": "rate limit exceeded"}, user, "throttled", headers={"Retry-After": info})
            return
        if write and sess["role"] != "admin":
            self.reply(403, {"error": "role observer may not modify inventory"}, user, "RBAC deny")
            return
        if write:
            length = int(self.headers.get("Content-Length", "0") or 0)
            try:
                item = json.loads(self.rfile.read(length) or b"{}")
            except json.JSONDecodeError:
                self.reply(400, {"error": "body is not valid JSON"}, user)
                return
            if not isinstance(item, dict) or "hostname" not in item:
                self.reply(400, {"error": "hostname is required"}, user)
                return
            item["id"] = f"dev-{len(DEVICES) + 1:03d}"
            DEVICES.append(item)
            self.reply(201, {"response": item}, user, f"token {fingerprint(token)}")
            return
        self.reply(200, {"response": DEVICES}, user, f"token {fingerprint(token)}")


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--bind", default="0.0.0.0")  # noqa: S104 (lab server, filtered by R1's ACL)
    ap.add_argument("--port", type=int, default=8443)
    ap.add_argument("--plain-http", action="store_true", help="no TLS (capture exercise only)")
    args = ap.parse_args()
    USERS.update(load_users())
    httpd = ThreadingHTTPServer((args.bind, args.port), Handler)
    if not args.plain_http:
        cert, key = os.environ.get("MOCK_CERT"), os.environ.get("MOCK_KEY")
        if not (cert and key):
            sys.exit("Set MOCK_CERT and MOCK_KEY (PEM files) or use --plain-http for the capture exercise")
        ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        ctx.minimum_version = ssl.TLSVersion.TLSv1_2
        ctx.load_cert_chain(cert, key)
        httpd.socket = ctx.wrap_socket(httpd.socket, server_side=True)
    scheme = "http" if args.plain_http else "https"
    print(f"mock controller on {scheme}://{args.bind}:{args.port} ttl={TOKEN_TTL}s rate={RATE}/{WINDOW}s", flush=True)
    try:
        httpd.serve_forever()
    except KeyboardInterrupt:
        pass
    return 0


if __name__ == "__main__":
    sys.exit(main())
