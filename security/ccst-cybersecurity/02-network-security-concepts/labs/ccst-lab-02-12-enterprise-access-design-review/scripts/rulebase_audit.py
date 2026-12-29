#!/usr/bin/env python3
"""Audit a first-match firewall rule base exported as CSV (lab 02-12).

    python3 rulebase_audit.py ../data/current-rulebase.csv
    python3 rulebase_audit.py ../data/current-rulebase.csv --csv findings.csv

CSV columns: id,name,src_zone,src,dst_zone,dst,service,action,hits_90d,owner,comment
  src/dst  : "any" or an IPv4 CIDR;  service: "any", "icmp", "tcp/443", "udp/53" or "tcp/1000-2000"
Findings:
  ANY-ANY      permit with source, destination and service all "any"
  SHADOWED     rule can never match: an earlier rule covers it completely with the opposite action
  REDUNDANT    an earlier rule covers it completely with the same action (can be deleted)
  CONFLICT     an earlier rule with the opposite action overlaps part of it without being a narrower exception
               inside it (the intent of this rule is partly defeated)
  LOW-TO-HIGH  permit from a less trusted zone into a more trusted zone with "any" or a risky service
               (a single destination host with one specific service from an internal zone is accepted)
  BROAD        permit with destination "any" and service "any" (not from OUTSIDE)
  UNUSED       0 hits in 90 days (candidate for removal after owner confirmation)
  NO-OWNER     owner or comment missing
Standard library only.
"""

from __future__ import annotations

import argparse
import csv
import ipaddress
import sys
from dataclasses import dataclass

TRUST = {"OUTSIDE": 0, "GUEST": 1, "IOT": 1, "DMZ": 2, "VPN": 3, "USERS": 3, "SERVERS": 4, "MGMT": 5}
RISKY = {("tcp", 22), ("tcp", 23), ("tcp", 445), ("tcp", 3389), ("tcp", 3306), ("tcp", 5432), ("tcp", 1433)}
SEVERITY = {"ANY-ANY": 3, "SHADOWED": 3, "LOW-TO-HIGH": 3, "CONFLICT": 2, "BROAD": 2, "REDUNDANT": 1,
            "UNUSED": 1, "NO-OWNER": 1}
SEV_NAME = {3: "HIGH", 2: "MEDIUM", 1: "LOW"}


@dataclass(frozen=True)
class Service:
    proto: str  # "any", "tcp", "udp", "icmp"
    lo: int = 0
    hi: int = 65535

    @classmethod
    def parse(cls, text: str) -> Service:
        t = text.strip().lower()
        if t == "any":
            return cls("any")
        if t == "icmp":
            return cls("icmp")
        proto, _, ports = t.partition("/")
        lo, _, hi = ports.partition("-")
        return cls(proto, int(lo), int(hi or lo))

    def covers(self, other: Service) -> bool:
        if self.proto == "any":
            return True
        if self.proto != other.proto:
            return False
        return self.lo <= other.lo and other.hi <= self.hi

    def overlaps(self, other: Service) -> bool:
        if "any" in (self.proto, other.proto):
            return True
        return self.proto == other.proto and self.lo <= other.hi and other.lo <= self.hi

    def risky(self) -> bool:
        return self.proto == "any" or any(p == self.proto and self.lo <= port <= self.hi for p, port in RISKY)


@dataclass
class Rule:
    rid: str
    name: str
    src_zone: str
    src: ipaddress.IPv4Network
    dst_zone: str
    dst: ipaddress.IPv4Network
    service: Service
    action: str
    hits: int
    owner: str
    comment: str
    src_any: bool
    dst_any: bool


def net(text: str) -> tuple[ipaddress.IPv4Network, bool]:
    t = text.strip().lower()
    if t == "any":
        return ipaddress.IPv4Network("0.0.0.0/0"), True
    return ipaddress.IPv4Network(t, strict=True), False


def load(path: str) -> list[Rule]:
    rules: list[Rule] = []
    with open(path, newline="", encoding="utf-8") as fh:
        for row in csv.DictReader(fh):
            src, src_any = net(row["src"])
            dst, dst_any = net(row["dst"])
            rules.append(Rule(row["id"], row["name"], row["src_zone"].strip(), src, row["dst_zone"].strip(), dst,
                              Service.parse(row["service"]), row["action"].strip().lower(),
                              int(row["hits_90d"] or 0), row["owner"].strip(), row["comment"].strip(),
                              src_any, dst_any))
    return rules


