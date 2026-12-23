#!/usr/bin/env python3
"""Check an SD-Access migration map against the traditional campus it replaces (lab encor-lab-12-03).

The script reads the as-is distribution switch configuration (VLAN SVIs and their subnets) and a
YAML migration map written by the learner, then applies the design criteria of the lab:

  C1  every routed VLAN is placed exactly once: in a VN pool, in the underlay, or outside the fabric
  C2  each pool keeps the subnet and the gateway address of its SVI (hosts need no re-addressing)
  C3  camera/IoT pools are macro-segmented: not in the same VN as user pools
  C4  management stays out of the overlay (underlay / global routing table)
  C5  every pool has a default SGT; SGT values are unique and in 2-65519
  C6  SGACL contracts only reference known groups in the SAME VN (cross-VN traffic is a
      fusion/firewall decision, not an SGACL)
  C7  every VN has a border hand-off: unique VLAN 2-4094, /30 inside 10.255.0.0/16, not overlapping pools
  C8  every VLAN bridged with a Layer 2 hand-off during migration names exactly one gateway location

Usage: python3 check_migration_map.py ../configs/final/DSW1.cfg migration-map.yaml
Exit code 0 when all criteria pass, 1 otherwise.
"""
from __future__ import annotations

import ipaddress
import re
import sys

import yaml


def svis_from_config(path: str) -> dict[int, ipaddress.IPv4Interface]:
    svis: dict[int, ipaddress.IPv4Interface] = {}
    current: int | None = None
    with open(path, encoding="utf-8") as fh:
        for line in fh:
            m = re.match(r"^interface Vlan(\d+)\s*$", line)
            if m:
                current = int(m.group(1))
                continue
            if not line.startswith(" "):
                current = None
            m = re.match(r"^ ip address (\S+) (\S+)\s*$", line)
            if m and current is not None:
                svis[current] = ipaddress.IPv4Interface(f"{m.group(1)}/{m.group(2)}")
    return svis


