#!/usr/bin/env python3
"""Retrieve data over NETCONF with <get-config> or <get>, using subtree or XPath filters.

Examples
  python3 nc_get.py --host 10.0.99.11 --subtree filters/ietf_interface_gi1.xml
  python3 nc_get.py --host 10.0.99.11 --subtree filters/native_hostname_ntp.xml --source candidate
  python3 nc_get.py --host 10.0.99.11 --oper --subtree filters/oper_interface_stats.xml
  python3 nc_get.py --host 10.0.99.11 --xpath "/if:interfaces/if:interface[if:name='Loopback0']" \\
      --ns if=urn:ietf:params:xml:ns:yang:ietf-interfaces
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

from nc_common import add_connection_args, connect, pretty


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    add_connection_args(p)
    flt = p.add_mutually_exclusive_group(required=True)
    flt.add_argument("--subtree", type=Path, help="file containing a subtree filter")
    flt.add_argument("--xpath", help="XPath expression (server must advertise :xpath)")
    p.add_argument("--ns", action="append", default=[],
                   help="prefix=namespace-URI used in --xpath (repeatable)")
    p.add_argument("--source", default="running", choices=["running", "candidate", "startup"])
    p.add_argument("--oper", action="store_true", help="use <get> (config + operational state)")
    args = p.parse_args(argv)

    if args.subtree:
        filter_spec = ("subtree", args.subtree.read_text(encoding="utf-8"))
    else:
        namespaces = {}
        for item in args.ns:
            prefix, sep, uri = item.partition("=")
            if not sep or not prefix or not uri:
                p.error(f"--ns must be prefix=URI, got {item!r}")
            namespaces[prefix] = uri
        # ncclient accepts (namespaces_dict, xpath) for prefixed XPath filters
        filter_spec = ("xpath", (namespaces, args.xpath)) if namespaces else ("xpath", args.xpath)
    try:
        with connect(args) as m:
            if args.oper:
                reply = m.get(filter=filter_spec)
            else:
                reply = m.get_config(source=args.source, filter=filter_spec)
    except Exception as exc:  # noqa: BLE001 - surface rpc-error / transport errors to the user
        print(f"NETCONF request failed: {type(exc).__name__}: {exc}", file=sys.stderr)
        return 1
    print(pretty(reply.data_ele))
    return 0


if __name__ == "__main__":
    sys.exit(main())
