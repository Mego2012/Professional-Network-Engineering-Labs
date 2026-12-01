#!/usr/bin/env python3
"""List or download YANG modules from a device with NETCONF <get-schema> (RFC 6022).

Downloading from the device guarantees you read exactly the revision it runs.
Host keys are verified against ~/.ssh/known_hosts unless --no-hostkey-verify (warned).

Examples
  python3 get_schema.py --host 10.0.99.11 --list --grep openconfig-interfaces
  python3 get_schema.py --host 10.0.99.11 --module ietf-interfaces --module ietf-ip --out-dir ../models/device
  pyang -f tree -p ../models/device ../models/device/ietf-interfaces.yang ../models/device/ietf-ip.yang
"""
from __future__ import annotations

import argparse
import getpass
import os
import re
import sys
from pathlib import Path

SCHEMAS_FILTER = """
<netconf-state xmlns="urn:ietf:params:xml:ns:yang:ietf-netconf-monitoring">
  <schemas/>
</netconf-state>
"""
NS = {"m": "urn:ietf:params:xml:ns:yang:ietf-netconf-monitoring"}
SAFE_NAME = re.compile(r"^[A-Za-z0-9_.-]+$")


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--host", required=True)
    p.add_argument("--port", type=int, default=830)
    p.add_argument("--timeout", type=int, default=60)
    p.add_argument("--list", action="store_true", help="list advertised schemas")
    p.add_argument("--grep", help="filter the list")
    p.add_argument("--module", action="append", default=[], help="module to download (repeatable)")
    p.add_argument("--out-dir", type=Path, default=Path("models_from_device"))
    p.add_argument("--no-hostkey-verify", action="store_true", help="lab only; prints a warning")
    args = p.parse_args(argv)
    if not args.list and not args.module:
        p.error("use --list and/or --module")
    bad = [m for m in args.module if not SAFE_NAME.match(m)]
    if bad:
        p.error(f"invalid module names: {bad}")

    from ncclient import manager

    if args.no_hostkey_verify:
        print("WARNING: SSH host key verification is DISABLED.", file=sys.stderr)
    user = os.environ.get("LAB_NET_USER") or input("Username: ").strip()
    password = os.environ.get("LAB_NET_PASSWORD") or getpass.getpass("Password: ")
    try:
        with manager.connect(host=args.host, port=args.port, username=user, password=password,
                             hostkey_verify=not args.no_hostkey_verify, look_for_keys=False,
                             allow_agent=False, device_params={"name": "iosxe"}, timeout=args.timeout) as m:
            if args.list:
                reply = m.get(filter=("subtree", SCHEMAS_FILTER))
                seen = set()
                for schema in reply.data_ele.findall(".//m:schema", NS):
                    ident = schema.findtext("m:identifier", namespaces=NS)
                    ver = schema.findtext("m:version", namespaces=NS)
                    if (ident, ver) in seen or (args.grep and args.grep not in ident):
                        continue
                    seen.add((ident, ver))
                    print(f"{ident}@{ver}")
                print(f"{len(seen)} schema(s)", file=sys.stderr)
            if args.module:
                args.out_dir.mkdir(parents=True, exist_ok=True)
                for mod in args.module:
                    text = m.get_schema(mod).data
                    dest = args.out_dir / f"{mod}.yang"
                    dest.write_text(text, encoding="utf-8")
                    print(f"saved {dest}")
    except Exception as exc:  # noqa: BLE001 - surface connection and rpc errors
        print(f"NETCONF error: {type(exc).__name__}: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
