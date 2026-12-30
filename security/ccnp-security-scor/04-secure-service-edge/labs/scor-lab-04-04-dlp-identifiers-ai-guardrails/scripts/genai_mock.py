#!/usr/bin/env python3
"""Stand-in "generative AI" and "personal storage" web apps on WEB-EXT: accept POSTs and echo their size.

Run on WEB-EXT:  python3 genai_mock.py 192.0.2.80 80
"""
from __future__ import annotations

import json
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


class Handler(BaseHTTPRequestHandler):
    def do_POST(self) -> None:
        size = int(self.headers.get("Content-Length", 0))
        self.rfile.read(size)
        raw = json.dumps({"host": self.headers.get("Host"), "received_bytes": size, "reply": "lab answer"}).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)


if __name__ == "__main__":
    ThreadingHTTPServer((sys.argv[1], int(sys.argv[2])), Handler).serve_forever()
