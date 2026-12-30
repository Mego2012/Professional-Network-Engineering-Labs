#!/usr/bin/env python3
"""Identity review for Security+ lab 03-09: privilege creep, hidden admin paths, gMSA candidates, account hygiene.

  identity_review.py <ad-export.json> [--stale-days 90]

Findings:
  CREEP      effective group membership (nested groups resolved) not justified by the user's role baseline
  ADMINPATH  user reaches Domain Admins through nested groups although not a Domain Admin by role
  GMSA       user account with an SPN and a non-expiring password -> migrate to a gMSA
  STALE      enabled account without logon for more than --stale-days
  SHARED     shared/generic account (no individual accountability)
  PROTECT    privileged account not in Protected Users
  GMSAHOST   gMSA used on a host that is not allowed to retrieve its password
"""
from __future__ import annotations

import json
import sys
from datetime import date


def effective_groups(member: str, groups: dict[str, list[str]]) -> dict[str, list[str]]:
    """Return {group: path} for every group the member belongs to, directly or through nesting."""
    found: dict[str, list[str]] = {}
    frontier = [(member, [member])]
    while frontier:
        m, path = frontier.pop()
        for g, members in groups.items():
            if m in members and g not in found:
                found[g] = path + [g]
                frontier.append((g, path + [g]))
    return found


def main(argv: list[str]) -> int:
    if not argv:
        print(__doc__)
        return 2
    d = json.load(open(argv[0], encoding="utf-8"))
    stale_days = int(argv[argv.index("--stale-days") + 1]) if "--stale-days" in argv else 90
    today = date.fromisoformat(d["export_date"])
    groups, base = d["groups"], d["role_baseline"]
    findings: list[tuple[str, str, str]] = []
    for u in d["users"]:
        if not u["enabled"]:
            continue
        eff = effective_groups(u["sam"], groups)
        allowed = set(base.get(u["title"], []))
        for g, path in sorted(eff.items()):
            if g not in allowed:
                kind = "ADMINPATH" if g == "Domain Admins" else "CREEP"
                findings.append((kind, u["sam"], f"{g} via {' -> '.join(path)}" if len(path) > 2 else g))
        if u["spn"] and u["pwd_never_expires"]:
            findings.append(("GMSA", u["sam"], f"SPN {u['spn'][0]}, password set {u['pwd_last_set']}"))
        idle = (today - date.fromisoformat(u["last_logon"])).days
        if idle > stale_days:
            findings.append(("STALE", u["sam"], f"no logon for {idle} days"))
        if u["title"] == "Shared":
            findings.append(("SHARED", u["sam"], "generic account, password never expires"))
        if (u["admin_account"] or "Domain Admins" in eff) and "Protected Users" not in eff:
            findings.append(("PROTECT", u["sam"], "privileged but not in Protected Users"))
    for g in d["gmsa"]:
        allowed_hosts = {h.rstrip("$") for h in groups.get(g["allowed_hosts_group"], [])}
        for h in g["used_on"]:
            if h not in allowed_hosts:
                findings.append(("GMSAHOST", g["sam"], f"used on {h}, not in {g['allowed_hosts_group']}"))
    order = ["ADMINPATH", "CREEP", "GMSA", "GMSAHOST", "PROTECT", "SHARED", "STALE"]
    for f in sorted(findings, key=lambda x: (order.index(x[0]), x[1])):
        print(f"{f[0]:<10} {f[1]:<13} {f[2]}")
    print(f"\n{len(findings)} finding(s)")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
