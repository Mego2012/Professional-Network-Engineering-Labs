#!/usr/bin/env python3
"""Report down, err-disabled and up/down interfaces across Cisco devices.

Live mode collects `show interfaces status` (switches) and `show ip interface brief`
(all devices) with Netmiko using `use_textfsm=True`, which parses the text with
the ntc-templates TextFSM library. Offline mode parses saved command output with
the built-in fallback parsers in this file, so it works with no extra libraries:

  --offline DIR  reads DIR/<HOST>_show_interfaces_status.txt and
                 DIR/<HOST>_show_ip_interface_brief.txt (either may be absent)

Findings
  CRITICAL  err-disabled port; interface up/down (line up, protocol down)
  WARNING   notconnect port that has a description (expected to be in use)
  INFO      administratively down / disabled

Writes interface-report.csv and interface-report.md. Exit code 1 if any CRITICAL
finding exists (handy for monitoring), 0 otherwise, 2 on usage errors.
"""
from __future__ import annotations

import argparse
import csv
import getpass
import logging
import os
import re
import sys
from dataclasses import asdict, dataclass
from pathlib import Path
from typing import Any

import yaml

LOG = logging.getLogger("interface_report")
EXIT_OK, EXIT_CRITICAL, EXIT_USAGE = 0, 1, 2
STATUS_CMD = "show interfaces status"
BRIEF_CMD = "show ip interface brief"
BRIEF_RE = re.compile(
    r"^(?P<interface>\S+)\s+(?P<ip_address>\S+)\s+(?:YES|NO)\s+(?P<method>\S+)\s+"
    r"(?P<status>administratively down|up|down|deleted)\s+(?P<proto>up|down)\s*$")


@dataclass
class Finding:
    device: str
    interface: str
    severity: str
    state: str
    description: str
    detail: str


def parse_interfaces_status(text: str) -> list[dict[str, str]]:
    """Parse `show interfaces status` using the header's column positions.

    The Name column can contain spaces, so splitting on whitespace is unreliable;
    instead every field is sliced between the start offsets of the header words.
    Keys match ntc-templates (port, name, status, vlan_id, duplex, speed, type).
    """
    lines = text.splitlines()
    header_idx = next((i for i, ln in enumerate(lines) if ln.startswith("Port") and "Status" in ln), None)
    if header_idx is None:
        return []
    header = lines[header_idx]
    cols = ["Port", "Name", "Status", "Vlan", "Duplex", "Speed", "Type"]
    starts = [header.index(c) for c in cols]
    keys = ["port", "name", "status", "vlan_id", "duplex", "speed", "type"]
    rows = []
    for ln in lines[header_idx + 1:]:
        if not ln.strip() or ln.startswith("-"):
            continue
        row = {}
        for n, key in enumerate(keys):
            end = starts[n + 1] if n + 1 < len(starts) else None
            row[key] = ln[starts[n]:end].strip()
        # Status values never contain spaces; repair rows where a long name pushed columns right.
        m = re.search(r"\s(connected|notconnect|err-disabled|disabled|inactive|monitoring|sfpAbsent|xcvrAbsen)\s",
                      " " + ln[starts[1]:] + " ")
        if m and row["status"] != m.group(1):
            row["status"] = m.group(1)
            row["name"] = ln[starts[1]:].split(m.group(1))[0].strip()
        rows.append(row)
    return rows


def parse_ip_interface_brief(text: str) -> list[dict[str, str]]:
    rows = []
    for ln in text.splitlines():
        m = BRIEF_RE.match(ln.rstrip())
        if m:
            rows.append(m.groupdict())
    return rows


def analyse(device: str, status_rows: list[dict[str, Any]], brief_rows: list[dict[str, Any]]) -> list[Finding]:
    findings = []
    for r in status_rows:
        port = r.get("port", "")
        state = r.get("status", "")
        name = r.get("name", "")
        if state == "err-disabled":
            findings.append(Finding(device, port, "CRITICAL", state, name,
                                    "check 'show interfaces status err-disabled' for the cause, fix it, then shut/no shut"))
        elif state == "notconnect" and name:
            findings.append(Finding(device, port, "WARNING", state, name, "described port has no link (cable/endpoint?)"))
        elif state == "disabled":
            findings.append(Finding(device, port, "INFO", state, name, "administratively shut down"))
    for r in brief_rows:
        # ntc-templates uses 'proto' in current releases and 'protocol' in older ones
        proto = r.get("proto") or r.get("protocol", "")
        status = r.get("status", "")
        iface = r.get("interface", "")
        if status == "up" and proto == "down":
            findings.append(Finding(device, iface, "CRITICAL", "up/down", r.get("ip_address", ""),
                                    "Layer 1 up, line protocol down: keepalive/encapsulation/err-disable/far end"))
        elif status == "down" and r.get("ip_address", "unassigned") != "unassigned":
            findings.append(Finding(device, iface, "WARNING", "down/down", r.get("ip_address", ""),
                                    "addressed interface without carrier"))
        elif status == "administratively down" and r.get("ip_address", "unassigned") != "unassigned":
            findings.append(Finding(device, iface, "INFO", "admin down", r.get("ip_address", ""),
                                    "addressed interface is shut down"))
    return findings


