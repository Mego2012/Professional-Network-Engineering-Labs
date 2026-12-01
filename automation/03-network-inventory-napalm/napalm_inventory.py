#!/usr/bin/env python3
"""Build a hardware/software inventory with NAPALM getters.

For each device in the inventory YAML the script calls the vendor-neutral
NAPALM getters `get_facts()` and `get_interfaces()` and writes:

  devices.csv     one row per device (hostname, vendor, model, serial, OS, uptime, #interfaces)
  interfaces.csv  one row per interface (device, name, up/enabled, speed, MTU, MAC, description)
  inventory.json  the combined structured data

Offline demo: --offline sample-input/napalm-getters.json supplies recorded getter
results (same structure NAPALM returns), so no device or NAPALM install is needed.

Credentials: NET_USERNAME / NET_PASSWORD (optional NET_SECRET) or getpass.
Exit codes: 0 all devices collected, 1 some failed, 2 usage error.
"""
from __future__ import annotations

import argparse
import csv
import getpass
import json
import logging
import os
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from typing import Any, Callable

import yaml

LOG = logging.getLogger("napalm_inventory")
EXIT_OK, EXIT_PARTIAL, EXIT_USAGE = 0, 1, 2
DEVICE_FIELDS = ["name", "hostname", "fqdn", "vendor", "model", "serial_number", "os_version",
                 "uptime_days", "interface_count", "interfaces_up"]
INTERFACE_FIELDS = ["device", "interface", "is_up", "is_enabled", "speed_mbps", "mtu", "mac_address", "description"]

Getter = Callable[[dict[str, Any], dict[str, str], int], dict[str, Any]]


def load_inventory(path: Path) -> list[dict[str, Any]]:
    data = yaml.safe_load(path.read_text(encoding="utf-8")) or {}
    defaults = data.get("defaults") or {}
    devices = []
    for raw in data.get("devices") or []:
        if "name" not in raw or "host" not in raw:
            raise ValueError(f"device entry needs name and host: {raw!r}")
        if "password" in raw:
            raise ValueError(f"{raw['name']}: passwords do not belong in the inventory")
        devices.append({"driver": "ios", "optional_args": {}, **defaults, **raw})
    return devices


def credentials() -> dict[str, str]:
    return {
        "username": os.environ.get("NET_USERNAME") or input("Username: "),
        "password": os.environ.get("NET_PASSWORD") or getpass.getpass("Password: "),
        "secret": os.environ.get("NET_SECRET", ""),
    }


def napalm_getter(device: dict[str, Any], creds: dict[str, str], timeout: int) -> dict[str, Any]:
    """Run the NAPALM getters against a live device (NAPALM imported lazily)."""
    from napalm import get_network_driver

    driver = get_network_driver(device["driver"])
    optional = dict(device.get("optional_args") or {})
    if creds.get("secret"):
        optional.setdefault("secret", creds["secret"])
    if "port" in device:
        optional.setdefault("port", device["port"])
    with driver(hostname=device["host"], username=creds["username"], password=creds["password"],
                timeout=timeout, optional_args=optional) as conn:
        return {"facts": conn.get_facts(), "interfaces": conn.get_interfaces()}


def offline_getter(recorded: Path) -> Getter:
    data = json.loads(recorded.read_text(encoding="utf-8"))

    def get(device: dict[str, Any], _c: dict[str, str], _t: int) -> dict[str, Any]:
        if device["name"] not in data:
            raise KeyError(f"no recorded getter data for {device['name']}")
        return data[device["name"]]
    return get


def flatten(name: str, result: dict[str, Any]) -> tuple[dict[str, Any], list[dict[str, Any]]]:
    facts, ifaces = result["facts"], result["interfaces"]
    rows = []
    for ifname in sorted(ifaces):
        i = ifaces[ifname]
        speed = i.get("speed", 0)
        rows.append({
            "device": name, "interface": ifname, "is_up": i.get("is_up"), "is_enabled": i.get("is_enabled"),
            # NAPALM >= 4 reports speed in Mbit/s as float; -1/0 means unknown
            "speed_mbps": int(speed) if speed and speed > 0 else "",
            "mtu": i.get("mtu", ""), "mac_address": i.get("mac_address", ""),
            "description": i.get("description", ""),
        })
    device_row = {
        "name": name, "hostname": facts.get("hostname", ""), "fqdn": facts.get("fqdn", ""),
        "vendor": facts.get("vendor", ""), "model": facts.get("model", ""),
        "serial_number": facts.get("serial_number", ""), "os_version": facts.get("os_version", ""),
        "uptime_days": round(float(facts.get("uptime", 0) or 0) / 86400, 1),
        "interface_count": len(rows), "interfaces_up": sum(1 for r in rows if r["is_up"]),
    }
    return device_row, rows


