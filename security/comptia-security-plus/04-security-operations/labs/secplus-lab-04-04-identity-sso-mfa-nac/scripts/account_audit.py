#!/usr/bin/env python3
"""Lab 04-04: account audit and access-review report from a directory export (CSV).

  account_audit.py data/accounts.csv [--today 2026-12-29] [--dormant-days 90]
Flags issues by account type: privileged accounts without MFA, shared admin accounts, service accounts with
interactive logon, third-party accounts without or past expiry, dormant/leaver accounts still enabled, emergency
account use (must be investigated), never-expiring passwords on human accounts and separation-of-duties conflicts.
"""
import argparse
import csv
from datetime import date

SOD_CONFLICTS = [("payments-create", "payments-approve")]


def audit(row, today, dormant_days):
    f = []
    groups = set(filter(None, row["groups"].split(";")))
    last = date.fromisoformat(row["last_logon"])
    t = row["type"]
    if row["enabled"] == "yes" and (today - last).days > dormant_days:
        f.append(f"dormant {(today - last).days} days - disable/deprovision")
    if "left" in row["owner"] and row["enabled"] == "yes":
        f.append("owner has left - leaver not deprovisioned")
    if t.startswith("privileged") and row["mfa"] != "yes":
        f.append("privileged without MFA")
    if t in ("user", "third-party") and row["mfa"] != "yes":
        f.append("user without MFA")
    if "shared" in row["owner"]:
        f.append("shared account - no individual accountability")
    if t == "service" and row["interactive_logon"] == "yes":
        f.append("service account allows interactive logon")
    if t == "third-party":
        if not row["expires"]:
            f.append("third-party account without expiry date")
        elif date.fromisoformat(row["expires"]) < today and row["enabled"] == "yes":
            f.append("third-party account past expiry but enabled")
    if t == "emergency" and (today - last).days < 30:
        f.append("emergency account used recently - confirm incident ticket and rotate")
    if t in ("user", "privileged-global") and row["password_never_expires"] == "yes":  # noqa: S105
        f.append("human account with password-never-expires")
    for a, b in SOD_CONFLICTS:
        if a in groups and b in groups:
            f.append(f"separation of duties: {a} + {b}")
    if t == "user" and "finance" in groups and "Finance" not in row["owner"]:
        f.append("possible privilege creep: finance group outside Finance")
    return f


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("csv")
    ap.add_argument("--today", default="2026-12-29")
    ap.add_argument("--dormant-days", type=int, default=90)
    args = ap.parse_args()
    today = date.fromisoformat(args.today)
    total = flagged = 0
    with open(args.csv, encoding="utf-8") as fh:
        for row in csv.DictReader(fh):
            total += 1
            findings = audit(row, today, args.dormant_days)
            if findings:
                flagged += 1
                print(f"{row['account']:13} {row['type']:18} " + "; ".join(findings))
    print(f"\npolicy report: {flagged}/{total} accounts need action")


if __name__ == "__main__":
    main()
