#!/usr/bin/env python3
"""Run read-only commands over SSH with raw Paramiko — host-key verification done right.

Host keys
  * System and user known_hosts files are loaded (load_system_host_keys) plus an
    optional --known-hosts file.
  * Unknown host keys are REJECTED by default (paramiko.RejectPolicy): connecting
    to an unverified key is exactly what a man-in-the-middle needs.
  * --lab-trust-on-first-use switches to AutoAddPolicy and saves the key; it is
    meant for disposable lab devices only and prints a warning.

Commands are sent on an `exec` channel (one channel per command, which Cisco
IOS/IOS-XE supports). Only commands starting with 'show ' are allowed.

Offline: --offline DIR prints DIR/<command with spaces replaced by _>.txt.
Credentials: NET_USERNAME / NET_PASSWORD or getpass; SSH agent/keys are tried
when --use-keys is given.
Exit codes: 0 ok, 1 SSH/command failure, 2 usage error.
"""
from __future__ import annotations

import argparse
import getpass
import logging
import os
import sys
from pathlib import Path
from typing import Any

LOG = logging.getLogger("ssh_basics")
EXIT_OK, EXIT_FAIL, EXIT_USAGE = 0, 1, 2


def make_client(known_hosts: Path | None, trust_on_first_use: bool) -> Any:
    import paramiko

    client = paramiko.SSHClient()
    client.load_system_host_keys()            # ~/.ssh/known_hosts and /etc/ssh/ssh_known_hosts
    if known_hosts:
        if known_hosts.exists():
            client.load_host_keys(str(known_hosts))   # also the file new keys are saved to
        else:
            known_hosts.touch(mode=0o600)
            client.load_host_keys(str(known_hosts))
    if trust_on_first_use:
        LOG.warning("Accepting UNKNOWN host keys automatically (lab mode). Never use this in production: "
                    "verify the fingerprint with 'show crypto key mypubkey rsa' on the console instead.")
        client.set_missing_host_key_policy(paramiko.AutoAddPolicy())  # noqa: S507 - explicit lab-only opt-in
    else:
        client.set_missing_host_key_policy(paramiko.RejectPolicy())
    return client


def run_commands(client: Any, host: str, port: int, username: str, password: str | None, commands: list[str],
                 timeout: float, use_keys: bool) -> dict[str, str]:
    client.connect(hostname=host, port=port, username=username, password=password, timeout=timeout,
                   banner_timeout=timeout, auth_timeout=timeout, look_for_keys=use_keys, allow_agent=use_keys)
    results = {}
    try:
        for cmd in commands:
            _stdin, stdout, stderr = client.exec_command(cmd, timeout=timeout)
            out = stdout.read().decode("utf-8", errors="replace")
            err = stderr.read().decode("utf-8", errors="replace")
            status = stdout.channel.recv_exit_status()
            if status not in (0, -1) or err.strip():
                LOG.warning("%s: exit %s %s", cmd, status, err.strip())
            results[cmd] = out
    finally:
        client.close()
    return results


def validate_commands(commands: list[str]) -> list[str]:
    bad = [c for c in commands if not c.strip().lower().startswith("show ") or any(ch in c for ch in "\n\r;")]
    if bad:
        raise ValueError(f"only single 'show ...' commands are allowed: {bad}")
    return [c.strip() for c in commands]


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description="Read-only SSH commands with Paramiko and strict host-key checking.")
    p.add_argument("host", help="device address or name")
    p.add_argument("-c", "--command", action="append", help="show command to run (repeatable)")
    p.add_argument("-p", "--port", type=int, default=22)
    p.add_argument("-t", "--timeout", type=float, default=15.0)
    p.add_argument("--known-hosts", type=Path, help="extra known_hosts file (new lab keys are saved here)")
    p.add_argument("--lab-trust-on-first-use", action="store_true",
                   help="accept unknown host keys (AutoAddPolicy) - LAB ONLY")
    p.add_argument("--use-keys", action="store_true", help="try SSH agent and ~/.ssh keys before the password")
    p.add_argument("--offline", type=Path, metavar="DIR", help="print saved output instead of connecting")
    args = p.parse_args(argv)
    logging.basicConfig(level=logging.INFO, format="%(levelname)s %(message)s")
    try:
        commands = validate_commands(args.command or ["show version", "show ip interface brief"])
    except ValueError as exc:
        LOG.error("%s", exc)
        return EXIT_USAGE
    if args.offline:
        try:
            results = {c: (args.offline / f"{c.replace(' ', '_')}.txt").read_text(encoding="utf-8") for c in commands}
        except OSError as exc:
            LOG.error("%s", exc)
            return EXIT_USAGE
    else:
        user = os.environ.get("NET_USERNAME") or input("Username: ")
        pwd = os.environ.get("NET_PASSWORD") or (None if args.use_keys else getpass.getpass("Password: "))
        try:
            client = make_client(args.known_hosts, args.lab_trust_on_first_use)
            results = run_commands(client, args.host, args.port, user, pwd, commands, args.timeout, args.use_keys)
        except Exception as exc:  # noqa: BLE001 - paramiko.SSHException, socket errors, auth failures
            LOG.error("%s: %s: %s", args.host, type(exc).__name__, exc)
            if type(exc).__name__ == "SSHException" and "not found in known_hosts" in str(exc):
                LOG.error("Unknown host key. Verify the fingerprint out-of-band, then add it, e.g. "
                          "ssh-keyscan -t rsa %s >> ~/.ssh/known_hosts", args.host)
            return EXIT_FAIL
    for cmd, out in results.items():
        print(f"===== {args.host}: {cmd} =====")
        print(out.rstrip())
    return EXIT_OK


if __name__ == "__main__":
    sys.exit(main())
