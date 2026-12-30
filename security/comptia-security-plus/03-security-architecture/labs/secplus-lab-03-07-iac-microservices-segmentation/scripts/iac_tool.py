#!/usr/bin/env python3
"""Infrastructure-as-code helper for Security+ lab 03-07.

  iac_tool.py check  <stack.yaml>                 policy-as-code guardrails (exit 1 on any FAIL)
  iac_tool.py render <stack.yaml> > policy.nft    micro-segmentation ruleset from the declared flows
  iac_tool.py drift  <stack.yaml> <live.nft>      compare the live ruleset with what the code renders

Addresses are derived from the zone and the service's position, so the same code always renders the same policy
(idempotent, reviewable). Requires PyYAML.
"""
from __future__ import annotations

import difflib
import sys

import yaml

ZONES = {"dmz": "10.0.50", "app": "10.0.60", "pci": "10.0.70", "data": "10.0.80"}
EXTERNAL = {"internet": "0.0.0.0/0", "monitoring": "10.0.99.0/24"}
ALLOWED_PUBLIC_PORTS = {443}
ZONE_RANK = {"dmz": 0, "app": 1, "pci": 2, "data": 2}


def addresses(stack: dict) -> dict[str, list[str]]:
    out: dict[str, list[str]] = {}
    counters: dict[str, int] = {}
    for name, s in stack["services"].items():
        base = counters.get(s["zone"], 10)
        out[name] = [f"{ZONES[s['zone']]}.{base + i + 1}" for i in range(s["replicas"])]
        counters[s["zone"]] = base + 10
    return out


def check(stack: dict) -> int:
    svc = stack["services"]
    results = []

    def res(ok: bool, rule: str, msg: str, level: str = "FAIL") -> None:
        results.append(("PASS" if ok else level, rule, msg))

    for n, s in svc.items():
        tag = s["image"].rsplit(":", 1)[-1]
        res(tag not in ("latest", "") and ":" in s["image"], "P1 pinned image", f"{n}: tag '{tag}'")
        if s.get("public"):
            res(s["zone"] == "dmz" and set(s["ports"]) <= ALLOWED_PUBLIC_PORTS, "P2 public exposure",
                f"{n}: zone {s['zone']}, ports {s['ports']}")
        res(not ({22, 3389} & set(s["ports"])), "P3 no admin ports in services", f"{n}: ports {s['ports']}")
        if s["data"] in ("confidential", "restricted"):
            res(s["replicas"] >= 2, "P4 availability (replicas >= 2)", f"{n}: {s['replicas']} replica(s)")
            res(s["region"] in stack["meta"]["allowed_regions"], "P5 data sovereignty", f"{n}: region {s['region']}")
            if s["zone"] == "data":
                res(bool(s.get("encrypted_at_rest")), "P6 encryption at rest", f"{n}: {s.get('encrypted_at_rest')}")
    for src, dst, port in stack["flows"]:
        if src in svc and dst in svc:
            hop = ZONE_RANK[svc[dst]["zone"]] - ZONE_RANK[svc[src]["zone"]]
            res(hop <= 1, "P7 no zone skipping", f"{src}({svc[src]['zone']}) -> {dst}({svc[dst]['zone']}):{port}")
        if dst in svc:
            res(port in svc[dst]["ports"] or port == 9100, "P8 flow targets a declared port", f"{src} -> {dst}:{port}")
    fails = 0
    for r in results:
        if r[0] != "PASS":
            fails += 1
            print(f"{r[0]:<4}  {r[1]:<34} {r[2]}")
    print(f"{len(results) - fails} passed, {fails} failed")
    return 1 if fails else 0


def render(stack: dict) -> str:
    addr = addresses(stack)
    lines = ["# RENDERED by iac_tool.py from stack.yaml - do not edit by hand", "table inet microseg {"]
    for n, ips in addr.items():
        lines.append(f"    set {n.replace('-', '_')} {{ type ipv4_addr; elements = {{ {', '.join(ips)} }} }}")
    lines += ["    chain forward {", "        type filter hook forward priority filter; policy drop;",
              "        ct state established,related accept", "        ct state invalid drop"]
    for src, dst, port in stack["flows"]:
        s = f"ip saddr {EXTERNAL[src]}" if src in EXTERNAL else f"ip saddr @{src.replace('-', '_')}"
        targets = list(addr) if dst == "*" else [dst]
        for t in targets:
            lines.append(f"        {s} ip daddr @{t.replace('-', '_')} tcp dport {port} accept comment \"{src}->{t}\"")
    lines += ['        log prefix "microseg-drop " drop', "    }", "}"]
    return "\n".join(lines) + "\n"


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        print(__doc__)
        return 2
    stack = yaml.safe_load(open(argv[1], encoding="utf-8"))
    if argv[0] == "check":
        return check(stack)
    if argv[0] == "render":
        sys.stdout.write(render(stack))
        return 0
    if argv[0] == "drift" and len(argv) == 3:
        want = [x for x in render(stack).splitlines() if not x.lstrip().startswith("#")]
        have = [x for x in open(argv[2], encoding="utf-8").read().splitlines() if not x.lstrip().startswith("#")]
        diff = [d for d in difflib.unified_diff(want, have, "rendered-from-code", "live", lineterm="", n=0)
                if not d.startswith("@@")]
        print("\n".join(diff) if diff else "no drift")
        return 1 if diff else 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
