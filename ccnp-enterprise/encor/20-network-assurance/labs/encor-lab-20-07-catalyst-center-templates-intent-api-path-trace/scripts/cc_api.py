#!/usr/bin/env python3
"""Small Catalyst Center Intent API client for assurance workflows: issues and path trace.

Live mode talks to a Catalyst Center (for example the DevNet always-on sandbox, which is read-only;
path trace may be unavailable there). Offline mode (--offline DIR) reads the representative JSON in
../fixtures so the whole workflow can be practised without an appliance.

Credentials come from CC_USER / CC_PASSWORD or an interactive prompt; nothing is stored.

Examples
  python3 cc_api.py --offline ../fixtures issues --priority P1 P2
  python3 cc_api.py --offline ../fixtures path-trace --src 10.0.10.10 --dst 10.0.100.10 --dport 443 --proto TCP
  CC_USER=devnetuser python3 cc_api.py --host sandboxdnac.cisco.com issues
"""
from __future__ import annotations

import argparse
import getpass
import json
import os
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

OFFLINE_FILES = {
    ("POST", "/dna/system/api/v1/auth/token"): "auth-token.json",
    ("GET", "/dna/intent/api/v1/issues"): "issues.json",
    ("POST", "/dna/intent/api/v1/flow-analysis"): "flow-analysis-post.json",
    ("GET", "/dna/intent/api/v1/flow-analysis/{id}"): "flow-analysis-result.json",
}


class Client:
    def __init__(self, host: str | None, offline: Path | None, verify: bool | str, timeout: float = 30.0):
        self.host, self.offline, self.verify, self.timeout = host, offline, verify, timeout
        self.token: str | None = None

    def call(self, method: str, path: str, template: str | None = None, **kwargs) -> dict:
        if self.offline:
            name = OFFLINE_FILES[(method, template or path)]
            return json.loads((self.offline / name).read_text(encoding="utf-8"))
        import requests  # late import: offline mode needs only the standard library

        headers = {"Accept": "application/json", "Content-Type": "application/json"}
        if self.token:
            headers["X-Auth-Token"] = self.token
        resp = requests.request(method, f"https://{self.host}{path}", headers=headers, verify=self.verify,
                                timeout=(5, self.timeout), **kwargs)
        if resp.status_code >= 400:
            raise RuntimeError(f"{method} {path} -> HTTP {resp.status_code}: {resp.text[:300]}")
        return resp.json()

    def login(self) -> None:
        user = os.environ.get("CC_USER") or ("offline" if self.offline else input("Username: ").strip())
        password = os.environ.get("CC_PASSWORD") or ("" if self.offline else getpass.getpass("Password: "))
        self.token = self.call("POST", "/dna/system/api/v1/auth/token", auth=(user, password))["Token"]


def cmd_issues(client: Client, args: argparse.Namespace) -> int:
    issues = client.call("GET", "/dna/intent/api/v1/issues", params={"issueStatus": "ACTIVE"})["response"]
    if args.priority:
        issues = [i for i in issues if i.get("priority") in args.priority]
    issues.sort(key=lambda i: (i.get("priority", "P9"), -int(i.get("last_occurence_time") or 0)))
    print(f"{'Pri':<4} {'AI':<4} {'Category':<13} {'Count':>5}  {'Last seen (UTC)':<17} Name")
    for i in issues:
        seen = datetime.fromtimestamp(int(i["last_occurence_time"]) / 1000, tz=timezone.utc).strftime("%Y-%m-%d %H:%M")
        print(f"{i['priority']:<4} {i.get('aiDriven', '-'):<4} {i['category']:<13} {i['issue_occurence_count']:>5}  "
              f"{seen:<17} {i['name']}")
    return 0


