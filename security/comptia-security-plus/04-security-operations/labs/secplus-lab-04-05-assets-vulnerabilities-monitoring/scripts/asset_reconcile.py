#!/usr/bin/env python3
"""Lab 04-05: reconcile the CMDB with network discovery and the MDM export.

  asset_reconcile.py data/cmdb.csv data/discovery.csv data/mdm.csv [--today 2026-12-29]
Reports: devices on the network but not in the CMDB (rogue/unmanaged), CMDB records not seen (lost or
decommissioned without paperwork), "decommissioned" assets still answering (disposal failure), assets past
end-of-life, missing owners, and MDM devices that are unknown to the CMDB, non-compliant or not checking in.
"""
import argparse
import csv
from datetime import date


def rows(path):
    with open(path, encoding="utf-8") as fh:
        return list(csv.DictReader(fh))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cmdb")
    ap.add_argument("discovery")
    ap.add_argument("mdm")
    ap.add_argument("--today", default="2026-12-29")
    a = ap.parse_args()
    today = date.fromisoformat(a.today)
    cmdb, disc, mdm = rows(a.cmdb), rows(a.discovery), rows(a.mdm)
    by_mac = {r["mac"]: r for r in cmdb if r["mac"]}
    seen = {d["mac"] for d in disc}
    findings = []
    for d in disc:
        rec = by_mac.get(d["mac"])
        if not rec:
            findings.append(("ROGUE/UNMANAGED", d["ip"], f"mac {d['mac']} ports {d['open_ports']} ({d['os_guess']}) not in CMDB"))
        elif rec["status"] == "decommissioned":
            findings.append(("DISPOSAL-FAILURE", rec["hostname"], "marked decommissioned but still on the network"))
    for r in cmdb:
        if r["mac"] and r["status"] == "in-use" and r["mac"] not in seen:
            findings.append(("NOT-SEEN", r["hostname"], "in CMDB but not discovered - lost, off, or retired without update"))
        if r["eol_date"] and r["status"] == "in-use" and date.fromisoformat(r["eol_date"]) < today:
            findings.append(("END-OF-LIFE", r["hostname"], f"{r['os']} end of vendor support {r['eol_date']}"))
        if not r["owner"]:
            findings.append(("NO-OWNER", r["hostname"], "no accountable owner"))
    known_devices = {r["hostname"] for r in cmdb}
    for m in mdm:
        if m["device"] not in known_devices:
            findings.append(("MDM-UNKNOWN", m["device"], f"enrolled by {m['user']} but not in CMDB (BYOD? procurement bypass?)"))
        problems = [k for k, bad in (("not encrypted", m["encrypted"] != "yes"), ("no passcode", m["passcode"] != "yes"),
                                     ("jailbroken/rooted", m["jailbroken"] == "yes")) if bad]
        if (today - date.fromisoformat(m["last_checkin"])).days > 14:
            problems.append(f"no check-in for {(today - date.fromisoformat(m['last_checkin'])).days} days")
        if problems:
            findings.append(("MDM-NONCOMPLIANT", m["device"], ", ".join(problems) + f" (OS {m['platform']} {m['os_version']})"))
    for kind, name, text in findings:
        print(f"{kind:17} {name:13} {text}")
    print(f"\n{len(cmdb)} CMDB records, {len(disc)} discovered, {len(mdm)} MDM devices -> {len(findings)} findings")


if __name__ == "__main__":
    main()
