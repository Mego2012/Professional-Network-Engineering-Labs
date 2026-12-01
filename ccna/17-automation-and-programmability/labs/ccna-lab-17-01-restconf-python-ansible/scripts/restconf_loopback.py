#!/usr/bin/env python3
"""Create, replace or delete a loopback interface on IOS-XE with RESTCONF.

PUT is idempotent: running the same command twice leaves the same result
(201 Created the first time, 204 No Content afterwards). DELETE removes it.

Usage:
    python3 restconf_loopback.py create --number 100 --ip 10.0.0.100 --mask 255.255.255.255
    python3 restconf_loopback.py delete --number 100
    python3 restconf_loopback.py create --number 100 --ip 10.0.0.100 --dry-run   # print JSON only
"""
from __future__ import annotations

import argparse
import ipaddress
import json

import requests

from restconf_common import fail, session, timeout


def build_body(name: str, ip: str, mask: str, description: str) -> dict:
    return {
        "ietf-interfaces:interface": {
            "name": name,
            "description": description,
            "type": "iana-if-type:softwareLoopback",
            "enabled": True,
            "ietf-ip:ipv4": {"address": [{"ip": ip, "netmask": mask}]},
        }
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("action", choices=["create", "delete"])
    parser.add_argument("--number", type=int, required=True, help="loopback number, e.g. 100")
    parser.add_argument("--ip", help="IPv4 address (create only)")
    parser.add_argument("--mask", default="255.255.255.255", help="subnet mask (default /32)")
    parser.add_argument("--description", default="Created by RESTCONF lab script")
    parser.add_argument("--dry-run", action="store_true", help="print the request without sending it")
    args = parser.parse_args()

    name = f"Loopback{args.number}"
    if args.action == "create":
        if not args.ip:
            parser.error("--ip is required for create")
        try:
            ipaddress.IPv4Interface(f"{args.ip}/{args.mask}")
        except ValueError as exc:
            parser.error(f"invalid address/mask: {exc}")
        body = build_body(name, args.ip, args.mask, args.description)
        if args.dry_run:
            print(f"PUT .../ietf-interfaces:interfaces/interface={name}")
            print(json.dumps(body, indent=2))
            return

    s, root = session()
    url = f"{root}/ietf-interfaces:interfaces/interface={name}"
    try:
        if args.action == "create":
            resp = s.put(url, json=body, timeout=timeout())
        else:
            resp = s.delete(url, timeout=timeout())
    except requests.RequestException as exc:
        raise SystemExit(f"Connection error: {exc}") from exc

    if resp.status_code not in (200, 201, 204):
        fail(resp)
    verb = {201: "created", 204: "updated/removed", 200: "ok"}[resp.status_code]
    print(f"{args.action} {name}: HTTP {resp.status_code} ({verb})")


if __name__ == "__main__":
    main()
