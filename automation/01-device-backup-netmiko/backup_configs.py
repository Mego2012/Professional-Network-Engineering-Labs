#!/usr/bin/env python3
"""Concurrent configuration backups for Cisco (and other Netmiko-supported) devices.

Reads a YAML inventory, connects to every device in parallel with Netmiko,
captures the running configuration, strips volatile lines (timestamps, byte
counts) so that consecutive backups diff cleanly, and writes one file per device:

    <output-dir>/<YYYYmmdd-HHMMSS>/<HOSTNAME>.cfg   # immutable, timestamped run
    <output-dir>/latest/<HOSTNAME>.cfg              # always the newest copy

With --git the output directory is a Git repository and every run that changes
`latest/` becomes one commit, which gives you a free change history.

Offline demo (no devices): --offline sample-input/running-configs reads
<HOSTNAME>.cfg files from that directory instead of connecting over SSH.

Credentials come from NET_USERNAME / NET_PASSWORD (and optional NET_SECRET for
enable mode) or are prompted for with getpass. They are never written to disk.

Exit codes: 0 = all devices backed up, 1 = at least one device failed,
2 = usage / inventory error.
"""
from __future__ import annotations

import argparse
import getpass
import logging
import os
import re
import shutil
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor, as_completed
from dataclasses import dataclass, field
from datetime import datetime
from pathlib import Path
from typing import Callable

import yaml

LOG = logging.getLogger("backup")

# Command that prints the full configuration, per Netmiko device_type.
BACKUP_COMMANDS = {
    "cisco_ios": "show running-config",
    "cisco_xe": "show running-config",
    "cisco_nxos": "show running-config",
    "cisco_asa": "show running-config",
    "arista_eos": "show running-config",
    "juniper_junos": "show configuration | display set",
}

# Lines that change on every capture and would create noise in diffs/Git history.
VOLATILE_PATTERNS = [
    re.compile(r"^Building configuration\.\.\.\s*$"),
    re.compile(r"^Current configuration\s*:\s*\d+ bytes\s*$"),
    re.compile(r"^! Last configuration change at .*$"),
    re.compile(r"^! NVRAM config last updated at .*$"),
    re.compile(r"^! No configuration change since last restart\s*$"),
    re.compile(r"^ntp clock-period \d+\s*$"),
]

EXIT_OK, EXIT_PARTIAL, EXIT_USAGE = 0, 1, 2


class InventoryError(ValueError):
    """Raised when the inventory file is missing or malformed."""


@dataclass
class Device:
    name: str
    host: str
    device_type: str = "cisco_ios"
    port: int = 22
    groups: list[str] = field(default_factory=list)


@dataclass
class Credentials:
    username: str
    password: str
    secret: str = ""


@dataclass
class BackupResult:
    device: str
    ok: bool
    path: Path | None = None
    error: str = ""
    seconds: float = 0.0


def load_inventory(path: Path) -> list[Device]:
    """Parse the inventory YAML (a `defaults` mapping plus a `devices` list)."""
    if not path.is_file():
        raise InventoryError(f"inventory file not found: {path}")
    data = yaml.safe_load(path.read_text(encoding="utf-8")) or {}
    if not isinstance(data, dict) or not isinstance(data.get("devices"), list):
        raise InventoryError(f"{path}: expected a mapping with a 'devices' list")
    defaults = data.get("defaults") or {}
    devices: list[Device] = []
    seen: set[str] = set()
    for idx, raw in enumerate(data["devices"], 1):
        if not isinstance(raw, dict) or "name" not in raw or "host" not in raw:
            raise InventoryError(f"{path}: device #{idx} needs 'name' and 'host'")
        if any(k in raw for k in ("password", "secret")):
            raise InventoryError(f"{path}: device {raw['name']} contains a secret; use environment variables")
        merged = {**defaults, **raw}
        if merged["name"] in seen:
            raise InventoryError(f"{path}: duplicate device name {merged['name']}")
        seen.add(merged["name"])
        devices.append(Device(
            name=str(merged["name"]),
            host=str(merged["host"]),
            device_type=str(merged.get("device_type", "cisco_ios")),
            port=int(merged.get("port", 22)),
            groups=list(merged.get("groups", [])),
        ))
    return devices


