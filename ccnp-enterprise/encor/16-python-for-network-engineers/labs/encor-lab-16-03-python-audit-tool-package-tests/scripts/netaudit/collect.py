"""Collect running configurations offline (files) or live (SSH with Netmiko, optional)."""
from __future__ import annotations

import getpass
import logging
import os
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path

LOG = logging.getLogger(__name__)


def from_directory(directory: Path) -> dict[str, str]:
    """Return {file stem: text} for every *.txt file in *directory*."""
    configs = {p.stem: p.read_text(encoding="utf-8") for p in sorted(directory.glob("*.txt"))}
    if not configs:
        raise FileNotFoundError(f"no *.txt configurations in {directory}")
    return configs


def _credentials() -> tuple[str, str]:
    user = os.environ.get("LAB_SSH_USER") or input("SSH user: ").strip()
    password = os.environ.get("LAB_SSH_PASSWORD") or getpass.getpass("SSH password: ")
    return user, password


def _fetch_one(host: str, user: str, password: str) -> str:
    from netmiko import ConnectHandler  # optional dependency, only for live mode

    params = {"device_type": "cisco_ios", "host": host, "username": user, "password": password,
              "conn_timeout": 10, "auth_timeout": 20}
    with ConnectHandler(**params) as conn:
        return conn.send_command("show running-config")


def from_devices(hosts: list[str], workers: int = 4) -> dict[str, str]:
    """Fetch configurations in parallel. A failed device is logged and skipped, never silently lost."""
    user, password = _credentials()
    results: dict[str, str] = {}
    with ThreadPoolExecutor(max_workers=workers) as pool:
        futures = {pool.submit(_fetch_one, host, user, password): host for host in hosts}
        for future in as_completed(futures):
            host = futures[future]
            try:
                results[host] = future.result()
            except Exception as exc:  # noqa: BLE001 - report every failure type per device
                LOG.error("%s: collection failed: %s", host, exc)
    return results
