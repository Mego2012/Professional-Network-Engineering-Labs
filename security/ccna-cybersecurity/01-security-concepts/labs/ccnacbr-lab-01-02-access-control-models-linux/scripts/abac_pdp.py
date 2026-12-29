#!/usr/bin/env python3
"""Tiny attribute-based access control (ABAC) policy decision point (PDP) - lab ccnacbr-lab-01-02.

A policy is a list of rules. Each rule has an effect (permit/deny) and conditions over four attribute
groups: subject, resource, action and environment. Combining algorithm: deny-overrides, and the
default is deny (no applicable permit -> deny). Standard library only.

Condition syntax (all conditions of a rule must match):
  {"attr": "subject.department", "op": "eq",  "value": "finance"}
  {"attr": "env.hour",           "op": "between", "value": [8, 18]}     # 8 <= hour < 18
  {"attr": "resource.classification", "op": "in", "value": ["internal", "public"]}
  {"attr": "subject.clearance",  "op": "gte_attr", "value": "resource.level"}   # compare two attributes
  {"attr": "subject.user",       "op": "eq_attr",  "value": "resource.created_by"}

Usage:  python3 abac_pdp.py ../data/abac-policy.json ../data/abac-requests.json [--trace]
"""
from __future__ import annotations

import argparse
import json
import sys


def get(req: dict, path: str):
    group, _, name = path.partition(".")
    return req.get(group, {}).get(name)


def match(cond: dict, req: dict) -> bool:
    left, op, value = get(req, cond["attr"]), cond["op"], cond["value"]
    if left is None:
        return False  # a missing attribute never satisfies a condition
    if op == "eq":
        return left == value
    if op == "ne":
        return left != value
    if op == "in":
        return left in value
    if op == "between":
        return value[0] <= left < value[1]
    if op == "eq_attr":
        return left == get(req, value)
    if op == "gte_attr":
        right = get(req, value)
        return right is not None and left >= right
    raise ValueError(f"unknown operator {op!r}")


def decide(policy: dict, req: dict, trace: bool = False) -> tuple[str, str]:
    permits = []
    for rule in policy["rules"]:
        if all(match(c, req) for c in rule["conditions"]):
            if trace:
                print(f"      matched {rule['id']} ({rule['effect']})")
            if rule["effect"] == "deny":
                return "DENY", rule["id"]  # deny-overrides
            permits.append(rule["id"])
    if permits:
        return "PERMIT", ",".join(permits)
    return "DENY", "default-deny"


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("policy")
    ap.add_argument("requests")
    ap.add_argument("--trace", action="store_true")
    args = ap.parse_args()
    with open(args.policy, encoding="utf-8") as fh:
        policy = json.load(fh)
    with open(args.requests, encoding="utf-8") as fh:
        requests = json.load(fh)
    wrong = 0
    for req in requests:
        decision, why = decide(policy, req, args.trace)
        expected = req.get("expect")
        mark = "" if expected is None else ("ok" if expected == decision else "UNEXPECTED")
        wrong += mark == "UNEXPECTED"
        print(f"{req['id']:4} {decision:6} by {why:28} {req['description']} {mark}")
    return 1 if wrong else 0


if __name__ == "__main__":
    sys.exit(main())
