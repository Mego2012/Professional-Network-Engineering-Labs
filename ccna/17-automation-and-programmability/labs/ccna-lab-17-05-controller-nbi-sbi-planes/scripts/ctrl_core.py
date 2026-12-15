"""Offline core of the Lab 17-05 mock controller: intent validation, rendering and planning.

The controller keeps *intent* (what the network should do) and turns it into per-device
CLI commands. This module has no network code, so it is fully unit-tested.

Intent document:
    {"ntp": {"servers": ["10.0.99.123"]},
     "segments": {"APP": {"device": "R2", "prefix": "10.0.30.0/24", "loopback": 30}}}
"""
from __future__ import annotations

import ipaddress
import re

MANAGED_TAG = "managed by controller"
NAME_RE = re.compile(r"^[A-Z][A-Z0-9-]{0,15}$")


def empty_intent() -> dict:
    return {"ntp": {"servers": []}, "segments": {}}


def validate_ntp(body: dict) -> list[str]:
    servers = body.get("servers")
    if not isinstance(servers, list) or not servers:
        return ["'servers' must be a non-empty list of IPv4 addresses"]
    errors = []
    for s in servers:
        try:
            ipaddress.IPv4Address(str(s))
        except ValueError:
            errors.append(f"'{s}' is not an IPv4 address")
    return errors


def validate_segment(name: str, body: dict, intent: dict, inventory: dict) -> list[str]:
    """Check one segment against naming rules, the inventory, the pool and existing segments."""
    errors = []
    if not NAME_RE.match(name):
        errors.append("segment name must be 1-16 characters, upper-case letters, digits or '-', starting with a letter")
    if body.get("device") not in inventory["devices"]:
        errors.append(f"unknown device '{body.get('device')}'")
    loopback = body.get("loopback")
    if not isinstance(loopback, int) or isinstance(loopback, bool) or not 1 <= loopback <= 999:
        errors.append("'loopback' must be an integer 1-999")
    try:
        net = ipaddress.IPv4Network(str(body.get("prefix")), strict=True)
    except ValueError:
        return errors + [f"'prefix' {body.get('prefix')!r} is not an IPv4 network (host bits must be zero)"]
    if not 24 <= net.prefixlen <= 30:
        errors.append("'prefix' length must be /24 to /30")
    if not net.subnet_of(ipaddress.IPv4Network(inventory["segment_pool"])):
        errors.append(f"'prefix' {net} is outside the segment pool {inventory['segment_pool']}")
    for r in inventory.get("reserved", []):
        if net.overlaps(ipaddress.IPv4Network(r)):
            errors.append(f"'prefix' {net} overlaps reserved range {r}")
    for other, seg in intent["segments"].items():
        if other == name:
            continue
        if net.overlaps(ipaddress.IPv4Network(seg["prefix"])):
            errors.append(f"'prefix' {net} overlaps segment {other} ({seg['prefix']})")
        if seg["device"] == body.get("device") and seg["loopback"] == loopback:
            errors.append(f"Loopback{loopback} on {seg['device']} is already used by segment {other}")
    return errors


def render(device: str, intent: dict) -> dict[str, list[str]]:
    """Desired configuration for one device: {parent: [children]}, '' holds global lines."""
    blocks: dict[str, list[str]] = {"": [f"ntp server {s}" for s in intent["ntp"]["servers"]]}
    for name, seg in sorted(intent["segments"].items()):
        if seg["device"] != device:
            continue
        net = ipaddress.IPv4Network(seg["prefix"])
        gateway = next(net.hosts())
        blocks[f"interface Loopback{seg['loopback']}"] = [
            f"description SEGMENT {name} - {MANAGED_TAG}",
            f"ip address {gateway} {net.netmask}",
            "ip ospf network point-to-point",
            "ip ospf 1 area 0",
        ]
    return blocks


def parse_running(text: str) -> dict[str, list[str]]:
    """Split a running-config into {parent: [children]}; top-level lines without children go under ''."""
    blocks: dict[str, list[str]] = {"": []}
    parent = ""
    for raw in text.splitlines():
        line = raw.rstrip()
        if not line or line.startswith("!") or line == "end":
            parent = ""
            continue
        if line.startswith(" "):
            if parent:
                blocks[parent].append(line.strip())
            continue
        if line.startswith("interface ") or line.startswith("router ") or line.startswith("line "):
            parent = line
            blocks.setdefault(parent, [])
        else:
            parent = ""
            blocks[""].append(line)
    return blocks


def plan(device: str, intent: dict, running_text: str) -> list[str]:
    """CLI commands that move the device from its running-config to the intent (empty = compliant)."""
    desired = render(device, intent)
    current = parse_running(running_text)
    commands: list[str] = []
    for line in desired[""]:
        if line not in current[""]:
            commands.append(line)
    for line in current[""]:
        if line.startswith("ntp server ") and line not in desired[""]:
            commands.append(f"no {line}")
    for parent, children in desired.items():
        if not parent:
            continue
        have = current.get(parent)
        missing = [c for c in children if have is None or c not in have]
        if missing:
            commands.append(parent)
            commands += [f" {c}" for c in missing]
    for parent, children in current.items():
        if parent.startswith("interface Loopback") and parent not in desired:
            if any(MANAGED_TAG in c for c in children):
                commands.append(f"no {parent}")
    return commands


def parse_ip_int_brief(text: str) -> list[dict]:
    """Parse 'show ip interface brief' into a list of dictionaries (the northbound representation)."""
    rows = []
    for line in text.splitlines():
        parts = line.split()
        if len(parts) < 6 or parts[0] == "Interface":
            continue
        status = " ".join(parts[4:-1])
        rows.append({"interface": parts[0], "ipv4": None if parts[1] == "unassigned" else parts[1],
                     "status": status, "protocol": parts[-1]})
    return rows
