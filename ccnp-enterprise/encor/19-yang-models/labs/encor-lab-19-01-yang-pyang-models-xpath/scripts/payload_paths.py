#!/usr/bin/env python3
"""Flatten a YANG-modelled JSON payload (RFC 7951) into instance paths - offline.

For every leaf the script prints:
  * an XPath-style instance path with list keys as predicates
  * the value
and, with --restconf, the RESTCONF data-resource path of each leaf.

List keys are not in the JSON itself, so pass them with --key list=leaf (repeatable);
'interface=name', 'address=ip', 'server=address' and 'subinterface=index' are built in.

Examples
  python3 payload_paths.py ../examples/ietf-interfaces-loopback0.json
  python3 payload_paths.py ../examples/openconfig-interfaces-loopback0.json --restconf
  python3 payload_paths.py ../examples/acme-ntp-instance.json --key server=address
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from urllib.parse import quote

DEFAULT_KEYS = {"interface": "name", "address": "ip", "server": "address", "subinterface": "index",
                "Loopback": "name", "GigabitEthernet": "name"}


def split_module(name: str, current: str | None) -> tuple[str, str | None]:
    """Return (display name, module) for a JSON member; members inherit their parent's module."""
    if ":" in name:
        module, local = name.split(":", 1)
        return f"{module}:{local}", module
    return name, current


def walk(node, xpath: str, rc: str, module: str | None, keys: dict[str, str], out: list):
    if isinstance(node, dict):
        for raw, value in node.items():
            disp, mod = split_module(raw, module)
            local = disp.split(":", 1)[-1]
            rc_seg = disp if mod != module else local  # RFC 8040: qualify only when the module changes
            if isinstance(value, list) and value and isinstance(value[0], dict):
                key = keys.get(local)
                for entry in value:
                    if key and key in entry:
                        kval = str(entry[key])
                        pred = f"[{key}='{kval}']"
                        walk(entry, f"{xpath}/{disp}{pred}", f"{rc}/{rc_seg}={quote(kval, safe='')}", mod, keys, out)
                    else:
                        walk(entry, f"{xpath}/{disp}", f"{rc}/{rc_seg}", mod, keys, out)
            else:
                walk(value, f"{xpath}/{disp}", f"{rc}/{rc_seg}", mod, keys, out)
    else:
        out.append((xpath, rc, node))


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("file", type=Path, help="JSON payload encoded per RFC 7951")
    p.add_argument("--key", action="append", default=[], help="list=keyleaf (repeatable)")
    p.add_argument("--restconf", action="store_true", help="also print RESTCONF data-resource paths")
    args = p.parse_args(argv)
    keys = dict(DEFAULT_KEYS)
    for item in args.key:
        lst, sep, leaf = item.partition("=")
        if not sep:
            p.error(f"--key must be list=leaf, got {item!r}")
        keys[lst] = leaf
    try:
        data = json.loads(args.file.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 2
    rows: list = []
    walk(data, "", "/restconf/data", None, keys, rows)
    for xpath, rc, value in rows:
        print(f"{xpath} = {json.dumps(value)}")
        if args.restconf:
            print(f"    RESTCONF: {rc}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
