#!/usr/bin/env python3
"""Minimal Cisco Secure Access (Umbrella-compatible) Policies API client for destination lists.

Lab use only. Credentials come from the environment, never from the code:
  SA_API_BASE    default https://api.sse.cisco.com (verify in the Secure Access API reference)
  SA_API_KEY     API key (client id) created in Admin > API Keys
  SA_API_SECRET  API secret shown once when the key is created

Endpoints used (OAuth 2.0 client-credentials flow, then Bearer token):
  POST /auth/v2/token
  GET  /policies/v2/destinationlists
  POST /policies/v2/destinationlists
  POST /policies/v2/destinationlists/{id}/destinations

Examples:
  python3 sa_policy_api.py list
  python3 sa_policy_api.py create "LAB-BLOCK-DNS" --access block
  python3 sa_policy_api.py add 17 bad.example.net phish.example.org
"""
from __future__ import annotations

import argparse
import json
import os
import sys

import requests

DEFAULT_BASE = "https://api.sse.cisco.com"
TIMEOUT = 15


class SecureAccessClient:
    def __init__(self, base: str, key: str, secret: str) -> None:
        self.base = base.rstrip("/")
        self.key = key
        self.secret = secret
        self.session = requests.Session()
        self._token: str | None = None

    @classmethod
    def from_env(cls) -> SecureAccessClient:
        key = os.environ.get("SA_API_KEY")
        secret = os.environ.get("SA_API_SECRET")
        if not key or not secret:
            raise SystemExit("set SA_API_KEY and SA_API_SECRET in the environment")
        return cls(os.environ.get("SA_API_BASE", DEFAULT_BASE), key, secret)

    def token(self) -> str:
        if self._token is None:
            r = self.session.post(f"{self.base}/auth/v2/token", auth=(self.key, self.secret),
                                  data={"grant_type": "client_credentials"}, timeout=TIMEOUT)
            r.raise_for_status()
            self._token = r.json()["access_token"]
        return self._token

    def _call(self, method: str, path: str, body: object | None = None) -> object:
        headers = {"Authorization": f"Bearer {self.token()}", "Accept": "application/json"}
        r = self.session.request(method, f"{self.base}{path}", json=body, headers=headers, timeout=TIMEOUT)
        if r.status_code == 401:  # token expired: fetch a new one once
            self._token = None
            headers["Authorization"] = f"Bearer {self.token()}"
            r = self.session.request(method, f"{self.base}{path}", json=body, headers=headers, timeout=TIMEOUT)
        r.raise_for_status()
        return r.json() if r.content else {}

    def list_destination_lists(self) -> list[dict]:
        data = self._call("GET", "/policies/v2/destinationlists")
        return data.get("data", []) if isinstance(data, dict) else data

    def create_destination_list(self, name: str, access: str = "block") -> dict:
        if access not in ("allow", "block"):
            raise ValueError("access must be allow or block")
        return self._call("POST", "/policies/v2/destinationlists",
                          {"name": name, "access": access, "isGlobal": False})

    def add_destinations(self, list_id: int, items: list[str], comment: str = "added by lab script") -> dict:
        clean = sorted({i.strip().lower().rstrip(".") for i in items if i.strip()})
        body = [{"destination": d, "comment": comment} for d in clean]
        return self._call("POST", f"/policies/v2/destinationlists/{list_id}/destinations", body)


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)
    sub.add_parser("list")
    c = sub.add_parser("create")
    c.add_argument("name")
    c.add_argument("--access", default="block", choices=["allow", "block"])
    a = sub.add_parser("add")
    a.add_argument("list_id", type=int)
    a.add_argument("destinations", nargs="+")
    args = p.parse_args(argv)
    client = SecureAccessClient.from_env()
    if args.cmd == "list":
        for dl in client.list_destination_lists():
            print(f"{dl['id']:>6}  {dl['access']:<5}  {dl.get('meta', {}).get('destinationCount', '?'):>4}  {dl['name']}")
    elif args.cmd == "create":
        print(json.dumps(client.create_destination_list(args.name, args.access), indent=2))
    else:
        print(json.dumps(client.add_destinations(args.list_id, args.destinations), indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
