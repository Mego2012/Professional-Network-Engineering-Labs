#!/usr/bin/env python3
"""RESTCONF (RFC 8040) client for Cisco IOS-XE using the ietf-interfaces YANG model.

Sub-commands
  list                       GET  /restconf/data/ietf-interfaces:interfaces
  get NAME                   GET  /restconf/data/ietf-interfaces:interfaces/interface=NAME
  create-loopback N ...      PUT  /restconf/data/ietf-interfaces:interfaces/interface=LoopbackN  (idempotent)
  delete-loopback N          DELETE the same resource (only Loopback interfaces may be deleted)
  save                       POST /restconf/operations/cisco-ia:save-config  (copy run start)

Safety: --dry-run prints the request instead of sending it; TLS certificates are
verified by default (--ca-bundle for a private CA); --insecure disables
verification for throw-away labs only and prints a warning. Every request has a
(connect, read) timeout. Credentials: RESTCONF_USERNAME / RESTCONF_PASSWORD
(falls back to NET_USERNAME / NET_PASSWORD) or getpass.

Offline: --offline sample-input/interfaces.json answers requests from a local
file and changes nothing.

Exit codes: 0 success, 1 HTTP/connection error, 2 usage error.
"""
from __future__ import annotations

import argparse
import getpass
import ipaddress
import json
import logging
import os
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Any
from urllib.parse import quote

LOG = logging.getLogger("restconf")
EXIT_OK, EXIT_HTTP, EXIT_USAGE = 0, 1, 2
MEDIA = "application/yang-data+json"
IF_PATH = "data/ietf-interfaces:interfaces"


@dataclass
class FakeResponse:
    status_code: int
    payload: Any = None

    @property
    def ok(self) -> bool:
        return 200 <= self.status_code < 300

    @property
    def text(self) -> str:
        return json.dumps(self.payload) if self.payload is not None else ""

    def json(self) -> Any:
        return self.payload


class OfflineSession:
    """Minimal stand-in for requests.Session backed by a JSON file (read-only)."""

    def __init__(self, data_file: Path):
        self.data = json.loads(data_file.read_text(encoding="utf-8"))
        self.sent: list[tuple[str, str, Any]] = []

    def request(self, method: str, url: str, json: Any = None, **_kw: Any) -> FakeResponse:  # noqa: A002
        self.sent.append((method, url, json))
        interfaces = self.data["ietf-interfaces:interfaces"]["interface"]
        if method == "GET" and url.endswith(IF_PATH):
            return FakeResponse(200, self.data)
        if "interface=" in url:
            name = url.rsplit("interface=", 1)[1].replace("%2F", "/")
            match = [i for i in interfaces if i["name"] == name]
            if method == "GET":
                return FakeResponse(200, {"ietf-interfaces:interface": match}) if match else FakeResponse(404)
            if method == "PUT":
                return FakeResponse(204 if match else 201)
            if method == "DELETE":
                return FakeResponse(204) if match else FakeResponse(404)
        if method == "POST" and "save-config" in url:
            return FakeResponse(200, {"cisco-ia:output": {"result": "Save running-config successful"}})
        return FakeResponse(400)


class RestconfClient:
    def __init__(self, host: str, session: Any, port: int = 443, timeout: tuple[float, float] = (5, 30),
                 verify: bool | str = True, dry_run: bool = False):
        self.base = f"https://{host}:{port}/restconf"
        self.session = session
        self.timeout = timeout
        self.verify = verify
        self.dry_run = dry_run

    def _request(self, method: str, path: str, body: Any = None) -> Any:
        url = f"{self.base}/{path}"
        if self.dry_run and method != "GET":
            print(f"DRY-RUN {method} {url}")
            if body is not None:
                print(json.dumps(body, indent=2))
            return None
        LOG.debug("%s %s", method, url)
        resp = self.session.request(method, url, json=body, timeout=self.timeout, verify=self.verify,
                                    headers={"Accept": MEDIA, "Content-Type": MEDIA})
        if not resp.ok:
            raise RuntimeError(f"{method} {url} -> HTTP {resp.status_code}: {resp.text[:300]}")
        return resp.json() if resp.text else None

    def list_interfaces(self) -> list[dict[str, Any]]:
        data = self._request("GET", IF_PATH) or {}
        return data.get("ietf-interfaces:interfaces", {}).get("interface", [])

    def get_interface(self, name: str) -> dict[str, Any]:
        data = self._request("GET", f"{IF_PATH}/interface={quote(name, safe='')}") or {}
        items = data.get("ietf-interfaces:interface", [])
        return items[0] if isinstance(items, list) and items else items

    def create_loopback(self, number: int, ip: str, netmask: str, description: str) -> None:
        name = f"Loopback{number}"
        body = {"ietf-interfaces:interface": {
            "name": name, "description": description, "type": "iana-if-type:softwareLoopback", "enabled": True,
            "ietf-ip:ipv4": {"address": [{"ip": ip, "netmask": netmask}]},
        }}
        self._request("PUT", f"{IF_PATH}/interface={name}", body)

    def delete_loopback(self, number: int) -> None:
        self._request("DELETE", f"{IF_PATH}/interface=Loopback{number}")

    def save_config(self) -> Any:
        return self._request("POST", "operations/cisco-ia:save-config")


