#!/usr/bin/env python3
"""Reconcile WAN edge routers between Catalyst Center and SD-WAN Manager (encor-lab-17-03).

Reads Catalyst Center routers (family=Routers, all pages) and SD-WAN Manager edges (device-type vedge),
joins them by hostname, flags onboarding gaps, version mismatches and unreachable devices, optionally
collects 'show version' through the Catalyst Center command runner for mismatched devices, and writes a
JSON report validated against schemas/reconcile-report.schema.json.

Environment: LAB_CC_URL, LAB_CC_USER, LAB_CC_PASSWORD, LAB_VM_URL, LAB_VM_USER, LAB_VM_PASSWORD
(missing passwords are prompted with getpass). Defaults point at the local mock on 127.0.0.1:8443.
Exit codes: 0 consistent, 1 issues found, 2 API, input or schema error.
"""
from __future__ import annotations

import argparse
import getpass
import json
import logging
import os
import sys
from datetime import datetime, timezone
from pathlib import Path

import requests
from ccsd_client import ApiError, CatalystCenter, SdwanManager
from jsonschema import Draft202012Validator

SCHEMA = Path(__file__).resolve().parent / "schemas" / "reconcile-report.schema.json"
MOCK = "http://127.0.0.1:8443"


def secret(var: str, prompt: str) -> str:
    return os.environ.get(var) or getpass.getpass(prompt)


def reconcile(cc_routers: list[dict], edges: list[dict]) -> list[dict]:
    cc = {d["hostname"]: d for d in cc_routers}
    vm = {d["host-name"]: d for d in edges}
    rows = []
    for name in sorted(cc.keys() | vm.keys()):
        c, v = cc.get(name), vm.get(name)
        row = {
            "hostname": name,
            "in_catalyst_center": c is not None,
            "in_sdwan_manager": v is not None,
            "management_ip": c["managementIpAddress"] if c else None,
            "system_ip": v["system-ip"] if v else None,
            "cc_version": c["softwareVersion"] if c else None,
            "sdwan_version": v["version"] if v else None,
            "issues": [],
        }
        if not c:
            row["issues"].append("not managed by Catalyst Center")
        if not v:
            row["issues"].append("not an SD-WAN edge")
        if c and v and c["softwareVersion"] != v["version"]:
            row["issues"].append(f"version mismatch: Catalyst Center {c['softwareVersion']}, SD-WAN {v['version']}")
        if (c and c["reachabilityStatus"] != "Reachable") or (v and v["reachability"] != "reachable"):
            row["issues"].append("unreachable in at least one controller")
        rows.append(row)
    return rows


def build_report(rows: list[dict], cc_url: str, vm_url: str, evidence: dict[str, str]) -> dict:
    return {
        "generated": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "sources": {"catalyst_center": cc_url, "sdwan_manager": vm_url},
        "summary": {
            "devices": len(rows),
            "in_both": sum(r["in_catalyst_center"] and r["in_sdwan_manager"] for r in rows),
            "with_issues": sorted(r["hostname"] for r in rows if r["issues"]),
        },
        "devices": rows,
        "evidence": evidence,
    }


def schema_errors(report: dict) -> list[str]:
    validator = Draft202012Validator(json.loads(SCHEMA.read_text(encoding="utf-8")))
    return [f"{'/'.join(map(str, e.absolute_path)) or '<root>'}: {e.message}" for e in validator.iter_errors(report)]


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--cc-url", default=os.environ.get("LAB_CC_URL", MOCK))
    parser.add_argument("--vm-url", default=os.environ.get("LAB_VM_URL", MOCK))
    parser.add_argument("--page-size", type=int, default=500)
    parser.add_argument("--collect", action="store_true", help="run 'show version' on mismatched devices")
    parser.add_argument("--ca-bundle", help="CA file for HTTPS controllers (default: system trust store)")
    parser.add_argument("-o", "--output", type=Path)
    parser.add_argument("-v", "--verbose", action="store_true")
    args = parser.parse_args(argv)
    logging.basicConfig(level=logging.DEBUG if args.verbose else logging.WARNING, format="%(levelname)s %(message)s")
    verify: bool | str = args.ca_bundle or True

    try:
        cc = CatalystCenter(args.cc_url, os.environ.get("LAB_CC_USER", "netops"),
                            secret("LAB_CC_PASSWORD", "Catalyst Center password: "), verify=verify)
        cc_routers = list(cc.devices(page_size=args.page_size, family="Routers"))
        with SdwanManager(args.vm_url, os.environ.get("LAB_VM_USER", "netops"),
                          secret("LAB_VM_PASSWORD", "SD-WAN Manager password: "), verify=verify) as vm:
            edges = [d for d in vm.get("/device") if d.get("device-type") == "vedge"]
        rows = reconcile(cc_routers, edges)
        evidence: dict[str, str] = {}
        if args.collect:
            ids = {d["hostname"]: d["id"] for d in cc_routers}
            targets = [r["hostname"] for r in rows if any(i.startswith("version mismatch") for i in r["issues"])]
            if targets:
                for result in cc.run_commands([ids[h] for h in targets], ["show version"]):
                    host = next(h for h in targets if ids[h] == result["deviceUuid"])
                    evidence[host] = result["commandResponses"]["SUCCESS"].get("show version", "")
    except (ApiError, TimeoutError, requests.RequestException) as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 2

    report = build_report(rows, args.cc_url, args.vm_url, evidence)
    problems = schema_errors(report)
    if problems:
        print("report failed schema validation:\n  " + "\n  ".join(problems), file=sys.stderr)
        return 2
    for r in rows:
        print(f"{r['hostname']:<10} CC:{'yes' if r['in_catalyst_center'] else 'no ':<4} SD-WAN:"
              f"{'yes' if r['in_sdwan_manager'] else 'no ':<4} {'; '.join(r['issues']) or 'OK'}")
    print(f"API calls: Catalyst Center {cc.calls}, SD-WAN Manager {vm.calls}")
    if args.output:
        args.output.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return 1 if report["summary"]["with_issues"] else 0


if __name__ == "__main__":
    sys.exit(main())
