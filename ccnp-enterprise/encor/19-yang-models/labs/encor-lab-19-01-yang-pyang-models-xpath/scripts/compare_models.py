#!/usr/bin/env python3
"""Fetch one loopback through the IETF, OpenConfig and Cisco native models over RESTCONF.

Shows that three models describe the same running configuration with different
structure. Credentials: LAB_NET_USER / LAB_NET_PASSWORD (or prompt).
TLS: --ca-bundle <device-cert.pem> (or LAB_CA_BUNDLE); --insecure is a warned lab-only escape.

Examples
  python3 compare_models.py --host 10.0.99.11 --ca-bundle r1.pem --loopback 0
  python3 compare_models.py --host 10.0.99.11 --loopback 0 --dry-run
"""
from __future__ import annotations

import argparse
import getpass
import json
import os
import sys

import requests

MEDIA = "application/yang-data+json"


def model_urls(host: str, number: int) -> dict[str, str]:
    base = f"https://{host}/restconf/data"
    return {
        "IETF": f"{base}/ietf-interfaces:interfaces/interface=Loopback{number}",
        "OpenConfig": f"{base}/openconfig-interfaces:interfaces/interface=Loopback{number}",
        "Native": f"{base}/Cisco-IOS-XE-native:native/interface/Loopback={number}",
    }


def description_of(model: str, body: dict) -> str | None:
    """Extract the description leaf - its location differs per model."""
    try:
        if model == "IETF":
            return body["ietf-interfaces:interface"].get("description")
        if model == "OpenConfig":
            return body["openconfig-interfaces:interface"][0]["config"].get("description")
        return body["Cisco-IOS-XE-native:Loopback"][0].get("description")
    except (KeyError, IndexError, TypeError):
        return None


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--host", required=True)
    p.add_argument("--loopback", type=int, default=0)
    p.add_argument("--timeout", type=float, default=30.0)
    p.add_argument("--dry-run", action="store_true", help="print the URLs only")
    p.add_argument("--full", action="store_true", help="print the full JSON bodies")
    tls = p.add_mutually_exclusive_group()
    tls.add_argument("--ca-bundle")
    tls.add_argument("--insecure", action="store_true", help="disable TLS verification (lab only, warns)")
    args = p.parse_args(argv)

    urls = model_urls(args.host, args.loopback)
    if args.dry_run:
        for model, url in urls.items():
            print(f"{model:<11} GET {url}")
        return 0
    verify: bool | str = args.ca_bundle or os.environ.get("LAB_CA_BUNDLE") or True
    if args.insecure:
        print("WARNING: TLS certificate verification is DISABLED (--insecure).", file=sys.stderr)
        verify = False
    user = os.environ.get("LAB_NET_USER") or input("Username: ").strip()
    password = os.environ.get("LAB_NET_PASSWORD") or getpass.getpass("Password: ")
    session = requests.Session()
    session.auth = (user, password)
    session.headers["Accept"] = MEDIA
    session.verify = verify
    failures = 0
    for model, url in urls.items():
        try:
            resp = session.get(url, timeout=(5, args.timeout))
        except requests.exceptions.RequestException as exc:
            print(f"{model:<11} request failed: {exc}")
            failures += 1
            continue
        if resp.status_code != 200:
            print(f"{model:<11} HTTP {resp.status_code} {resp.reason}")
            failures += 1
            continue
        body = resp.json()
        print(f"{model:<11} HTTP 200  description={description_of(model, body)!r}  top-level key={next(iter(body))}")
        if args.full:
            print(json.dumps(body, indent=2))
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