def filter_devices(devices: list[Device], group: str | None, names: list[str] | None) -> list[Device]:
    selected = devices
    if group:
        selected = [d for d in selected if group in d.groups]
    if names:
        wanted = set(names)
        selected = [d for d in selected if d.name in wanted]
    return selected


def get_credentials() -> Credentials:
    """Read credentials from the environment, prompting only for what is missing."""
    username = os.environ.get("NET_USERNAME") or input("Username: ")
    password = os.environ.get("NET_PASSWORD") or getpass.getpass("Password: ")
    secret = os.environ.get("NET_SECRET", "")
    return Credentials(username=username, password=password, secret=secret)


def clean_config(text: str) -> str:
    """Remove volatile lines and trailing whitespace; always end with a newline."""
    kept = []
    for line in text.replace("\r\n", "\n").split("\n"):
        line = line.rstrip()
        if any(p.match(line) for p in VOLATILE_PATTERNS):
            continue
        kept.append(line)
    while kept and not kept[0].strip():
        kept.pop(0)
    while kept and not kept[-1].strip():
        kept.pop()
    return "\n".join(kept) + "\n"


def fetch_via_netmiko(device: Device, creds: Credentials, timeout: int) -> str:
    """Connect with Netmiko and return the raw running configuration."""
    from netmiko import ConnectHandler  # lazy import: offline mode/tests need no Netmiko

    params = {
        "device_type": device.device_type,
        "host": device.host,
        "port": device.port,
        "username": creds.username,
        "password": creds.password,
        "secret": creds.secret,
        "conn_timeout": timeout,
        "auth_timeout": timeout,
        "banner_timeout": timeout,
        "fast_cli": False,
    }
    command = BACKUP_COMMANDS.get(device.device_type, "show running-config")
    with ConnectHandler(**params) as conn:
        if creds.secret and not conn.check_enable_mode():
            conn.enable()
        return conn.send_command(command, read_timeout=timeout * 4)


def make_offline_fetcher(directory: Path) -> Callable[[Device, Credentials, int], str]:
    """Return a fetcher that reads <name>.cfg from a directory (demo/test mode)."""
    def fetch(device: Device, _creds: Credentials, _timeout: int) -> str:
        path = directory / f"{device.name}.cfg"
        if not path.is_file():
            raise FileNotFoundError(f"offline config not found: {path}")
        return path.read_text(encoding="utf-8")
    return fetch


def backup_device(device: Device, creds: Credentials, run_dir: Path, latest_dir: Path,
                  fetcher: Callable[[Device, Credentials, int], str], timeout: int) -> BackupResult:
    start = time.monotonic()
    try:
        config = clean_config(fetcher(device, creds, timeout))
        if len(config.strip()) == 0:
            raise ValueError("device returned an empty configuration")
        target = run_dir / f"{device.name}.cfg"
        target.write_text(config, encoding="utf-8")
        (latest_dir / f"{device.name}.cfg").write_text(config, encoding="utf-8")
        LOG.info("%-12s backed up (%d lines) -> %s", device.name, config.count("\n"), target)
        return BackupResult(device.name, True, target, seconds=time.monotonic() - start)
    except Exception as exc:  # noqa: BLE001 - one bad device must not stop the run
        LOG.error("%-12s FAILED: %s", device.name, exc)
        return BackupResult(device.name, False, error=f"{type(exc).__name__}: {exc}",
                            seconds=time.monotonic() - start)


def run_backups(devices: list[Device], creds: Credentials, output_dir: Path,
                fetcher: Callable[[Device, Credentials, int], str], workers: int = 5,
                timeout: int = 30, stamp: str | None = None) -> list[BackupResult]:
    stamp = stamp or datetime.now().strftime("%Y%m%d-%H%M%S")
    run_dir = output_dir / stamp
    latest_dir = output_dir / "latest"
    run_dir.mkdir(parents=True, exist_ok=True)
    latest_dir.mkdir(parents=True, exist_ok=True)
    results: list[BackupResult] = []
    with ThreadPoolExecutor(max_workers=max(1, workers)) as pool:
        futures = [pool.submit(backup_device, d, creds, run_dir, latest_dir, fetcher, timeout) for d in devices]
        for fut in as_completed(futures):
            results.append(fut.result())
    return sorted(results, key=lambda r: r.device)


