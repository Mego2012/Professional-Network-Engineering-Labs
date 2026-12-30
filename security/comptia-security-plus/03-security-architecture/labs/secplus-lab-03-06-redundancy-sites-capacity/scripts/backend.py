#!/usr/bin/env python3
"""Minimal web backend for lab 03-06: answers / with its name and /health with 200 (or 503 after `touch <name>.down`).

  backend.py <name> <port>
"""
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

NAME, PORT = sys.argv[1], int(sys.argv[2])


class H(BaseHTTPRequestHandler):
    def do_GET(self):  # noqa: N802 - http.server API
        down = Path(f"{NAME}.down").exists()
        code = 503 if (self.path == "/health" and down) else 200
        body = f"{NAME}\n".encode()
        self.send_response(code)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


class Quiet(ThreadingHTTPServer):
    def handle_error(self, request, client_address):
        pass  # health checks close connections early; ignore resets


Quiet(("127.0.0.1", PORT), H).serve_forever()
