#!/usr/bin/env python3
"""Deliberately vulnerable lab web app (binds to 127.0.0.1 only).

Weaknesses in --mode vulnerable (OWASP Top 10 2021 category in brackets):
  /search?q=      SQL injection by string concatenation            [A03 Injection]
  /file?name=     path traversal outside ./public                  [A01 Broken Access Control]
  /greet?name=    reflected XSS, no output encoding                [A03 Injection]
  POST /transfer  state change without anti-CSRF token             [A01 / CSRF]
  /admin          hard-coded credential admin:admin                [A07 Identification and Authentication Failures]
--mode secure fixes each one. NEVER expose this program on a network.
"""
from __future__ import annotations

import argparse
import html
import os
import secrets
import sqlite3
import tempfile
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

PUBLIC = Path(tempfile.mkdtemp(prefix="vulnapp-")) / "public"
PUBLIC.mkdir()
(PUBLIC / "welcome.txt").write_text("Welcome to the lab portal\n", encoding="utf-8")
# a "secret" one level above public/ so traversal has something to find
(PUBLIC.parent / "config.ini").write_text("[db]\npassword=CHANGE_ME_LAB_ONLY\n", encoding="utf-8")

DB = sqlite3.connect(":memory:", check_same_thread=False)
DB.executescript("""
CREATE TABLE products(id INTEGER PRIMARY KEY, name TEXT, public INTEGER);
INSERT INTO products(name, public) VALUES ('router', 1), ('switch', 1), ('prototype-firewall', 0);
CREATE TABLE users(name TEXT, role TEXT);
INSERT INTO users VALUES ('alice', 'admin'), ('bob', 'user');
""")
CSRF_TOKEN = secrets.token_hex(16)
MODE = "vulnerable"


class Handler(BaseHTTPRequestHandler):
    server_version = "LabPortal/1.0"

    def log_message(self, fmt, *args):  # quieter console
        pass

    def reply(self, code: int, body: str, ctype: str = "text/plain") -> None:
        data = body.encode()
        self.send_response(code)
        self.send_header("Content-Type", f"{ctype}; charset=utf-8")
        if MODE == "secure":
            self.send_header("Content-Security-Policy", "default-src 'none'")
            self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        url = urlparse(self.path)
        q = {k: v[0] for k, v in parse_qs(url.query).items()}
        if url.path == "/search":
            term = q.get("q", "")
            if MODE == "vulnerable":
                sql = f"SELECT name FROM products WHERE public = 1 AND name LIKE '%{term}%'"  # noqa: S608 - the planted flaw
                try:
                    rows = DB.execute(sql).fetchall()
                except sqlite3.Error as exc:
                    return self.reply(500, f"database error: {exc}\n")  # error disclosure, too
            else:
                rows = DB.execute("SELECT name FROM products WHERE public = 1 AND name LIKE ?", (f"%{term}%",)).fetchall()
            return self.reply(200, "\n".join(r[0] for r in rows) + "\n")
        if url.path == "/file":
            name = q.get("name", "")
            target = PUBLIC / name
            if MODE == "secure":
                target = target.resolve()
                if PUBLIC.resolve() not in target.parents:
                    return self.reply(403, "forbidden\n")
            try:
                return self.reply(200, target.read_text(encoding="utf-8"))
            except OSError:
                return self.reply(404, "not found\n")
        if url.path == "/greet":
            name = q.get("name", "guest")
            shown = name if MODE == "vulnerable" else html.escape(name)
            return self.reply(200, f"<p>Hello {shown}</p>\n", "text/html")
        if url.path == "/admin":
            auth = self.headers.get("Authorization", "")
            if MODE == "vulnerable" and auth == "Basic YWRtaW46YWRtaW4=":  # admin:admin, hard-coded
                return self.reply(200, "admin console\n")
            return self.reply(401, "unauthorised\n")
        return self.reply(404, "not found\n")

    def do_POST(self):
        if self.path != "/transfer":
            return self.reply(404, "not found\n")
        length = int(self.headers.get("Content-Length", "0"))
        form = {k: v[0] for k, v in parse_qs(self.rfile.read(length).decode()).items()}
        if MODE == "secure" and form.get("csrf") != CSRF_TOKEN:
            return self.reply(403, "missing or wrong CSRF token\n")
        return self.reply(200, f"transferred {form.get('amount', '0')} to {form.get('to', '?')}\n")


def main() -> None:
    global MODE
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--mode", choices=["vulnerable", "secure"], default="vulnerable")
    ap.add_argument("--port", type=int, default=int(os.environ.get("LAB_PORT", "8081")))
    args = ap.parse_args()
    MODE = args.mode
    print(f"lab portal ({MODE}) on http://127.0.0.1:{args.port}/")
    ThreadingHTTPServer(("127.0.0.1", args.port), Handler).serve_forever()


if __name__ == "__main__":
    main()
