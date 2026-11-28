#!/usr/bin/env python3
"""Open a NETCONF session and list the server's capabilities (the <hello> exchange).

Examples
  python3 nc_capabilities.py --host 10.0.99.11
  python3 nc_capabilities.py --host 10.0.99.11 --grep openconfig
  python3 nc_capabilities.py --host 10.0.99.11 --protocol-only
"""
from __future__ import annotations

import argparse
import sys
from urllib.parse import parse_qs, urlparse

from nc_common import add_connection_args, connect


def describe(cap: str) -> str:
    """Turn 'http://...?module=ietf-interfaces&revision=2014-05-08' into 'ietf-interfaces@2014-05-08'."""
    q = parse_qs(urlparse(cap).query)
    if "module" in q:
        rev = q.get("revision", ["?"])[0]
        return f"{q['module'][0]}@{rev}"
    return cap


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    add_connection_args(p)
    p.add_argument("--grep", help="only show capabilities containing this text")
    p.add_argument("--protocol-only", action="store_true", help="only urn:ietf:params:netconf capabilities")
    args = p.parse_args(argv)
    try:
        with connect(args) as m:
            caps = sorted(m.server_capabilities)
            print(f"session-id {m.session_id}, {len(caps)} capabilities")
    except Exception as exc:  # noqa: BLE001 - report connection/auth/host-key errors clearly
        print(f"NETCONF connection failed: {type(exc).__name__}: {exc}", file=sys.stderr)
        return 1
    for cap in caps:
        if args.protocol_only and not cap.startswith("urn:ietf:params:netconf"):
            continue
        if args.grep and args.grep.lower() not in cap.lower():
            continue
        print(f"  {describe(cap)}")
    names = " ".join(caps)
    for feature in (":candidate", ":confirmed-commit", ":validate", ":xpath", ":writable-running"):
        print(f"{feature:<20} {'yes' if feature in names else 'no'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
