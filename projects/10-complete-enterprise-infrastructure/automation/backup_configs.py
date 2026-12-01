#!/usr/bin/env python3
"""Back up running configurations of the project 10 Cisco devices.

Runs on SRV-AAA01 (10.0.110.11) from cron. For each device in the inventory it
opens an SSH session with Netmiko, captures ``show running-config``, removes the
volatile header lines, and writes ``<backup_dir>/<host>.cfg``. If ``backup_dir``
is a Git working tree, the changed files are committed so every change has a
timestamped, diff-able history.

Credentials are never stored: the username comes from ``NET_BACKUP_USER`` and
the password from ``NET_BACKUP_PASSWORD`` (or an interactive getpass prompt).
Use a dedicated TACACS+ account that is authorised only for ``show`` commands.

Usage:
    NET_BACKUP_USER=svc-backup python3 backup_configs.py --backup-dir /srv/netbackup
    python3 backup_configs.py --dry-run          # list what would be backed up
"""
from __future__ import annotations

import argparse
import getpass
import os
import re
import subprocess
import sys
from pathlib import Path

INVENTORY: dict[str, str] = {
    "HQ-R1": "10.0.0.1",
    "HQ-CSW1": "10.0.0.2",
    "HQ-CSW2": "10.0.0.3",
    "HQ-DSW1": "10.0.0.4",
    "HQ-DSW2": "10.0.0.5",
    "HQ-SSW1": "10.0.0.6",
    "HQ-ASW1": "10.0.99.11",
    "BR1-R1": "10.1.0.1",
    "BR1-SW1": "10.1.99.11",
    "BR2-R1": "10.2.0.1",
    "BR2-SW1": "10.2.99.11",
}

VOLATILE = re.compile(r"^(Building configuration|Current configuration|! Last configuration change|! NVRAM config last updated)")


def clean(config: str) -> str:
    """Drop lines that change on every capture so diffs only show real changes."""
    lines = [ln for ln in config.splitlines() if not VOLATILE.match(ln)]
    return "\n".join(lines).strip() + "\n"


def fetch(host: str, address: str, username: str, password: str) -> str:
    """Return the cleaned running configuration of one device."""
    from netmiko import ConnectHandler  # imported lazily so --dry-run works without netmiko

    params = {
        "device_type": "cisco_ios",
        "host": address,
        "username": username,
        "password": password,
        "fast_cli": False,
        "conn_timeout": 15,
    }
    with ConnectHandler(**params) as conn:
        output = conn.send_command("show running-config", read_timeout=60)
    if f"hostname {host}" not in output:
        raise RuntimeError(f"{host}: unexpected output (hostname line missing)")
    return clean(output)


def git_commit(directory: Path) -> None:
    """Commit changes if the backup directory is a Git working tree."""
    if not (directory / ".git").is_dir():
        return
    subprocess.run(["git", "-C", str(directory), "add", "-A"], check=True)
    status = subprocess.run(["git", "-C", str(directory), "status", "--porcelain"],
                            check=True, capture_output=True, text=True)
    if status.stdout.strip():
        subprocess.run(["git", "-C", str(directory), "commit", "-q", "-m", "Automated config backup"], check=True)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--backup-dir", type=Path, default=Path("/srv/netbackup"))
    parser.add_argument("--only", nargs="*", help="limit to these hostnames")
    parser.add_argument("--dry-run", action="store_true", help="show targets, connect to nothing")
    args = parser.parse_args(argv)

    targets = {h: a for h, a in INVENTORY.items() if not args.only or h in args.only}
    if args.dry_run:
        for host, address in targets.items():
            print(f"would back up {host} ({address}) -> {args.backup_dir / (host + '.cfg')}")
        return 0

    username = os.environ.get("NET_BACKUP_USER") or input("Username: ")
    password = os.environ.get("NET_BACKUP_PASSWORD") or getpass.getpass("Password: ")
    args.backup_dir.mkdir(parents=True, exist_ok=True)

    failures = 0
    for host, address in targets.items():
        try:
            (args.backup_dir / f"{host}.cfg").write_text(fetch(host, address, username, password), encoding="utf-8")
            print(f"OK    {host}")
        except Exception as exc:  # noqa: BLE001 - report and continue with the next device
            failures += 1
            print(f"FAIL  {host}: {exc}", file=sys.stderr)
    git_commit(args.backup_dir)
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