def acl_text(iface: dict | None) -> tuple[str, str, str]:
    phys = (iface or {}).get("physicalInterface") or {}
    acl = phys.get("aclAnalysis") or {}
    aces = "; ".join(a.get("ace", "") for a in acl.get("matchingAces") or [])
    return phys.get("name", "-"), f"{acl.get('aclName') or '-'}:{acl.get('result', '-')}", aces


def cmd_path_trace(client: Client, args: argparse.Namespace) -> int:
    body = {"sourceIP": args.src, "destIP": args.dst, "protocol": args.proto,
            "inclusions": ["INTERFACE-STATS", "ACL-TRACE", "DEVICE-STATS"]}
    if args.dport:
        body["destPort"] = str(args.dport)
    flow_id = client.call("POST", "/dna/intent/api/v1/flow-analysis", json=body)["response"]["flowAnalysisId"]
    print(f"flow analysis {flow_id} requested", file=sys.stderr)
    for _ in range(args.polls):
        result = client.call("GET", f"/dna/intent/api/v1/flow-analysis/{flow_id}",
                             template="/dna/intent/api/v1/flow-analysis/{id}")["response"]
        status = result["request"]["status"]
        if status in ("COMPLETED", "FAILED"):
            break
        time.sleep(args.interval)
    else:
        print("path trace did not complete in time", file=sys.stderr)
        return 3
    if status == "FAILED":
        print(f"path trace FAILED: {result.get('detailedStatus')}", file=sys.stderr)
        return 3
    blocked = None
    print(f"{'Hop':<3} {'Device':<8} {'IP':<12} {'Ingress':<20} {'In ACL':<18} {'Egress':<20} {'Out ACL':<18}")
    for n, el in enumerate(result["networkElementsInfo"]):
        in_if, in_acl, in_aces = acl_text(el.get("ingressInterface"))
        out_if, out_acl, out_aces = acl_text(el.get("egressInterface"))
        print(f"{n:<3} {el['name']:<8} {el.get('ip', '-'):<12} {in_if:<20} {in_acl:<18} {out_if:<20} {out_acl:<18}")
        for direction, acl, aces, ifname in (("in", in_acl, in_aces, in_if), ("out", out_acl, out_aces, out_if)):
            if acl.endswith(":DENY") and blocked is None:
                blocked = f"{el['name']} {ifname} {direction}bound, ACL {acl.split(':')[0]} ({aces})"
    print(f"\nRESULT: {'BLOCKED at ' + blocked if blocked else 'no ACL denies this flow'}")
    return 2 if blocked else 0


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    src = p.add_mutually_exclusive_group(required=True)
    src.add_argument("--host", help="Catalyst Center address")
    src.add_argument("--offline", type=Path, help="directory with fixture JSON files")
    tls = p.add_mutually_exclusive_group()
    tls.add_argument("--ca-bundle", help="PEM file to trust for the controller certificate")
    tls.add_argument("--insecure", action="store_true", help="disable TLS verification (lab only, warns)")
    sub = p.add_subparsers(dest="cmd", required=True)
    s = sub.add_parser("issues", help="list active issues, P1 first")
    s.add_argument("--priority", nargs="*", choices=["P1", "P2", "P3", "P4"])
    s = sub.add_parser("path-trace", help="run a path trace and find the first ACL that denies the flow")
    s.add_argument("--src", required=True)
    s.add_argument("--dst", required=True)
    s.add_argument("--dport", type=int)
    s.add_argument("--proto", default="TCP", choices=["TCP", "UDP", "ICMP"])
    s.add_argument("--polls", type=int, default=20)
    s.add_argument("--interval", type=float, default=3.0)
    args = p.parse_args(argv)
    verify: bool | str = args.ca_bundle or True
    if args.insecure:
        print("WARNING: TLS certificate verification is DISABLED (--insecure).", file=sys.stderr)
        verify = False
    client = Client(args.host, args.offline, verify)
    try:
        client.login()
        return {"issues": cmd_issues, "path-trace": cmd_path_trace}[args.cmd](client, args)
    except (RuntimeError, KeyError, OSError) as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
