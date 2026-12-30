#!/usr/bin/env python3
"""Mechanical configuration lint for the Security+ lab 03-12 design package.

  review_lint.py <package-dir>

Covers only what a tool can decide from syntax: firewall default policies and destination-less accept rules,
risky sshd options, WireGuard peers with more than one host route, and account hygiene flags. Design decisions
(models, sovereignty, placement, failure modes, single points of failure) are deliberately NOT checked - that is
the reviewer's job.
"""
from __future__ import annotations

import csv
import re
import sys
from pathlib import Path


def main(pkg: Path) -> int:
    out = []
    nft = (pkg / "fw01.nft").read_text()
    for chain, policy in re.findall(r"chain (\w+) \{\s*type filter hook \w+ priority \w+; policy (\w+);", nft):
        if policy == "accept":
            out.append(("fw01.nft", f"chain {chain} has policy accept"))
    for line in nft.splitlines():
        s = line.strip()
        if s.endswith("accept") or " accept comment" in s:
            if s.startswith("ip saddr") and "daddr" not in s and "dport" not in s:
                out.append(("fw01.nft", f"rule without destination/port: {s.split(' comment')[0]}"))
            if s.startswith("tcp dport 22") and "saddr" not in s:
                out.append(("fw01.nft", "SSH accepted from any source"))
    risky = {"permitrootlogin": "yes", "passwordauthentication": "yes", "allowtcpforwarding": "yes",
             "permittunnel": "yes"}
    for line in (pkg / "sshd-bastion.conf").read_text().splitlines():
        if line.strip() and not line.startswith("#"):
            k, v = line.split(None, 1)
            if risky.get(k.lower()) == v.strip().lower():
                out.append(("sshd-bastion.conf", f"{k} {v.strip()}"))
            if k.lower() == "maxauthtries" and int(v) > 4:
                out.append(("sshd-bastion.conf", f"MaxAuthTries {v.strip()}"))
    peer = None
    for line in (pkg / "wg0-fw01.conf").read_text().splitlines():
        if line.startswith("#"):
            peer = line.lstrip("# ").strip()
        m = re.match(r"AllowedIPs\s*=\s*(.+)", line)
        if m:
            nets = [n.strip() for n in m.group(1).split(",")]
            if len(nets) > 1 or not nets[0].endswith("/32"):
                out.append(("wg0-fw01.conf", f"peer '{peer}' AllowedIPs {', '.join(nets)}"))
    for a in csv.DictReader(open(pkg / "accounts.csv", encoding="utf-8")):
        if a["password_never_expires"] == "true":  # noqa: S105 - CSV flag, not a password
            out.append(("accounts.csv", f"{a['account']}: password never expires"))
        if "shared" in a["owner"]:
            out.append(("accounts.csv", f"{a['account']}: shared account"))
    for f, msg in out:
        print(f"{f:<18} {msg}")
    print(f"\n{len(out)} mechanical finding(s) - now review the design itself")
    return 1 if out else 0


if __name__ == "__main__":
    sys.exit(main(Path(sys.argv[1] if len(sys.argv) > 1 else "package")))
