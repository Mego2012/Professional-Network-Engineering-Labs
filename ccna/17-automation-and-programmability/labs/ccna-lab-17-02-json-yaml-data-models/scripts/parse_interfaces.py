#!/usr/bin/env python3
"""Join RESTCONF interface configuration and state data and report anomalies.

Offline by default: reads the sample files in ../data. With --live the same parser
reads the data from a router over RESTCONF (credentials from environment variables).

Environment variables for --live (nothing is ever stored in the repository):
    RESTCONF_HOST      router address (default 10.0.99.1)
    RESTCONF_USER      username (prompted if unset)
    RESTCONF_PASSWORD  password (prompted with getpass if unset)
    RESTCONF_VERIFY    "true" (default), path to a CA/cert PEM file, or "false" (lab only)
    RESTCONF_TIMEOUT   seconds per request (default 10)

Usage:
    python3 parse_interfaces.py                       # table from the sample files
    python3 parse_interfaces.py --format json         # normalised JSON for other tools
    python3 parse_interfaces.py --live                # same report from a live router
"""
from __future__ import annotations

import argparse
import getpass
import ipaddress
import json
import os
import sys
from pathlib import Path

DATA_DIR = Path(__file__).resolve().parent.parent / "data"
YANG_JSON = "application/yang-data+json"


def load_json(path: Path) -> dict:
    """Read a JSON file and return the parsed object (a Python dict)."""
    with path.open(encoding="utf-8") as handle:
        return json.load(handle)


def fetch_live(path: str) -> dict:
    """GET one RESTCONF resource and return the parsed JSON body."""
    import requests  # imported here so offline mode needs only the standard library

    host = os.environ.get("RESTCONF_HOST", "10.0.99.1")
    user = os.environ.get("RESTCONF_USER") or input("RESTCONF username: ")
    password = os.environ.get("RESTCONF_PASSWORD") or getpass.getpass("RESTCONF password: ")
    verify_env = os.environ.get("RESTCONF_VERIFY", "true").strip()
    verify: bool | str
    if verify_env.lower() in {"true", "1", "yes"}:
        verify = True
    elif verify_env.lower() in {"false", "0", "no"}:
        print("WARNING: TLS certificate verification is disabled (lab use only).", file=sys.stderr)
        verify = False
    else:
        verify = verify_env
    try:
        timeout = float(os.environ.get("RESTCONF_TIMEOUT", "10"))
    except ValueError:
        sys.exit("RESTCONF_TIMEOUT must be a number of seconds")
    url = f"https://{host}/restconf/data/{path}"
    try:
        resp = requests.get(url, auth=(user, password), headers={"Accept": YANG_JSON},
                            verify=verify, timeout=timeout)
    except requests.RequestException as exc:
        sys.exit(f"Connection error: {exc}")
    if resp.status_code != 200:
        sys.exit(f"HTTP {resp.status_code} {resp.reason} for {url}\n{resp.text[:300]}")
    return resp.json()


def ipv4_list(cfg: dict) -> list[str]:
    """Return addresses in CIDR notation from an ietf-ip:ipv4 container."""
    out = []
    for addr in cfg.get("ietf-ip:ipv4", {}).get("address", []):
        iface = ipaddress.IPv4Interface(f"{addr['ip']}/{addr['netmask']}")
        out.append(str(iface))
    return out


def join(config: dict, state: dict) -> list[dict]:
    """Merge configuration and operational records by interface name."""
    cfg_list = config["ietf-interfaces:interfaces"]["interface"]
    state_by_name = {s["name"]: s for s in state["ietf-interfaces:interfaces-state"]["interface"]}
    rows = []
    for cfg in cfg_list:
        st = state_by_name.get(cfg["name"], {})
        stats = st.get("statistics", {})
        row = {
            "name": cfg["name"],
            "description": cfg.get("description", ""),
            "enabled": cfg.get("enabled", False),
            "ipv4": ipv4_list(cfg),
            "admin_status": st.get("admin-status", "unknown"),
            "oper_status": st.get("oper-status", "unknown"),
            "in_errors": int(stats.get("in-errors", 0)),
            "out_errors": int(stats.get("out-errors", 0)),
        }
        row["issues"] = find_issues(row, cfg.get("type", ""))
        rows.append(row)
    return rows


def find_issues(row: dict, if_type: str) -> list[str]:
    """Return human-readable problems for one interface."""
    issues = []
    if row["admin_status"] == "up" and row["oper_status"] != "up":
        issues.append("enabled but operationally down (cable, far end, speed/duplex)")
    if row["in_errors"] or row["out_errors"]:
        issues.append(f"errors in={row['in_errors']} out={row['out_errors']}")
    if row["enabled"] and not row["ipv4"] and if_type != "iana-if-type:softwareLoopback":
        issues.append("enabled without an IPv4 address")
    return issues


def print_table(rows: list[dict]) -> None:
    header = f"{'Interface':<18} {'IPv4':<18} {'Admin':<6} {'Oper':<6} Issues"
    print(header)
    print("-" * len(header))
    for r in rows:
        ip = ", ".join(r["ipv4"]) or "-"
        print(f"{r['name']:<18} {ip:<18} {r['admin_status']:<6} {r['oper_status']:<6} {'; '.join(r['issues']) or 'ok'}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--config", type=Path, default=DATA_DIR / "interfaces.json")
    parser.add_argument("--state", type=Path, default=DATA_DIR / "interfaces-state.json")
    parser.add_argument("--format", choices=["table", "json"], default="table")
    parser.add_argument("--live", action="store_true", help="read from RESTCONF instead of files")
    args = parser.parse_args()

    if args.live:
        config = fetch_live("ietf-interfaces:interfaces")
        state = fetch_live("ietf-interfaces:interfaces-state")
    else:
        config, state = load_json(args.config), load_json(args.state)

    rows = join(config, state)
    if args.format == "json":
        print(json.dumps(rows, indent=2))
    else:
        print_table(rows)
    return 1 if any(r["issues"] for r in rows) else 0


if __name__ == "__main__":
    sys.exit(main())
