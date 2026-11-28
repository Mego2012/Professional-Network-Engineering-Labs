#!/usr/bin/env python3
"""Change configuration over NETCONF using the candidate datastore and a confirmed commit.

Workflow (candidate available):
  lock candidate -> discard-changes -> edit-config -> validate -> commit confirmed (timeout)
  -> verify with get-config -> confirming commit -> unlock
If the candidate datastore is not enabled, the script falls back to editing running
(writable-running) only when --allow-running is given.

The default is a dry run that prints the rendered XML. Use --commit to apply.

Examples
  python3 nc_edit_config.py --host 10.0.99.11 loopback --number 200 --ip 10.200.200.1 --description "via NETCONF"
  python3 nc_edit_config.py --host 10.0.99.11 --commit loopback --number 200 --ip 10.200.200.1 --description "via NETCONF"
  python3 nc_edit_config.py --host 10.0.99.11 --commit remove-loopback --number 200
  python3 nc_edit_config.py --host 10.0.99.11 --commit ntp --ip 10.0.99.50
"""
from __future__ import annotations

import argparse
import ipaddress
import sys
from pathlib import Path
from string import Template
from xml.sax.saxutils import escape

from nc_common import add_connection_args, connect, pretty

HERE = Path(__file__).resolve().parent
CANDIDATE_CAP = "urn:ietf:params:netconf:capability:candidate:1.0"
CONFIRMED_CAP = "urn:ietf:params:netconf:capability:confirmed-commit:1.0"


def render(template: str, **values: str) -> str:
    text = (HERE / "templates" / template).read_text(encoding="utf-8")
    return Template(text).substitute({k: escape(str(v)) for k, v in values.items()})


def build_payload(args: argparse.Namespace) -> tuple[str, str]:
    """Return (config_xml, verification subtree filter)."""
    if args.change in ("loopback", "remove-loopback"):
        verify = (f'<interfaces xmlns="urn:ietf:params:xml:ns:yang:ietf-interfaces"><interface>'
                  f"<name>Loopback{args.number}</name></interface></interfaces>")
        if args.change == "loopback":
            return render("loopback_merge.xml", number=args.number, ip=args.ip,
                          netmask=args.netmask, description=args.description), verify
        return render("loopback_remove.xml", number=args.number), verify
    verify = '<native xmlns="http://cisco.com/ns/yang/Cisco-IOS-XE-native"><ntp/></native>'
    return render("ntp_server_merge.xml", ip=args.ip), verify


def parse_args(argv: list[str] | None) -> argparse.Namespace:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    add_connection_args(p)
    p.add_argument("--commit", action="store_true", help="apply the change (default: dry run)")
    p.add_argument("--confirm-timeout", type=int, default=120, help="seconds before automatic rollback")
    p.add_argument("--allow-running", action="store_true",
                   help="edit running directly if the candidate datastore is not available")
    sub = p.add_subparsers(dest="change", required=True)
    lo = sub.add_parser("loopback", help="create/merge a loopback (ietf-interfaces)")
    lo.add_argument("--number", type=int, required=True)
    lo.add_argument("--ip", required=True)
    lo.add_argument("--netmask", default="255.255.255.255")
    lo.add_argument("--description", default="configured via NETCONF")
    rm = sub.add_parser("remove-loopback", help="remove a loopback (operation=remove)")
    rm.add_argument("--number", type=int, required=True)
    ntp = sub.add_parser("ntp", help="add an NTP server (Cisco-IOS-XE-native)")
    ntp.add_argument("--ip", required=True)
    args = p.parse_args(argv)
    if getattr(args, "ip", None):
        try:
            ipaddress.IPv4Address(args.ip)
            if args.change == "loopback":
                ipaddress.IPv4Interface(f"{args.ip}/{args.netmask}")
        except ValueError as exc:
            p.error(f"invalid address: {exc}")
    return args


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    config_xml, verify_filter = build_payload(args)
    if not args.commit:
        print("DRY RUN - rendered <edit-config> payload:\n")
        print(config_xml)
        return 0
    try:
        with connect(args) as m:
            caps = set(m.server_capabilities)
            if CANDIDATE_CAP in caps:
                with m.locked("candidate"):
                    m.discard_changes()
                    m.edit_config(target="candidate", config=config_xml)
                    m.validate(source="candidate")
                    if CONFIRMED_CAP in caps:
                        m.commit(confirmed=True, timeout=str(args.confirm_timeout))
                        print(f"confirmed commit sent - device rolls back in {args.confirm_timeout}s unless confirmed")
                    else:
                        m.commit()
                    result = m.get_config(source="running", filter=("subtree", verify_filter))
                    print(pretty(result.data_ele))
                    if CONFIRMED_CAP in caps:
                        m.commit()  # confirming commit
                        print("change confirmed")
            elif args.allow_running:
                print("candidate datastore not available - editing running (no rollback safety net)")
                m.edit_config(target="running", config=config_xml)
                result = m.get_config(source="running", filter=("subtree", verify_filter))
                print(pretty(result.data_ele))
            else:
                print("candidate datastore not enabled on the device. Configure "
                      "'netconf-yang feature candidate-datastore' or re-run with --allow-running.",
                      file=sys.stderr)
                return 2
    except Exception as exc:  # noqa: BLE001 - rpc-error details are in the exception text
        print(f"NETCONF change failed: {type(exc).__name__}: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
