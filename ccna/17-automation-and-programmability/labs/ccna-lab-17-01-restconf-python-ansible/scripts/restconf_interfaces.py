#!/usr/bin/env python3
"""Read the hostname and interfaces of an IOS-XE router over RESTCONF.

Uses the YANG models Cisco-IOS-XE-native (hostname) and ietf-interfaces
(configured interfaces with IPv4 addresses). Read-only: safe to run at any time.

Usage:
    export RESTCONF_HOST=10.0.99.1 RESTCONF_USER=netadmin
    read -rs RESTCONF_PASSWORD && export RESTCONF_PASSWORD
    python3 restconf_interfaces.py            # table output
    python3 restconf_interfaces.py --json     # raw JSON from the device
"""
from __future__ import annotations

import argparse
import ipaddress
import json

import requests

from restconf_common import fail, session, timeout


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--json", action="store_true", help="print the raw JSON response")
    args = parser.parse_args()

    s, root = session()
    try:
        host_resp = s.get(f"{root}/Cisco-IOS-XE-native:native/hostname", timeout=timeout())
        intf_resp = s.get(f"{root}/ietf-interfaces:interfaces", timeout=timeout())
    except requests.RequestException as exc:
        raise SystemExit(f"Connection error: {exc}") from exc

    for resp in (host_resp, intf_resp):
        if resp.status_code != 200:
            fail(resp)

    hostname = host_resp.json().get("Cisco-IOS-XE-native:hostname", "?")
    interfaces = intf_resp.json().get("ietf-interfaces:interfaces", {}).get("interface", [])

    if args.json:
        print(json.dumps(intf_resp.json(), indent=2))
        return

    print(f"Device: {hostname}  ({len(interfaces)} configured interfaces)")
    print(f"{'Interface':<22}{'Enabled':<9}{'IPv4 address':<20}Description")
    for intf in interfaces:
        addrs = intf.get("ietf-ip:ipv4", {}).get("address", [])
        ipv4 = ", ".join(str(ipaddress.IPv4Interface(f"{a['ip']}/{a['netmask']}")) for a in addrs) or "-"
        print(f"{intf['name']:<22}{str(intf.get('enabled', '?')):<9}{ipv4:<20}{intf.get('description', '')}")


if __name__ == "__main__":
    main()
