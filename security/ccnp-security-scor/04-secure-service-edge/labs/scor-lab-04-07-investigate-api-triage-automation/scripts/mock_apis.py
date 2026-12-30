#!/usr/bin/env python3
"""One local mock for the Investigate endpoints and the Policies token/destination endpoints used in lab 04-07.

Synthetic data only. Behaviour to practise against: Bearer checks, a 429 with Retry-After on the first
security call, and idempotent destination adds. Run: python3 mock_apis.py 8098
"""
from __future__ import annotations

import json
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import unquote, urlparse

INV_TOKEN = "inv-example-token"  # noqa: S105 - mock-only value
POL_TOKEN = "pol-example-token"  # noqa: S105 - mock-only value

DOMAINS = {
    "www.example.com": ({"status": 1, "security_categories": []}, {"dga_score": 0.0, "securerank2": 41.0}, 2),
    "secure-login-example.org": ({"status": 0, "security_categories": []}, {"dga_score": -3.0, "securerank2": -12.4}, 84),
    "cdn-77.example.net": ({"status": 0, "security_categories": []}, {"dga_score": -8.0, "securerank2": 5.3}, 38),
    "newshop.example.org": ({"status": 0, "security_categories": ["Newly Seen Domains"]}, {"dga_score": -1.0, "securerank2": 0.0}, 55),
    "q9zk2v7x1m.example.net": ({"status": 0, "security_categories": []}, {"dga_score": -88.0, "securerank2": -40.0}, 91),
}


class State:
    def __init__(self) -> None:
        self.lists: dict[int, list[str]] = {7: []}
        self.throttled = False
        self.calls = 0


def make_handler(st: State):
    class H(BaseHTTPRequestHandler):
        def log_message(self, *args) -> None:
            pass

        def _send(self, code: int, body: object, headers: dict | None = None) -> None:
            raw = json.dumps(body).encode()
            self.send_response(code)
            for k, v in (headers or {}).items():
                self.send_header(k, v)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

        def do_GET(self) -> None:
            if self.headers.get("Authorization") != f"Bearer {INV_TOKEN}":
                return self._send(401, {"errorMessage": "invalid token"})
            st.calls += 1
            path = urlparse(self.path).path
            name = unquote(path.rsplit("/", 1)[-1])
            if name not in DOMAINS:
                return self._send(404, {"errorMessage": "unknown lab domain"})
            cat, sec, risk = DOMAINS[name]
            if path.startswith("/domains/categorization/"):
                return self._send(200, {name: cat})
            if path.startswith("/security/name/"):
                if not st.throttled:
                    st.throttled = True
                    return self._send(429, {"errorMessage": "rate limit"}, {"Retry-After": "0"})
                return self._send(200, sec)
            if path.startswith("/domains/risk-score/"):
                return self._send(200, {"risk_score": risk, "indicators": []})
            return self._send(404, {"errorMessage": "not found"})

        def do_POST(self) -> None:
            body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
            if self.path == "/auth/v2/token":
                return self._send(200, {"access_token": POL_TOKEN, "token_type": "bearer", "expires_in": 3600})
            if self.headers.get("Authorization") != f"Bearer {POL_TOKEN}":
                return self._send(401, {"message": "unauthorized"})
            parts = self.path.strip("/").split("/")
            if len(parts) == 5 and parts[4] == "destinations" and int(parts[3]) in st.lists:
                dl = st.lists[int(parts[3])]
                for item in json.loads(body):
                    if item["destination"] not in dl:
                        dl.append(item["destination"])
                return self._send(200, {"id": int(parts[3]), "meta": {"destinationCount": len(dl)}})
            return self._send(404, {"message": "not found"})

    return H


def serve(port: int = 0) -> tuple[ThreadingHTTPServer, State]:
    st = State()
    srv = ThreadingHTTPServer(("127.0.0.1", port), make_handler(st))
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    return srv, st


if __name__ == "__main__":
    s, _ = serve(int(sys.argv[1]) if len(sys.argv) > 1 else 8098)
    print(f"mock Investigate + Policies API on http://127.0.0.1:{s.server_address[1]}")
    try:
        threading.Event().wait()
    except KeyboardInterrupt:
        s.shutdown()
