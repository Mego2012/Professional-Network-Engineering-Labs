#!/usr/bin/env python3
"""Well-behaved API client for encor-lab-14-07.

- verifies the server certificate (API_CA) and its host name
- obtains a token once, reuses it, re-authenticates once on 401 (expiry)
- honours 429 Retry-After with a bounded number of retries
- never prints or stores the token or password (only a short fingerprint)
- revokes the token at the end

Environment: API_BASE (default https://controller.lab.example.com:8443), API_USER (default noc),
API_PASS (prompted with getpass if unset), API_CA (PEM of the server certificate, required).
Usage: python3 api_client.py [--count N] [--create HOSTNAME]
"""
from __future__ import annotations

import argparse
import base64
import getpass
import hashlib
import json
import os
import ssl
import sys
import time
import urllib.error
import urllib.request

BASE = os.environ.get("API_BASE", "https://controller.lab.example.com:8443")
MAX_RETRIES = 3


class Api:
    def __init__(self, user: str, password: str, ca_file: str) -> None:
        self.user, self._password = user, password
        self.ctx = ssl.create_default_context(cafile=ca_file)
        self.ctx.minimum_version = ssl.TLSVersion.TLSv1_2
        self.token: str | None = None

    def _send(self, method: str, path: str, headers: dict, body: bytes | None = None) -> tuple[int, dict, dict]:
        req = urllib.request.Request(BASE + path, data=body, method=method, headers=headers)  # noqa: S310
        try:
            with urllib.request.urlopen(req, context=self.ctx, timeout=10) as resp:  # noqa: S310 (https base)
                return resp.status, dict(resp.headers), json.loads(resp.read() or b"{}")
        except urllib.error.HTTPError as exc:
            return exc.code, dict(exc.headers), json.loads(exc.read() or b"{}")

    def login(self) -> None:
        basic = base64.b64encode(f"{self.user}:{self._password}".encode()).decode()
        status, _, body = self._send("POST", "/api/system/v1/auth/token", {"Authorization": f"Basic {basic}"})
        if status != 200:
            raise SystemExit(f"login failed: HTTP {status} {body.get('error', '')}")
        self.token = body["Token"]
        print(f"login ok, token fp={hashlib.sha256(self.token.encode()).hexdigest()[:10]} ttl={body.get('expiresIn')}s")

    def call(self, method: str, path: str, payload: dict | None = None) -> tuple[int, dict]:
        body = json.dumps(payload).encode() if payload is not None else None
        relogged = False
        for attempt in range(MAX_RETRIES + 1):
            if self.token is None:
                self.login()
            headers = {"X-Auth-Token": self.token or "", "Accept": "application/json"}
            if body is not None:
                headers["Content-Type"] = "application/json"
            status, hdrs, data = self._send(method, path, headers, body)
            if status == 401 and not relogged:          # expired or revoked: re-authenticate once
                print("401 - token rejected, logging in again")
                self.token, relogged = None, True
                continue
            if status == 429 and attempt < MAX_RETRIES:  # throttled: wait as instructed, then retry
                wait = int(hdrs.get("Retry-After", "1"))
                print(f"429 - rate limited, waiting {wait}s (attempt {attempt + 1}/{MAX_RETRIES})")
                time.sleep(wait)
                continue
            return status, data
        return status, data

    def logout(self) -> None:
        if self.token:
            status, _, _ = self._send("DELETE", "/api/system/v1/auth/token", {"X-Auth-Token": self.token})
            print(f"logout: HTTP {status}")
            self.token = None


def main() -> int:
    ap = argparse.ArgumentParser(description="token-based API client")
    ap.add_argument("--count", type=int, default=1, help="number of GET requests to send")
    ap.add_argument("--create", metavar="HOSTNAME", help="try to add a device (needs the admin role)")
    args = ap.parse_args()
    ca_file = os.environ.get("API_CA")
    if not ca_file or not os.path.isfile(ca_file):
        print("Set API_CA to the PEM file of the controller certificate", file=sys.stderr)
        return 2
    user = os.environ.get("API_USER", "noc")
    password = os.environ.get("API_PASS") or getpass.getpass(f"Password for {user}: ")
    api = Api(user, password, ca_file)
    try:
        for i in range(args.count):
            status, data = api.call("GET", "/api/v1/network-device")
            print(f"GET #{i + 1}: HTTP {status}, {len(data.get('response', []))} device(s)")
        if args.create:
            status, data = api.call("POST", "/api/v1/network-device", {"hostname": args.create})
            print(f"POST: HTTP {status} {data.get('error', data.get('response', ''))}")
    finally:
        api.logout()
    return 0


if __name__ == "__main__":
    sys.exit(main())
