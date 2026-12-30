#!/usr/bin/env python3
"""Static sanity checks for Cisco IOS / IOS-XE configuration files (*.cfg).

This is NOT a substitute for loading the configuration on a device or emulator.
It catches the obvious mistakes that make a config unusable as a lab artifact:

- hostname line present and equal to the file name (R1.cfg -> hostname R1)
- file ends with `end`
- no tabs, no `configure terminal` / exec-mode commands mixed in
- interface names have a valid shape
- IPv4 addresses and masks are valid; masks are contiguous
- no duplicate IPv4 address assignment within the same file and VRF
- `router ospf` network statements use wildcard masks (not subnet masks)

Files under `broken/` or `configs/initial/` may contain deliberate faults, so
they only receive the structural checks (hostname and final `end`).

Usage: python3 tools/lint_configs.py [paths...]
"""
from __future__ import annotations

import ipaddress
import re

from common import Reporter, iter_files, main_guard, rel, roots_from_argv

IFACE_RE = re.compile(
    r"^interface\s+(?:range\s+)?((?:GigabitEthernet|FastEthernet|TenGigabitEthernet|TwentyFiveGigE|FortyGigabitEthernet|"
    r"HundredGigE|Ethernet|Serial|Loopback|Tunnel|Vlan|Port-channel|BDI|Dialer|Virtual-Template|NVI|"
    r"Null|Wlan-GigabitEthernet|AppGigabitEthernet|Embedded-Service-Engine|Cellular)"
    r"[0-9/.:]*(?:\s*-\s*\d+)?(?:\s*,\s*\S+(?:\s*-\s*\d+)?)*)(\s+point-to-point|\s+multipoint|\s+type\s+(?:tunnel|ethernet|serial))?\s*$", re.I)
EXEC_CMDS = re.compile(r"^\s*(configure terminal|conf t|copy run|write mem|wr$|show |reload|enable$|exit$ ?)", re.I)
NON_CISCO_CFG = {"ansible.cfg", "setup.cfg", "tox.cfg"}
IP_RE = re.compile(r"^\s*ip address (\d+\.\d+\.\d+\.\d+) (\d+\.\d+\.\d+\.\d+)(\s+secondary)?")
OSPF_NET_RE = re.compile(r"^\s*network (\d+\.\d+\.\d+\.\d+) (\d+\.\d+\.\d+\.\d+) area \S+")


def contiguous(mask: str) -> bool:
    bits = bin(int(ipaddress.IPv4Address(mask)))[2:].zfill(32)
    return "01" not in bits


def run(argv: list[str]) -> int:
    rep = Reporter("configs")
    count = 0
    for path in iter_files(roots_from_argv(argv), (".cfg",)):
        if path.name in NON_CISCO_CFG:
            continue
        count += 1
        lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
        text = "\n".join(lines)
        host = re.search(r"^hostname\s+(\S+)\s*$", text, re.M)
        if not host:
            rep.error(f"{rel(path)}: no 'hostname' line")
        elif host.group(1).lower() != path.stem.lower():
            rep.error(f"{rel(path)}: hostname '{host.group(1)}' does not match file name '{path.stem}'")
        tail = [ln.strip() for ln in lines if ln.strip()]
        if not tail or tail[-1] != "end":
            rep.error(f"{rel(path)}: must end with 'end'")
        seen_ips: dict[str, int] = {}
        section = ""
        vrf = ""
        # Deliberately faulty material (troubleshooting) only gets structural checks.
        if "broken" in path.parts or "initial" in path.parts:
            continue
        for n, line in enumerate(lines, 1):
            if "\t" in line:
                rep.error(f"{rel(path)}:{n}: tab character")
            if EXEC_CMDS.match(line) and not line.startswith(" "):
                rep.error(f"{rel(path)}:{n}: exec-mode command in config file: '{line.strip()}'")
            if not line.startswith(" ") and line.strip():
                section = line.strip()
                vrf = ""
            vm = re.match(r"^\s+(?:ip )?vrf forwarding (\S+)", line)
            if vm:
                vrf = vm.group(1)
            if line.startswith("interface "):
                if not IFACE_RE.match(line.strip()):
                    rep.error(f"{rel(path)}:{n}: unusual interface name '{line.strip()}'")
            m = IP_RE.match(line)
            if m:
                addr, mask = m.group(1), m.group(2)
                try:
                    ipaddress.IPv4Address(addr)
                    if not contiguous(mask):
                        rep.error(f"{rel(path)}:{n}: non-contiguous subnet mask {mask}")
                    else:
                        iface = ipaddress.IPv4Interface(f"{addr}/{mask}")
                        if iface.network.prefixlen < 31 and addr in (str(iface.network.network_address), str(iface.network.broadcast_address)):
                            rep.error(f"{rel(path)}:{n}: {addr}/{iface.network.prefixlen} is a network/broadcast address")
                except ValueError as exc:
                    rep.error(f"{rel(path)}:{n}: invalid address: {exc}")
                key = f"{vrf}|{addr}"  # duplicates only matter within the same VRF
                if key in seen_ips and section.lower().startswith("interface") and not m.group(3):
                    rep.error(f"{rel(path)}:{n}: duplicate IP {addr} (also line {seen_ips[key]})")
                seen_ips.setdefault(key, n)
            o = OSPF_NET_RE.match(line)
            if o and section.lower().startswith("router ospf"):
                wc = o.group(2)
                try:
                    if int(ipaddress.IPv4Address(wc)) > 0 and contiguous(wc) and wc != "255.255.255.255":
                        rep.error(f"{rel(path)}:{n}: OSPF network uses subnet mask {wc}; expected wildcard")
                except ValueError as exc:
                    rep.error(f"{rel(path)}:{n}: invalid wildcard: {exc}")
    return rep.finish(count, "config files")


if __name__ == "__main__":
    main_guard(run)
