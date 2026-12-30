#!/usr/bin/env python3
"""Correlate MDM, ISE session/posture and EDR inventories and report compliance gaps (lab 05-10).

Join key: MAC address (lowercase); serial joins MDM and EDR when MACs differ.
Usage: python3 gap_hunt.py ../data ../configs/compliance-rules.yaml
"""
from __future__ import annotations

import csv
import sys
from datetime import datetime, timedelta
from pathlib import Path

import yaml


def rows(path: Path) -> list[dict]:
    with path.open(encoding="utf-8") as fh:
        return list(csv.DictReader(fh))


def ts(s: str) -> datetime | None:
    return datetime.fromisoformat(s) if s else None


def ver(v: str) -> tuple[int, ...]:
    return tuple(int(x) for x in v.split("."))


def hunt(data: Path, rules: dict) -> list[tuple[str, str, str]]:
    now = datetime.fromisoformat(rules["now"])
    mdm = {r["mac"].lower(): r for r in rows(data / "mdm-export.csv")}
    ise = {r["mac"].lower(): r for r in rows(data / "ise-sessions.csv")}
    edr = {r["mac"].lower(): r for r in rows(data / "edr-computers.csv")}
    edr_by_serial = {r["serial"]: r for r in edr.values()}
    out: list[tuple[str, str, str]] = []

    def add(sev: str, mac: str, msg: str) -> None:
        out.append((sev, mac, msg))

    for mac, s in sorted(ise.items()):
        m = mdm.get(mac)
        full = s["authz_profile"] in rules["full_access_authz"]
        if m is None:
            add("HIGH", mac, f"on the network as {s['username']} with {s['authz_profile']} but unknown to MDM")
        if full and s["posture_status"] != "Compliant":
            add("HIGH", mac, f"posture {s['posture_status']} but full access ({s['authz_profile']}) - authorization rule gap")
        if s["posture_status"] == "Compliant" and ts(s["last_posture"]) < now - timedelta(days=rules["reassessment_days"]):
            add("MEDIUM", mac, f"Compliant result is stale (last assessed {s['last_posture'][:10]}) - reassessment not enforced")
        if s["authz_profile"] in rules["mobile_mdm_authz"] and m is not None and m["compliant"] != "true":
            add("HIGH", mac, f"MDM says non-compliant but ISE gave {s['authz_profile']} - MDM attribute not used in policy")
        if m is not None and m["compliant"] == "true" and s["posture_status"] == "NonCompliant":
            add("LOW", mac, "MDM compliant but ISE posture NonCompliant - requirement mismatch between the two")

    for mac, m in sorted(mdm.items()):
        if ts(m["last_checkin"]) < now - timedelta(days=rules["mdm_checkin_max_days"]):
            add("MEDIUM", mac, f"MDM last check-in {m['last_checkin'][:10]} - compliance flag is stale")
        if m["platform"] in rules["edr_required_platforms"] and m["encrypted"] != "true":
            add("HIGH", mac, "disk not encrypted")
        if m["platform"] in rules["edr_required_platforms"]:
            e = edr.get(mac) or edr_by_serial.get(m["serial"])
            if e is None:
                add("HIGH", mac, f"{m['platform']} device of {m['owner']} has no EDR connector")
                continue
            if ver(e["connector_version"]) < ver(rules["min_connector_version"]):
                add("MEDIUM", mac, f"EDR connector {e['connector_version']} below {rules['min_connector_version']}")
            if ts(e["last_seen"]) < now - timedelta(days=rules["edr_last_seen_max_days"]):
                add("HIGH", mac, f"EDR connector silent since {e['last_seen'][:10]} (disabled or broken)")
    order = {"HIGH": 0, "MEDIUM": 1, "LOW": 2}
    return sorted(out, key=lambda x: (order[x[0]], x[1], x[2]))


def main() -> int:
    rules = yaml.safe_load(Path(sys.argv[2]).read_text(encoding="utf-8"))
    findings = hunt(Path(sys.argv[1]), rules)
    for sev, mac, msg in findings:
        print(f"{sev:<6} {mac}  {msg}")
    print(f"total {len(findings)}: " + ", ".join(f"{s}={sum(1 for f in findings if f[0] == s)}" for s in ("HIGH", "MEDIUM", "LOW")))
    return 1 if any(f[0] == "HIGH" for f in findings) else 0


if __name__ == "__main__":
    sys.exit(main())
