#!/usr/bin/env python3
"""Local mock of an IOS XE RESTCONF server (RFC 8040 subset) for lab use. Not the real product.

  GET   /restconf/data/Cisco-IOS-XE-native:native/hostname
  GET   /restconf/data/ietf-interfaces:interfaces
  GET   /restconf/data/ietf-interfaces:interfaces/interface=<name>
  PATCH /restconf/data/ietf-interfaces:interfaces/interface=<name>    body {"ietf-interfaces:interface": {...}}
Media type: application/yang-data+json (Accept and, for PATCH, Content-Type). Basic auth:
MOCK_RC_USER / MOCK_RC_PASS (defaults restconf / CHANGE_ME_LAB_ONLY).
"""
from __future__ import annotations

import base64
import json
import os
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import unquote, urlparse

YANG = "application/yang-data+json"
IFACES = {n: {"name": n, "description": d, "type": "iana-if-type:ethernetCsmacd", "enabled": True}
          for n, d in (("GigabitEthernet1", "Internet (untrusted)"), ("GigabitEthernet2", "Inside users"),
                       ("GigabitEthernet3", "Out-of-band management"))}
LOCK = threading.Lock()


def err(tag: str, msg: str) -> dict:
    return {"ietf-restconf:errors": {"error": [{"error-type": "protocol", "error-tag": tag, "error-message": msg}]}}


class H(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        pass

    def send(self, code: int, body: dict | None = None) -> None:
        data = json.dumps(body).encode() if body is not None else b""
        self.send_response(code)
        if body is not None:
            self.send_header("Content-Type", YANG)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def ok_auth(self) -> bool:
        want = base64.b64encode(f"{os.environ.get('MOCK_RC_USER', 'restconf')}:"
                                f"{os.environ.get('MOCK_RC_PASS', 'CHANGE_ME_LAB_ONLY')}".encode()).decode()
        if self.headers.get("Authorization") != f"Basic {want}":
            self.send(401, err("access-denied", "authentication failed"))
            return False
        if YANG not in self.headers.get("Accept", ""):
            self.send(406, err("operation-not-supported", f"Accept must be {YANG}"))
            return False
        return True

    def do_GET(self):  # noqa: N802
        if not self.ok_auth():
            return
        p = unquote(urlparse(self.path).path)
        if p == "/restconf/data/Cisco-IOS-XE-native:native/hostname":
            return self.send(200, {"Cisco-IOS-XE-native:hostname": "R1"})
        if p == "/restconf/data/ietf-interfaces:interfaces":
            return self.send(200, {"ietf-interfaces:interfaces": {"interface": list(IFACES.values())}})
        if p.startswith("/restconf/data/ietf-interfaces:interfaces/interface="):
            name = p.split("=", 1)[1]
            if name in IFACES:
                return self.send(200, {"ietf-interfaces:interface": [IFACES[name]]})
        return self.send(404, err("invalid-value", "uri keypath not found"))

    def do_PATCH(self):  # noqa: N802
        if not self.ok_auth():
            return
        if self.headers.get("Content-Type") != YANG:
            return self.send(415, err("operation-not-supported", f"Content-Type must be {YANG}"))
        p = unquote(urlparse(self.path).path)
        name = p.split("interface=", 1)[-1]
        body = json.loads(self.rfile.read(int(self.headers.get("Content-Length", "0"))) or b"{}")
        data = body.get("ietf-interfaces:interface", {})
        if name not in IFACES or data.get("name", name) != name:
            return self.send(400, err("invalid-value", "key mismatch or unknown interface"))
        with LOCK:
            IFACES[name].update({k: v for k, v in data.items() if k in ("description", "enabled")})
        return self.send(204)


def serve(port: int = 0) -> ThreadingHTTPServer:
    srv = ThreadingHTTPServer(("127.0.0.1", port), H)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    return srv


if __name__ == "__main__":
    s = serve(int(os.environ.get("MOCK_RC_PORT", "8444")))
    print(f"mock RESTCONF on http://127.0.0.1:{s.server_address[1]}")
    threading.Event().wait()
