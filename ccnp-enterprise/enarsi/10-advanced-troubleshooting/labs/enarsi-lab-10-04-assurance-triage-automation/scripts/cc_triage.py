#!/usr/bin/env python3
"""Triage Catalyst Center Assurance data: separate monitoring gaps, root causes and dependent symptoms.

Two sub-commands:

  collect  Read network/device/site health and issues from a live Catalyst Center through the Intent API and
           save them as JSON files (device-health.json, site-health.json, issues.json) in a directory.
           Credentials come from CC_USER / CC_PASSWORD (or an interactive prompt); the host from CC_HOST or --host.
           Nothing is written to disk except the API responses. Never commit those files from a production system.
  triage   Analyse a directory of those files (offline). The lab ships three snapshots in ../data.

Triage rules (see the lab README, section 8):
  1. Monitoring gap  - device Unreachable / no health while its site's client health is >= 80 %.
  2. Same adjacency  - a Connectivity issue on device A that names device B's management IP, when B also has a
                       Connectivity issue: one root cause seen from both ends.
  3. Dependent       - Onboarding issues at a site that also has an open Connectivity issue (DHCP replies need
                       routing back to the relay) are listed under that Connectivity issue.
  4. Everything else is an independent root-cause candidate, ordered by priority and occurrence count.

Examples
  python3 cc_triage.py triage ../data/before
  python3 cc_triage.py triage ../data/before --json
  CC_HOST=cc.lab.example.com CC_USER=assurance-ro python3 cc_triage.py collect --out ./snapshot --ca-file cc-ca.pem
"""
from __future__ import annotations

import argparse
import base64
import getpass
import json
import os
import re
import ssl
import sys
import urllib.request
from pathlib import Path

ENDPOINTS = {
    "device-health.json": "/dna/intent/api/v1/device-health",
    "site-health.json": "/dna/intent/api/v1/site-health",
    "issues.json": "/dna/intent/api/v1/issues?issueStatus=ACTIVE",
    "network-health.json": "/dna/intent/api/v1/network-health",
}
PRIO = {"P1": 1, "P2": 2, "P3": 3, "P4": 4}
CLI = {
    "Availability": ["ping <mgmt-ip> source <collector-side>", "show snmp group / show snmp user",
                     "show access-lists (SNMP and VTY ACLs)", "show ip ssh"],
    "Connectivity": ["show ip bgp summary", "show ip ospf neighbor", "show ip route <prefix>",
                     "show logging | include BGP|OSPF"],
    "Onboarding": ["show ip dhcp server statistics (server)", "show running-config interface <relay> | include helper",
                   "ping <server> source <relay-interface>"],
    "Device": ["show ntp associations", "show processes cpu sorted", "show memory statistics"],
}
IP_RE = re.compile(r"\b(\d{1,3}(?:\.\d{1,3}){3})\b")


# ---------------------------------------------------------------- collect (live)

def _ssl_context(ca_file: str | None) -> ssl.SSLContext:
    ctx = ssl.create_default_context()
    if ca_file:
        ctx.load_verify_locations(ca_file)
    return ctx


def _request(url: str, ctx: ssl.SSLContext, method: str = "GET", headers: dict | None = None) -> dict:
    if not url.startswith("https://"):
        raise ValueError("only https:// URLs are allowed")
    req = urllib.request.Request(url, method=method, headers=headers or {})  # noqa: S310 - scheme checked above
    with urllib.request.urlopen(req, context=ctx, timeout=30) as resp:  # noqa: S310 - scheme checked above
        return json.loads(resp.read().decode("utf-8"))


def collect(host: str, out: Path, ca_file: str | None) -> int:
    user = os.environ.get("CC_USER") or input("Catalyst Center user: ")
    password = os.environ.get("CC_PASSWORD") or getpass.getpass("Password: ")
    ctx = _ssl_context(ca_file)
    basic = base64.b64encode(f"{user}:{password}".encode()).decode()
    token = _request(f"https://{host}/dna/system/api/v1/auth/token", ctx, "POST",
                     {"Authorization": f"Basic {basic}", "Content-Type": "application/json"})["Token"]
    out.mkdir(parents=True, exist_ok=True)
    for name, path in ENDPOINTS.items():
        data = _request(f"https://{host}{path}", ctx, headers={"X-Auth-Token": token, "Accept": "application/json"})
        (out / name).write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
        print(f"saved {out / name}")
    return 0


# ---------------------------------------------------------------- triage (offline)

def _load(directory: Path, name: str) -> list[dict]:
    return json.loads((directory / name).read_text(encoding="utf-8")).get("response", [])