def check(svis: dict[int, ipaddress.IPv4Interface], mp: dict) -> list[str]:
    errs: list[str] = []
    placed: dict[int, str] = {}
    pools: list[dict] = []
    group_vn: dict[str, str] = {}

    for vn, body in (mp.get("virtual_networks") or {}).items():
        for pool in body.get("pools") or []:
            pool = dict(pool, vn=vn)
            pools.append(pool)
            vlan = pool.get("vlan")
            if vlan in placed:
                errs.append(f"C1 VLAN {vlan} placed twice ({placed[vlan]} and VN {vn})")
            placed[vlan] = f"VN {vn}"
            if pool.get("sgt_name"):
                group_vn[pool["sgt_name"]] = vn
    for key in ("underlay", "outside_fabric"):
        for vlan in mp.get(key) or []:
            if vlan in placed:
                errs.append(f"C1 VLAN {vlan} placed twice ({placed[vlan]} and {key})")
            placed[vlan] = key
    for vlan in svis:
        if vlan not in placed:
            errs.append(f"C1 VLAN {vlan} ({svis[vlan].network}) is not placed anywhere")
    for vlan in placed:
        if vlan not in svis:
            errs.append(f"C1 VLAN {vlan} does not exist as an SVI on the traditional campus")

    for p in pools:
        svi = svis.get(p.get("vlan"))
        if not svi:
            continue
        if str(svi.network) != str(p.get("prefix")):
            errs.append(f"C2 pool {p.get('name')}: prefix {p.get('prefix')} != SVI subnet {svi.network}")
        if str(svi.ip) != str(p.get("gateway")):
            errs.append(f"C2 pool {p.get('name')}: gateway {p.get('gateway')} != current gateway {svi.ip}")

    user_vns = {p["vn"] for p in pools if "USER" in str(p.get("name", "")).upper()}
    for p in pools:
        if re.search(r"CAMERA|IOT", str(p.get("name", "")), re.I) and p["vn"] in user_vns:
            errs.append(f"C3 pool {p['name']} shares VN {p['vn']} with user pools (needs macro-segmentation)")

    mgmt = [v for v, s in svis.items() if v == 99]
    for v in mgmt:
        if placed.get(v, "").startswith("VN"):
            errs.append(f"C4 management VLAN {v} must not be an overlay pool")

    sgts = mp.get("scalable_groups") or {}
    seen: dict[int, str] = {}
    for name, value in sgts.items():
        if not isinstance(value, int) or not 2 <= value <= 65519:
            errs.append(f"C5 SGT {name}={value} outside 2-65519")
        elif value in seen:
            errs.append(f"C5 SGT value {value} used by {seen[value]} and {name}")
        else:
            seen[value] = name
    for p in pools:
        if p.get("sgt_name") not in sgts:
            errs.append(f"C5 pool {p.get('name')}: default SGT '{p.get('sgt_name')}' not defined")

    for c in mp.get("contracts") or []:
        src, dst = c.get("src"), c.get("dst")
        for g in (src, dst):
            if g not in sgts:
                errs.append(f"C6 contract {src}->{dst}: unknown group {g}")
        if src in group_vn and dst in group_vn and group_vn[src] != group_vn[dst]:
            errs.append(f"C6 contract {src}->{dst} crosses VNs {group_vn[src]}/{group_vn[dst]}: "
                        "enforce at the fusion router or firewall instead")
        if c.get("action") not in ("permit", "deny"):
            errs.append(f"C6 contract {src}->{dst}: action must be permit or deny")

    pool_nets = []
    for p in pools:
        try:
            pool_nets.append(ipaddress.IPv4Network(str(p.get("prefix"))))
        except ValueError:
            errs.append(f"C2 pool {p.get('name')}: prefix '{p.get('prefix')}' is not a valid IPv4 prefix")
    vlans_used: set[int] = set()
    handoffs = {h.get("vn"): h for h in mp.get("border_handoff") or []}
    for vn in (mp.get("virtual_networks") or {}):
        h = handoffs.get(vn)
        if not h:
            errs.append(f"C7 VN {vn} has no border hand-off")
            continue
        vlan = h.get("vlan")
        if not isinstance(vlan, int) or not 2 <= vlan <= 4094 or vlan in vlans_used or vlan in svis:
            errs.append(f"C7 VN {vn}: hand-off VLAN {vlan} invalid, reused or clashing with a campus VLAN")
        vlans_used.add(vlan)
        try:
            net = ipaddress.IPv4Network(str(h.get("subnet")))
        except ValueError:
            errs.append(f"C7 VN {vn}: hand-off subnet {h.get('subnet')} invalid")
            continue
        if net.prefixlen != 30 or not net.subnet_of(ipaddress.IPv4Network("10.255.0.0/16")):
            errs.append(f"C7 VN {vn}: hand-off subnet {net} must be a /30 inside 10.255.0.0/16")
        if any(net.overlaps(p) for p in pool_nets):
            errs.append(f"C7 VN {vn}: hand-off subnet {net} overlaps a host pool")

    for l2 in mp.get("l2_handoff") or []:
        if l2.get("gateway") not in ("fabric", "legacy"):
            errs.append(f"C8 L2 hand-off VLAN {l2.get('vlan')}: gateway must be exactly 'fabric' or 'legacy'")
        if l2.get("vlan") not in svis:
            errs.append(f"C8 L2 hand-off VLAN {l2.get('vlan')} is not a campus VLAN")
    return errs


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print(__doc__)
        return 2
    svis = svis_from_config(argv[0])
    with open(argv[1], encoding="utf-8") as fh:
        mp = yaml.safe_load(fh) or {}
    errs = check(svis, mp)
    print(f"campus SVIs found: {', '.join(f'Vlan{v}={n.network}' for v, n in sorted(svis.items()))}")
    if errs:
        print(f"RESULT: FAIL ({len(errs)} finding(s))")
        for e in errs:
            print(f"  - {e}")
        return 1
    print("RESULT: PASS - criteria C1-C8 met")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
