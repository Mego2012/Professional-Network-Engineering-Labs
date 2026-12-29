#!/usr/bin/env python3
"""Lab 04-03 — fixed demo shop (stdlib only): validated input, parameterised SQL, secure cookie, no eval."""
import re
import secrets
import sqlite3
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.parse import parse_qs, urlparse

DB = sqlite3.connect(":memory:", check_same_thread=False)
DB.executescript("""
CREATE TABLE items(id INTEGER PRIMARY KEY, name TEXT, price REAL);
INSERT INTO items VALUES (1,'Lab cable',4.5),(2,'Lab switch',99.0);
""")
ITEM_ID = re.compile(r"^[0-9]{1,6}$")  # allow-list: digits only, bounded length


class Shop(BaseHTTPRequestHandler):
    def _send(self, code, body, headers=()):
        self.send_response(code)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("X-Content-Type-Options", "nosniff")
        for k, v in headers:
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(body.encode())

    def do_GET(self):
        url = urlparse(self.path)
        q = parse_qs(url.query)
        if url.path == "/item":
            item_id = q.get("id", [""])[0]
            if not ITEM_ID.fullmatch(item_id):
                return self._send(400, "invalid id\n")
            rows = DB.execute("SELECT name, price FROM items WHERE id = ?", (int(item_id),)).fetchall()
            return self._send(200, "\n".join(f"{n} {p}" for n, p in rows) + "\n")
        if url.path == "/login":
            sid = secrets.token_urlsafe(32)
            cookie = f"sid={sid}; Secure; HttpOnly; SameSite=Strict; Path=/; Max-Age=1800"
            return self._send(200, "logged in\n", [("Set-Cookie", cookie)])
        return self._send(404, "not found\n")

    def log_message(self, fmt, *args):
        pass


if __name__ == "__main__":
    HTTPServer(("127.0.0.1", 8081), Shop).serve_forever()
