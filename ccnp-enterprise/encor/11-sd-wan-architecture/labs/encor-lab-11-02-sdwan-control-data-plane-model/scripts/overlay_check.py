#!/usr/bin/env python3
"""Validate a Catalyst SD-WAN overlay description and predict its control and data plane.

Lab: encor-lab-11-02-sdwan-control-data-plane-model (static model, no controller needed).

The script reads a YAML file that describes the controllers and WAN edges of an overlay and:
  1. checks the identifiers a real overlay refuses to work without (organization name, unique
     system IPs, valid site IDs, known colours, one TLOC per colour per edge);
  2. predicts the control plane: control connections and OMP peers per edge;
  3. predicts the data plane: which TLOC pairs build IPsec tunnels with BFD, honouring
     same-site suppression and `restrict`, for full mesh or hub-and-spoke;
  4. optionally prints a tunnel-scale comparison for N branches.

It is a teaching model of documented default behaviour, not a re-implementation of the controller.
Usage:
  python3 overlay_check.py overlay.yaml
  python3 overlay_check.py overlay.yaml --hub-site 100
  python3 overlay_check.py overlay.yaml --scale 40
"""
from __future__ import annotations

import argparse
import ipaddress
import itertools
import sys

import yaml

COLOURS = {
    "mpls", "metro-ethernet", "private1", "private2", "private3", "private4", "private5", "private6",
    "biz-internet", "public-internet", "lte", "3g", "blue", "bronze", "custom1", "custom2", "custom3",
    "default", "gold", "green", "red", "silver",
}
PRIVATE_COLOURS = {"mpls", "metro-ethernet", "private1", "private2", "private3", "private4", "private5", "private6"}


def load(path: str) -> dict:
    with open(path, encoding="utf-8") as fh:
        return yaml.safe_load(fh) or {}


def validate(ov: dict) -> list[str]:
    errors: list[str] = []
    org = ov.get("organization")
    if not org:
        errors.append("overlay: 'organization' is missing")
    if not ov.get("validator"):
        errors.append("overlay: 'validator' address is missing (edges cannot start onboarding)")
    seen_sysip: dict[str, str] = {}
    devices = [("controller", c) for c in ov.get("controllers", [])]
    if ov.get("manager"):
        devices.append(("manager", ov["manager"]))
    devices += [("edge", e) for e in ov.get("edges", [])]
    seen_tloc_ip: dict[str, str] = {}
    for kind, dev in devices:
        name = dev.get("name", "?")
        sysip = str(dev.get("system_ip", ""))
        try:
            ipaddress.IPv4Address(sysip)
        except ValueError:
            errors.append(f"{name}: system_ip '{sysip}' is not a dotted-decimal IPv4 value")
        if sysip in seen_sysip:
            errors.append(f"{name}: system_ip {sysip} duplicates {seen_sysip[sysip]}")
        seen_sysip[sysip] = name
        if kind != "edge":
            continue
        if dev.get("organization", org) != org:
            errors.append(f"{name}: organization '{dev.get('organization')}' != overlay '{org}' "
                          "(certificate check fails, control connections stay down)")
        site = dev.get("site_id")
        if not isinstance(site, int) or not 1 <= site <= 4294967295:
            errors.append(f"{name}: site_id '{site}' must be an integer 1-4294967295")
        tlocs = dev.get("tlocs", [])
        if not tlocs:
            errors.append(f"{name}: no TLOC (transport interface) defined")
        colours = [t.get("color") for t in tlocs]
        for c in colours:
            if c not in COLOURS:
                errors.append(f"{name}: unknown color '{c}'")
        for c in {c for c in colours if colours.count(c) > 1}:
            errors.append(f"{name}: color '{c}' used on more than one TLOC (a TLOC is system-ip + color + encap)")
        for t in tlocs:
            ip = str(t.get("ip", ""))
            if ip in seen_tloc_ip:
                errors.append(f"{name}: TLOC address {ip} duplicates {seen_tloc_ip[ip]}")
            seen_tloc_ip[ip] = name
    return errors


def tunnel_allowed(a: dict, b: dict) -> bool:
    if a.get("restrict") or b.get("restrict"):
        return a["color"] == b["color"]
    return True


def data_plane(ov: dict, hub_site: int | None) -> list[tuple[str, str, str, str]]:
    tunnels = []
    for e1, e2 in itertools.combinations(ov.get("edges", []), 2):
        if e1["site_id"] == e2["site_id"]:
            continue  # edges at the same site never build overlay tunnels to each other
        if hub_site is not None and hub_site not in (e1["site_id"], e2["site_id"]):
            continue  # hub-and-spoke control policy: spokes only learn hub TLOCs
        for t1 in e1["tlocs"]:
            for t2 in e2["tlocs"]:
                if tunnel_allowed(t1, t2):
                    tunnels.append((e1["name"], t1["color"], e2["name"], t2["color"]))
    return tunnels


def control_plane(ov: dict) -> dict[str, tuple[int, int, int]]:
    n_ctrl = len(ov.get("controllers", []))
    per_tloc = min(int(ov.get("max_control_connections", 2)), n_ctrl)
    out = {}
    for e in ov.get("edges", []):
        to_controllers = per_tloc * len(e["tlocs"])
        to_manager = 1 if ov.get("manager") else 0
        omp_peers = min(int(ov.get("max_omp_sessions", 2)), n_ctrl)
        out[e["name"]] = (to_controllers, to_manager, omp_peers)
    return out


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("overlay")
    ap.add_argument("--hub-site", type=int, help="model a hub-and-spoke control policy with this hub site-id")
    ap.add_argument("--scale", type=int, help="also print tunnel counts for N branches with 2 TLOCs each")
    args = ap.parse_args(argv)
    ov = load(args.overlay)

    errors = validate(ov)
    if errors:
        print("VALIDATION: FAIL")
        for e in errors:
            print(f"  - {e}")
        return 1
    print("VALIDATION: OK")

    print("\nCONTROL PLANE (per edge)")
    print(f"  {'edge':12} {'to-controllers':>14} {'to-manager':>10} {'omp-peers':>9}")
    for name, (c, m, o) in control_plane(ov).items():
        print(f"  {name:12} {c:>14} {m:>10} {o:>9}")

    tunnels = data_plane(ov, args.hub_site)
    mode = f"hub-and-spoke (hub site {args.hub_site})" if args.hub_site is not None else "full mesh"
    print(f"\nDATA PLANE: {mode}: {len(tunnels)} edge-to-edge IPsec tunnels (one BFD session each, seen at both ends)")
    per_edge: dict[str, int] = {e["name"]: 0 for e in ov.get("edges", [])}
    for a, ca, b, cb in tunnels:
        per_edge[a] += 1
        per_edge[b] += 1
        print(f"  {a}:{ca:<14} <-> {b}:{cb}")
    print("  BFD sessions per edge: " + ", ".join(f"{k}={v}" for k, v in per_edge.items()))
    for e in ov.get("edges", []):
        for t in e["tlocs"]:
            kind = "private (uses private IP)" if t["color"] in PRIVATE_COLOURS else "public (uses NAT public IP)"
            print(f"  TLOC {e['system_ip']}/{t['color']}: {kind}{', restrict' if t.get('restrict') else ''}")

    if args.scale:
        n = args.scale
        full = n * (n - 1) // 2 * 2
        hub = n * 2 * 2
        print(f"\nSCALE: {n} branches, 2 TLOCs each (mpls restrict + biz-internet), 2 hub edges")
        print(f"  full mesh branch-to-branch tunnels: {full}")
        print(f"  hub-and-spoke tunnels:              {hub}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
