#!/usr/bin/env python3
"""Read interface configuration and counters from IOS-XE over RESTCONF and print a table.

Uses two standard YANG resources:
  /restconf/data/ietf-interfaces:interfaces        (configuration: name, description, enabled, IPv4)
  /restconf/data/ietf-interfaces:interfaces-state  (operational: oper-status, counters)

--from-file parses a saved JSON response instead of contacting a device (offline practice).

Examples
  python3 restconf_interfaces.py --host 10.0.99.11 --ca-bundle r1.pem
  python3 restconf_interfaces.py --from-file payloads/sample_interfaces_response.json
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import requests

from api_common import add_tls_args, build_session, call, credentials, explain

ACCEPT = "application/yang-data+json"


def summarize(config: dict, state: dict | None) -> list[dict]:
    """Join config and state data by interface name into flat rows."""
    states = {}
    for s in (state or {}).get("ietf-interfaces:interfaces-state", {}).get("interface", []):
        states[s["name"]] = s
    rows = []
    for intf in config.get("ietf-interfaces:interfaces", {}).get("interface", []):
        addrs = intf.get("ietf-ip:ipv4", {}).get("address", [])
        st = states.get(intf["name"], {})
        stats = st.get("statistics", {})
        rows.append({
            "name": intf["name"],
            "description": intf.get("description", ""),
            "enabled": intf.get("enabled", True),
            "ipv4": ", ".join(f"{a['ip']}/{a.get('netmask', '?')}" for a in addrs) or "-",
            "oper_status": st.get("oper-status", "n/a"),
            "in_octets": int(stats.get("in-octets", 0)),
            "out_octets": int(stats.get("out-octets", 0)),
        })
    return rows


def print_table(rows: list[dict]) -> None:
    print(f"{'Interface':<22} {'Admin':<6} {'Oper':<6} {'IPv4':<30} {'In octets':>12} {'Out octets':>12}  Description")
    for r in rows:
        admin = "up" if r["enabled"] else "down"
        print(f"{r['name']:<22} {admin:<6} {r['oper_status']:<6} {r['ipv4']:<30} "
              f"{r['in_octets']:>12} {r['out_octets']:>12}  {r['description']}")


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    src = p.add_mutually_exclusive_group(required=True)
    src.add_argument("--host", help="device management IP / name")
    src.add_argument("--from-file", type=Path, help="saved JSON response (config only)")
    p.add_argument("--port", type=int, default=443)
    p.add_argument("--json", action="store_true", help="print rows as JSON instead of a table")
    add_tls_args(p)
    args = p.parse_args(argv)

    if args.from_file:
        rows = summarize(json.loads(args.from_file.read_text(encoding="utf-8")), None)
    else:
        try:
            auth = credentials("LAB_API_USER", "LAB_API_PASSWORD")
        except RuntimeError as exc:
            print(f"error: {exc}", file=sys.stderr)
            return 2
        session = build_session(args, ACCEPT, auth)
        base = f"https://{args.host}:{args.port}/restconf/data"
        try:
            cfg = call(session, "GET", f"{base}/ietf-interfaces:interfaces", args)
            if cfg.status_code != 200:
                print(f"config request failed: {explain(cfg)}\n{cfg.text[:500]}", file=sys.stderr)
                return 1
            st = call(session, "GET", f"{base}/ietf-interfaces:interfaces-state", args)
            state = st.json() if st.status_code == 200 else None
            if state is None:
                print(f"state request: {explain(st)} - continuing without counters", file=sys.stderr)
            rows = summarize(cfg.json(), state)
        except requests.exceptions.SSLError as exc:
            print(f"TLS verification failed: {exc}\nExport the device certificate and use --ca-bundle.",
                  file=sys.stderr)
            return 1
        except requests.exceptions.RequestException as exc:
            print(f"request failed: {exc}", file=sys.stderr)
            return 1
    if args.json:
        print(json.dumps(rows, indent=2))
    else:
        print_table(rows)
    return 0


if __name__ == "__main__":
    sys.exit(main())
