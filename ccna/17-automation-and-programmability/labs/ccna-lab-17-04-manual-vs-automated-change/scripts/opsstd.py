"""Offline logic for Lab 17-04: render the operations standard and measure compliance.

Nothing in this module talks to a device, so every function can be unit-tested
(tests/test_opsstd.py) and reused by stdctl.py (Netmiko) or compared with the
Ansible playbook in ansible/standard.yml.
"""
from __future__ import annotations

import csv
import ipaddress
import statistics
from pathlib import Path

import yaml

# Lines that may legitimately appear only once per standard key. Anything else that
# starts with one of these prefixes and is not in the rendered standard is "unexpected".
MANAGED_PREFIXES = ("ntp server ", "logging host ", "logging trap ", "snmp-server location ")
VALID_TRAP_LEVELS = {
    "emergencies", "alerts", "critical", "errors", "warnings", "notifications", "informational", "debugging",
}


def load_standard(path: str | Path) -> dict:
    with open(path, encoding="utf-8") as fh:
        return yaml.safe_load(fh)


def validate_standard(doc: dict) -> list[str]:
    """Return a list of problems; an empty list means the standard is safe to render."""
    problems: list[str] = []
    std = doc.get("standard") or {}
    for key in ("ntp_servers", "logging_hosts"):
        for value in std.get(key, []):
            try:
                ipaddress.IPv4Address(str(value))
            except ValueError:
                problems.append(f"standard.{key}: '{value}' is not an IPv4 address")
    if std.get("logging_trap") not in VALID_TRAP_LEVELS:
        problems.append(f"standard.logging_trap: '{std.get('logging_trap')}' is not a syslog level name")
    if std.get("logging_trap") == "informational":
        problems.append("standard.logging_trap: 'informational' is the IOS default and is not shown in "
                        "running-config, so compliance checks could never see it - choose another level")
    devices = doc.get("devices") or {}
    if not devices:
        problems.append("devices: at least one device is required")
    for name, dev in devices.items():
        if "host" not in dev:
            problems.append(f"devices.{name}: 'host' is missing")
        if not str(dev.get("location", "")).strip():
            problems.append(f"devices.{name}: 'location' is missing")
    return problems


def render_lines(doc: dict, device: str) -> list[str]:
    """Global-configuration lines for one device, written exactly as running-config shows them."""
    std = doc["standard"]
    dev = doc["devices"][device]
    lines: list[str] = []
    if std.get("timestamps"):
        lines.append("service timestamps log datetime msec")
    if std.get("domain_lookup") is False:
        lines.append("no ip domain lookup")
    lines.append(f"logging trap {std['logging_trap']}")
    lines += [f"logging host {h}" for h in std.get("logging_hosts", [])]
    lines.append(f"snmp-server location {dev['location']}")
    lines += [f"ntp server {s}" for s in std.get("ntp_servers", [])]
    return lines


def _global_lines(running_config: str) -> set[str]:
    return {ln.rstrip() for ln in running_config.splitlines() if ln and not ln.startswith((" ", "!"))}


def compliance(doc: dict, device: str, running_config: str) -> dict:
    """Compare one device's running-config with the standard.

    missing    - required lines that are absent (forgotten or mistyped)
    unexpected - managed lines present on the device that the standard does not contain
                 (for example a mistyped NTP address, or an old syslog server)
    """
    wanted = render_lines(doc, device)
    present = _global_lines(running_config)
    missing = [ln for ln in wanted if ln not in present]
    unexpected = sorted(ln for ln in present if ln.startswith(MANAGED_PREFIXES) and ln not in wanted)
    return {
        "device": device,
        "missing": missing,
        "unexpected": unexpected,
        "deviations": len(missing) + len(unexpected),
        "compliant": not missing and not unexpected,
    }


def read_timings(path: str | Path) -> list[dict]:
    with open(path, encoding="utf-8", newline="") as fh:
        return [{"method": r["method"], "host": r["host"], "seconds": float(r["seconds"])} for r in csv.DictReader(fh)]


def summarise(timings: list[dict], deviations: dict[str, dict[str, int]], fleet: int = 500,
              workers: int = 10) -> list[dict]:
    """Per method: mean seconds per device, error rate and a projection for a larger fleet.

    deviations maps method -> {host: number of deviations found by the compliance check}.
    Manual work is projected serially; automated work runs `workers` devices in parallel.
    """
    out = []
    for method in sorted({t["method"] for t in timings}):
        rows = [t for t in timings if t["method"] == method]
        mean = statistics.fmean(r["seconds"] for r in rows)
        devs = deviations.get(method, {})
        bad = sum(1 for r in rows if devs.get(r["host"], 0) > 0)
        parallel = 1 if method == "manual" else workers
        out.append({
            "method": method,
            "devices": len(rows),
            "mean_seconds": round(mean, 1),
            "error_rate": round(bad / len(rows), 2),
            "projected_hours": round(mean * fleet / parallel / 3600, 2),
        })
    return out
