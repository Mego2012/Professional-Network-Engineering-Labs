#!/usr/bin/env python3
"""Render a validated campus-vlans JSON instance into IOS XE switch configuration (encor-lab-19-02).

The point: once data follows a YANG model, any tool can consume it - this renderer, RESTCONF,
NETCONF or a controller - and validation happens before anything touches a device.
Usage: render_ios.py -m models/campus-vlans.yang instances/hq-campus.json
"""
from __future__ import annotations

import argparse
import ipaddress
import json
import sys
from pathlib import Path

import yang_json_check as ycheck


def render(doc: dict) -> str:
    campus = doc["campus-vlans:campus"]
    stp = campus.get("stp", {})
    vids = ",".join(str(v["id"]) for v in campus.get("vlan", []))
    lines = [f"! generated from campus-vlans instance for site {campus['site']}",
             f"spanning-tree mode {stp.get('mode', 'rapid-pvst')}"]
    if stp.get("mode", "rapid-pvst") == "rapid-pvst" and vids:
        lines.append(f"spanning-tree vlan {vids} priority {stp.get('priority', 32768)}")
    snoop = [str(v["id"]) for v in campus.get("vlan", []) if v.get("dhcp-snooping", False)]
    for vlan in campus.get("vlan", []):
        lines += [f"vlan {vlan['id']}", f" name {vlan['name']}"]
        if vlan.get("status", "active") == "suspended":
            lines.append(" state suspend")
    if snoop:
        lines += ["ip dhcp snooping", f"ip dhcp snooping vlan {','.join(snoop)}"]
    for vlan in campus.get("vlan", []):
        if "gateway" in vlan and "prefix-length" in vlan:
            mask = ipaddress.ip_network(f"0.0.0.0/{vlan['prefix-length']}").netmask
            lines += [f"interface Vlan{vlan['id']}", f" description {vlan['name']} gateway",
                      f" ip address {vlan['gateway']} {mask}", " no shutdown"]
        for port in vlan.get("member-ports", []):
            lines += [f"interface {port}", " switchport mode access", f" switchport access vlan {vlan['id']}"]
    return "\n".join(lines) + "\n"


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("-m", "--module", type=Path, default=Path(__file__).resolve().parent.parent / "models" / "campus-vlans.yang")
    parser.add_argument("instance", type=Path)
    args = parser.parse_args(argv)
    schema = ycheck.Schema([args.module])
    doc = json.loads(args.instance.read_text(encoding="utf-8"))
    errors = ycheck.validate(schema, doc)
    if errors:
        print("refusing to render an invalid instance:\n  " + "\n  ".join(errors), file=sys.stderr)
        return 1
    print(render(doc), end="")
    return 0


if __name__ == "__main__":
    sys.exit(main())
