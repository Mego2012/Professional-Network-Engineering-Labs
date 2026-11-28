#!/usr/bin/env python3
"""List network devices from a Catalyst Center (DNA Center) Intent API - optional sandbox exercise.

Requires a Catalyst Center you are allowed to use, e.g. a Cisco DevNet sandbox reservation.
Connection details come from the environment:
  CC_URL       base URL, e.g. https://<sandbox-host>      (no trailing slash)
  CC_USER      API user
  CC_PASSWORD  API password (or you are prompted)

Flow: POST /dna/system/api/v1/auth/token (Basic) -> token; then
      GET /dna/intent/api/v1/network-device?offset=N&limit=M with X-Auth-Token, paginating.

Examples
  python3 catalyst_center_inventory.py --dry-run
  python3 catalyst_center_inventory.py --page-size 100 --csv devices.csv
"""
from __future__ import annotations

import argparse
import csv
import os
import sys
from pathlib import Path

import requests

from api_common import add_tls_args, build_session, call, credentials, explain

FIELDS = ["hostname", "managementIpAddress", "platformId", "softwareVersion", "role", "reachabilityStatus"]


def get_token(session: requests.Session, base: str, auth: tuple[str, str], args: argparse.Namespace) -> str:
    resp = call(session, "POST", f"{base}/dna/system/api/v1/auth/token", args, auth=auth)
    if resp.status_code != 200:
        raise RuntimeError(f"token request failed: {explain(resp)}")
    return resp.json()["Token"]


def iter_devices(session: requests.Session, base: str, args: argparse.Namespace):
    offset = 1  # Catalyst Center pagination is 1-based
    while True:
        resp = call(session, "GET", f"{base}/dna/intent/api/v1/network-device", args,
                    params={"offset": offset, "limit": args.page_size})
        if resp.status_code != 200:
            raise RuntimeError(f"device list failed at offset {offset}: {explain(resp)}")
        page = resp.json().get("response", [])
        yield from page
        if len(page) < args.page_size:
            return
        offset += args.page_size


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--page-size", type=int, default=100, help="1-500 (API maximum is 500)")
    p.add_argument("--csv", type=Path, help="also write the inventory to this CSV file")
    p.add_argument("--dry-run", action="store_true", help="show the calls that would be made")
    add_tls_args(p)
    args = p.parse_args(argv)
    if not 1 <= args.page_size <= 500:
        p.error("--page-size must be 1-500")
    base = os.environ.get("CC_URL", "").rstrip("/")
    if args.dry_run:
        shown = base or "<CC_URL not set>"
        print(f"DRY RUN:\n  POST {shown}/dna/system/api/v1/auth/token  (Basic auth)\n"
              f"  GET  {shown}/dna/intent/api/v1/network-device?offset=1&limit={args.page_size}  (X-Auth-Token)")
        return 0
    if not base.startswith("https://"):
        print("error: set CC_URL to the https:// base URL of your Catalyst Center", file=sys.stderr)
        return 2
    try:
        auth = credentials("CC_USER", "CC_PASSWORD")
        session = build_session(args, "application/json")
        session.headers["X-Auth-Token"] = get_token(session, base, auth, args)
        devices = list(iter_devices(session, base, args))
    except (RuntimeError, requests.exceptions.RequestException, KeyError, ValueError) as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 1
    print(f"{'Hostname':<32} {'Mgmt IP':<16} {'Platform':<18} {'Version':<10} Reachability")
    for d in devices:
        print(f"{str(d.get('hostname')):<32} {str(d.get('managementIpAddress')):<16} "
              f"{str(d.get('platformId')):<18} {str(d.get('softwareVersion')):<10} {d.get('reachabilityStatus')}")
    print(f"{len(devices)} device(s)")
    if args.csv:
        with args.csv.open("w", newline="", encoding="utf-8") as fh:
            writer = csv.DictWriter(fh, fieldnames=FIELDS, extrasaction="ignore")
            writer.writeheader()
            writer.writerows(devices)
        print(f"written {args.csv}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
