#!/usr/bin/env python3
"""Zero Trust policy enforcement point (PEP) + policy decision point (PDP) for Security+ lab 03-08.

  ZT_SIGNING_KEY=... zt_gateway.py <policy.yaml> <devices.json> <pki-dir> [--port 8443]

Every request to https://127.0.0.1:8443/<app> is decided from:
  device  : mutual TLS client certificate (CN = inventory id) issued by the device CA, plus MDM health
  user    : bearer token from idp.py (signature, age, MFA claim), roles from policy users
  app     : per-app roles, device level and MFA requirement
Decisions are logged as JSON lines to stdout. Requires PyYAML.
"""
from __future__ import annotations

import json
import os
import ssl
import sys
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import yaml

sys.path.insert(0, str(Path(__file__).parent))
from idp import verify  # noqa: E402

POLICY = yaml.safe_load(open(sys.argv[1], encoding="utf-8"))
DEV_FILE = sys.argv[2]
PKI = Path(sys.argv[3])
PORT = int(sys.argv[sys.argv.index("--port") + 1]) if "--port" in sys.argv else 8443
KEY = os.environ.get("ZT_SIGNING_KEY", "").encode()


def load_devices() -> dict:
    raw = json.loads(Path(DEV_FILE).read_text())
    now = time.time()
    return {k: {**v, "last_seen": now - v["age_minutes"] * 60} for k, v in raw.items() if not k.startswith("_")}


def device_level(dev: dict | None) -> str:
    if dev is None:
        return "unknown"
    if (time.time() - dev["last_seen"]) / 60 > POLICY["posture_max_age_minutes"]:
        return "stale"
    healthy = dev["managed"] and dev["patched"] and dev["disk_encrypted"] and dev["edr_running"]
    return "compliant" if healthy else "registered"


def decide(app: str, device_id: str | None, token: str | None) -> tuple[bool, str, str | None]:
    a = POLICY["apps"].get(app)
    if a is None:
        return False, "no such application", None
    claims = verify(token, KEY) if token else None
    if claims is None:
        return False, "no valid user token", None
    user = claims["sub"]
    if (time.time() - claims["iat"]) / 60 > POLICY["token_max_age_minutes"]:
        return False, "token expired", user
    roles = set(POLICY["users"].get(user, []))
    if "*" not in a["roles"] and not roles & set(a["roles"]):
        return False, f"role {sorted(roles)} not allowed", user
    if a["mfa"] and not claims.get("mfa"):
        return False, "MFA required", user
    devices = load_devices()
    level = device_level(devices.get(device_id or ""))
    if level == "stale":
        if POLICY["fail_mode"] == "open":
            return True, "device posture stale - FAIL OPEN", user
        return False, "device posture stale - fail closed", user
    order = ["unknown", "registered", "compliant"]
    if order.index(level) < order.index(a["device"]):
        return False, f"device {device_id} is {level}, needs {a['device']}", user
    return True, f"allow (device {level})", user


class PEP(BaseHTTPRequestHandler):
    def do_GET(self):  # noqa: N802 - http.server API
        cert = self.connection.getpeercert() or {}
        cn = next((v for rdn in cert.get("subject", ()) for k, v in rdn if k == "commonName"), None)
        auth = self.headers.get("Authorization", "")
        token = auth[7:] if auth.startswith("Bearer ") else None
        app = self.path.strip("/") or "wiki"
        ok, reason, user = decide(app, cn, token)
        print(json.dumps({"t": time.strftime("%H:%M:%S"), "user": user, "device": cn, "app": app,
                          "decision": "ALLOW" if ok else "DENY", "reason": reason}), flush=True)
        body = (POLICY["apps"][app]["content"] if ok else f"denied: {reason}") + "\n"
        self.send_response(200 if ok else 403)
        self.send_header("Content-Type", "text/plain")
        self.end_headers()
        self.wfile.write(body.encode())

    def log_message(self, *args):
        pass


def main() -> int:
    if len(KEY) < 32:
        print("set ZT_SIGNING_KEY (>= 32 characters)", file=sys.stderr)
        return 1
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.minimum_version = ssl.TLSVersion.TLSv1_3
    ctx.load_cert_chain(PKI / "gateway.crt", PKI / "gateway.key")
    ctx.load_verify_locations(PKI / "device-ca.crt")
    ctx.verify_mode = ssl.CERT_OPTIONAL      # no certificate -> device "unknown" (decided by policy, logged)
    srv = ThreadingHTTPServer(("127.0.0.1", PORT), PEP)
    srv.socket = ctx.wrap_socket(srv.socket, server_side=True)
    print(f"PEP listening on https://127.0.0.1:{PORT} fail_mode={POLICY['fail_mode']}", flush=True)
    srv.serve_forever()
    return 0


if __name__ == "__main__":
    sys.exit(main())
