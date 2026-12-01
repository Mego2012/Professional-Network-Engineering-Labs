"""Shared helpers for the lab scripts: inventory loading and credential handling.

Credentials are never stored in files. They are read from environment variables
(LAB_NET_USER, LAB_NET_PASSWORD, LAB_NET_ENABLE) and, when missing and a terminal is
attached, prompted for with getpass so they are not echoed.
"""
from __future__ import annotations

import getpass
import os
import sys
from dataclasses import dataclass, field
from pathlib import Path

import yaml


@dataclass(frozen=True)
class Device:
    name: str
    host: str
    device_type: str
    groups: tuple[str, ...] = field(default_factory=tuple)


@dataclass(frozen=True)
class Credentials:
    username: str
    password: str = field(repr=False)
    secret: str = field(repr=False)


def load_inventory(path: Path, limit: list[str] | None = None) -> list[Device]:
    """Return devices from a YAML inventory, optionally filtered by name or group."""
    data = yaml.safe_load(path.read_text(encoding="utf-8")) or {}
    devices: list[Device] = []
    for name, attrs in (data.get("devices") or {}).items():
        attrs = attrs or {}
        if "host" not in attrs:
            raise ValueError(f"inventory entry {name!r} has no 'host'")
        devices.append(
            Device(
                name=name,
                host=str(attrs["host"]),
                device_type=str(attrs.get("device_type", "cisco_ios")),
                groups=tuple(attrs.get("groups") or ()),
            )
        )
    if limit:
        wanted = set(limit)
        devices = [d for d in devices if d.name in wanted or wanted.intersection(d.groups)]
    return devices


def get_credentials(interactive: bool = True) -> Credentials:
    """Read credentials from the environment, prompting only if allowed and possible."""
    username = os.environ.get("LAB_NET_USER", "")
    password = os.environ.get("LAB_NET_PASSWORD", "")
    can_prompt = interactive and sys.stdin.isatty()
    if not username:
        if not can_prompt:
            raise RuntimeError("LAB_NET_USER is not set and no terminal is available to prompt")
        username = input("Username: ").strip()
    if not password:
        if not can_prompt:
            raise RuntimeError("LAB_NET_PASSWORD is not set and no terminal is available to prompt")
        password = getpass.getpass("Password: ")
    secret = os.environ.get("LAB_NET_ENABLE") or password
    return Credentials(username=username, password=password, secret=secret)


def netmiko_params(dev: Device, creds: Credentials, timeout: int, strict_host_key: bool = True) -> dict:
    """Build Netmiko ConnectHandler arguments with explicit timeouts and host-key policy."""
    return {
        "device_type": dev.device_type,
        "host": dev.host,
        "username": creds.username,
        "password": creds.password,
        "secret": creds.secret,
        "conn_timeout": timeout,
        "auth_timeout": timeout * 2,
        "banner_timeout": timeout,
        "session_timeout": timeout * 6,
        "ssh_strict": strict_host_key,
        "system_host_keys": True,
        "fast_cli": False,
    }


def warn(message: str) -> None:
    print(f"WARNING: {message}", file=sys.stderr)
