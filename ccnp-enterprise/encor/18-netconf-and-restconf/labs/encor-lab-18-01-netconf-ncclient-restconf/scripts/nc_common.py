"""Shared NETCONF helpers: credentials and a safely configured ncclient connection.

Host keys are verified against ~/.ssh/known_hosts by default (entry "[host]:830").
--no-hostkey-verify is an explicit, warned opt-out for throwaway labs.
"""
from __future__ import annotations

import argparse
import getpass
import os
import sys


def add_connection_args(p: argparse.ArgumentParser) -> None:
    p.add_argument("--host", required=True, help="device management address")
    p.add_argument("--port", type=int, default=830)
    p.add_argument("--timeout", type=int, default=30, help="connect/RPC timeout in seconds")
    p.add_argument("--no-hostkey-verify", action="store_true",
                   help="do NOT verify the SSH host key (isolated lab only, prints a warning)")


def credentials() -> tuple[str, str]:
    user = os.environ.get("LAB_NET_USER", "")
    password = os.environ.get("LAB_NET_PASSWORD", "")
    if not user or not password:
        if not sys.stdin.isatty():
            raise RuntimeError("set LAB_NET_USER and LAB_NET_PASSWORD (no terminal available to prompt)")
        user = user or input("Username: ").strip()
        password = password or getpass.getpass("Password: ")
    return user, password


def connect(args: argparse.Namespace):
    """Return an ncclient Manager (use it as a context manager)."""
    from ncclient import manager  # late import: --help and --dry-run work without ncclient

    if args.no_hostkey_verify:
        print("WARNING: SSH host key verification is DISABLED (--no-hostkey-verify). "
              "Use only in an isolated lab.", file=sys.stderr)
    user, password = credentials()
    return manager.connect(
        host=args.host,
        port=args.port,
        username=user,
        password=password,
        hostkey_verify=not args.no_hostkey_verify,
        look_for_keys=False,
        allow_agent=False,
        device_params={"name": "iosxe"},
        timeout=args.timeout,
    )


def pretty(element) -> str:
    """Pretty-print an lxml element returned by ncclient."""
    from ncclient.xml_ import to_xml

    return to_xml(element, pretty_print=True)
