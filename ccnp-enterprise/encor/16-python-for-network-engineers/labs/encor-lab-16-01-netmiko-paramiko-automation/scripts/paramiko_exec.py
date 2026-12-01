#!/usr/bin/env python3
"""Run read-only commands on one device with raw Paramiko (no Netmiko).

Shows what Netmiko hides: host-key policy, exec channels, timeouts and decoding.
Cisco IOS accepts one command per exec channel, so each command opens a new channel
on the same SSH transport.

Examples
  python3 paramiko_exec.py 10.0.99.11 "show clock" "show ip route summary"
  python3 paramiko_exec.py 10.0.99.11 "show clock" --dry-run
"""
from __future__ import annotations

import argparse
import socket
import sys

from netlab_common import get_credentials, warn


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("host", help="device IP or name")
    p.add_argument("commands", nargs="+", help="show commands to run")
    p.add_argument("-p", "--port", type=int, default=22)
    p.add_argument("-t", "--timeout", type=float, default=10.0, help="TCP/auth/banner timeout (s)")
    p.add_argument("--cmd-timeout", type=float, default=30.0, help="per-command channel timeout (s)")
    p.add_argument("--dry-run", action="store_true", help="print what would run, do not connect")
    p.add_argument("--accept-unknown-host", action="store_true",
                   help="warn instead of rejecting unknown host keys (lab only)")
    args = p.parse_args(argv)
    bad = [c for c in args.commands if not c.lower().startswith("show ")]
    if bad:
        p.error(f"only show commands are allowed: {bad}")
    return args


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    if args.dry_run:
        print(f"DRY RUN - would connect to {args.host}:{args.port} and run:")
        for c in args.commands:
            print(f"  {c}")
        return 0

    import paramiko  # imported late so --help/--dry-run work without paramiko installed

    try:
        creds = get_credentials()
    except RuntimeError as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 2
    client = paramiko.SSHClient()
    client.load_system_host_keys()  # ~/.ssh/known_hosts
    if args.accept_unknown_host:
        warn("unknown host keys will be accepted (WarningPolicy). Never do this outside an isolated lab.")
        client.set_missing_host_key_policy(paramiko.WarningPolicy())  # noqa: S507 - explicit, opt-in, warned
    else:
        client.set_missing_host_key_policy(paramiko.RejectPolicy())
    try:
        client.connect(
            args.host,
            port=args.port,
            username=creds.username,
            password=creds.password,
            timeout=args.timeout,
            auth_timeout=args.timeout,
            banner_timeout=args.timeout,
            look_for_keys=False,
            allow_agent=False,
        )
        for cmd in args.commands:
            _stdin, stdout, stderr = client.exec_command(cmd, timeout=args.cmd_timeout)
            out = stdout.read().decode("utf-8", errors="replace")
            err = stderr.read().decode("utf-8", errors="replace")
            print(f"===== {args.host}: {cmd} =====")
            print(out.rstrip())
            if err.strip():
                print(err.rstrip(), file=sys.stderr)
        return 0
    except paramiko.BadHostKeyException as exc:
        print(f"HOST KEY MISMATCH for {args.host} - possible MITM, aborting: {exc}", file=sys.stderr)
        return 3
    except paramiko.SSHException as exc:
        print(f"SSH error: {exc} (unknown host key? add it to known_hosts after verifying)", file=sys.stderr)
        return 1
    except (socket.timeout, OSError) as exc:
        print(f"connection failed: {exc}", file=sys.stderr)
        return 1
    finally:
        client.close()


if __name__ == "__main__":
    sys.exit(main())