def zone_covers(a: str, b: str) -> bool:
    return a == "any" or a == b


def zone_overlaps(a: str, b: str) -> bool:
    return "any" in (a, b) or a == b


def covers(a: Rule, b: Rule) -> bool:
    return (zone_covers(a.src_zone, b.src_zone) and zone_covers(a.dst_zone, b.dst_zone)
            and b.src.subnet_of(a.src) and b.dst.subnet_of(a.dst) and a.service.covers(b.service))


def overlaps(a: Rule, b: Rule) -> bool:
    return (zone_overlaps(a.src_zone, b.src_zone) and zone_overlaps(a.dst_zone, b.dst_zone)
            and a.src.overlaps(b.src) and a.dst.overlaps(b.dst) and a.service.overlaps(b.service))


def audit(rules: list[Rule]) -> list[tuple[str, str, str]]:
    findings: list[tuple[str, str, str]] = []
    for i, r in enumerate(rules):
        earlier = rules[:i]
        full = next((e for e in earlier if covers(e, r)), None)
        if full is not None:
            kind = "REDUNDANT" if full.action == r.action else "SHADOWED"
            findings.append((r.rid, kind, f"fully covered by rule {full.rid} ({full.name}, {full.action})"))
        else:
            for e in earlier:
                # an earlier, narrower rule with the opposite action is a deliberate exception - not a conflict
                if e.action != r.action and overlaps(e, r) and not covers(r, e):
                    verb = "permitted" if e.action == "permit" else "denied"
                    findings.append((r.rid, "CONFLICT", f"part of it already {verb} by rule {e.rid} ({e.name})"))
        if r.action == "permit":
            if r.src_any and r.dst_any and r.service.proto == "any":
                findings.append((r.rid, "ANY-ANY", "permits everything - remove or replace with explicit rules"))
            elif r.dst_any and r.service.proto == "any" and r.src_zone != "OUTSIDE":
                findings.append((r.rid, "BROAD", f"{r.src_zone} may reach any destination on any service"))
            lo, hi = TRUST.get(r.src_zone), TRUST.get(r.dst_zone)
            narrow = r.dst.prefixlen == 32 and r.service.proto != "any" and r.src_zone != "OUTSIDE"
            if lo is not None and hi is not None and lo < hi and r.service.risky() and not narrow:
                findings.append((r.rid, "LOW-TO-HIGH",
                                 f"{r.src_zone} -> {r.dst_zone} with {'any service' if r.service.proto == 'any' else 'a risky service'}"))
        if r.hits == 0 and not (r.action == "deny" and i == len(rules) - 1):
            findings.append((r.rid, "UNUSED", "0 hits in 90 days"))
        if not r.owner or not r.comment:
            findings.append((r.rid, "NO-OWNER", "owner or business justification missing"))
    return findings


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("rulebase")
    ap.add_argument("--csv", help="also write findings to this CSV file")
    args = ap.parse_args()
    rules = load(args.rulebase)
    names = {r.rid: r.name for r in rules}
    findings = audit(rules)
    findings.sort(key=lambda f: (-SEVERITY[f[1]], int(f[0])))
    print(f"rules: {len(rules)}   findings: {len(findings)}\n")
    print(f"{'sev':<7}{'rule':<6}{'name':<24}{'finding':<13}detail")
    for rid, kind, detail in findings:
        print(f"{SEV_NAME[SEVERITY[kind]]:<7}{rid:<6}{names[rid]:<24}{kind:<13}{detail}")
    weight = {3: 10, 2: 4, 1: 1}
    score = max(0, 100 - sum(weight[SEVERITY[k]] for _, k, _ in findings))
    counts = {s: sum(1 for _, k, _ in findings if SEV_NAME[SEVERITY[k]] == s) for s in ("HIGH", "MEDIUM", "LOW")}
    print(f"\nsummary: {counts['HIGH']} high, {counts['MEDIUM']} medium, {counts['LOW']} low   hygiene score {score}/100")
    if args.csv:
        with open(args.csv, "w", newline="", encoding="utf-8") as fh:
            w = csv.writer(fh)
            w.writerow(["rule", "name", "severity", "finding", "detail"])
            for rid, kind, detail in findings:
                w.writerow([rid, names[rid], SEV_NAME[SEVERITY[kind]], kind, detail])
    return 1 if counts["HIGH"] else 0


if __name__ == "__main__":
    sys.exit(main())