def make_live_session(user: str, password: str) -> Any:
    import requests

    s = requests.Session()
    s.auth = (user, password)
    return s


def resolve_verify(ca_bundle: Path | None, insecure: bool) -> bool | str:
    if insecure:
        LOG.warning("TLS certificate verification is DISABLED (--insecure). Use only in an isolated lab; "
                    "credentials could be intercepted by a man-in-the-middle.")
        import urllib3

        urllib3.disable_warnings(urllib3.exceptions.InsecureRequestWarning)
        return False
    return str(ca_bundle) if ca_bundle else True


def print_table(interfaces: list[dict[str, Any]]) -> None:
    print(f"{'Interface':<24} {'Enabled':<8} {'IPv4':<20} Description")
    for i in interfaces:
        addrs = i.get("ietf-ip:ipv4", {}).get("address", [])
        ipv4 = ", ".join(f"{a['ip']}/{ipaddress.IPv4Network('0.0.0.0/' + a['netmask']).prefixlen}" for a in addrs)
        print(f"{i['name']:<24} {str(i.get('enabled', '')):<8} {ipv4 or '-':<20} {i.get('description', '')}")


def build_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(description="IOS-XE RESTCONF client (ietf-interfaces).")
    p.add_argument("--host", default=os.environ.get("RESTCONF_HOST", "10.0.99.1"))
    p.add_argument("--port", type=int, default=443)
    p.add_argument("--ca-bundle", type=Path, help="PEM CA bundle that signed the device certificate")
    p.add_argument("--insecure", action="store_true", help="disable TLS verification (lab only, prints warning)")
    p.add_argument("--connect-timeout", type=float, default=5.0)
    p.add_argument("--read-timeout", type=float, default=30.0)
    p.add_argument("--offline", type=Path, metavar="JSON", help="answer requests from a local JSON file")
    p.add_argument("--dry-run", action="store_true", help="print changing requests instead of sending them")
    p.add_argument("--json", action="store_true", help="print raw JSON instead of a table")
    p.add_argument("-v", "--verbose", action="store_true")
    sub = p.add_subparsers(dest="command", required=True)
    sub.add_parser("list", help="list all interfaces")
    g = sub.add_parser("get", help="show one interface")
    g.add_argument("name")
    c = sub.add_parser("create-loopback", help="create or update LoopbackN")
    c.add_argument("number", type=int)
    c.add_argument("--ip", required=True)
    c.add_argument("--netmask", default="255.255.255.255")
    c.add_argument("--description", default="Created by restconf_client.py")
    d = sub.add_parser("delete-loopback", help="delete LoopbackN")
    d.add_argument("number", type=int)
    sub.add_parser("save", help="copy running-config to startup-config")
    return p


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    logging.basicConfig(level=logging.DEBUG if args.verbose else logging.INFO, format="%(levelname)s %(message)s")
    if args.command == "create-loopback":
        try:
            ipaddress.IPv4Interface(f"{args.ip}/{args.netmask}")
        except ValueError as exc:
            LOG.error("invalid address: %s", exc)
            return EXIT_USAGE
    if args.command in ("create-loopback", "delete-loopback") and not 0 <= args.number <= 2147483647:
        LOG.error("loopback number out of range")
        return EXIT_USAGE
    if args.offline:
        session: Any = OfflineSession(args.offline)
        verify: bool | str = True
    else:
        user = os.environ.get("RESTCONF_USERNAME") or os.environ.get("NET_USERNAME") or input("Username: ")
        pwd = os.environ.get("RESTCONF_PASSWORD") or os.environ.get("NET_PASSWORD") or getpass.getpass("Password: ")
        verify = resolve_verify(args.ca_bundle, args.insecure)
        session = make_live_session(user, pwd)
    client = RestconfClient(args.host, session, args.port, (args.connect_timeout, args.read_timeout),
                            verify, args.dry_run)
    try:
        if args.command == "list":
            data = client.list_interfaces()
            print(json.dumps(data, indent=2)) if args.json else print_table(data)
        elif args.command == "get":
            data = client.get_interface(args.name)
            print(json.dumps(data, indent=2)) if args.json else print_table([data])
        elif args.command == "create-loopback":
            client.create_loopback(args.number, args.ip, args.netmask, args.description)
            if not args.dry_run:
                LOG.info("Loopback%d configured with %s %s", args.number, args.ip, args.netmask)
        elif args.command == "delete-loopback":
            client.delete_loopback(args.number)
            if not args.dry_run:
                LOG.info("Loopback%d deleted", args.number)
        elif args.command == "save":
            result = client.save_config()
            if result is not None:
                LOG.info("%s", result)
    except Exception as exc:  # noqa: BLE001 - requests exceptions, HTTP errors -> exit 1
        LOG.error("%s", exc)
        return EXIT_HTTP
    return EXIT_OK


if __name__ == "__main__":
    sys.exit(main())
