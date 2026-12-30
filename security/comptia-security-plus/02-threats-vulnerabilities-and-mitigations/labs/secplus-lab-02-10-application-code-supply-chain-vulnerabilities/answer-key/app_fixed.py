#!/usr/bin/env python3
"""Reference FIXED version of the lab 02-10 orders service (answer key). LAB USE ONLY - 127.0.0.1.

Each fix is marked FIX. Secrets come from environment variables; lab defaults are generated at start-up.
"""
from __future__ import annotations

import base64
import hashlib
import hmac
import json
import logging
import os
import secrets
import sqlite3
import tempfile
import time
import traceback
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

API_KEY = os.environ.get("LAB_API_KEY") or secrets.token_hex(16)          # FIX: no secret in code
WEBHOOK_KEY = (os.environ.get("LAB_WEBHOOK_KEY") or secrets.token_hex(16)).encode()
TOKEN_KEY = (os.environ.get("LAB_TOKEN_KEY") or secrets.token_hex(16)).encode()
ALLOWED_ORIGINS = {"https://orders.corp.example.com"}
SEEN_NONCES: set[str] = set()
log = logging.getLogger("orders")
WORK = tempfile.mkdtemp(prefix="lab0210-")
FILES = os.path.join(WORK, "public")
DB = os.path.join(WORK, "orders.db")


def init() -> None:
    os.makedirs(FILES, exist_ok=True)
    with open(os.path.join(FILES, "brochure.txt"), "w") as fh:
        fh.write("Public brochure\n")
    with open(os.path.join(WORK, "secret.txt"), "w") as fh:
        fh.write("LAB-SECRET: payroll export location\n")
    con = sqlite3.connect(DB)
    con.executescript("""
        CREATE TABLE IF NOT EXISTS products(id INTEGER PRIMARY KEY, name TEXT, price REAL);
        CREATE TABLE IF NOT EXISTS users(id INTEGER PRIMARY KEY, username TEXT, pw_hash TEXT, role TEXT, email TEXT);
        CREATE TABLE IF NOT EXISTS coupons(code TEXT PRIMARY KEY, used INTEGER);
        CREATE TABLE IF NOT EXISTS credits(username TEXT, amount INTEGER);
        DELETE FROM products; DELETE FROM users; DELETE FROM coupons; DELETE FROM credits;
        INSERT INTO products VALUES (1, 'Router', 199.0), (2, 'Switch', 99.0);
        INSERT INTO users VALUES (1, 'anna', 'pbkdf2$lab$aaaa', 'user', 'anna@corp.example.com'),
                                 (2, 'admin', 'pbkdf2$lab$bbbb', 'admin', 'admin@corp.example.com');
        INSERT INTO coupons VALUES ('WELCOME50', 0);
    """)
    con.commit()
    con.close()


def b64(d: bytes) -> str:
    return base64.urlsafe_b64encode(d).rstrip(b"=").decode()


def unb64(s: str) -> bytes:
    return base64.urlsafe_b64decode(s + "=" * (-len(s) % 4))


def make_token(sub: str, exp: int, alg: str = "HS256") -> str:
    h, p = b64(json.dumps({"alg": alg}).encode()), b64(json.dumps({"sub": sub, "exp": exp, "aud": "orders"}).encode())
    sig = b64(hmac.new(TOKEN_KEY, f"{h}.{p}".encode(), hashlib.sha256).digest()) if alg == "HS256" else ""
    return f"{h}.{p}.{sig}"


def verify_token(tok: str) -> dict | None:
    try:
        h, p, s = tok.split(".")
        if json.loads(unb64(h)).get("alg") != "HS256":       # FIX: algorithm allow list set by the server
            return None
        good = b64(hmac.new(TOKEN_KEY, f"{h}.{p}".encode(), hashlib.sha256).digest())
        if not hmac.compare_digest(good, s):
            return None
        claims = json.loads(unb64(p))
    except (ValueError, KeyError):
        return None
    if claims.get("exp", 0) < time.time() or claims.get("aud") != "orders":   # FIX: expiry and audience
        return None
    return claims


