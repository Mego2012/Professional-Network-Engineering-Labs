#!/usr/bin/env python3
"""Local mock of the Secure Access token + destination-list endpoints, for offline lab practice.

It implements only what sa_policy_api.py calls and is NOT a description of the real service.
Run:  python3 mock_sa_api.py 8099   then  SA_API_BASE=http://127.0.0.1:8099 SA_API_KEY=lab SA_API_SECRET=lab ...
"""
from __future__ import annotations

import base64
import json
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs

LAB_TOKEN = "lab-placeholder-token"  # noqa: S105 - mock-only value, not a secret


class State:
    def __init__(self) -> None:
        self.lock = threading.Lock()
        self.lists: dict[int, dict] = {
            1: {"id": 1, "name": "Global Block List", "access": "block", "isGlobal": True, "destinations": []},
            2: {"id": 2, "name": "Global Allow List", "access": "allow", "isGlobal": True, "destinations": []},
        }
        self.next_id = 3
        self.token_requests = 0


def make_handler(state: State, key: str, secret: str):
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *args) -> None:  # keep test output quiet
            pass

        def _send(self, code: int, body: object) -> None:
            raw = json.dumps(body).encode()
            self.send_response(code)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

        def _body(self) -> bytes:
            return self.rfile.read(int(self.headers.get("Content-Length", 0)))

        def _authorized(self) -> bool:
            return self.headers.get("Authorization") == f"Bearer {LAB_TOKEN}"

        @staticmethod
        def _view(dl: dict) -> dict:
            out = {k: v for k, v in dl.items() if k != "destinations"}
            out["meta"] = {"destinationCount": len(dl["destinations"])}
            return out

        def do_GET(self) -> None:
            if not self._authorized():
                return self._send(401, {"message": "unauthorized"})
            if self.path == "/policies/v2/destinationlists":
                with state.lock:
                    return self._send(200, {"data": [self._view(d) for d in state.lists.values()]})
            return self._send(404, {"message": "not found"})

        def do_POST(self) -> None:
            if self.path == "/auth/v2/token":
                expected = "Basic " + base64.b64encode(f"{key}:{secret}".encode()).decode()
                form = parse_qs(self._body().decode())
                if self.headers.get("Authorization") != expected or form.get("grant_type") != ["client_credentials"]:
                    return self._send(401, {"error": "invalid_client"})
                state.token_requests += 1
                return self._send(200, {"access_token": LAB_TOKEN, "token_type": "bearer", "expires_in": 3600})
            if not self._authorized():
                return self._send(401, {"message": "unauthorized"})
            body = json.loads(self._body() or b"null")
            if self.path == "/policies/v2/destinationlists":
                if not isinstance(body, dict) or body.get("access") not in ("allow", "block") or not body.get("name"):
                    return self._send(400, {"message": "name and access (allow|block) are required"})
                with state.lock:
                    dl = {"id": state.next_id, "name": body["name"], "access": body["access"],
                          "isGlobal": bool(body.get("isGlobal")), "destinations": []}
                    state.lists[state.next_id] = dl
                    state.next_id += 1
                return self._send(200, self._view(dl))
            parts = self.path.strip("/").split("/")
            if len(parts) == 5 and parts[:3] == ["policies", "v2", "destinationlists"] and parts[4] == "destinations":
                with state.lock:
                    dl = state.lists.get(int(parts[3]))
                    if dl is None:
                        return self._send(404, {"message": "destination list not found"})
                    for item in body:
                        if item["destination"] not in dl["destinations"]:
                            dl["destinations"].append(item["destination"])
                    return self._send(200, self._view(dl))
            return self._send(404, {"message": "not found"})

    return Handler


def serve(port: int = 0, key: str = "lab", secret: str = "lab") -> tuple[ThreadingHTTPServer, State]:  # noqa: S107 - mock default
    state = State()
    httpd = ThreadingHTTPServer(("127.0.0.1", port), make_handler(state, key, secret))
    threading.Thread(target=httpd.serve_forever, daemon=True).start()
    return httpd, state


if __name__ == "__main__":
    srv, _ = serve(int(sys.argv[1]) if len(sys.argv) > 1 else 8099)
    print(f"mock Secure Access API on http://127.0.0.1:{srv.server_address[1]} (Ctrl+C to stop)")
    try:
        threading.Event().wait()
    except KeyboardInterrupt:
        srv.shutdown()
