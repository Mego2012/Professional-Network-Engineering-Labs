#!/usr/bin/env python3
"""Small Cisco Secure Firewall Management Center (FMC) REST API client.

Environment variables (never hard-code credentials):
  FMC_URL       e.g. https://fmc.corp.example.com  (lab mock: http://127.0.0.1:8443)
  FMC_USER      API user (a dedicated FMC user with the minimum role needed)
  FMC_PASS      its password - export it from a vault or read it with `read -rs FMC_PASS`
  FMC_CA_BUNDLE optional path to the CA that signed the FMC certificate (TLS is always verified)

Examples:
  python3 fmc_client.py list
  python3 fmc_client.py add TI-203.0.113.66 203.0.113.66
  python3 fmc_client.py block-group TI-BLOCK indicators.txt   # one IPv4/CIDR per line
"""
from __future__ import annotations

import os
import sys
import time

import requests

API_PLATFORM = "/api/fmc_platform/v1"
API_CONFIG = "/api/fmc_config/v1"


class FMCError(RuntimeError):
    pass


class FMC:
    def __init__(self, url: str, user: str, password: str, verify: bool | str = True, timeout: int = 15):
        self.url = url.rstrip("/")
        self.auth = (user, password)
        self.s = requests.Session()
        self.s.verify = verify
        self.s.headers.update({"Accept": "application/json", "Content-Type": "application/json"})
        self.timeout = timeout
        self.domain = ""
        self.refresh_token = ""

    # --- authentication -------------------------------------------------------------
    def login(self) -> None:
        r = self.s.post(f"{self.url}{API_PLATFORM}/auth/generatetoken", auth=self.auth, timeout=self.timeout)
        if r.status_code != 204:
            raise FMCError(f"login failed: HTTP {r.status_code}")
        self.s.headers["X-auth-access-token"] = r.headers["X-auth-access-token"]
        self.refresh_token = r.headers["X-auth-refresh-token"]
        self.domain = r.headers["DOMAIN_UUID"]

    def refresh(self) -> None:
        r = self.s.post(f"{self.url}{API_PLATFORM}/auth/refreshtoken",
                        headers={"X-auth-refresh-token": self.refresh_token}, timeout=self.timeout)
        if r.status_code != 204:
            self.login()  # refresh token no longer valid -> full login
            return
        self.s.headers["X-auth-access-token"] = r.headers["X-auth-access-token"]
        self.refresh_token = r.headers["X-auth-refresh-token"]

    # --- generic request with one retry on 401 and back-off on 429 -----------------------
    def request(self, method: str, path: str, **kw) -> requests.Response:
        for attempt in range(3):
            r = self.s.request(method, f"{self.url}{path}", timeout=self.timeout, **kw)
            if r.status_code == 401 and attempt == 0:
                self.refresh()
                continue
            if r.status_code == 429:  # FMC rate-limits API calls per minute
                time.sleep(2 ** attempt)
                continue
            return r
        return r

    def cfg(self, path: str) -> str:
        return f"{API_CONFIG}/domain/{self.domain}{path}"

    # --- objects ----------------------------------------------------------------------
    def list_objects(self, kind: str = "networks", expanded: bool = True, limit: int = 25) -> list[dict]:
        items, offset = [], 0
        while True:
            r = self.request("GET", self.cfg(f"/object/{kind}"),
                             params={"offset": offset, "limit": limit, "expanded": str(expanded).lower()})
            if r.status_code != 200:
                raise FMCError(f"GET {kind}: HTTP {r.status_code} {r.text[:200]}")
            data = r.json()
            items.extend(data.get("items", []))
            if "next" not in data.get("paging", {}):
                return items
            offset += limit

    def add_network(self, name: str, value: str) -> dict:
        r = self.request("POST", self.cfg("/object/networks"), json={"name": name, "value": value, "type": "Network"})
        if r.status_code == 400 and "already exists" in r.text:
            return next(o for o in self.list_objects() if o["name"] == name)  # idempotent
        if r.status_code != 201:
            raise FMCError(f"POST network {name}: HTTP {r.status_code} {r.text[:200]}")
        return r.json()

    def block_group(self, group: str, values: list[str]) -> dict:
        objs = [self.add_network(f"TI-{v.replace('/', '_')}", v) for v in values]
        body = {"name": group, "type": "NetworkGroup", "objects": [{"id": o["id"], "type": "Network"} for o in objs]}
        r = self.request("POST", self.cfg("/object/networkgroups"), json=body)
        if r.status_code != 201:
            raise FMCError(f"POST group {group}: HTTP {r.status_code} {r.text[:200]}")
        return r.json()


def from_env() -> FMC:
    try:
        url, user, pw = os.environ["FMC_URL"], os.environ["FMC_USER"], os.environ["FMC_PASS"]
    except KeyError as exc:
        sys.exit(f"set {exc.args[0]} in the environment")
    fmc = FMC(url, user, pw, verify=os.environ.get("FMC_CA_BUNDLE", True))
    fmc.login()
    return fmc


def main(argv: list[str]) -> int:
    if not argv:
        sys.exit(__doc__)
    fmc = from_env()
    if argv[0] == "list":
        objs = fmc.list_objects()
        for o in objs:
            print(f"{o['name']:20} {o.get('value', '')}")
        print(f"{len(objs)} network object(s)")
    elif argv[0] == "add" and len(argv) == 3:
        print(fmc.add_network(argv[1], argv[2])["id"])
    elif argv[0] == "block-group" and len(argv) == 3:
        with open(argv[2], encoding="utf-8") as fh:
            values = [ln.strip() for ln in fh if ln.strip() and not ln.startswith("#")]
        g = fmc.block_group(argv[1], values)
        print(f"group {g['name']} id={g['id']} members={len(g['objects'])}")
    else:
        sys.exit(__doc__)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
