#!/usr/bin/env python3
"""Device health report: CPU, memory, uptime and interface errors -> HTML (Jinja2) + JSON.

Commands collected per device (read-only, Cisco IOS / IOS-XE):
  show version                      -> uptime, software version
  show processes cpu | include CPU  -> 5 s / 1 min / 5 min CPU
  show processes memory | include Processor Pool
  show interfaces                   -> input/CRC/output errors per interface

Each metric is compared with thresholds (thresholds.yml or defaults) and rated
OK / WARN / CRIT. Offline: --offline DIR reads DIR/<HOST>/<command>.txt files.

Exit codes: 0 all OK, 1 at least one WARN/CRIT (or unreachable device), 2 usage error.
"""
from __future__ import annotations

import argparse
import getpass
import json
import logging
import os
import re
import sys
from dataclasses import asdict, dataclass, field
from datetime import datetime
from pathlib import Path
from typing import Any

import yaml

LOG = logging.getLogger("device_health")
EXIT_OK, EXIT_ISSUES, EXIT_USAGE = 0, 1, 2
COMMANDS = {
    "show_version": "show version",
    "show_processes_cpu": "show processes cpu | include CPU utilization",
    "show_processes_memory": "show processes memory | include Processor Pool",
    "show_interfaces": "show interfaces",
}
DEFAULT_THRESHOLDS = {
    "cpu_5min_warn": 60, "cpu_5min_crit": 85,
    "memory_used_warn": 75, "memory_used_crit": 90,
    "uptime_min_hours": 24,            # a younger uptime means an (unplanned?) reload
    "crc_warn": 1, "crc_crit": 100,
    "input_errors_warn": 10, "output_errors_warn": 10,
}
RANK = {"OK": 0, "WARN": 1, "CRIT": 2}
UPTIME_RE = re.compile(r"uptime is (.+)$", re.M)
UNIT_HOURS = {"year": 8760, "week": 168, "day": 24, "hour": 1, "minute": 1 / 60}
CPU_RE = re.compile(r"five seconds: (\d+)%(?:/(\d+)%)?; one minute: (\d+)%; five minutes: (\d+)%")
MEM_RE = re.compile(r"Processor Pool Total:\s+(\d+) Used:\s+(\d+) Free:\s+(\d+)")
VERSION_RE = re.compile(r"Version ([^\s,]+)")
IF_HEADER_RE = re.compile(r"^(\S+) is (up|down|administratively down), line protocol is (up|down)", re.M)
IN_ERR_RE = re.compile(r"(\d+) input errors, (\d+) CRC")
OUT_ERR_RE = re.compile(r"(\d+) output errors")


@dataclass
class Check:
    metric: str
    value: str
    status: str
    detail: str = ""


@dataclass
class DeviceHealth:
    name: str
    host: str
    status: str = "OK"
    version: str = ""
    uptime: str = ""
    checks: list[Check] = field(default_factory=list)
    error: str = ""


def parse_uptime_hours(text: str) -> tuple[str, float]:
    m = UPTIME_RE.search(text)
    if not m:
        return "", 0.0
    raw = m.group(1).strip()
    hours = 0.0
    for num, unit in re.findall(r"(\d+) (year|week|day|hour|minute)s?", raw):
        hours += int(num) * UNIT_HOURS[unit]
    return raw, round(hours, 2)


def parse_cpu(text: str) -> dict[str, int] | None:
    m = CPU_RE.search(text)
    if not m:
        return None
    return {"five_sec": int(m.group(1)), "one_min": int(m.group(3)), "five_min": int(m.group(4))}


def parse_memory(text: str) -> dict[str, float] | None:
    m = MEM_RE.search(text)
    if not m:
        return None
    total, used = int(m.group(1)), int(m.group(2))
    return {"total": total, "used": used, "used_pct": round(100.0 * used / total, 1) if total else 0.0}


def parse_interfaces(text: str) -> list[dict[str, Any]]:
    """Split `show interfaces` into per-interface blocks and extract error counters."""
    result = []
    headers = list(IF_HEADER_RE.finditer(text))
    for i, h in enumerate(headers):
        block = text[h.start(): headers[i + 1].start() if i + 1 < len(headers) else len(text)]
        ie = IN_ERR_RE.search(block)
        oe = OUT_ERR_RE.search(block)
        result.append({
            "interface": h.group(1), "status": h.group(2), "protocol": h.group(3),
            "input_errors": int(ie.group(1)) if ie else 0, "crc": int(ie.group(2)) if ie else 0,
            "output_errors": int(oe.group(1)) if oe else 0,
        })
    return result


def rate(value: float, warn: float, crit: float | None = None) -> str:
    if crit is not None and value >= crit:
        return "CRIT"
    return "WARN" if value >= warn else "OK"


