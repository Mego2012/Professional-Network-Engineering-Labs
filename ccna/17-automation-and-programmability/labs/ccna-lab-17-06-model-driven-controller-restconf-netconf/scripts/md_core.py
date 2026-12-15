"""Offline core of the Lab 17-06 model-driven controller (mdctl).

Intent = service addresses (/32 loopbacks) that applications need on specific routers.
The core renders the SAME intent into two southbound encodings:
  * RESTCONF  - JSON body for PUT /restconf/data/ietf-interfaces:interfaces/interface=<name>
  * NETCONF   - XML <config> for <edit-config> on the running datastore
and normalises what each API returns back into one common model, so the diff logic does
not care which southbound API a device uses.
"""
from __future__ import annotations

import ipaddress
import re

from defusedxml import ElementTree

TAG = "managed by mdctl"
IF_NS = "urn:ietf:params:xml:ns:yang:ietf-interfaces"
IP_NS = "urn:ietf:params:xml:ns:yang:ietf-ip"
NC_NS = "urn:ietf:params:xml:ns:netconf:base:1.0"
NAME_RE = re.compile(r"^[A-Z][A-Z0-9-]{0,15}$")


def validate_service(name: str, body: dict, services: dict, inventory: dict) -> list[str]:
    errors = []
    if not NAME_RE.match(name):
        errors.append("name must be 1-16 upper-case letters, digits or '-', starting with a letter")
    device = body.get("device")
    dev = inventory["devices"].get(device)
    if dev is None:
        return errors + [f"unknown device '{device}'"]
    low, high = inventory["loopback_range"]
    lb = body.get("loopback")
    if not isinstance(lb, int) or isinstance(lb, bool) or not low <= lb <= high:
        errors.append(f"'loopback' must be an integer {low}-{high} (range reserved for the controller)")
    try:
        addr = ipaddress.IPv4Address(str(body.get("address")))
    except ValueError:
        return errors + [f"'address' {body.get('address')!r} is not an IPv4 address"]
    if addr not in ipaddress.IPv4Network(dev["pool"]):
        errors.append(f"'address' {addr} is outside {device}'s service pool {dev['pool']}")
    for other, svc in services.items():
        if other == name:
            continue
        if svc["address"] == str(addr):
            errors.append(f"'address' {addr} is already used by service {other}")
        if svc["device"] == device and svc["loopback"] == lb:
            errors.append(f"Loopback{lb} on {device} is already used by service {other}")
    return errors


def desired_model(device: str, services: dict) -> dict[str, dict]:
    """Common model: {interface name: {"description": str, "ipv4": "a.b.c.d/32"}} for one device."""
    return {
        f"Loopback{s['loopback']}": {"description": f"SERVICE {name} - {TAG}", "ipv4": f"{s['address']}/32"}
        for name, s in sorted(services.items()) if s["device"] == device
    }


def diff(desired: dict[str, dict], actual: dict[str, dict]) -> list[dict]:
    """Operations to make the managed interfaces equal the intent. actual holds managed interfaces only."""
    ops = []
    for name, want in desired.items():
        have = actual.get(name)
        if have is None:
            ops.append({"op": "create", "interface": name, **want})
        elif have != want:
            ops.append({"op": "update", "interface": name, **want, "was": have})
    for name in sorted(set(actual) - set(desired)):
        ops.append({"op": "delete", "interface": name})
    return ops


# ---------- RESTCONF (JSON) ----------

def restconf_body(name: str, item: dict) -> dict:
    ip = item["ipv4"].split("/")[0]
    return {"ietf-interfaces:interface": {
        "name": name,
        "description": item["description"],
        "type": "iana-if-type:softwareLoopback",
        "enabled": True,
        "ietf-ip:ipv4": {"address": [{"ip": ip, "netmask": "255.255.255.255"}]},
    }}


def normalise_restconf(doc: dict) -> dict[str, dict]:
    """Managed interfaces from GET .../ietf-interfaces:interfaces (JSON)."""
    out = {}
    for itf in doc.get("ietf-interfaces:interfaces", {}).get("interface", []):
        if TAG not in itf.get("description", ""):
            continue
        addrs = itf.get("ietf-ip:ipv4", {}).get("address", [])
        ipv4 = None
        if addrs:
            net = ipaddress.IPv4Network(f"{addrs[0]['ip']}/{addrs[0]['netmask']}", strict=False)
            ipv4 = f"{addrs[0]['ip']}/{net.prefixlen}"
        out[itf["name"]] = {"description": itf["description"], "ipv4": ipv4}
    return out


# ---------- NETCONF (XML) ----------

GET_FILTER = f'<interfaces xmlns="{IF_NS}"/>'


def netconf_config(ops: list[dict]) -> str:
    """One <config> element carrying every operation, sent in a single <edit-config>."""
    parts = []
    for op in ops:
        if op["op"] == "delete":
            parts.append(f'<interface nc:operation="delete"><name>{op["interface"]}</name></interface>')
            continue
        ip = op["ipv4"].split("/")[0]
        parts.append(
            f'<interface nc:operation="replace"><name>{op["interface"]}</name>'
            f'<description>{op["description"]}</description>'
            '<type xmlns:ianaift="urn:ietf:params:xml:ns:yang:iana-if-type">ianaift:softwareLoopback</type>'
            '<enabled>true</enabled>'
            f'<ipv4 xmlns="{IP_NS}"><address><ip>{ip}</ip><netmask>255.255.255.255</netmask></address></ipv4>'
            '</interface>')
    return (f'<config xmlns="{NC_NS}" xmlns:nc="{NC_NS}"><interfaces xmlns="{IF_NS}">'
            + "".join(parts) + "</interfaces></config>")


def normalise_netconf(xml_text: str) -> dict[str, dict]:
    """Managed interfaces from a <get-config> reply (XML)."""
    root = ElementTree.fromstring(xml_text.encode())
    out = {}
    for itf in root.iter(f"{{{IF_NS}}}interface"):
        desc = itf.findtext(f"{{{IF_NS}}}description") or ""
        if TAG not in desc:
            continue
        ip = itf.findtext(f"{{{IP_NS}}}ipv4/{{{IP_NS}}}address/{{{IP_NS}}}ip")
        mask = itf.findtext(f"{{{IP_NS}}}ipv4/{{{IP_NS}}}address/{{{IP_NS}}}netmask")
        ipv4 = f"{ip}/{ipaddress.IPv4Network(f'{ip}/{mask}', strict=False).prefixlen}" if ip and mask else None
        out[itf.findtext(f"{{{IF_NS}}}name")] = {"description": desc, "ipv4": ipv4}
    return out
