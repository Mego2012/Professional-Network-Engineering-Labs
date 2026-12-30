#!/usr/bin/env python3
"""RESTCONF client for IOS XE (RFC 8040) - reads the hostname and interfaces and sets a description.

Environment: RC_URL (https://10.0.99.10 on the router; lab mock http://127.0.0.1:8444), RC_USER, RC_PASS,
optional RC_CA_BUNDLE (TLS is verified; the router's self-signed certificate must be trusted explicitly).
Usage:
  python3 restconf_client.py show
  python3 restconf_client.py describe GigabitEthernet2 "Inside users - VLAN 10"
"""
from __future__ import annotations

import os
import sys
from urllib.parse import quote

import requests

YANG = "application/yang-data+json"


class RestconfError(RuntimeError):
    pass


class Restconf:
    def __init__(self, url: str, user: str, password: str, verify: bool | str = True):
        self.base = url.rstrip("/") + "/restconf/data"
        self.s = requests.Session()
        self.s.auth = (user, password)
        self.s.verify = verify
        self.s.headers.update({"Accept": YANG, "Content-Type": YANG})

    def _get(self, path: str) -> dict:
        r = self.s.get(f"{self.base}/{path}", timeout=10)
        if r.status_code != 200:
            raise RestconfError(f"GET {path}: HTTP {r.status_code} {r.text[:160]}")
        return r.json()

    def hostname(self) -> str:
        return self._get("Cisco-IOS-XE-native:native/hostname")["Cisco-IOS-XE-native:hostname"]

    def interfaces(self) -> list[dict]:
        return self._get("ietf-interfaces:interfaces")["ietf-interfaces:interfaces"]["interface"]

    def set_description(self, name: str, text: str) -> None:
        body = {"ietf-interfaces:interface": {"name": name, "description": text}}
        r = self.s.patch(f"{self.base}/ietf-interfaces:interfaces/interface={quote(name, safe='')}", json=body,
                         timeout=10)
        if r.status_code not in (200, 204):
            raise RestconfError(f"PATCH {name}: HTTP {r.status_code} {r.text[:160]}")


def main(argv: list[str]) -> int:
    rc = Restconf(os.environ["RC_URL"], os.environ["RC_USER"], os.environ["RC_PASS"],
                  verify=os.environ.get("RC_CA_BUNDLE", True))
    if argv[:1] == ["show"]:
        print("hostname:", rc.hostname())
        for i in rc.interfaces():
            print(f"  {i['name']:18} enabled={i['enabled']!s:5} {i.get('description', '')}")
    elif argv[:1] == ["describe"] and len(argv) == 3:
        rc.set_description(argv[1], argv[2])
        print(f"description of {argv[1]} set")
    else:
        sys.exit(__doc__)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