def triage(directory: Path) -> dict:
    devices = {d["uuid"]: d for d in _load(directory, "device-health.json")}
    by_ip = {d["ipAddress"]: d["name"] for d in devices.values()}
    sites = {s["siteId"]: s for s in _load(directory, "site-health.json")}
    site_by_name = {s["siteName"]: s for s in sites.values()}
    issues = [i for i in _load(directory, "issues.json") if str(i.get("status", "")).lower() == "active"]

    def dev_name(issue: dict) -> str:
        return devices.get(issue.get("deviceId"), {}).get("name", "?")

    gaps, used = [], set()
    for d in devices.values():
        site = site_by_name.get(d.get("location"), {})
        clients = site.get("healthyClientsPercentage")
        if d.get("reachabilityHealth") != "Reachable" and (clients is None or clients >= 80):
            related = [i["issueId"] for i in issues if i.get("deviceId") == d["uuid"] and i["category"] == "Availability"]
            used.update(related)
            gaps.append({"device": d["name"], "site": d.get("location"), "client_health": clients, "issues": related,
                         "verdict": "monitoring gap - users at this site are healthy; check collection (SNMP/SSH/ACL)",
                         "cli": CLI["Availability"]})

    conn = [i for i in issues if i["category"] == "Connectivity"]
    groups: list[dict] = []
    for i in sorted(conn, key=lambda x: (PRIO.get(x["priority"], 9), -x.get("issue_occurence_count", 0))):
        if i["issueId"] in used:
            continue
        group = {"root": i, "same_adjacency": [], "dependents": []}
        named = {by_ip[ip] for ip in IP_RE.findall(i["name"]) if ip in by_ip}
        for j in conn:
            if j is not i and j["issueId"] not in used and dev_name(j) in named:
                group["same_adjacency"].append(j)
                used.add(j["issueId"])
        sites_in_group = {i["siteId"]} | {j["siteId"] for j in group["same_adjacency"]}
        for j in issues:
            if j["category"] == "Onboarding" and j["siteId"] in sites_in_group and j["issueId"] not in used:
                group["dependents"].append(j)
                used.add(j["issueId"])
        used.add(i["issueId"])
        groups.append(group)

    independent = [i for i in issues if i["issueId"] not in used]
    independent.sort(key=lambda x: (PRIO.get(x["priority"], 9), -x.get("issue_occurence_count", 0)))

    def brief(i: dict) -> dict:
        return {"id": i["issueId"], "priority": i["priority"], "device": dev_name(i), "category": i["category"],
                "name": i["name"]}

    return {
        "snapshot": str(directory),
        "active_issues": len(issues),
        "monitoring_gaps": gaps,
        "root_causes": [
            {**brief(g["root"]), "cli": CLI["Connectivity"],
             "same_adjacency": [brief(j) for j in g["same_adjacency"]],
             "dependents": [brief(j) for j in g["dependents"]]} for g in groups
        ] + [{**brief(i), "cli": CLI.get(i["category"], []), "same_adjacency": [], "dependents": []}
             for i in independent],
        "site_health": [{"site": s["siteName"], "clients": s.get("healthyClientsPercentage"),
                         "network": s.get("networkHealthAverage")} for s in sites.values()],
    }


def print_report(r: dict) -> None:
    print(f'Snapshot {r["snapshot"]}: {r["active_issues"]} active issue(s)')
    for s in r["site_health"]:
        print(f'  site {s["site"]:22} client health {s["clients"]!s:>4} %  network health {s["network"]!s:>4}')
    print("\nMonitoring gaps (fix collection, not the network):")
    for g in r["monitoring_gaps"] or [{"device": "none"}]:
        print(f'  - {g["device"]}' + (f' ({", ".join(g["issues"])}): {g["verdict"]}' if "verdict" in g else ""))
    print("\nRoot-cause candidates (work top-down):")
    for n, rc in enumerate(r["root_causes"], 1):
        print(f'  {n}. {rc["priority"]} {rc["device"]} [{rc["category"]}] {rc["name"]} ({rc["id"]})')
        for j in rc["same_adjacency"]:
            print(f'       same adjacency seen from {j["device"]}: {j["name"]} ({j["id"]})')
        for j in rc["dependents"]:
            print(f'       likely consequence: {j["priority"]} {j["name"]} ({j["id"]}) - re-check after the fix')
        if rc["cli"]:
            print(f'       confirm: {" | ".join(rc["cli"])}')
    if not r["root_causes"] and not r["monitoring_gaps"]:
        print("  none - all clear")


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    sub = ap.add_subparsers(dest="cmd", required=True)
    c = sub.add_parser("collect", help="save live Intent API data (needs a reachable Catalyst Center)")
    c.add_argument("--host", default=os.environ.get("CC_HOST"), help="appliance FQDN (or CC_HOST)")
    c.add_argument("--out", type=Path, required=True)
    c.add_argument("--ca-file", help="PEM file of the CA that signed the appliance certificate")
    t = sub.add_parser("triage", help="analyse a saved snapshot directory")
    t.add_argument("directory", type=Path)
    t.add_argument("--json", action="store_true")
    args = ap.parse_args()
    try:
        if args.cmd == "collect":
            if not args.host:
                ap.error("set --host or CC_HOST")
            return collect(args.host, args.out, args.ca_file)
        result = triage(args.directory)
    except (OSError, KeyError, ValueError) as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 1
    if args.json:
        print(json.dumps(result, indent=2))
    else:
        print_report(result)
    return 0


if __name__ == "__main__":
    sys.exit(main())
