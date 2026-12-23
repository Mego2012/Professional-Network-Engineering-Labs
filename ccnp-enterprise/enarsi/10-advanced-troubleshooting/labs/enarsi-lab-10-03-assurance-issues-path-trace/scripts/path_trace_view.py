#!/usr/bin/env python3
"""Show Assurance issues and a path-trace (flow-analysis) result as tables, and flag what to check on the CLI.

Usage
  python3 path_trace_view.py issues ../data/issues-before.json [--status active]
  python3 path_trace_view.py trace ../data/flow-analysis-before.json [--expected R3 R2 R1]

trace exits with status 1 when an ACL denies the flow or the path differs from --expected, so it can be used as a
before/after check.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

PRIORITY_ORDER = {"P1": 1, "P2": 2, "P3": 3, "P4": 4}


def load(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def show_issues(path: Path, status: str | None) -> int:
    issues = load(path)["response"]
    if status:
        issues = [i for i in issues if i.get("status") == status]
    for i in sorted(issues, key=lambda x: PRIORITY_ORDER.get(x.get("priority", "P4"), 9)):
        print(f'{i["priority"]} [{i.get("status", "?"):8}] {i["deviceName"]:4} {i.get("category", ""):12} {i["name"]}')
        for action in i.get("suggestedActions", []):
            print(f"      -> {action}")
    print(f"{len(issues)} issue(s)")
    return 0


def acl_text(side: dict | None) -> tuple[str, str, bool]:
    if not side:
        return "-", "", False
    phys = side.get("physicalInterface", {})
    acl = phys.get("aclAnalysis", {})
    result = acl.get("result", "NO_ACL")
    detail = acl.get("aclName", "")
    if acl.get("matchingAces"):
        detail += " (" + "; ".join(a["ace"] for a in acl["matchingAces"]) + ")"
    return phys.get("name", "-"), f"{result} {detail}".strip(), result == "DENY"


def show_trace(path: Path, expected: list[str] | None) -> int:
    resp = load(path)["response"]
    req = resp["request"]
    print(f'Path trace {req["sourceIP"]} -> {req["destIP"]} {req.get("protocol", "")}/{req.get("destPort", "")}'
          f' status {req.get("status")}  (computed {resp.get("lastUpdate", "?")})')
    print(f'{"#":>2} {"Hop":8} {"Ingress":20} {"Ingress ACL":45} {"Egress":20} Egress ACL')
    denied, routers = [], []
    for n, el in enumerate(resp["networkElementsInfo"], 1):
        in_if, in_acl, in_deny = acl_text(el.get("ingressInterface"))
        out_if, out_acl, out_deny = acl_text(el.get("egressInterface"))
        if el.get("type") == "Routers":
            routers.append(el["name"])
        print(f'{n:>2} {el["name"]:8} {in_if:20} {in_acl:45} {out_if:20} {out_acl}')
        if in_deny or out_deny:
            denied.append(f'{el["name"]} {in_if if in_deny else out_if}')
    rc = 0
    for d in denied:
        print(f"! ACL DENY at {d}: check 'show access-lists' hit counters and 'show ip interface' on that device")
        rc = 1
    if expected and routers != expected:
        print(f"! Path {' > '.join(routers)} differs from expected {' > '.join(expected)}: "
              "check routing on the first diverging hop (show ip route, show ip ospf neighbor)")
        rc = 1
    if rc == 0:
        print("Path matches expectations and no ACL denies the flow.")
    return rc


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    sub = ap.add_subparsers(dest="cmd", required=True)
    pi = sub.add_parser("issues")
    pi.add_argument("file", type=Path)
    pi.add_argument("--status", choices=["active", "resolved", "ignored"])
    pt = sub.add_parser("trace")
    pt.add_argument("file", type=Path)
    pt.add_argument("--expected", nargs="+", metavar="ROUTER")
    args = ap.parse_args()
    try:
        if args.cmd == "issues":
            return show_issues(args.file, args.status)
        return show_trace(args.file, args.expected)
    except (OSError, KeyError, ValueError) as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
