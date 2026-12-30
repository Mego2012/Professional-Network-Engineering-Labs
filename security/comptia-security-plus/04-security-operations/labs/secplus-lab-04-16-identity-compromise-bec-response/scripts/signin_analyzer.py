#!/usr/bin/env python3
"""Lab 04-16: find identity-compromise indicators in sign-in logs (synthetic, IdP-agnostic JSON lines).

  signin_analyzer.py data/signins.jsonl
Indicators: MFA fatigue (>=3 denied pushes then approval), new/unknown device + new country, impossible travel
(different countries within 60 min), session/token reuse from a second IP, legacy protocol sign-ins without MFA.
"""
import json
import sys
from collections import defaultdict
from datetime import datetime, timedelta

LEGACY = {"IMAP", "POP3", "SMTP AUTH", "EWS basic"}


def t(e):
    return datetime.fromisoformat(e["ts"].replace("Z", "+00:00"))


def main():
    ev = sorted((json.loads(x) for x in open(sys.argv[1], encoding="utf-8") if x.strip()), key=t)
    by_user = defaultdict(list)
    for e in ev:
        by_user[e["user"]].append(e)
    findings = []
    for user, es in by_user.items():
        denied = 0
        last_ok = None
        sessions = {}
        for e in es:
            if e["mfa"] == "push-denied":
                denied += 1
            if e["result"] == "success":
                if e["mfa"] == "push-approved" and denied >= 3:
                    findings.append((e["ts"], user, "HIGH", f"MFA fatigue: {denied} denied pushes then approval from {e['ip']}"))
                denied = 0
                if e["device"] == "unknown" and e["country"] != "HOME":
                    findings.append((e["ts"], user, "MED", f"unknown device from new location {e['country']} ({e['ip']})"))
                if last_ok and last_ok["country"] != e["country"] and t(e) - t(last_ok) < timedelta(minutes=60):
                    findings.append((e["ts"], user, "HIGH", f"impossible travel {last_ok['country']} -> {e['country']} in "
                                     f"{int((t(e) - t(last_ok)).total_seconds() // 60)} min"))
                s = e["session"]
                if s in sessions and sessions[s] != e["ip"]:
                    findings.append((e["ts"], user, "HIGH", f"session {s} reused from {e['ip']} (first {sessions[s]}) - token theft/replay"))
                sessions.setdefault(s, e["ip"])
                if e["client"] in LEGACY and e["mfa"] == "none":
                    findings.append((e["ts"], user, "HIGH", f"legacy protocol {e['client']} sign-in without MFA from {e['ip']}"))
                last_ok = e
    for ts, user, sev, msg in sorted(findings):
        print(f"{ts[11:16]}  {sev:4}  {user:26} {msg}")
    print(f"{len(findings)} indicator(s) for {len({f[1] for f in findings})} account(s)")


if __name__ == "__main__":
    main()
