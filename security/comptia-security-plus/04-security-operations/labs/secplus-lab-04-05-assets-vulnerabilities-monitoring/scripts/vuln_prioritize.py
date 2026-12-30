#!/usr/bin/env python3
"""Lab 04-05: risk-based vulnerability prioritisation and remediation verification.

  vuln_prioritize.py data/scan-findings.csv data/cmdb.csv [--rescan data/rescan.csv] [--found 2026-12-29]
score = CVSS x exposure x asset criticality, with known-exploited findings forced to the top. Exposure: 1.5 if
Internet-facing, 1.0 otherwise; criticality from the CMDB: high 1.5, medium 1.0, low 0.7. Remediation SLA by
priority (an organisational choice for this lab): P1 7 days, P2 30 days, P3 90 days.
With --rescan, a finding counts as verified-fixed only if the rescan authenticated successfully.
"""
import argparse
import csv
from datetime import date, timedelta

CRIT = {"high": 1.5, "medium": 1.0, "low": 0.7}
SLA = {"P1": 7, "P2": 30, "P3": 90}


def load(path, key):
    with open(path, encoding="utf-8") as fh:
        return {r[key]: r for r in csv.DictReader(fh)}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("findings")
    ap.add_argument("cmdb")
    ap.add_argument("--rescan")
    ap.add_argument("--found", default="2026-12-29")
    a = ap.parse_args()
    found = date.fromisoformat(a.found)
    cmdb = load(a.cmdb, "hostname")
    rows = []
    for f in load(a.findings, "finding_id").values():
        crit = cmdb.get(f["host"], {}).get("criticality", "medium")
        score = float(f["cvss"]) * (1.5 if f["internet_facing"] == "yes" else 1.0) * CRIT[crit]
        kev = f["known_exploited"] == "yes"
        prio = "P1" if kev or score >= 12 else "P2" if score >= 7 else "P3"
        rows.append((kev, score, prio, crit, f))
    rows.sort(key=lambda r: (not r[0], -r[1]))
    print(f"{'id':5} {'host':10} {'CVSS':>4} {'KEV':3} {'EPSS':>4} {'crit':6} {'score':>5} {'prio':4} {'due':10} title")
    for kev, score, prio, crit, f in rows:
        due = found + timedelta(days=SLA[prio])
        print(f"{f['finding_id']:5} {f['host']:10} {f['cvss']:>4} {'yes' if kev else 'no':3} {f['epss']:>4} "
              f"{crit:6} {score:5.1f} {prio:4} {due} {f['title']}")
        if f["auth_ok"] != "yes":
            print(f"{'':5} note: scan of {f['host']} was NOT authenticated - results may be incomplete")
    if a.rescan:
        print("\nverification after remediation window:")
        for fid, r in load(a.rescan, "finding_id").items():
            if r["status"] == "closed" and r["auth_ok"] == "yes":
                verdict = "VERIFIED FIXED"
            elif r["status"] == "closed":
                verdict = "NOT VERIFIED - finding disappeared but the rescan failed to authenticate"
            else:
                verdict = "STILL OPEN"
            print(f"  {fid}: {verdict}")


if __name__ == "__main__":
    main()
