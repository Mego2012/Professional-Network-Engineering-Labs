#!/usr/bin/env python3
"""Create, update, show or delete a loopback interface over RESTCONF (ietf-interfaces).

Method choice (RFC 8040):
  create  -> PUT    .../interface=LoopbackN   201 Created, or 204 if it already existed (replaced)
  update  -> PATCH  .../interface=LoopbackN   204 (merge: only the given leaves change)
  show    -> GET    .../interface=LoopbackN   200 or 404
  delete  -> DELETE .../interface=LoopbackN   204 or 404

--dry-run prints the method, URL and JSON body without sending anything.

Examples
  python3 restconf_loopback.py --host 10.0.99.11 create --number 100 --ip 10.100.100.1 \\
      --mask 255.255.255.255 --description "Created by RESTCONF" --dry-run
  python3 restconf_loopback.py --host 10.0.99.11 --ca-bundle r1.pem update --number 100 --description "new text"
"""
from __future__ import annotations

import argparse
import ipaddress
import json
import sys
from urllib.parse import quote

import requests

from api_common import add_tls_args, build_session, call, credentials, explain

MEDIA = "application/yang-data+json"


def loopback_body(number: int, ip: str | None, mask: str | None, description: str | None,
                  full: bool) -> dict:
    intf: dict = {"name": f"Loopback{number}"}
    if full:
        intf["type"] = "iana-if-type:softwareLoopback"
        intf["enabled"] = True
    if description is not None:
        intf["description"] = description
    if ip:
        intf["ietf-ip:ipv4"] = {"address": [{"ip": ip, "netmask": mask}]}
    return {"ietf-interfaces:interface": intf}


def parse_args(argv: list[str] | None) -> argparse.Namespace:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--host", required=True)
    p.add_argument("--port", type=int, default=443)
    p.add_argument("--dry-run", action="store_true")
    add_tls_args(p)
    sub = p.add_subparsers(dest="action", required=True)
    for name in ("create", "update", "show", "delete"):
        sp = sub.add_parser(name)
        sp.add_argument("--number", type=int, required=True, help="loopback number 0-2147483647")
        # also accepted after the action; SUPPRESS keeps the global value when omitted here
        sp.add_argument("--dry-run", action="store_true", default=argparse.SUPPRESS)
        if name in ("create", "update"):
            sp.add_argument("--ip")
            sp.add_argument("--mask", default="255.255.255.255")
            sp.add_argument("--description")
    args = p.parse_args(argv)
    if not 0 <= args.number <= 2147483647:
        p.error("--number out of range")
    if getattr(args, "ip", None):
        try:
            ipaddress.IPv4Interface(f"{args.ip}/{args.mask}")
        except ValueError as exc:
            p.error(f"invalid IPv4 address/mask: {exc}")
    if args.action == "create" and not args.ip:
        p.error("create requires --ip")
    return args


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    name = f"Loopback{args.number}"
    url = (f"https://{args.host}:{args.port}/restconf/data/"
           f"ietf-interfaces:interfaces/interface={quote(name, safe='')}")
    method = {"create": "PUT", "update": "PATCH", "show": "GET", "delete": "DELETE"}[args.action]
    body = None
    if args.action in ("create", "update"):
        body = loopback_body(args.number, args.ip, args.mask, args.description, full=args.action == "create")

    if args.dry_run:
        print(f"DRY RUN: {method} {url}")
        if body:
            print(json.dumps(body, indent=2))
        return 0

    try:
        auth = credentials("LAB_API_USER", "LAB_API_PASSWORD")
    except RuntimeError as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 2
    session = build_session(args, MEDIA, auth)
    headers = {"Content-Type": MEDIA} if body else {}
    try:
        resp = call(session, method, url, args, json=body, headers=headers)
    except requests.exceptions.RequestException as exc:
        print(f"request failed: {exc}", file=sys.stderr)
        return 1
    print(f"{method} {name}: {explain(resp)}")
    if resp.status_code == 200 and resp.text:
        print(json.dumps(resp.json(), indent=2))
    elif resp.status_code >= 400 and resp.text:
        # RESTCONF errors come back as {"ietf-restconf:errors": {"error": [...]}}
        try:
            for err in resp.json().get("ietf-restconf:errors", {}).get("error", []):
                print(f"  {err.get('error-tag')}: {err.get('error-message', '')} {err.get('error-path', '')}")
        except ValueError:
            print(resp.text[:500])
    ok = resp.status_code in (200, 201, 204) or (args.action == "delete" and resp.status_code == 404)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
