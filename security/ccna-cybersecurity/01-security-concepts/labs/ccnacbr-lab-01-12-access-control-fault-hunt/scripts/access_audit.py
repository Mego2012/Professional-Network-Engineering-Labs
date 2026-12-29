#!/usr/bin/env python3
"""Rule-based access-control audit for lab ccnacbr-lab-01-12 (standard library only).

Compares an evidence directory (from collect-evidence.sh) with data/policy.json and the HR roster, and prints
FAIL/PASS per automated check plus a MANUAL list for what a script cannot judge safely.
Usage: python3 access_audit.py EVIDENCE_DIR [--policy ../data/policy.json] [--roster ../data/hr-roster.csv]
"""
from __future__ import annotations

import argparse
import csv
import ipaddress
import json
import re
from pathlib import Path

HERE = Path(__file__).resolve().parent


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("evidence", type=Path)
    ap.add_argument("--policy", type=Path, default=HERE.parent / "data" / "policy.json")
    ap.add_argument("--roster", type=Path, default=HERE.parent / "data" / "hr-roster.csv")
    a = ap.parse_args()
    pol = json.loads(a.policy.read_text(encoding="utf-8"))
    ev = a.evidence
    fails = 0

    def report(ok: bool, check: str, detail: str) -> None:
        nonlocal fails
        fails += not ok
        print(f"{'PASS' if ok else 'FAIL'}  {check:<34} {detail}")

    # 1 DAC: permissions for "other" on the share
    bad = [ln for ln in (ev / "modes.txt").read_text().splitlines() if ln and int(ln.split()[0][-1]) & 4]
    report(not bad, "DAC other-read on share", "; ".join(f"{b.split()[0]} {b.split()[-1]}" for b in bad) or "none")

    # 2 DAC: named-user ACL entries (owner-granted exceptions)
    named, current = [], None
    for ln in (ev / "getfacl.txt").read_text().splitlines():
        if ln.startswith("# file:"):
            current = ln.split(":", 1)[1].strip()
        m = re.match(r"^(default:)?user:([^:]+):(\S+)", ln)
        if m and m.group(2) not in pol["allowed_named_acl_users"]:
            named.append(f"{current} {m.group(0)}")
    report(not named, "DAC named-user ACL entries", "; ".join(named) or "none")

    # 3 RBAC: group membership vs HR roster (joiner/mover/leaver)
    with open(a.roster, encoding="utf-8") as fh:
        roster = {r["user"]: r for r in csv.DictReader(fh)}
    issues = []
    for ln in (ev / "groups.txt").read_text().splitlines():
        name, _, _, members = ln.split(":")
        for u in filter(None, members.split(",")):
            role = roster.get(u, {}).get("role", "")
            if name in pol["groups"] and name != role:
                issues.append(f"{u} in {name} (roster role: {role or 'none'})")
    report(not issues, "RBAC membership vs HR roster", "; ".join(issues) or "none")

    # 4 RBAC/least privilege: sudo commands that allow shell escapes, or wildcards in arguments
    #   ('*' in sudoers arguments also matches '/', spaces and '..', so it can reach paths outside the intent)
    sudo_bad = []
    for ln in (ev / "sudoers.txt").read_text().splitlines():
        if ln.strip().startswith("#") or "ALL=" not in ln:
            continue
        cmds = re.sub(r"^.*?\)\s*", "", ln)                 # drop "who host=(runas)"
        cmds = re.sub(r"^(NO)?PASSWD:\s*", "", cmds)
        for cmd in cmds.split(", "):
            words = cmd.split()
            binary = Path(words[0]).name if words else ""
            why = "shell escape" if binary in pol["sudo_forbidden_binaries"] else "wildcard" if "*" in cmd else ""
            if why:
                sudo_bad.append(f"{ln.split()[0]} -> {cmd.strip()} [{why}]")
    report(not sudo_bad, "RBAC sudo commands", "; ".join(sudo_bad) or "none")

    # 5 Rule-based: first SSH accept rule must be restricted to allowed sources
    allowed = [ipaddress.ip_network(n) for n in pol["ssh_allowed_sources"]]
    first = next((ln.strip() for ln in (ev / "nft.txt").read_text().splitlines()
                  if "dport 22" in ln and "accept" in ln), "")
    m = re.search(r"saddr (\S+)", first)
    ok = bool(m) and any(ipaddress.ip_network(m.group(1), strict=False).subnet_of(n) for n in allowed)
    report(ok, "Rule-based first SSH rule", first or "no SSH rule")

    print("\nMANUAL - verify by reading the evidence (a script cannot judge these reliably):")
    print(f"  MAC        aa-status: are {', '.join(pol['apparmor_enforce'])} in ENFORCE mode?            -> aa-status.txt")
    print(f"  Time-based is pam_time.so active for {', '.join(pol['pam_time_services'])}, and does time.conf match policy? -> pam_time.txt, time.conf.txt")
    print(f"  AAA        is every path in {pol['audit_watch']} watched by auditd?                -> auditctl.txt")
    print("  ABAC       does the PDP policy still give the expected decisions?          -> lab 01-02 abac_pdp.py")

    print(f"\n{fails} automated check(s) failed")
    return 1 if fails else 0


if __name__ == "__main__":
    raise SystemExit(main())
