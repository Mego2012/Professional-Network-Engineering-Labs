#!/usr/bin/env python3
"""Assurance-readiness compliance: validate a design, audit running-configs against it, emit remediation.

  validate DESIGN                     check the design against the lab's acceptance criteria
  audit DESIGN CAPTURE... [--out DIR] compare "show running-config" captures with the design;
                                      writes DIR/<device>-remediation.txt for every non-compliant device

The capture's "hostname" line identifies the device; it must be listed under devices: in the design
(directly or in that device's aliases: list, e.g. the emulator hostname R1 for BR1-R1).
Exit code: 0 compliant, 1 findings, 2 usage/input error.
"""
from __future__ import annotations

import argparse
import ipaddress
import re
import sys
from pathlib import Path

import yaml

LEVELS = ["emergencies", "alerts", "critical", "errors", "warnings", "notifications", "informational", "debugging"]
ROLES = {"router", "access-switch", "distribution-switch", "core-switch", "wlc"}


def validate(design: dict) -> list[str]:
    errs = []
    mgmt = ipaddress.ip_network(design.get("mgmt_prefix", "0.0.0.0/32"))
    collector = design.get("collector", "")
    try:
        if ipaddress.ip_address(collector) not in mgmt:
            errs.append(f"C1 collector {collector} is outside the management prefix {mgmt}")
    except ValueError:
        errs.append(f"C1 collector {collector!r} is not an IP address")
    if not design.get("ntp_servers"):
        errs.append("C2 no NTP server: issues and events from different devices cannot be correlated")
    syslog = design.get("syslog") or {}
    if syslog.get("level") not in LEVELS or LEVELS.index(syslog["level"]) < LEVELS.index("informational"):
        errs.append("C3 syslog level must be informational or more detailed (link, config and adjacency events)")
    if not str(syslog.get("source_interface", "")).startswith("Loopback"):
        errs.append("C4 syslog source must be a loopback: the management address used at discovery")
    snmp = design.get("snmp") or {}
    if snmp.get("version") != "v3" or snmp.get("security") != "priv":
        errs.append("C5 SNMP must be v3 authPriv (no community strings)")
    nf = design.get("netflow") or {}
    if nf.get("port") != 6007 or nf.get("protocol") not in ("ipfix", "v9"):
        errs.append("C6 NetFlow must be IPFIX or v9 to the collector port UDP 6007")
    if not (design.get("wired_client_data") or {}).get("policy_name"):
        errs.append("C7 wired client data needs a device-tracking policy name for access switches")
    for name, dev in (design.get("devices") or {}).items():
        if dev.get("role") not in ROLES:
            errs.append(f"C8 device {name}: unknown role {dev.get('role')!r}")
    return errs


def blocks(text: str) -> dict[str, list[str]]:
    """Map each top-level line to the indented lines below it."""
    out: dict[str, list[str]] = {}
    current = None
    for line in text.splitlines():
        if not line.strip() or line.startswith("!"):
            continue
        if line.startswith(" ") and current is not None:
            out[current].append(line.strip())
        else:
            current = line.strip()
            out.setdefault(current, [])
    return out


