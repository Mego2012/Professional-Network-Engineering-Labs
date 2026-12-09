#!/usr/bin/env python3
"""Validate a YAML device inventory and print it grouped by site (or export JSON).

Checks: required keys, unique hostnames, valid and unique management IPs, management
IP inside the site's management subnet, known roles. Exit code 1 if any check fails,
so the script can run as a gate in a pipeline (Lab 17-03).

Usage:
    python3 inventory_report.py                         # uses ../data/inventory.yaml
    python3 inventory_report.py --json > inventory.json # YAML -> JSON conversion
"""
from __future__ import annotations

import argparse
import ipaddress
import json
import sys
from collections import defaultdict
from pathlib import Path

import yaml

DATA_DIR = Path(__file__).resolve().parent.parent / "data"
REQUIRED = ("hostname", "mgmt_ip", "platform", "role", "site")
ROLES = {"wan-edge", "branch-edge", "core", "distribution", "access"}


def load_inventory(path: Path) -> dict:
    """Parse YAML safely: yaml.safe_load builds only plain Python objects."""
    with path.open(encoding="utf-8") as handle:
        data = yaml.safe_load(handle)
    if not isinstance(data, dict) or "devices" not in data:
        raise ValueError(f"{path}: top level must be a mapping with a 'devices' list")
    return data


def validate(inv: dict) -> list[str]:
    """Return a list of error strings (empty list = inventory is valid)."""
    errors: list[str] = []
    sites = {name: ipaddress.ip_network(s["mgmt_subnet"]) for name, s in inv.get("sites", {}).items()}
    seen_host: set[str] = set()
    seen_ip: dict[str, str] = {}
    for i, dev in enumerate(inv["devices"], 1):
        label = dev.get("hostname", f"device #{i}")
        missing = [k for k in REQUIRED if k not in dev]
        if missing:
            errors.append(f"{label}: missing keys {missing}")
            continue
        if dev["hostname"] in seen_host:
            errors.append(f"{label}: duplicate hostname")
        seen_host.add(dev["hostname"])
        try:
            ip = ipaddress.ip_address(dev["mgmt_ip"])
        except ValueError:
            errors.append(f"{label}: invalid mgmt_ip {dev['mgmt_ip']!r}")
            continue
        if str(ip) in seen_ip:
            errors.append(f"{label}: mgmt_ip {ip} already used by {seen_ip[str(ip)]}")
        seen_ip[str(ip)] = label
        subnet = sites.get(dev["site"])
        if subnet is None:
            errors.append(f"{label}: unknown site {dev['site']!r}")
        elif ip not in subnet:
            errors.append(f"{label}: mgmt_ip {ip} is outside site {dev['site']} subnet {subnet}")
        if dev["role"] not in ROLES:
            errors.append(f"{label}: unknown role {dev['role']!r}")
    return errors


def print_by_site(inv: dict) -> None:
    by_site: dict[str, list[dict]] = defaultdict(list)
    for dev in inv["devices"]:
        by_site[dev.get("site", "?")].append(dev)
    for site in sorted(by_site):
        print(f"Site {site}:")
        for dev in sorted(by_site[site], key=lambda d: d.get("hostname", "")):
            ifaces = len(dev.get("interfaces", []))
            print(f"  {dev.get('hostname', '?'):<10} {dev.get('mgmt_ip', '?'):<14} "
                  f"{dev.get('platform', '?'):<9} {dev.get('role', '?'):<12} {ifaces} interfaces")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--file", type=Path, default=DATA_DIR / "inventory.yaml")
    parser.add_argument("--json", action="store_true", help="print the inventory as JSON")
    args = parser.parse_args()
    try:
        inv = load_inventory(args.file)
    except (OSError, ValueError, yaml.YAMLError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1
    if args.json:
        print(json.dumps(inv, indent=2))
    else:
        print_by_site(inv)
    errors = validate(inv)
    for err in errors:
        print(f"INVALID: {err}", file=sys.stderr)
    print(f"{len(inv['devices'])} devices, {len(errors)} problem(s)", file=sys.stderr)
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
