#!/usr/bin/env python3
"""auto_block.py - REVIEWED version (reference answer for lab 01-08).

Pushes indicator IPs into FMC network objects named TI-<ip> and purges TI- objects no longer in the feed.
Credentials: FMC_URL, FMC_USER, FMC_PASS; optional FMC_CA_BUNDLE for TLS verification.
Usage: python3 auto_block.py feed.txt
"""
from __future__ import annotations

import ipaddress
import logging
import os
import sys

import requests

API = "/api/fmc_config/v1/domain/{dom}/object/networks"
PREFIX = "TI-"
PROTECTED = [ipaddress.ip_network(n) for n in ("10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16", "203.0.113.0/30")]
log = logging.getLogger("auto_block")


class AutoBlock:
    def __init__(self, url: str, user: str, password: str, verify: bool | str = True):
        self.url = url.rstrip("/")
        self.s = requests.Session()
        self.s.verify = verify                                   # fix: never disable TLS verification
        r = self.s.post(f"{self.url}/api/fmc_platform/v1/auth/generatetoken", auth=(user, password), timeout=10)
        r.raise_for_status()
        self.dom = r.headers["DOMAIN_UUID"]
        self.s.headers["X-auth-access-token"] = r.headers["X-auth-access-token"]
        log.info("logged in to %s (domain %s)", self.url, self.dom)  # fix: never log the token

    def objects(self) -> list[dict]:
        items, offset, limit = [], 0, 25                        # fix: follow pagination
        while True:
            r = self.s.get(self.url + API.format(dom=self.dom),
                           params={"expanded": "true", "offset": offset, "limit": limit}, timeout=10)
            r.raise_for_status()
            data = r.json()
            items += data.get("items", [])
            if "next" not in data.get("paging", {}):
                return items
            offset += limit

    def add(self, ip: str) -> None:
        addr = ipaddress.ip_address(ip)                          # fix: validate and protect own space
        if any(addr in n for n in PROTECTED):
            raise ValueError(f"refusing to block protected address {ip}")
        r = self.s.post(self.url + API.format(dom=self.dom),
                        json={"name": f"{PREFIX}{ip}", "value": ip, "type": "Network"}, timeout=10)
        if r.status_code not in (201, 400) or (r.status_code == 400 and "already exists" not in r.text):
            r.raise_for_status()                                 # fix: do not ignore errors

    def purge(self, keep: set[str]) -> list[str]:
        removed = []
        for o in self.objects():
            if o["name"].startswith(PREFIX) and o.get("value") not in keep:   # fix: prefix match only
                self.s.delete(self.url + API.format(dom=self.dom) + "/" + o["id"], timeout=10).raise_for_status()
                removed.append(o["name"])
        return removed

    def sync(self, feed: list[str]) -> list[str]:
        for ip in feed:
            self.add(ip)
        return self.purge(set(feed))


def main(path: str) -> int:
    logging.basicConfig(level=logging.INFO, format="%(levelname)s %(message)s")
    with open(path, encoding="utf-8") as fh:
        feed = [ln.strip() for ln in fh if ln.strip() and not ln.startswith("#")]
    ab = AutoBlock(os.environ["FMC_URL"], os.environ["FMC_USER"], os.environ["FMC_PASS"],
                   verify=os.environ.get("FMC_CA_BUNDLE", True))
    log.info("purged: %s", ab.sync(feed))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))
