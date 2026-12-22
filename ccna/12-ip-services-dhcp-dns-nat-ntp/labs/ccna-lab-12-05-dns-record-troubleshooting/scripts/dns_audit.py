#!/usr/bin/env python3
"""Lab 12-05 - audit the DNS records of a zone from a client, the way a helpdesk engineer would.

Checks (each prints PASS/FAIL with the evidence):
  serial      every authoritative server returns the same SOA serial
  consistent  every authoritative server gives the same answer for each name (same serial, different data
              = the serial was not incremented)
  names       every name resolves (following CNAMEs) to at least one A/AAAA, and each address answers a ping
  mx          every MX target exists and has an address, and is not an alias (CNAME)
  ptr         every IPv4 address found has a PTR, and the PTR name resolves back to the same address
  delegation  each delegated child zone gets an authoritative answer from every server named in its NS set

Only the `dig` and `ping` commands are used (package bind9-dnsutils / iputils-ping); nothing is changed.

Usage:
  python3 dns_audit.py --zone corp.example.com --servers 10.0.100.53 10.0.100.54 \
      --names www intranet portal srv1 --children lab
"""
from __future__ import annotations

import argparse
import subprocess
import sys


def dig(name: str, rtype: str, server: str | None = None, *extra: str) -> list[str]:
    cmd = ["dig", "+short", "+time=2", "+tries=1", *extra, name, rtype]
    if server:
        cmd.insert(1, f"@{server}")
    out = subprocess.run(cmd, capture_output=True, text=True, check=False).stdout
    return [ln.strip() for ln in out.splitlines() if ln.strip() and not ln.startswith(";")]


def dig_flags(name: str, rtype: str, server: str) -> tuple[str, str]:
    """Return (status, flags) of a non-recursive query, e.g. ('NOERROR', 'qr aa')."""
    out = subprocess.run(["dig", f"@{server}", "+norecurse", "+time=2", "+tries=1", name, rtype],
                         capture_output=True, text=True, check=False).stdout
    status, flags = "TIMEOUT", ""
    for line in out.splitlines():
        if "status:" in line:
            status = line.split("status:")[1].split(",")[0].strip()
        if line.startswith(";; flags:"):
            flags = line.split(";", 3)[2].replace("flags:", "").strip()
    return status, flags


def pings(addr: str) -> bool:
    cmd = ["ping", "-c", "1", "-W", "1", addr]
    return subprocess.run(cmd, capture_output=True, check=False).returncode == 0


class Audit:
    def __init__(self) -> None:
        self.failed = 0

    def result(self, ok: bool, check: str, text: str) -> None:
        self.failed += not ok
        print(f"{'PASS' if ok else 'FAIL'}  {check:<10} {text}")


def resolve(fqdn: str) -> tuple[list[str], list[str], list[str]]:
    """Follow the CNAME chain with the default resolver; return (chain, ipv4, ipv6)."""
    chain = [ln for ln in dig(fqdn, "A") if ln.endswith(".")]
    v4 = [ln for ln in dig(fqdn, "A") if not ln.endswith(".")]
    v6 = [ln for ln in dig(fqdn, "AAAA") if not ln.endswith(".")]
    return chain, v4, v6


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--zone", required=True)
    ap.add_argument("--servers", nargs="+", required=True, help="addresses of all authoritative servers")
    ap.add_argument("--names", nargs="*", default=[], help="host labels inside the zone to check")
    ap.add_argument("--children", nargs="*", default=[], help="delegated child labels, e.g. lab")
    args = ap.parse_args(argv)
    zone = args.zone.rstrip(".")
    audit = Audit()

    # serial
    serials = {}
    for srv in args.servers:
        soa = dig(zone, "SOA", srv)
        serials[srv] = soa[0].split()[2] if soa else "no answer"
    audit.result(len(set(serials.values())) == 1, "serial", ", ".join(f"{s}={v}" for s, v in serials.items()))

    # consistency between authoritative servers
    for label in args.names:
        fqdn = f"{label}.{zone}"
        answers = {srv: sorted(dig(fqdn, "A", srv, "+norecurse")) for srv in args.servers}
        same = len({tuple(a) for a in answers.values()}) == 1
        audit.result(same, "consistent", f"{fqdn}: " + "; ".join(f"{s}={a or 'none'}" for s, a in answers.items()))

    # names
    v4_seen: set[str] = set()
    for label in args.names:
        fqdn = f"{label}.{zone}"
        chain, v4, v6 = resolve(fqdn)
        hops = " -> ".join([fqdn, *chain]) if chain else fqdn
        if not v4 and not v6:
            audit.result(False, "names", f"{hops}: no A/AAAA (status {dig_flags(fqdn, 'A', args.servers[0])[0]})")
            continue
        for addr in v4 + v6:
            up = pings(addr)
            audit.result(up, "names", f"{hops} {addr} {'answers' if up else 'does not answer'} ping")
        v4_seen.update(v4)

    # mx
    for mx in dig(zone, "MX"):
        target = mx.split()[-1].rstrip(".")
        cname = [ln for ln in dig(target, "CNAME") if ln.endswith(".")]
        _, v4, v6 = resolve(target)
        ok = bool(v4 or v6) and not cname
        why = "is a CNAME (RFC 2181 10.3)" if cname else ("has no address" if not ok else ", ".join(v4 + v6))
        audit.result(ok, "mx", f"{mx}: {target} {why}")
        v4_seen.update(v4)

    # ptr (forward-confirmed reverse DNS)
    for addr in sorted(v4_seen):
        ptr = dig_ptr(addr)
        if not ptr:
            audit.result(False, "ptr", f"{addr}: no PTR record")
            continue
        back = [a for p in ptr for a in dig(p.rstrip("."), "A") if not a.endswith(".")]
        audit.result(addr in back, "ptr", f"{addr} -> {', '.join(ptr)} -> {', '.join(back) or 'no A'}")

    # delegation
    for child in args.children:
        sub = f"{child}.{zone}"
        ns_names = [n.rstrip(".") for n in dig(sub, "NS", args.servers[0], "+norecurse") if n.endswith(".")]
        if not ns_names:
            ns_names = [n.rstrip(".") for n in dig(sub, "NS")]
        if not ns_names:
            audit.result(False, "delegation", f"{sub}: no NS records")
        for ns in ns_names:
            for addr in dig(ns, "A") or ["no address"]:
                status, flags = dig_flags(sub, "SOA", addr) if addr != "no address" else ("-", "")
                ok = status == "NOERROR" and "aa" in flags.split()
                audit.result(ok, "delegation", f"{sub} NS {ns} {addr}: status {status}, flags [{flags}]")

    print(f"\n{audit.failed} check(s) failed")
    return 1 if audit.failed else 0


def dig_ptr(addr: str) -> list[str]:
    out = subprocess.run(["dig", "+short", "+time=2", "+tries=1", "-x", addr],
                         capture_output=True, text=True, check=False).stdout
    return [ln.strip() for ln in out.splitlines() if ln.strip().endswith(".")]


if __name__ == "__main__":
    sys.exit(main())
