#!/usr/bin/env python3
"""Minimal local mock of the Cisco Secure Firewall Management Center (FMC) REST API, for lab use.

Implements just enough of the documented API shape to exercise a client:
  POST /api/fmc_platform/v1/auth/generatetoken      Basic auth -> X-auth-access-token, X-auth-refresh-token, DOMAIN_UUID
  POST /api/fmc_platform/v1/auth/refreshtoken       X-auth-access-token + X-auth-refresh-token -> new access token
  GET  /api/fmc_config/v1/domain/{uuid}/object/networks?offset=&limit=&expanded=
  POST /api/fmc_config/v1/domain/{uuid}/object/networks         {"name", "value", "type": "Network"}
  GET  /api/fmc_config/v1/domain/{uuid}/object/networkgroups
  POST /api/fmc_config/v1/domain/{uuid}/object/networkgroups    {"name", "objects": [{"id", "type"}]}
  DELETE /api/fmc_config/v1/domain/{uuid}/object/networks/{id}
Credentials: MOCK_FMC_USER / MOCK_FMC_PASS environment variables (defaults: apiuser / CHANGE_ME_LAB_ONLY).
Tokens expire after MOCK_FMC_TOKEN_TTL requests (default 1000) so clients can test refresh logic.
This is NOT the real product; field names follow the public API documentation as far as the lab needs.
"""
from __future__ import annotations

import base64
import json
import os
import re
import secrets
import threading
import uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

DOMAIN = "e276abec-e0f2-11e3-8169-6d9ed49b625f"  # the global domain UUID a fresh FMC reports
NET_RE = re.compile(rf"^/api/fmc_config/v1/domain/{DOMAIN}/object/(networks|networkgroups)/?$")
OBJ_RE = re.compile(rf"^/api/fmc_config/v1/domain/{DOMAIN}/object/networks/([0-9a-f-]+)$")


class State:
    def __init__(self) -> None:
        self.lock = threading.Lock()
        self.tokens: dict[str, int] = {}  # access token -> remaining uses
        self.refresh: dict[str, str] = {}
        self.objects: dict[str, list[dict]] = {"networks": [], "networkgroups": []}
        self.ttl = int(os.environ.get("MOCK_FMC_TOKEN_TTL", "1000"))
        for i in range(1, 31):  # 30 pre-existing objects -> forces pagination at limit 25
            self.add("networks", {"name": f"NET-SITE-{i:02d}", "value": f"10.{i}.0.0/16", "type": "Network"})

    def add(self, kind: str, body: dict) -> dict:
        obj = dict(body, id=str(uuid.uuid4()))
        obj["links"] = {"self": f"/api/fmc_config/v1/domain/{DOMAIN}/object/{kind}/{obj['id']}"}
        self.objects[kind].append(obj)
        return obj


STATE = State()


