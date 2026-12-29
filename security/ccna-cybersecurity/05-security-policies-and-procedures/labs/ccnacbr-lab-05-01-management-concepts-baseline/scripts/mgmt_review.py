#!/usr/bin/env python3
"""Lab 05-01: one-page review of the five management disciplines (CCNA Cybersecurity 5.1).

Reads the lab's synthetic CSV/config files and prints:
  1. asset management       - discovered hosts vs CMDB (unknown, missing, retired-but-alive, unmanaged)
  2. configuration management - effective sshd settings vs the golden baseline (drift)
  3. mobile device management - compliance of each enrolled phone/tablet
  4. patch management       - updates outside the SLA for their severity
  5. vulnerability management - findings ranked by a simple contextual risk score

Standard library only. Usage:
  python3 scripts/mgmt_review.py --data data --as-of 2026-12-28
"""
from __future__ import annotations

import argparse
import csv
from datetime import date
from pathlib import Path

PATCH_SLA_DAYS = {"critical": 14, "high": 30, "medium": 60, "low": 90}   # lab policy, not a standard
CRITICALITY_WEIGHT = {"critical": 1.5, "high": 1.25, "medium": 1.0, "low": 0.75}
MDM_MAX_CHECKIN_DAYS = 14


def rows(path: Path) -> list[dict]:
    with path.open(newline="", encoding="utf-8") as fh:
        return list(csv.DictReader(fh))


def parse_conf(path: Path) -> dict[str, str]:
    out = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if line and not line.startswith("#"):
            key, _, value = line.partition(" ")
            out[key.lower()] = value.strip()
    return out


def asset_section(data: Path) -> dict[str, dict]:
    cmdb = {r["ip"]: r for r in rows(data / "cmdb-assets.csv")}
    seen = {r["ip"]: r for r in rows(data / "discovered-hosts.csv")}
    print("== 1. Asset management (discovery vs CMDB) ==")
    for ip, host in sorted(seen.items()):
        if ip not in cmdb:
            print(f"  UNKNOWN   {ip:<15} {host['hostname_seen']:<12} ports {host['open_ports']} first seen {host['first_seen']}")
    for ip, asset in sorted(cmdb.items()):
        if asset["status"] == "active" and ip not in seen:
            print(f"  MISSING   {ip:<15} {asset['hostname']:<12} in CMDB but not answering")
        if asset["status"] == "retired" and ip in seen:
            print(f"  ZOMBIE    {ip:<15} {asset['hostname']:<12} retired in CMDB but still on the network")
        if asset["managed_by"] == "none" and asset["status"] == "active":
            print(f"  UNMANAGED {ip:<15} {asset['hostname']:<12} no configuration/patch tool owns it")
    return {a["hostname"]: a for a in cmdb.values()}


def config_section(data: Path) -> None:
    print("== 2. Configuration management (sshd drift vs baseline HH-LNX-SSH v3) ==")
    base = parse_conf(data / "configs" / "sshd-baseline.conf")
    for running in sorted((data / "configs").glob("sshd-*-running.conf")):
        host = running.stem.split("-")[1]
        cur = parse_conf(running)
        drift = [(k, base[k], cur.get(k, "<absent>")) for k in base if cur.get(k) != base[k]]
        status = "COMPLIANT" if not drift else f"DRIFT ({len(drift)})"
        print(f"  {host:<8} {status}")
        for key, want, got in drift:
            print(f"           {key}: baseline '{want}' running '{got}'")


def mdm_section(data: Path, as_of: date) -> None:
    print(f"== 3. Mobile device management (stale check-in > {MDM_MAX_CHECKIN_DAYS} days) ==")
    for d in rows(data / "mdm-devices.csv"):
        issues = []
        major = lambda v: [int(x) for x in v.split(".")]  # noqa: E731
        if major(d["os_version"]) < major(d["min_os_required"]):
            issues.append(f"OS {d['os_version']} < {d['min_os_required']}")
        if d["encrypted"] != "yes":
            issues.append("not encrypted")
        if d["passcode_set"] != "yes":
            issues.append("no passcode")
        if d["jailbroken_or_rooted"] == "yes":
            issues.append("rooted/jailbroken")
        age = (as_of - date.fromisoformat(d["last_checkin"])).days
        if age > MDM_MAX_CHECKIN_DAYS:
            issues.append(f"last check-in {age} days ago")
        verdict = "compliant" if not issues else "NON-COMPLIANT: " + ", ".join(issues)
        print(f"  {d['device_id']} {d['platform']:<8} data={d['corporate_data']:<9} {verdict}")


def patch_section(data: Path, as_of: date) -> None:
    print("== 4. Patch management (SLA: critical 14d, high 30d, medium 60d) ==")
    for p in rows(data / "patch-status.csv"):
        released = date.fromisoformat(p["released"])
        sla = PATCH_SLA_DAYS[p["severity"]]
        if p["installed"]:
            took = (date.fromisoformat(p["installed"]) - released).days
            state = "ok" if took <= sla else "LATE"
            print(f"  {p['hostname']:<9} {p['update_id']:<34} installed after {took:>2}d ({state})")
        else:
            age = (as_of - released).days
            state = "OVERDUE" if age > sla else "pending, within SLA"
            print(f"  {p['hostname']:<9} {p['update_id']:<34} missing for {age:>2}d ({state})")


def vuln_section(data: Path, assets: dict[str, dict]) -> None:
    print("== 5. Vulnerability management (risk = CVSS x criticality + exploit + exposure) ==")
    scored = []
    for v in rows(data / "vuln-findings.csv"):
        crit = assets[v["hostname"]]["criticality"]
        score = float(v["cvss_base"]) * CRITICALITY_WEIGHT[crit]
        score += 1.0 if v["exploit_available"] == "yes" else 0.0
        score += 1.0 if v["internet_exposed"] == "yes" else 0.0
        scored.append((round(score, 2), v, crit))
    for rank, (score, v, crit) in enumerate(sorted(scored, key=lambda t: -t[0]), 1):
        print(f"  #{rank} {score:>5}  {v['finding_id']} {v['hostname']:<9} ({crit:<8}) cvss {v['cvss_base']}  {v['title']}")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--data", type=Path, default=Path(__file__).resolve().parent.parent / "data")
    ap.add_argument("--as-of", type=date.fromisoformat, default=date.today())
    args = ap.parse_args()
    assets = asset_section(args.data)
    config_section(args.data)
    mdm_section(args.data, args.as_of)
    patch_section(args.data, args.as_of)
    vuln_section(args.data, assets)


if __name__ == "__main__":
    main()
