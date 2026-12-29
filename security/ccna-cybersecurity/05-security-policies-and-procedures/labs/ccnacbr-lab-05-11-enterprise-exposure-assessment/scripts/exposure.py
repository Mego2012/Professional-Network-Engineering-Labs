#!/usr/bin/env python3
"""Lab 05-11: enterprise exposure assessment - join management, profiling and data-classification evidence.

For every asset: data classes found (5.9) -> derived criticality; who reaches it and on which ports, and
what it sends out (5.7); server-profile deviations (5.8); patch and vulnerability state, management and MDM
(5.1). Prints findings per asset, policy-design warnings and a ranked exposure list. Standard library only.

  python3 scripts/exposure.py --data data --policy data/policy.json
"""
from __future__ import annotations

import argparse
import csv
import ipaddress
import json
from collections import defaultdict
from pathlib import Path

RANK = ["low", "medium", "high", "critical"]
WEIGHT = {"low": 1, "medium": 2, "high": 3, "critical": 4}


def load(data: Path, name: str) -> list[dict]:
    with (data / name).open(newline="", encoding="utf-8") as fh:
        return list(csv.DictReader(fh))


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--data", type=Path, required=True)
    ap.add_argument("--policy", type=Path, required=True)
    a = ap.parse_args()
    pol = json.loads(a.policy.read_text(encoding="utf-8"))
    assets = {r["hostname"]: r for r in load(a.data, "assets.csv")}
    by_ip = {r["ip"]: r["hostname"] for r in assets.values()}
    zones = {z: ipaddress.ip_network(n) for z, n in pol["zones"].items()}
    crit = {z: ipaddress.ip_network(n) for z, n in pol["critical_zones"].items()}
    findings: dict[str, list[str]] = defaultdict(list)

    def zone_of(ip: str) -> str:
        addr = ipaddress.ip_address(ip)
        return next((z for z, n in zones.items() if addr in n), "external")

    print("== Policy design checks ==")
    for z, n in crit.items():
        share = sum(ipaddress.ip_address(r["ip"]) in n for r in assets.values()) / len(assets)
        if share > 0.5:
            print(f"  WARNING critical zone '{z}' {n} covers {share:.0%} of all assets - the critical asset space is meaningless")

    # 5.9 + 5.1.a: data classes and derived criticality
    classes = defaultdict(set)
    for r in load(a.data, "data-scan.csv"):
        for c in r["classes"].split(";"):
            if c != "none":
                classes[r["hostname"]].add(c)
                if c in ("PHI", "PSI") and assets[r["hostname"]]["zone"] not in ("regulated",):
                    findings[r["hostname"]].append(f"DATA {c} outside the regulated zone: {r['path']} ({r['records']} records)")
    derived = {}
    for h, asset in assets.items():
        floor = max((pol["data_class_floor"][c] for c in classes[h]), key=RANK.index, default="low")
        derived[h] = max(asset["declared_criticality"], floor, key=RANK.index)
        if derived[h] != asset["declared_criticality"]:
            findings[h].append(f"CRITICALITY declared {asset['declared_criticality']} but data ({', '.join(sorted(classes[h]))}) requires {derived[h]}")
        if asset["managed"] != "yes" and classes[h]:
            findings[h].append(f"UNMANAGED endpoint holds {', '.join(sorted(classes[h]))}")

    # 5.7: reachability of the critical address space, throughput, ports, session duration
    allowed = {(r["src_zone"], int(r["dst_port"])) for r in pol["allowed_to_critical"]}
    allowed_ext = {e.split()[0] for e in pol["allowed_external"]}
    for f in load(a.data, "flows-30d.csv"):
        src, dst, port = f["src_ip"], f["dst_ip"], int(f["dst_port"])
        dst_host = by_ip.get(dst)
        src_host = by_ip.get(src, src)
        if any(ipaddress.ip_address(dst) in n for n in crit.values()) and (zone_of(src), port) not in allowed:
            findings[dst_host or dst].append(f"REACH {src} ({zone_of(src)}) -> :{port} not in the allowed list ({f['flows']} flows)")
        if zone_of(dst) == "external":
            size = int(f["bytes"])
            vol = f"{size / 1e9:.1f} GB" if size >= 1e9 else f"{size / 1e6:.1f} MB"
            if f"{dst}:{port}" not in allowed_ext:
                findings[src_host].append(f"EGRESS {dst}:{port} not approved, {vol} in 30 days")
            if port not in pol["approved_ports_outbound"]:
                findings[src_host].append(f"PORT outbound {port}/{f['proto']} not approved")
        if int(f["max_duration_s"]) > pol["max_session_hours"] * 3600:
            findings[src_host].append(f"DURATION {src} -> {dst}:{port} lasted {int(f['max_duration_s']) / 3600:.1f} h")

    # 5.8: server profile deviations
    for r in load(a.data, "server-deviations.csv"):
        if r["in_baseline"] != "yes":
            findings[r["hostname"]].append(f"PROFILE {r['element']}: {r['value']}")

    # 5.1.d / 5.1.e: patch age and vulnerabilities
    for v in load(a.data, "vulns.csv"):
        sla = pol["patch_sla_days"][v["severity"]]
        overdue = int(v["patch_age_days"]) > sla
        if overdue or v["known_exploited"] == "yes":
            findings[v["hostname"]].append(
                f"VULN {v['finding']} cvss {v['cvss']}" + (" known-exploited" if v["known_exploited"] == "yes" else "")
                + (f", patch {v['patch_age_days']} d > SLA {sla} d" if overdue else ""))

    # 5.1.c: MDM
    for m in load(a.data, "mdm-endpoints.csv"):
        if m["managed"] != "yes" and m["holds_protected_data"]:
            findings[f"mobile:{m['device']}"].append(f"MDM unmanaged {m['platform']} of {m['user']} holds {m['holds_protected_data']}")

    print("\n== Findings per asset ==")
    scores = []
    for h in sorted(findings):
        level = derived.get(h, "high")
        score = WEIGHT[level] * len(findings[h])
        scores.append((score, h, level))
        print(f"{h} (criticality {level})")
        for line in findings[h]:
            print(f"    {line}")
    print("\n== Ranked exposure (criticality weight x findings) ==")
    for i, (score, h, level) in enumerate(sorted(scores, key=lambda t: (-t[0], t[1])), 1):
        print(f"  #{i:<2} {score:>3}  {h:<14} {level}")


if __name__ == "__main__":
    main()