def git_commit(repo: Path, message: str) -> bool:
    """Commit the contents of `repo` (initialising it if needed). Returns True if a commit was made."""
    git = shutil.which("git")
    if not git:
        LOG.warning("git not found in PATH; skipping commit")
        return False
    env = {**os.environ}
    env.setdefault("GIT_AUTHOR_NAME", "netbackup")
    env.setdefault("GIT_AUTHOR_EMAIL", "netbackup@localhost")
    env.setdefault("GIT_COMMITTER_NAME", env["GIT_AUTHOR_NAME"])
    env.setdefault("GIT_COMMITTER_EMAIL", env["GIT_AUTHOR_EMAIL"])

    def git_run(*args: str) -> subprocess.CompletedProcess:
        return subprocess.run([git, "-C", str(repo), *args], capture_output=True, text=True,
                              timeout=60, env=env, check=False)

    if not (repo / ".git").exists():
        git_run("init", "-q")
    git_run("add", "latest")
    if git_run("diff", "--cached", "--quiet").returncode == 0:
        LOG.info("git: no configuration changes since the last commit")
        return False
    result = git_run("commit", "-q", "-m", message)
    if result.returncode != 0:
        LOG.error("git commit failed: %s", result.stderr.strip())
        return False
    LOG.info("git: committed '%s'", message)
    return True


def build_parser() -> argparse.ArgumentParser:
    here = Path(__file__).resolve().parent
    p = argparse.ArgumentParser(description="Back up device configurations concurrently with Netmiko.")
    p.add_argument("-i", "--inventory", type=Path, default=here / "inventory.yml", help="inventory YAML file")
    p.add_argument("-o", "--output-dir", type=Path, default=here / "backups" / "output", help="backup root directory")
    p.add_argument("-g", "--group", help="only devices in this inventory group")
    p.add_argument("-d", "--device", action="append", help="only this device (repeatable)")
    p.add_argument("-w", "--workers", type=int, default=5, help="parallel SSH sessions (default 5)")
    p.add_argument("-t", "--timeout", type=int, default=30, help="connect/auth timeout in seconds (default 30)")
    p.add_argument("--offline", type=Path, metavar="DIR", help="read <HOSTNAME>.cfg from DIR instead of SSH")
    p.add_argument("--git", action="store_true", help="commit latest/ in the output directory to Git")
    p.add_argument("--dry-run", action="store_true", help="show what would be backed up and exit")
    p.add_argument("-v", "--verbose", action="store_true", help="debug logging")
    return p


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    logging.basicConfig(level=logging.DEBUG if args.verbose else logging.INFO,
                        format="%(asctime)s %(levelname)-7s %(message)s")
    try:
        devices = filter_devices(load_inventory(args.inventory), args.group, args.device)
    except (InventoryError, yaml.YAMLError) as exc:
        LOG.error("%s", exc)
        return EXIT_USAGE
    if not devices:
        LOG.error("no devices matched the selection")
        return EXIT_USAGE
    if args.dry_run:
        for d in devices:
            print(f"would back up {d.name:<12} {d.host:<15} {d.device_type}")
        return EXIT_OK

    if args.offline:
        if not args.offline.is_dir():
            LOG.error("offline directory not found: %s", args.offline)
            return EXIT_USAGE
        creds = Credentials("offline", "")
        fetcher = make_offline_fetcher(args.offline)
    else:
        creds = get_credentials()
        fetcher = fetch_via_netmiko

    results = run_backups(devices, creds, args.output_dir, fetcher, args.workers, args.timeout)
    ok = [r for r in results if r.ok]
    failed = [r for r in results if not r.ok]
    print(f"\nBackup summary: {len(ok)} succeeded, {len(failed)} failed, output in {args.output_dir}")
    for r in failed:
        print(f"  FAILED {r.device}: {r.error}")
    if args.git and ok:
        git_commit(args.output_dir, f"Config backup {datetime.now():%Y-%m-%d %H:%M} ({len(ok)} devices)")
    return EXIT_OK if not failed else EXIT_PARTIAL


if __name__ == "__main__":
    sys.exit(main())