def collect_offline(directory: Path, device: str) -> tuple[list[dict], list[dict]]:
    status_file = directory / f"{device}_show_interfaces_status.txt"
    brief_file = directory / f"{device}_show_ip_interface_brief.txt"
    status = parse_interfaces_status(status_file.read_text(encoding="utf-8")) if status_file.is_file() else []
    brief = parse_ip_interface_brief(brief_file.read_text(encoding="utf-8")) if brief_file.is_file() else []
    if not status_file.is_file() and not brief_file.is_file():
        raise FileNotFoundError(f"no saved output for {device} in {directory}")
    return status, brief


def collect_live(dev: dict[str, Any], user: str, pwd: str, timeout: int) -> tuple[list[dict], list[dict]]:
    from netmiko import ConnectHandler  # lazy import

    params = {"device_type": dev.get("device_type", "cisco_ios"), "host": dev["host"],
              "port": int(dev.get("port", 22)), "username": user, "password": pwd,
              "conn_timeout": timeout, "auth_timeout": timeout}
    with ConnectHandler(**params) as conn:
        brief = conn.send_command(BRIEF_CMD, use_textfsm=True, read_timeout=timeout * 2)
        status = conn.send_command(STATUS_CMD, use_textfsm=True, read_timeout=timeout * 2) \
            if dev.get("role", "switch") == "switch" else []
    # If no template matched, Netmiko returns the raw string: fall back to our parsers.
    if isinstance(brief, str):
        brief = parse_ip_interface_brief(brief)
    if isinstance(status, str):
        status = parse_interfaces_status(status)
    return status, brief


def write_reports(findings: list[Finding], out: Path) -> None:
    out.mkdir(parents=True, exist_ok=True)
    with (out / "interface-report.csv").open("w", newline="", encoding="utf-8") as fh:
        w = csv.DictWriter(fh, fieldnames=list(Finding.__dataclass_fields__))
        w.writeheader()
        w.writerows(asdict(f) for f in findings)
    order = {"CRITICAL": 0, "WARNING": 1, "INFO": 2}
    md = ["# Interface Status Report", "",
          f"Critical: {sum(f.severity == 'CRITICAL' for f in findings)} | "
          f"Warning: {sum(f.severity == 'WARNING' for f in findings)} | "
          f"Info: {sum(f.severity == 'INFO' for f in findings)}", "",
          "| Severity | Device | Interface | State | Description / IP | Next step |", "|---|---|---|---|---|---|"]
    for f in sorted(findings, key=lambda x: (order[x.severity], x.device, x.interface)):
        md.append(f"| {f.severity} | {f.device} | {f.interface} | {f.state} | {f.description} | {f.detail} |")
    (out / "interface-report.md").write_text("\n".join(md) + "\n", encoding="utf-8")


def main(argv: list[str] | None = None) -> int:
    here = Path(__file__).resolve().parent
    p = argparse.ArgumentParser(description="Find down / err-disabled interfaces.")
    p.add_argument("-i", "--inventory", type=Path, default=here / "inventory.yml")
    p.add_argument("--offline", type=Path, metavar="DIR", help="parse saved command output from DIR")
    p.add_argument("-o", "--output-dir", type=Path, default=here / "reports" / "output")
    p.add_argument("-t", "--timeout", type=int, default=30)
    args = p.parse_args(argv)
    logging.basicConfig(level=logging.INFO, format="%(levelname)s %(message)s")
    try:
        inv = yaml.safe_load(args.inventory.read_text(encoding="utf-8")) or {}
        devices = [{**(inv.get("defaults") or {}), **d} for d in inv.get("devices") or []]
    except (OSError, yaml.YAMLError) as exc:
        LOG.error("inventory: %s", exc)
        return EXIT_USAGE
    if args.offline and not args.offline.is_dir():
        LOG.error("offline directory not found: %s", args.offline)
        return EXIT_USAGE
    user = pwd = ""
    if not args.offline:
        user = os.environ.get("NET_USERNAME") or input("Username: ")
        pwd = os.environ.get("NET_PASSWORD") or getpass.getpass("Password: ")
    findings: list[Finding] = []
    for dev in devices:
        try:
            status, brief = (collect_offline(args.offline, dev["name"]) if args.offline
                             else collect_live(dev, user, pwd, args.timeout))
        except Exception as exc:  # noqa: BLE001 - report unreachable device, continue
            LOG.error("%s: %s", dev["name"], exc)
            findings.append(Finding(dev["name"], "-", "CRITICAL", "collection-failed", "", str(exc)))
            continue
        LOG.info("%s: %d switchports, %d L3 interfaces parsed", dev["name"], len(status), len(brief))
        findings.extend(analyse(dev["name"], status, brief))
    write_reports(findings, args.output_dir)
    for f in findings:
        if f.severity != "INFO":
            print(f"{f.severity:<8} {f.device:<10} {f.interface:<22} {f.state:<14} {f.description}")
    return EXIT_CRITICAL if any(f.severity == "CRITICAL" for f in findings) else EXIT_OK


if __name__ == "__main__":
    sys.exit(main())