def evaluate(name: str, host: str, outputs: dict[str, str], th: dict[str, float]) -> DeviceHealth:
    dh = DeviceHealth(name, host)
    ver = outputs.get("show_version", "")
    vm = VERSION_RE.search(ver)
    dh.version = vm.group(1) if vm else "unknown"
    dh.uptime, hours = parse_uptime_hours(ver)
    if dh.uptime:
        st = "WARN" if hours < th["uptime_min_hours"] else "OK"
        dh.checks.append(Check("uptime", dh.uptime, st, "recent reload - check 'show version' reload reason"
                               if st != "OK" else ""))
    cpu = parse_cpu(outputs.get("show_processes_cpu", ""))
    if cpu:
        dh.checks.append(Check("cpu_5min", f"{cpu['five_min']}%",
                               rate(cpu["five_min"], th["cpu_5min_warn"], th["cpu_5min_crit"]),
                               f"5s {cpu['five_sec']}% / 1m {cpu['one_min']}%"))
    else:
        dh.checks.append(Check("cpu_5min", "n/a", "WARN", "could not parse CPU output"))
    mem = parse_memory(outputs.get("show_processes_memory", ""))
    if mem:
        dh.checks.append(Check("memory_used", f"{mem['used_pct']}%",
                               rate(mem["used_pct"], th["memory_used_warn"], th["memory_used_crit"]),
                               f"{mem['used'] // 1024 // 1024} of {mem['total'] // 1024 // 1024} MiB"))
    for itf in parse_interfaces(outputs.get("show_interfaces", "")):
        statuses = [rate(itf["crc"], th["crc_warn"], th["crc_crit"]),
                    rate(itf["input_errors"], th["input_errors_warn"]),
                    rate(itf["output_errors"], th["output_errors_warn"])]
        worst = max(statuses, key=RANK.__getitem__)
        if worst != "OK":
            dh.checks.append(Check(f"errors {itf['interface']}",
                                   f"in {itf['input_errors']} / crc {itf['crc']} / out {itf['output_errors']}",
                                   worst, "CRC usually = duplex mismatch, bad cable/optic or EMI"))
    dh.status = max((c.status for c in dh.checks), key=RANK.__getitem__, default="OK")
    return dh


def collect_offline(directory: Path, name: str) -> dict[str, str]:
    devdir = directory / name
    if not devdir.is_dir():
        raise FileNotFoundError(f"no saved output directory {devdir}")
    return {key: (devdir / f"{key}.txt").read_text(encoding="utf-8")
            for key in COMMANDS if (devdir / f"{key}.txt").is_file()}


def collect_live(dev: dict[str, Any], user: str, pwd: str, timeout: int) -> dict[str, str]:
    from netmiko import ConnectHandler  # lazy import

    params = {"device_type": dev.get("device_type", "cisco_ios"), "host": dev["host"],
              "port": int(dev.get("port", 22)), "username": user, "password": pwd,
              "conn_timeout": timeout, "auth_timeout": timeout}
    with ConnectHandler(**params) as conn:
        return {key: conn.send_command(cmd, read_timeout=timeout * 2) for key, cmd in COMMANDS.items()}


def render_html(results: list[DeviceHealth], template_dir: Path, generated: str) -> str:
    from jinja2 import Environment, FileSystemLoader, select_autoescape

    env = Environment(loader=FileSystemLoader(str(template_dir)), autoescape=select_autoescape(["html", "j2"]),
                      trim_blocks=True, lstrip_blocks=True)
    summary = {s: sum(1 for r in results if r.status == s) for s in RANK}
    return env.get_template("health_report.html.j2").render(results=results, summary=summary, generated=generated)


def main(argv: list[str] | None = None) -> int:
    here = Path(__file__).resolve().parent
    p = argparse.ArgumentParser(description="CPU/memory/uptime/interface-error health report.")
    p.add_argument("-i", "--inventory", type=Path, default=here / "inventory.yml")
    p.add_argument("--thresholds", type=Path, default=here / "thresholds.yml")
    p.add_argument("--offline", type=Path, metavar="DIR", help="read DIR/<HOST>/<command>.txt instead of SSH")
    p.add_argument("-o", "--output-dir", type=Path, default=here / "reports" / "output")
    p.add_argument("-t", "--timeout", type=int, default=30)
    args = p.parse_args(argv)
    logging.basicConfig(level=logging.INFO, format="%(levelname)s %(message)s")
    try:
        inv = yaml.safe_load(args.inventory.read_text(encoding="utf-8")) or {}
        devices = [{**(inv.get("defaults") or {}), **d} for d in inv.get("devices") or []]
        th = dict(DEFAULT_THRESHOLDS)
        if args.thresholds.is_file():
            th.update(yaml.safe_load(args.thresholds.read_text(encoding="utf-8")) or {})
    except (OSError, yaml.YAMLError) as exc:
        LOG.error("%s", exc)
        return EXIT_USAGE
    user = pwd = ""
    if not args.offline:
        user = os.environ.get("NET_USERNAME") or input("Username: ")
        pwd = os.environ.get("NET_PASSWORD") or getpass.getpass("Password: ")
    results = []
    for dev in devices:
        try:
            outputs = collect_offline(args.offline, dev["name"]) if args.offline else \
                collect_live(dev, user, pwd, args.timeout)
            results.append(evaluate(dev["name"], dev["host"], outputs, th))
        except Exception as exc:  # noqa: BLE001 - unreachable device is a CRIT row, not a crash
            LOG.error("%s: %s", dev["name"], exc)
            results.append(DeviceHealth(dev["name"], dev["host"], "CRIT", error=str(exc)))
    args.output_dir.mkdir(parents=True, exist_ok=True)
    generated = datetime.now().strftime("%Y-%m-%d %H:%M")
    (args.output_dir / "health-report.html").write_text(render_html(results, here / "templates", generated),
                                                        encoding="utf-8")
    (args.output_dir / "health-report.json").write_text(
        json.dumps({"generated": generated, "devices": [asdict(r) for r in results]}, indent=2) + "\n",
        encoding="utf-8")
    for r in results:
        bad = [f"{c.metric}={c.value}({c.status})" for c in r.checks if c.status != "OK"]
        print(f"{r.status:<5} {r.name:<10} {r.version:<12} {'; '.join(bad) or r.error or 'all checks OK'}")
    LOG.info("report written to %s", args.output_dir / "health-report.html")
    return EXIT_OK if all(r.status == "OK" for r in results) else EXIT_ISSUES


if __name__ == "__main__":
    sys.exit(main())
