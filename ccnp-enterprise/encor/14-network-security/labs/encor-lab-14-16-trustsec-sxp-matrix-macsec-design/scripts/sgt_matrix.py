#!/usr/bin/env python3
"""Validate a TrustSec SGT matrix (YAML) and render IOS XE configuration from it (encor-lab-14-16).

Checks
  E1  every SGT used in the matrix is defined, and SGT values are 2..65519
  E2  every RBACL used in the matrix (and the default) is defined
  E3  RBACL entries use only the role-based syntax this lab allows (no IP addresses)
  E4  with a default-deny policy, every permitted TCP/UDP destination port has a matching *source* port permit in
      the reverse cell (SGACLs are stateless) - otherwise replies are dropped
  W1  an RBACL that does not end with an explicit deny (with log) hides denied traffic from the counters
  W2  an RBACL defined but never used

Usage
  python3 sgt_matrix.py ../policy/sgt-matrix.yaml                      # validate + print config
  python3 sgt_matrix.py ../policy/sgt-matrix.yaml --check-config ../configs/final/R2.cfg
Exit code 0 = no errors, 1 = errors (or config drift with --check-config).
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

import yaml

ACE_RE = re.compile(r"^(permit|deny) (ip|icmp|tcp|udp)(?: (src|dst) eq (\d{1,5}))?( log)?$")


def load(path: Path) -> dict:
    data = yaml.safe_load(path.read_text())
    for key in ("default", "sgts", "rbacls", "matrix"):
        if key not in data:
            raise SystemExit(f"{path}: missing top-level key '{key}'")
    return data


def validate(p: dict) -> tuple[list[str], list[str]]:
    errors: list[str] = []
    warnings: list[str] = []
    sgts = {int(k) for k in p["sgts"]}
    rbacls: dict[str, list[str]] = p["rbacls"]

    for s in sgts:
        if not 2 <= s <= 65519:
            errors.append(f"E1 SGT {s} out of range 2-65519")
    used = {p["default"]}
    for src, row in p["matrix"].items():
        for dst, acl in row.items():
            for tag in (int(src), int(dst)):
                if tag not in sgts:
                    errors.append(f"E1 cell {src}->{dst}: SGT {tag} not defined")
            used.add(acl)
            if acl not in rbacls:
                errors.append(f"E2 cell {src}->{dst}: RBACL {acl} not defined")
    if p["default"] not in rbacls:
        errors.append(f"E2 default RBACL {p['default']} not defined")

    for name, aces in rbacls.items():
        for ace in aces:
            if not ACE_RE.match(ace):
                errors.append(f"E3 {name}: unsupported or address-based entry '{ace}'")
        if not aces or not aces[-1].startswith("deny ip"):
            warnings.append(f"W1 {name}: does not end with 'deny ip log'")
        elif not aces[-1].endswith(" log"):
            warnings.append(f"W1 {name}: final deny has no 'log'")
        if name not in used:
            warnings.append(f"W2 {name}: defined but not used")

    default_denies = all(a.startswith("deny") for a in rbacls.get(p["default"], ["deny ip"]))
    if default_denies:
        for src, row in p["matrix"].items():
            for dst, acl in row.items():
                for ace in rbacls.get(acl, []):
                    m = ACE_RE.match(ace)
                    if not m or m.group(1) != "permit" or m.group(3) != "dst":
                        continue
                    proto, port = m.group(2), m.group(4)
                    rev_acl = p["matrix"].get(dst, {}).get(src) or p["matrix"].get(int(dst), {}).get(int(src))
                    needed = f"permit {proto} src eq {port}"
                    if not rev_acl or needed not in rbacls.get(rev_acl, []):
                        errors.append(f"E4 {src}->{dst} permits {proto}/{port} but reverse cell {dst}->{src} "
                                      f"({rev_acl or 'default ' + p['default']}) lacks '{needed}'")
    return errors, warnings


def render(p: dict) -> list[str]:
    lines: list[str] = []
    for name in sorted(p["rbacls"]):
        lines.append(f"ip access-list role-based {name}")
        lines += [f" {ace}" for ace in p["rbacls"][name]]
        lines.append("!")
    lines.append(f"cts role-based permissions default {p['default']}")
    for src in sorted(p["matrix"], key=int):
        for dst in sorted(p["matrix"][src], key=int):
            lines.append(f"cts role-based permissions from {src} to {dst} {p['matrix'][src][dst]}")
    return lines


def main() -> int:
    ap = argparse.ArgumentParser(description="Validate and render a TrustSec SGT matrix")
    ap.add_argument("policy", type=Path)
    ap.add_argument("--check-config", type=Path, help="device config that must contain the rendered lines")
    args = ap.parse_args()
    policy = load(args.policy)
    errors, warnings = validate(policy)
    for w in warnings:
        print("WARNING", w)
    for e in errors:
        print("ERROR  ", e)
    lines = render(policy)
    rc = 1 if errors else 0
    if args.check_config:
        cfg = {ln.rstrip() for ln in args.check_config.read_text().splitlines()}
        missing = [ln for ln in lines if ln != "!" and ln not in cfg]
        for ln in missing:
            print("DRIFT   missing in config:", ln.strip())
        rc |= 1 if missing else 0
        print(f"config check: {len(missing)} missing line(s)")
    else:
        print("\n".join(lines))
    print(f"result: {len(errors)} error(s), {len(warnings)} warning(s)")
    return rc


if __name__ == "__main__":
    sys.exit(main())