class H(BaseHTTPRequestHandler):
    def log_message(self, *a) -> None:
        pass

    def send(self, code: int, body: str) -> None:
        self.send_response(code)
        self.send_header("Content-Type", "text/plain")
        self.end_headers()
        self.wfile.write(body.encode())

    def user(self) -> str | None:
        c = self.headers.get("Cookie", "")
        return c.split("session=")[1].split(";")[0] if "session=" in c else None

    def do_GET(self) -> None:
        u = urlparse(self.path)
        q = {k: v[0] for k, v in parse_qs(u.query).items()}
        try:
            if u.path == "/product":
                con = sqlite3.connect(DB)
                if not q.get("id", "").isdigit():                                  # FIX: input validation
                    return self.send(400, "invalid id")
                rows = con.execute("SELECT name, price FROM products WHERE id = ?", (int(q["id"]),)).fetchall()  # FIX
                return self.send(200, json.dumps(rows))
            if u.path == "/download":
                path = os.path.realpath(os.path.join(FILES, q["file"]))
                if not path.startswith(os.path.realpath(FILES) + os.sep):          # FIX: stay inside the folder
                    return self.send(403, "forbidden")
                with open(path) as fh:
                    return self.send(200, fh.read())
            if u.path == "/qty":
                return self.send(200, str(int(q["n"]) * 2))
            if u.path == "/me":
                claims = verify_token(self.headers.get("Authorization", "Bearer x.x.x").split()[1])
                return self.send(200 if claims else 401, json.dumps(claims))
            return self.send(404, "not found")
        except Exception:  # noqa: BLE001 - FIX: log details server-side, generic message to the client
            ref = secrets.token_hex(4)
            log.error("request failed ref=%s\n%s", ref, traceback.format_exc())
            return self.send(500, f"Internal error (reference {ref})")

    def do_POST(self) -> None:
        n = int(self.headers.get("Content-Length", 0))
        body = self.rfile.read(n).decode()
        con = sqlite3.connect(DB, timeout=5)
        try:
            self.post(con, urlparse(self.path).path, body, {k: v[0] for k, v in parse_qs(body).items()})
        finally:
            con.commit()
            con.close()

    def post(self, con: sqlite3.Connection, u: str, body: str, f: dict) -> None:
        if u == "/redeem":
            cur = con.execute("UPDATE coupons SET used=1 WHERE code=? AND used=0", (f["code"],))  # FIX: atomic
            won = cur.rowcount == 1
            if won:
                con.execute("INSERT INTO credits VALUES (?, 50)", (f["user"],))
            con.commit()
            time.sleep(0.2)                                             # same delay, no longer a window
            if won:
                con.commit()
                return self.send(200, "redeemed")
            return self.send(409, "already used")
        if u == "/email":
            who = self.user()
            if not who:
                return self.send(401, "login required")
            if self.headers.get("Origin") not in ALLOWED_ORIGINS:       # FIX: Origin check (add a CSRF token too)
                return self.send(403, "cross-site request refused")
            con.execute("UPDATE users SET email=? WHERE username=?", (f["email"], who))
            con.commit()
            return self.send(200, f"email of {who} changed")
        if u == "/role":
            who = self.user()
            row = con.execute("SELECT role FROM users WHERE username=?", (who,)).fetchone()
            if not row or row[0] != "admin":                               # FIX: server-side authorisation
                return self.send(403, "admin role required")
            con.execute("UPDATE users SET role=? WHERE username=?", (f["role"], f["username"]))
            con.commit()
            return self.send(200, f"{who} set role of {f['username']} to {f['role']}")
        if u == "/webhook":
            sig = self.headers.get("X-Signature", "")
            good = hmac.new(WEBHOOK_KEY, body.encode(), hashlib.sha256).hexdigest()
            fresh = abs(time.time() - int(f.get("ts", 0))) <= 300      # FIX: 5-minute window ...
            if hmac.compare_digest(sig, good) and fresh and f.get("nonce") not in SEEN_NONCES:   # ... and one-time nonce
                SEEN_NONCES.add(f["nonce"])
                con.execute("INSERT INTO credits VALUES (?, ?)", (f["user"], int(f["amount"])))
                con.commit()
                return self.send(200, "payment applied")
            return self.send(403, "bad signature")
        return self.send(404, "not found")


def serve(port: int = 8088) -> ThreadingHTTPServer:
    init()
    return ThreadingHTTPServer(("127.0.0.1", port), H)


if __name__ == "__main__":
    print("lab app on http://127.0.0.1:8088 (Ctrl+C to stop)")
    serve().serve_forever()
