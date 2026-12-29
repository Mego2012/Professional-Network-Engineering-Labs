#!/usr/bin/env python3
"""Lab 04-03 — deliberately VULNERABLE demo shop (stdlib only). Run only on an isolated lab VM.

Flaws on purpose: SQL built by string formatting (injection), no input validation, session cookie without
Secure/HttpOnly/SameSite, and a debug endpoint that evaluates input.
"""
import sqlite3
import uuid
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import parse_qs, urlparse

DB = sqlite3.connect(":memory:", check_same_thread=False)
DB.executescript("""
CREATE TABLE items(id INTEGER PRIMARY KEY, name TEXT, price REAL);
CREATE TABLE users(id INTEGER PRIMARY KEY, username TEXT, pwhash TEXT);
INSERT INTO items VALUES (1,'Lab cable',4.5),(2,'Lab switch',99.0);
INSERT INTO users VALUES (1,'admin','$argon2id$v=19$synthetic-lab-hash');
""")


class Shop(BaseHTTPRequestHandler):
    def _send(self, code, body, headers=()):
        self.send_response(code)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        for k, v in headers:
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(body.encode())

    def do_GET(self):
        url = urlparse(self.path)
        q = parse_qs(url.query)
        if url.path == "/item":
            item_id = q.get("id", [""])[0]
            sql = f"SELECT name, price FROM items WHERE id = {item_id}"  # noqa: S608 - VULNERABLE on purpose
            try:
                rows = DB.execute(sql).fetchall()
            except sqlite3.Error as exc:
                return self._send(500, f"DB error: {exc}\nquery: {sql}\n")  # VULNERABLE: leaks query
            return self._send(200, "\n".join(f"{n} {p}" for n, p in rows) + "\n")
        if url.path == "/login":
            sid = uuid.uuid4().hex
            return self._send(200, "logged in\n", [("Set-Cookie", f"sid={sid}")])  # VULNERABLE: no flags
        if url.path == "/debug":
            expr = q.get("x", ["0"])[0]
            return self._send(200, str(eval(expr)) + "\n")  # noqa: S307 - VULNERABLE on purpose
        return self._send(404, "not found\n")

    def log_message(self, fmt, *args):
        pass


if __name__ == "__main__":
    HTTPServer(("127.0.0.1", 8080), Shop).serve_forever()
