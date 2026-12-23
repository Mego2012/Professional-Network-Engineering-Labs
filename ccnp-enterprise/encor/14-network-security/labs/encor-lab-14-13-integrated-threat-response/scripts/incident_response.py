#!/usr/bin/env python3
"""Turn Suricata alerts into an incident record and an IOC block on the NGFW (encor-lab-14-13).

Reads Suricata eve.json (one JSON object per line), keeps alerts whose signature ID is in --sids, groups them by
internal host, extracts the indicators (external IPs, SNI, DNS names) and prints an incident record. With --apply it
adds the external IPs to the nftables set inet/filter/c2_block with a timeout (block at the NGFW). Host containment
(RADIUS CoA) is a separate, deliberate step on the AAA server - see the README playbook.

Usage:
  python3 incident_response.py --eve /var/log/suricata/eve.json --sids 1000010,1000011,1000012
  sudo python3 incident_response.py --eve /var/log/suricata/eve.json --sids 1000010,1000011 --apply --timeout 2h
"""
from __future__ import annotations

import argparse
import ipaddress
import json
import re
import shutil
import subprocess
import sys
from collections import defaultdict
from pathlib import Path

INTERNAL = [ipaddress.ip_network(n) for n in ("10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16")]
TIMEOUT_RE = re.compile(r"^\d+[smhd]$")


def is_internal(ip: str) -> bool:
    try:
        addr = ipaddress.ip_address(ip)
    except ValueError:
        return False
    return any(addr in net for net in INTERNAL)


def load_alerts(eve: Path, sids: set[int]) -> list[dict]:
    alerts = []
    with eve.open(encoding="utf-8") as fh:
        for n, line in enumerate(fh, 1):
            try:
                ev = json.loads(line)
            except json.JSONDecodeError:
                print(f"skipping malformed line {n}", file=sys.stderr)
                continue
            if ev.get("event_type") == "alert" and ev.get("alert", {}).get("signature_id") in sids:
                alerts.append(ev)
    return alerts


def build_incident(alerts: list[dict]) -> dict:
    hosts: dict[str, dict] = defaultdict(lambda: {"alerts": 0, "signatures": set(), "first": None, "last": None})
    iocs = {"ips": set(), "sni": set(), "dns": set()}
    for ev in alerts:
        src, dst = ev.get("src_ip", ""), ev.get("dest_ip", "")
        inside, outside = (src, dst) if is_internal(src) else (dst, src)
        h = hosts[inside]
        h["alerts"] += 1
        h["signatures"].add(f"{ev['alert']['signature_id']} {ev['alert']['signature']} [{ev['alert'].get('action')}]")
        ts = ev.get("timestamp")
        h["first"] = min(filter(None, [h["first"], ts]))
        h["last"] = max(filter(None, [h["last"], ts]))
        if outside and not is_internal(outside):
            iocs["ips"].add(outside)
        if ev.get("tls", {}).get("sni"):
            iocs["sni"].add(ev["tls"]["sni"])
        dns = ev.get("dns", {})
        for q in (dns.get("query") or []) + (dns.get("queries") or []):  # Suricata 6 vs 7 alert metadata
            if q.get("rrname"):
                iocs["dns"].add(q["rrname"])
        if ev.get("dns", {}).get("rrname"):
            iocs["dns"].add(ev["dns"]["rrname"])
    return {
        "affected_hosts": {ip: {**v, "signatures": sorted(v["signatures"])} for ip, v in sorted(hosts.items())},
        "indicators": {k: sorted(v) for k, v in iocs.items()},
        "recommended_actions": [
            "block indicator IPs at the NGFW (this script, --apply)",
            "contain each affected host with a RADIUS CoA to the quarantine VLAN (AAA server)",
            "collect endpoint telemetry for the affected hosts, then eradicate and release",
        ],
    }


def block_ips(ips: list[str], timeout: str) -> None:
    if not TIMEOUT_RE.match(timeout):
        raise SystemExit("timeout must look like 30m, 2h or 1d")
    if shutil.which("nft") is None:
        raise SystemExit("nft not found - run on FW1")
    for ip in ips:
        ipaddress.ip_address(ip)   # never pass unvalidated text to nft
        cmd = ["nft", "add", "element", "inet", "filter", "c2_block", "{", f"{ip} timeout {timeout}", "}"]
        proc = subprocess.run(cmd, capture_output=True, text=True, check=False)
        print(f"block {ip} for {timeout}: {'ok' if proc.returncode == 0 else proc.stderr.strip()}")


def main() -> int:
    ap = argparse.ArgumentParser(description="Suricata alerts -> incident record -> NGFW block")
    ap.add_argument("--eve", type=Path, required=True)
    ap.add_argument("--sids", required=True, help="comma-separated signature IDs to act on")
    ap.add_argument("--apply", action="store_true")
    ap.add_argument("--timeout", default="1h")
    args = ap.parse_args()
    sids = {int(s) for s in args.sids.split(",") if s.strip()}
    incident = build_incident(load_alerts(args.eve, sids))
    print(json.dumps(incident, indent=2))
    if args.apply and incident["indicators"]["ips"]:
        block_ips(incident["indicators"]["ips"], args.timeout)
    return 0 if incident["affected_hosts"] else 1


if __name__ == "__main__":
    sys.exit(main())
