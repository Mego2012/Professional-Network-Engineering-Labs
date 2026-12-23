#!/usr/bin/env python3
"""Interface inventory from RESTCONF ietf-interfaces JSON (encor-lab-16-02).

This script is deliberately small and uses one example of each basic Python component
so that it can be read line by line in the lab (section 8, Task 2):

  imports, a module constant, a function with type hints and a docstring, dict and list
  access, a for loop, if/elif/else, a list comprehension, f-strings, try/except, argparse
  and the ``if __name__ == "__main__"`` guard.

Offline (default): reads fixtures/R1_ietf_interfaces.json.
Live (optional):   --live https://10.0.99.11  reads the same data from an IOS XE RESTCONF
                   server. Credentials come from LAB_API_USER / LAB_API_PASSWORD or a
                   getpass prompt; the device certificate is verified (use --ca-bundle).
"""
from __future__ import annotations

import argparse
import getpass
import json
import os
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
DEFAULT_FIXTURE = HERE / "fixtures" / "R1_ietf_interfaces.json"
RESTCONF_PATH = "/restconf/data/ietf-interfaces:interfaces"
MODULE_KEY = "ietf-interfaces:interfaces"


def load_offline(path: Path) -> dict:
    """Return the parsed JSON document stored in *path*."""
    with path.open(encoding="utf-8") as handle:
        return json.load(handle)


def load_live(base_url: str, ca_bundle: str | None) -> dict:
    """GET the interface list from a RESTCONF server (optional live mode)."""
    import requests  # imported here so the offline mode needs only the standard library

    user = os.environ.get("LAB_API_USER") or input("RESTCONF user: ").strip()
    password = os.environ.get("LAB_API_PASSWORD") or getpass.getpass("RESTCONF password: ")
    resp = requests.get(
        base_url.rstrip("/") + RESTCONF_PATH,
        auth=(user, password),
        headers={"Accept": "application/yang-data+json"},
        verify=ca_bundle or True,
        timeout=(5, 30),
    )
    resp.raise_for_status()
    return resp.json()


def first_ipv4(interface: dict) -> str:
    """Return 'address/prefix' of the first IPv4 address, or '-' when there is none."""
    try:
        addr = interface["ietf-ip:ipv4"]["address"][0]
    except (KeyError, IndexError):
        return "-"
    return f"{addr['ip']}/{mask_to_prefix(addr['netmask'])}"


def mask_to_prefix(netmask: str) -> int:
    """Convert a dotted netmask such as 255.255.255.0 into a prefix length (24)."""
    return sum(bin(int(octet)).count("1") for octet in netmask.split("."))


def classify(interface: dict) -> str:
    """Return a short state label used in the report."""
    if not interface.get("enabled", True):
        return "admin-down"
    elif first_ipv4(interface) == "-":
        return "up-no-ip"
    else:
        return "up"


def build_report(document: dict, device: str) -> dict:
    """Turn the RESTCONF document into the report structure written as JSON."""
    rows = []
    for intf in document[MODULE_KEY]["interface"]:
        rows.append({
            "name": intf["name"],
            "description": intf.get("description", ""),
            "ipv4": first_ipv4(intf),
            "state": classify(intf),
        })
    down = [row["name"] for row in rows if row["state"] == "admin-down"]
    return {"device": device, "interface_count": len(rows), "admin_down": down, "interfaces": rows}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--fixture", type=Path, default=DEFAULT_FIXTURE, help="offline JSON input")
    parser.add_argument("--live", metavar="BASE_URL", help="read from RESTCONF, e.g. https://10.0.99.11")
    parser.add_argument("--ca-bundle", help="PEM file that signs the device certificate (live mode)")
    parser.add_argument("--device", default="R1", help="name written into the report")
    parser.add_argument("-o", "--output", type=Path, help="write the report to this JSON file")
    args = parser.parse_args(argv)

    try:
        document = load_live(args.live, args.ca_bundle) if args.live else load_offline(args.fixture)
        report = build_report(document, args.device)
    except (OSError, ValueError, KeyError) as exc:
        print(f"error: {exc.__class__.__name__}: {exc}", file=sys.stderr)
        return 2

    for row in report["interfaces"]:
        print(f"{row['name']:<22}{row['ipv4']:<20}{row['state']:<12}{row['description']}")
    print(f"{report['interface_count']} interfaces, admin-down: {', '.join(report['admin_down']) or 'none'}")

    if args.output:
        args.output.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
        print(f"report written to {args.output}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
