#!/usr/bin/env python3
"""Read the same YANG data over RESTCONF that nc_get.py reads over NETCONF.

Examples
  python3 restconf_read.py --host 10.0.99.11 --ca-bundle r1.pem \\
      --path "ietf-interfaces:interfaces/interface=Loopback200"
  python3 restconf_read.py --host 10.0.99.11 --ca-bundle r1.pem \\
      --path "Cisco-IOS-XE-native:native/ntp" --xml
"""
from __future__ import annotations

import argparse
import getpass
import os
import sys

import requests


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--host", required=True)
    p.add_argument("--path", required=True, help="path below /restconf/data/ (list keys URL-encoded)")
    p.add_argument("--xml", action="store_true", help="request application/yang-data+xml")
    p.add_argument("--depth", type=int, help="RESTCONF depth query parameter")
    p.add_argument("--timeout", type=float, default=30.0)
    tls = p.add_mutually_exclusive_group()
    tls.add_argument("--ca-bundle", help="PEM file to trust (exported device certificate)")
    tls.add_argument("--insecure", action="store_true", help="disable TLS verification (lab only, warns)")
    args = p.parse_args(argv)

    verify: bool | str = args.ca_bundle or os.environ.get("LAB_CA_BUNDLE") or True
    if args.insecure:
        print("WARNING: TLS certificate verification is DISABLED (--insecure).", file=sys.stderr)
        verify = False
    user = os.environ.get("LAB_NET_USER") or input("Username: ").strip()
    password = os.environ.get("LAB_NET_PASSWORD") or getpass.getpass("Password: ")
    media = "application/yang-data+xml" if args.xml else "application/yang-data+json"
    params = {"depth": args.depth} if args.depth else None
    url = f"https://{args.host}/restconf/data/{args.path}"
    try:
        resp = requests.get(url, auth=(user, password), headers={"Accept": media}, params=params,
                            verify=verify, timeout=(5, args.timeout))
    except requests.exceptions.RequestException as exc:
        print(f"request failed: {exc}", file=sys.stderr)
        return 1
    print(f"GET {url} -> {resp.status_code} {resp.reason}", file=sys.stderr)
    print(resp.text)
    return 0 if resp.status_code == 200 else 1


if __name__ == "__main__":
    sys.exit(main())