def collect(devices: list[dict[str, Any]], getter: Getter, creds: dict[str, str], timeout: int,
            workers: int) -> tuple[list[dict], list[dict], dict[str, str]]:
    def one(dev: dict[str, Any]) -> tuple[str, dict[str, Any] | None, str]:
        try:
            return dev["name"], getter(dev, creds, timeout), ""
        except Exception as exc:  # noqa: BLE001 - keep going with other devices
            LOG.error("%s: %s", dev["name"], exc)
            return dev["name"], None, f"{type(exc).__name__}: {exc}"

    dev_rows, if_rows, errors = [], [], {}
    with ThreadPoolExecutor(max_workers=max(1, workers)) as pool:
        for name, result, err in pool.map(one, devices):
            if result is None:
                errors[name] = err
                continue
            d, i = flatten(name, result)
            dev_rows.append(d)
            if_rows.extend(i)
    return dev_rows, if_rows, errors


def write_outputs(out: Path, dev_rows: list[dict], if_rows: list[dict], errors: dict[str, str]) -> None:
    out.mkdir(parents=True, exist_ok=True)
    for fname, fields, rows in (("devices.csv", DEVICE_FIELDS, dev_rows), ("interfaces.csv", INTERFACE_FIELDS, if_rows)):
        with (out / fname).open("w", newline="", encoding="utf-8") as fh:
            w = csv.DictWriter(fh, fieldnames=fields)
            w.writeheader()
            w.writerows(rows)
    (out / "inventory.json").write_text(
        json.dumps({"devices": dev_rows, "interfaces": if_rows, "errors": errors}, indent=2) + "\n", encoding="utf-8")


def main(argv: list[str] | None = None) -> int:
    here = Path(__file__).resolve().parent
    p = argparse.ArgumentParser(description="Network inventory from NAPALM get_facts/get_interfaces.")
    p.add_argument("-i", "--inventory", type=Path, default=here / "inventory.yml")
    p.add_argument("-o", "--output-dir", type=Path, default=here / "reports" / "output")
    p.add_argument("--offline", type=Path, metavar="JSON", help="recorded getter results instead of live devices")
    p.add_argument("-t", "--timeout", type=int, default=30)
    p.add_argument("-w", "--workers", type=int, default=5)
    p.add_argument("-v", "--verbose", action="store_true")
    args = p.parse_args(argv)
    logging.basicConfig(level=logging.DEBUG if args.verbose else logging.INFO, format="%(levelname)s %(message)s")
    try:
        devices = load_inventory(args.inventory)
    except (OSError, ValueError, yaml.YAMLError) as exc:
        LOG.error("inventory: %s", exc)
        return EXIT_USAGE
    if args.offline:
        if not args.offline.is_file():
            LOG.error("offline data not found: %s", args.offline)
            return EXIT_USAGE
        getter, creds = offline_getter(args.offline), {}
    else:
        getter, creds = napalm_getter, credentials()
    dev_rows, if_rows, errors = collect(devices, getter, creds, args.timeout, args.workers)
    write_outputs(args.output_dir, dev_rows, if_rows, errors)
    for d in dev_rows:
        print(f"{d['name']:<10} {d['vendor']:<6} {d['model']:<22} {d['serial_number']:<14} "
              f"{d['os_version'][:40]:<40} up {d['interfaces_up']}/{d['interface_count']}")
    print(f"{len(dev_rows)} device(s) collected, {len(errors)} failed -> {args.output_dir}")
    return EXIT_PARTIAL if errors else EXIT_OK


if __name__ == "__main__":
    sys.exit(main())
