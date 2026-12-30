#!/usr/bin/env python3
"""Lab 04-16: flag BEC persistence in mailbox audit records — hiding/forwarding rules, risky OAuth consents, sends
from suspicious IPs.  mailbox_audit.py data/mailbox-audit.jsonl --internal-domain corp.example.com --bad-ips 203.0.113.140,198.51.100.23
"""
import argparse
import json


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("audit")
    ap.add_argument("--internal-domain", required=True)
    ap.add_argument("--bad-ips", default="")
    a = ap.parse_args()
    bad = set(filter(None, a.bad_ips.split(",")))
    n = 0
    for line in open(a.audit, encoding="utf-8"):
        if not line.strip():
            continue
        e, why = json.loads(line), []
        p = e["params"]
        if e["op"] == "New-InboxRule":
            if p.get("ForwardTo") and not p["ForwardTo"].endswith("@" + a.internal_domain):
                why.append(f"forwards to external {p['ForwardTo']}")
            if p.get("MoveToFolder") in ("RSS Feeds", "RSS Subscriptions", "Conversation History", "Archive") and p.get("MarkAsRead"):
                why.append(f"hides mail (move to '{p['MoveToFolder']}' + mark read)")
            if len(p.get("Name", "x").strip(". ")) == 0:
                why.append(f"meaningless rule name '{p['Name']}'")
        if e["op"] == "Consent to application" and ("Mail." in p.get("Permissions", "") and p.get("Publisher") != "verified"):
            why.append(f"OAuth consent to unverified app '{p['App']}' with {p['Permissions']} (survives password reset)")
        if e["ip"] in bad:
            why.append(f"from suspicious IP {e['ip']}")
        if why:
            n += 1
            print(f"{e['ts'][11:16]}  {e['user']:26} {e['op']:22} " + "; ".join(why))
    print(f"{n} suspicious mailbox action(s)")


if __name__ == "__main__":
    main()