def audit_one(design: dict, text: str) -> tuple[str, list[str], list[str]]:
    cfg = blocks(text)
    host = next((k.split()[1] for k in cfg if k.startswith("hostname ")), "?")
    devices = design.get("devices") or {}
    dev = devices.get(host) or next((d for d in devices.values() if host in (d.get("aliases") or [])), None)
    if dev is None:
        raise ValueError(f"device {host!r} is not in the design inventory")
    col, findings, fix = design["collector"], [], []

    def need(line: str, why: str) -> None:
        if line not in cfg:
            findings.append(why)
            fix.append(line)

    for ntp in design["ntp_servers"]:
        need(f"ntp server {ntp}", f"NTP server {ntp} missing")
    need(f"logging host {col}", "syslog not sent to the collector")
    src = (design["syslog"].get("source_interface_by_role") or {}).get(dev["role"], design["syslog"]["source_interface"])
    need(f"logging source-interface {src}", f"syslog source is not {src} (the address used at discovery)")
    trap = next((k.split()[2] for k in cfg if re.match(r"^logging trap \S+$", k)), "informational")
    if LEVELS.index(trap) < LEVELS.index(design["syslog"]["level"]):
        findings.append(f"logging trap {trap} drops level-{LEVELS.index(design['syslog']['level'])} events")
        fix.append(f"logging trap {design['syslog']['level']}")
    for k in cfg:
        if k.startswith("snmp-server community "):
            findings.append(f"SNMPv1/v2c community present ({' '.join(k.split()[:2])} ...)")
            fix.append(f"no {k}")
    if not any(re.match(r"^snmp-server group \S+ v3 priv", k) for k in cfg):
        findings.append("no SNMPv3 priv group")
        fix.append("snmp-server group CC-GRP v3 priv read CC-VIEW access CC-MGMT")
    need(f"snmp-server host {col} version 3 priv {design['snmp']['trap_user']}", "SNMPv3 trap host missing")
    if dev.get("platform") == "iosxe":
        need("netconf-yang", "NETCONF disabled")
    if dev["role"] == "router":
        exporters = [k.split()[2] for k, body in cfg.items()
                     if k.startswith("flow exporter ") and f"destination {col}" in body]
        if not exporters:
            findings.append("no flow exporter to the collector")
        for name in exporters:
            if f"transport udp {design['netflow']['port']}" not in cfg[f"flow exporter {name}"]:
                findings.append(f"flow exporter {name} uses the wrong UDP port")
                fix += [f"flow exporter {name}", f" transport udp {design['netflow']['port']}"]
        monitors = [k.split()[2] for k, body in cfg.items()
                    if k.startswith("flow monitor ") and any(f"exporter {e}" == b for e in exporters for b in body)]
        applied = any(any(b.startswith(f"ip flow monitor {m} ") for m in monitors for b in body)
                      for k, body in cfg.items() if k.startswith("interface "))
        if monitors and not applied:
            findings.append(f"flow monitor {monitors[0]} is not applied to any interface")
            fix.append(f"! apply on the user-facing interface: ip flow monitor {monitors[0]} input / output")
    if dev["role"] == "access-switch":
        pol = design["wired_client_data"]["policy_name"]
        if f"device-tracking policy {pol}" not in cfg:
            findings.append(f"device-tracking policy {pol} missing")
            fix += [f"device-tracking policy {pol}", " tracking enable"]
        for k, body in cfg.items():
            if k.startswith("interface ") and "switchport mode access" in body \
                    and f"device-tracking attach-policy {pol}" not in body:
                findings.append(f"{k.split()[1]}: access port without device-tracking (no wired client data)")
                fix += [k, f" device-tracking attach-policy {pol}"]
    return host, findings, fix


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)
    v = sub.add_parser("validate")
    v.add_argument("design", type=Path)
    a = sub.add_parser("audit")
    a.add_argument("design", type=Path)
    a.add_argument("captures", type=Path, nargs="+")
    a.add_argument("--out", type=Path, help="directory for <device>-remediation.txt files")
    args = p.parse_args(argv)
    design = yaml.safe_load(args.design.read_text(encoding="utf-8")) or {}
    errs = validate(design)
    if args.cmd == "validate":
        for e in errs:
            print(f"FAIL {e}")
        print(f"{'design OK' if not errs else f'{len(errs)} criterion/criteria failed'}")
        return 1 if errs else 0
    if errs:
        print("design does not validate - fix it first (run 'validate')", file=sys.stderr)
        return 2
    total = 0
    for cap in args.captures:
        try:
            host, findings, fix = audit_one(design, cap.read_text(encoding="utf-8"))
        except ValueError as exc:
            print(f"{cap.name}: {exc}", file=sys.stderr)
            return 2
        total += len(findings)
        print(f"== {host}: {'COMPLIANT' if not findings else f'{len(findings)} finding(s)'}")
        for f in findings:
            print(f"   - {f}")
        if findings and args.out:
            args.out.mkdir(parents=True, exist_ok=True)
            (args.out / f"{host}-remediation.txt").write_text("\n".join(fix) + "\nend\n", encoding="utf-8")
    return 1 if total else 0


if __name__ == "__main__":
    sys.exit(main())
