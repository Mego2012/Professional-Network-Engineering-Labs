#!/usr/bin/env python3
"""Lab 04-07: just-in-time (JIT) privileged access with approval and automatic expiry, on a JSON group store.

  jit_access.py request <user> <group> <minutes> --approver <name> --ticket <id> [--now ISO]
  jit_access.py expire [--now ISO]      remove grants whose time is over (run from cron every minute)
  jit_access.py show
In the lab the store stands in for AD/LDAP group membership; the same logic drives PAM tools.
Rules: the approver cannot be the requester (separation of duties), grants last at most 240 minutes,
and only groups listed as JIT-eligible can be requested.
"""
import argparse
import json
import os
from datetime import datetime, timedelta

STORE = os.environ.get("JIT_STORE", "jit-store.json")
ELIGIBLE = {"domain-admins": 120, "fw-admins": 240, "db-admins": 240}


def load():
    return json.load(open(STORE, encoding="utf-8")) if os.path.exists(STORE) else {"grants": [], "log": []}


def save(s):
    json.dump(s, open(STORE, "w", encoding="utf-8"), indent=1)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["request", "expire", "show"])
    ap.add_argument("args", nargs="*")
    ap.add_argument("--approver")
    ap.add_argument("--ticket")
    ap.add_argument("--now")
    a = ap.parse_args()
    now = datetime.fromisoformat(a.now) if a.now else datetime.now()
    s = load()
    if a.cmd == "request":
        user, group, minutes = a.args[0], a.args[1], int(a.args[2])
        if group not in ELIGIBLE:
            raise SystemExit(f"DENY {group} is not JIT-eligible")
        if not a.approver or a.approver == user:
            raise SystemExit("DENY approver missing or same as requester (separation of duties)")
        if not a.ticket:
            raise SystemExit("DENY change/incident ticket required")
        minutes = min(minutes, ELIGIBLE[group])
        until = now + timedelta(minutes=minutes)
        s["grants"].append({"user": user, "group": group, "until": until.isoformat(), "ticket": a.ticket})
        s["log"].append(f"{now.isoformat()} GRANT {user} -> {group} until {until.isoformat()} by {a.approver} ({a.ticket})")
        print(f"GRANT {user} -> {group} for {minutes} min (until {until:%H:%M}), approved by {a.approver}, {a.ticket}")
    elif a.cmd == "expire":
        keep = []
        for g in s["grants"]:
            if datetime.fromisoformat(g["until"]) <= now:
                s["log"].append(f"{now.isoformat()} REVOKE {g['user']} -> {g['group']} (expired)")
                print(f"REVOKE {g['user']} -> {g['group']} (expired {g['until']})")
            else:
                keep.append(g)
        s["grants"] = keep
    else:
        for g in s["grants"]:
            print(f"{g['user']:10} {g['group']:14} until {g['until']} {g['ticket']}")
        print("\n".join(s["log"]))
    save(s)


if __name__ == "__main__":
    main()