class Handler(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        pass

    def send_json(self, code: int, body: dict | None = None, headers: dict | None = None) -> None:
        data = json.dumps(body or {}).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        for k, v in (headers or {}).items():
            self.send_header(k, v)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def authorised(self) -> bool:
        tok = self.headers.get("X-auth-access-token", "")
        with STATE.lock:
            left = STATE.tokens.get(tok, 0)
            if left <= 0:
                return False
            STATE.tokens[tok] = left - 1
        return True

    def issue(self) -> None:
        access, refresh = secrets.token_hex(16), secrets.token_hex(16)
        with STATE.lock:
            STATE.tokens[access] = STATE.ttl
            STATE.refresh[refresh] = access
        self.send_json(204, None, {"X-auth-access-token": access, "X-auth-refresh-token": refresh,
                                   "DOMAIN_UUID": DOMAIN})

    def do_POST(self):  # noqa: N802
        url = urlparse(self.path)
        if url.path == "/api/fmc_platform/v1/auth/generatetoken":
            want = base64.b64encode(f"{os.environ.get('MOCK_FMC_USER', 'apiuser')}:"
                                    f"{os.environ.get('MOCK_FMC_PASS', 'CHANGE_ME_LAB_ONLY')}".encode()).decode()
            if self.headers.get("Authorization") != f"Basic {want}":
                return self.send_json(401, {"error": {"messages": [{"description": "Invalid credentials"}]}})
            return self.issue()
        if url.path == "/api/fmc_platform/v1/auth/refreshtoken":
            if self.headers.get("X-auth-refresh-token", "") not in STATE.refresh:
                return self.send_json(401, {"error": {"messages": [{"description": "Invalid refresh token"}]}})
            return self.issue()
        m = NET_RE.match(url.path)
        if not m:
            return self.send_json(404, {"error": {"messages": [{"description": "Not found"}]}})
        if not self.authorised():
            return self.send_json(401, {"error": {"messages": [{"description": "Access token invalid."}]}})
        body = json.loads(self.rfile.read(int(self.headers.get("Content-Length", "0"))) or b"{}")
        kind = m.group(1)
        with STATE.lock:
            if any(o["name"] == body.get("name") for o in STATE.objects[kind]):
                return self.send_json(400, {"error": {"messages": [
                    {"description": f"The object name {body.get('name')} already exists. Enter a new name."}]}})
            if kind == "networks" and not re.match(r"^\d+\.\d+\.\d+\.\d+(/\d+)?$", str(body.get("value", ""))):
                return self.send_json(422, {"error": {"messages": [{"description": "Invalid value"}]}})
            obj = STATE.add(kind, body)
        return self.send_json(201, obj)

    def do_GET(self):  # noqa: N802
        url = urlparse(self.path)
        m = NET_RE.match(url.path)
        if not m:
            return self.send_json(404, {"error": {"messages": [{"description": "Not found"}]}})
        if not self.authorised():
            return self.send_json(401, {"error": {"messages": [{"description": "Access token invalid."}]}})
        q = {k: v[0] for k, v in parse_qs(url.query).items()}
        offset, limit = int(q.get("offset", 0)), min(int(q.get("limit", 25)), 1000)
        expanded = q.get("expanded", "false") == "true"
        items = STATE.objects[m.group(1)]
        page = items[offset:offset + limit]
        if not expanded:
            page = [{k: o[k] for k in ("id", "name", "type", "links")} for o in page]
        pages = max(1, -(-len(items) // limit))
        paging = {"offset": offset, "limit": limit, "count": len(items), "pages": pages}
        if offset + limit < len(items):
            paging["next"] = [f"{url.path}?offset={offset + limit}&limit={limit}"
                              + ("&expanded=true" if expanded else "")]
        return self.send_json(200, {"links": {"self": self.path}, "items": page, "paging": paging})


    def do_DELETE(self):  # noqa: N802
        m = OBJ_RE.match(urlparse(self.path).path)
        if not m:
            return self.send_json(404, {"error": {"messages": [{"description": "Not found"}]}})
        if not self.authorised():
            return self.send_json(401, {"error": {"messages": [{"description": "Access token invalid."}]}})
        with STATE.lock:
            for i, o in enumerate(STATE.objects["networks"]):
                if o["id"] == m.group(1):
                    return self.send_json(200, STATE.objects["networks"].pop(i))
        return self.send_json(404, {"error": {"messages": [{"description": "Object not found"}]}})


def serve(port: int = 0) -> ThreadingHTTPServer:
    """Start the mock in a background thread; port 0 picks a free port. Returns the server."""
    srv = ThreadingHTTPServer(("127.0.0.1", port), Handler)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    return srv


if __name__ == "__main__":
    s = serve(int(os.environ.get("MOCK_FMC_PORT", "8443")))
    print(f"mock FMC on http://127.0.0.1:{s.server_address[1]}  (Ctrl+C to stop)")
    try:
        threading.Event().wait()
    except KeyboardInterrupt:
        s.shutdown()
