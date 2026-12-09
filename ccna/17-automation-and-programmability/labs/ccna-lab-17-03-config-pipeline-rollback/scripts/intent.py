"""Pure, offline helpers for the configuration pipeline: load, validate, render and diff intent.

Nothing in this module talks to a device, so it can be unit-tested (tests/test_intent.py)
and run as the first, fail-fast stage of the pipeline.
"""
from __future__ import annotations

import ipaddress
import re
from pathlib import Path

import yaml

NAME_RE = re.compile(r"^(GigabitEthernet\d+|Loopback\d+)$")
MAX_DESCRIPTION = 200


def load_intent(path: Path) -> dict:
    with path.open(encoding="utf-8") as handle:
        data = yaml.safe_load(handle)
    if not isinstance(data, dict) or not isinstance(data.get("interfaces"), list):
        raise ValueError(f"{path}: expected a mapping with an 'interfaces' list")
    return data


def validate_intent(intent: dict) -> list[str]:
    """Return a list of problems found without contacting the device."""
    errors: list[str] = []
    names: set[str] = set()
    networks: list[tuple[str, ipaddress.IPv4Network]] = []
    for i, item in enumerate(intent["interfaces"], 1):
        name = item.get("name", f"entry #{i}")
        if not NAME_RE.match(str(name)):
            errors.append(f"{name}: unsupported interface name (GigabitEthernetN or LoopbackN)")
        if name in names:
            errors.append(f"{name}: listed twice")
        names.add(name)
        if not isinstance(item.get("enabled", True), bool):
            errors.append(f"{name}: 'enabled' must be true or false")
        desc = item.get("description", "")
        if not isinstance(desc, str) or len(desc) > MAX_DESCRIPTION:
            errors.append(f"{name}: description must be a string of at most {MAX_DESCRIPTION} characters")
        if "ipv4" in item:
            try:
                iface = ipaddress.IPv4Interface(item["ipv4"])
            except ValueError as exc:
                errors.append(f"{name}: invalid ipv4 {item['ipv4']!r} ({exc})")
                continue
            if str(name).startswith("Loopback") and iface.network.prefixlen != 32:
                errors.append(f"{name}: loopbacks must use a /32")
            for other, net in networks:
                if iface.network.overlaps(net):
                    errors.append(f"{name}: {iface.network} overlaps {other} {net}")
            networks.append((name, iface.network))
    return errors


def render(item: dict) -> dict:
    """Build the ietf-interfaces JSON body for one interface (RFC 8343 + RFC 8344)."""
    loop = item["name"].startswith("Loopback")
    body: dict = {
        "name": item["name"],
        "description": item.get("description", ""),
        "type": "iana-if-type:softwareLoopback" if loop else "iana-if-type:ethernetCsmacd",
        "enabled": item.get("enabled", True),
    }
    if "ipv4" in item:
        iface = ipaddress.IPv4Interface(item["ipv4"])
        body["ietf-ip:ipv4"] = {"address": [{"ip": str(iface.ip), "netmask": str(iface.netmask)}]}
    return {"ietf-interfaces:interface": body}


def normalise(body: dict | None) -> dict | None:
    """Reduce a device or rendered body to the leaves the pipeline manages (None = absent)."""
    if body is None:
        return None
    data = body.get("ietf-interfaces:interface", body)
    if isinstance(data, list):  # some releases wrap a single list entry in a list
        data = data[0]
    addrs = data.get("ietf-ip:ipv4", {}).get("address", [])
    return {
        "description": data.get("description", ""),
        "enabled": data.get("enabled", True),
        "ipv4": sorted(str(ipaddress.IPv4Interface(f"{a['ip']}/{a['netmask']}")) for a in addrs),
    }


def diff(current: dict | None, desired: dict) -> dict:
    """Return {'action': create|update|none, 'changes': {leaf: (old, new)}}."""
    cur, des = normalise(current), normalise(desired)
    if cur is None:
        return {"action": "create", "changes": {k: (None, v) for k, v in des.items()}}
    changes = {k: (cur.get(k), v) for k, v in des.items() if cur.get(k) != v}
    return {"action": "update" if changes else "none", "changes": changes}
