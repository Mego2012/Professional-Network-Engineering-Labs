#!/usr/bin/env python3
"""Offline SPF / DKIM-alignment / DMARC evaluator plus look-alike checks for lab messages.

The DNS answers come from data/dns.json (no real DNS queries). DKIM signature verification is
done by the receiving MTA; its result ("pass"/"fail") is supplied in data/messages.json and this
script evaluates *alignment* and the DMARC disposition, as a gateway does after verification.

Usage: python3 mail_auth_check.py data/dns.json data/messages.json [--protected corp.example.com]
"""
from __future__ import annotations

import argparse
import ipaddress
import json
import re

MAX_LOOKUPS = 10  # RFC 7208 section 4.6.4 DNS-lookup limit


def domain_of(addr: str) -> str:
    m = re.search(r"<([^>]+)>", addr)
    return (m.group(1) if m else addr).rsplit("@", 1)[-1].strip().lower()


def org_domain(d: str) -> str:
    # lab simplification of the Public Suffix List: last two labels
    return ".".join(d.split(".")[-2:])


def spf_record(dns: dict, d: str) -> str | None:
    recs = [r for r in dns.get(d, []) if r.startswith("v=spf1")]
    return recs[0] if len(recs) == 1 else None  # 0 or >1 records -> none / permerror (simplified)


def check_spf(dns: dict, d: str, ip: str, counter: list[int]) -> str:
    rec = spf_record(dns, d)
    if rec is None:
        return "none"
    qual_map = {"+": "pass", "-": "fail", "~": "softfail", "?": "neutral"}
    for term in rec.split()[1:]:
        q = term[0] if term[0] in qual_map else "+"
        mech = term.lstrip("+-~?")
        if mech.startswith("ip4:"):
            if ipaddress.ip_address(ip) in ipaddress.ip_network(mech[4:], strict=False):
                return qual_map[q]
        elif mech.startswith("include:"):
            counter[0] += 1
            if counter[0] > MAX_LOOKUPS:
                return "permerror"
            if check_spf(dns, mech[8:], ip, counter) == "pass":
                return qual_map[q]
        elif mech == "all":
            return qual_map[q]
    return "neutral"


def dmarc_policy(dns: dict, d: str) -> dict | None:
    for name in (f"_dmarc.{d}", f"_dmarc.{org_domain(d)}"):
        for rec in dns.get(name, []):
            if rec.startswith("v=DMARC1"):
                tags = dict(t.strip().split("=", 1) for t in rec.split(";") if "=" in t)
                tags["_sub"] = name != f"_dmarc.{d}"
                return tags
    return None


def aligned(a: str, b: str, mode: str) -> bool:
    return a == b if mode == "s" else org_domain(a) == org_domain(b)


def lookalike(d: str, protected: str) -> bool:
    if d == protected or org_domain(d) == org_domain(protected):
        return False
    plain = re.sub(r"[^a-z0-9]", "", d)
    return plain == re.sub(r"[^a-z0-9]", "", protected) or d.startswith("xn--")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("dns")
    ap.add_argument("messages")
    ap.add_argument("--protected", default="corp.example.com")
    a = ap.parse_args()
    with open(a.dns, encoding="utf-8") as fh:
        dns = json.load(fh)
    with open(a.messages, encoding="utf-8") as fh:
        messages = json.load(fh)
    print(f"{'ID':3} {'SPF':9} {'DKIM':5} {'ALIGN':9} {'DMARC':6} {'ACTION':10} FLAGS")
    for m in messages:
        mf, hf = domain_of(m["mail_from"]), domain_of(m["header_from"])
        spf = check_spf(dns, mf, m["ip"], [0])
        dk = m["dkim"] or {}
        dkim = dk.get("result", "none")
        pol = dmarc_policy(dns, hf)
        flags = []
        if pol is None:
            dmarc, action, al = "none", "deliver", "-"
        else:
            spf_al = spf == "pass" and aligned(mf, hf, pol.get("aspf", "r"))
            dkim_al = dkim == "pass" and aligned(dk.get("d", ""), hf, pol.get("adkim", "r"))
            al = "+".join(x for x, ok in (("spf", spf_al), ("dkim", dkim_al)) if ok) or "none"
            dmarc = "pass" if (spf_al or dkim_al) else "fail"
            p = pol.get("sp", pol.get("p")) if pol["_sub"] else pol.get("p")
            action = "deliver" if dmarc == "pass" else {"reject": "reject", "quarantine": "quarantine"}.get(p, "deliver")
            if dmarc == "fail" and p == "none":
                flags.append("p=none: monitoring only")
        if lookalike(hf, a.protected):
            flags.append(f"look-alike of {a.protected}")
        display = m["header_from"].split("<")[0]
        if "@" in display and domain_of(display.strip(' "')) != hf:
            flags.append("display name contains another address")
        if re.search(r"(?i)urgent|wire|gift card|password expires|verify now|confidential", m["subject"]):
            flags.append("pressure/urgency wording")
        print(f"{m['id']:3} {spf:9} {dkim:5} {al:9} {dmarc:6} {action:10} {'; '.join(flags)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
