#!/usr/bin/env python3
"""Lab 04-03: evaluate SPF, DKIM result, DMARC alignment/policy and BIMI eligibility for test messages.

  mail_auth_check.py <zone-file> <test-messages.csv>
Offline teaching model of RFC 7208 (SPF: ip4, a, mx, -all/~all only), RFC 7489 (DMARC relaxed/strict alignment;
the organisational domain is approximated by the last two labels) and BIMI's DMARC-enforcement requirement.
DKIM signatures are not verified here; the CSV states the verifier's result (in the lab, opendkim does it).
"""
import csv
import ipaddress
import re
import sys


def strip_comment(raw):
    """Remove a ';' comment that is outside double quotes (TXT data contains ';')."""
    inside = False
    for i, ch in enumerate(raw):
        if ch == '"':
            inside = not inside
        elif ch == ";" and not inside:
            return raw[:i]
    return raw


def load_zone(path):
    origin, records = "", []
    for raw in open(path, encoding="utf-8"):
        line = strip_comment(raw).strip()
        if not line:
            continue
        if line.startswith("$ORIGIN"):
            origin = line.split()[1].rstrip(".")
            continue
        if line.startswith("$"):
            continue
        m = re.match(r'^(\S+)\s+IN\s+(\S+)\s+(.*)$', line)
        if m:
            name, rtype, data = m.groups()
            fqdn = origin if name == "@" else f"{name}.{origin}"
            records.append((fqdn.lower(), rtype.upper(), data.strip().strip('"')))
    return records


def lookup(records, name, rtype):
    return [d for n, t, d in records if n == name and t == rtype]


def org_domain(domain):
    return ".".join(domain.lower().split(".")[-2:])


def spf_eval(records, domain, ip):
    txt = [r for r in lookup(records, domain, "TXT") if r.startswith("v=spf1")]
    if not txt:
        return "none"
    ip = ipaddress.ip_address(ip)
    for term in txt[0].split()[1:]:
        q, mech = ("+", term) if term[0] not in "+-~?" else (term[0], term[1:])
        result = {"+": "pass", "-": "fail", "~": "softfail", "?": "neutral"}[q]
        if mech.startswith("ip4:") and ip in ipaddress.ip_network(mech[4:], strict=False):
            return result
        if mech in ("a", "mx"):
            hosts = [domain] if mech == "a" else [d.split()[-1].rstrip(".") for d in lookup(records, domain, "MX")]
            if any(ip == ipaddress.ip_address(a) for h in hosts for a in lookup(records, h, "A")):
                return result
        if mech == "all":
            return result
    return "neutral"


def aligned(domain, header_domain, mode):
    if mode == "s":
        return domain == header_domain
    return org_domain(domain) == org_domain(header_domain)


def tags(record):
    return dict(p.strip().split("=", 1) for p in record.split(";") if "=" in p)


def main(zone_path, msgs_path):
    records = load_zone(zone_path)
    print(f"{'id':3} {'SPF':9} {'DKIM':5} {'aligned':12} {'DMARC':5} {'action':10} BIMI  description")
    for m in csv.DictReader(open(msgs_path, encoding="utf-8")):
        env_dom = m["mail_from"].split("@")[1].lower()
        hdr_dom = m["header_from"].split("@")[1].lower()
        spf = spf_eval(records, env_dom, m["client_ip"])
        dkim = "pass" if m["dkim_valid"] == "yes" and m["dkim_d"] else "none"
        dm = [r for r in lookup(records, f"_dmarc.{org_domain(hdr_dom)}", "TXT") if r.startswith("v=DMARC1")]
        policy = tags(dm[0]) if dm else {}
        aspf, adkim = policy.get("aspf", "r"), policy.get("adkim", "r")
        spf_al = spf == "pass" and aligned(env_dom, hdr_dom, aspf)
        dkim_al = dkim == "pass" and aligned(m["dkim_d"].lower(), hdr_dom, adkim)
        dmarc = "pass" if (spf_al or dkim_al) else "fail"
        p = policy.get("p", "none (no record)")
        action = "deliver" if dmarc == "pass" else {"reject": "reject", "quarantine": "quarantine"}.get(p, "deliver*")
        bimi = bool(lookup(records, f"default._bimi.{org_domain(hdr_dom)}", "TXT"))
        bimi_ok = "show" if bimi and dmarc == "pass" and p in ("reject", "quarantine") else "no"
        al = ("spf" if spf_al else "") + ("+" if spf_al and dkim_al else "") + ("dkim" if dkim_al else "")
        print(f"{m['id']:3} {spf:9} {dkim:5} {al or '-':12} {dmarc:5} {action:10} {bimi_ok:5} {m['description']}")
    print("deliver* = DMARC failed but policy p=none: delivered and only reported")


if __name__ == "__main__":
    main(*sys.argv[1:3])
