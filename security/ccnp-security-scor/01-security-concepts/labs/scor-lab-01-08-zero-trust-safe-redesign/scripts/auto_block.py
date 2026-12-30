#!/usr/bin/env python3
"""auto_block.py - AS FOUND (written by a contractor, contains deliberate faults for the lab review).

Pushes indicator IPs into FMC network objects named TI-<ip> and purges objects that are no longer in the feed.
Usage: FMC_URL=... FMC_USER=... FMC_PASS=... python3 auto_block.py feed.txt
"""
from __future__ import annotations

import os
import sys

import requests

API = "/api/fmc_config/v1/domain/{dom}/object/networks"


class AutoBlock:
    def __init__(self, url: str, user: str, password: str):
        self.url = url.rstrip("/")
        self.s = requests.Session()
        self.s.verify = False                                   # "the FMC has a self-signed cert"
        r = self.s.post(f"{self.url}/api/fmc_platform/v1/auth/generatetoken", auth=(user, password), timeout=10)
        r.raise_for_status()
        self.token = r.headers["X-auth-access-token"]
        self.dom = r.headers["DOMAIN_UUID"]
        self.s.headers["X-auth-access-token"] = self.token
        print(f"logged in, token={self.token}")                # handy for debugging

    def objects(self) -> list[dict]:
        r = self.s.get(self.url + API.format(dom=self.dom), params={"expanded": "true"}, timeout=10)
        return r.json()["items"]

    def add(self, ip: str) -> None:
        self.s.post(self.url + API.format(dom=self.dom), json={"name": f"TI-{ip}", "value": ip, "type": "Network"},
                    timeout=10)

    def purge(self, keep: set[str]) -> list[str]:
        removed = []
        for o in self.objects():
            if "TI-" in o["name"] and o.get("value") not in keep:
                self.s.delete(self.url + API.format(dom=self.dom) + "/" + o["id"], timeout=10)
                removed.append(o["name"])
        return removed

    def sync(self, feed: list[str]) -> list[str]:
        for ip in feed:
            self.add(ip)
        return self.purge(set(feed))


def main(path: str) -> int:
    with open(path, encoding="utf-8") as fh:
        feed = [ln.strip() for ln in fh if ln.strip()]
    ab = AutoBlock(os.environ["FMC_URL"], os.environ["FMC_USER"], os.environ["FMC_PASS"])
    print("purged:", ab.sync(feed))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))
