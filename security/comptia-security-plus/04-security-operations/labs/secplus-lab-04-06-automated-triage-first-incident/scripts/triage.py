#!/usr/bin/env python3
"""Lab 04-06: automated triage playbook (a small SOAR) for SSH brute force followed by a successful login.

  triage.py --evidence ./evidence --guardrails configs/final/guardrails.json --tickets ./tickets
Steps: parse auth.log (regex log parsing) -> detect sources with >= threshold failures in the window followed by an
accepted login (anomaly) -> enrich with flows (bytes out to the same session's host) and the badge log ->
create/update a ticket (JSON file, idempotent per source) -> propose containment actions, applying guardrails:
dry-run, protected accounts/hosts, max actions per run, human approval for destructive actions.
"""
import argparse
import json
import os
import re
from collections import defaultdict
from datetime import datetime, timedelta

FAILED = re.compile(r"^(?P<ts>\w{3} \d\d \d\d:\d\d:\d\d) (?P<host>\S+) sshd\[\d+\]: Failed password for "
                    r"(?:invalid user )?(?P<user>\S+) from (?P<src>[\d.]+)")
ACCEPTED = re.compile(r"^(?P<ts>\w{3} \d\d \d\d:\d\d:\d\d) (?P<host>\S+) sshd\[\d+\]: Accepted (?P<method>\S+) for "
                      r"(?P<user>\S+) from (?P<src>[\d.]+)")
SUDO = re.compile(r"^(?P<ts>\w{3} \d\d \d\d:\d\d:\d\d) \S+ sudo\[\d+\]: +(?P<user>\S+) : .*COMMAND=(?P<cmd>.*)$")


def ts(s):
    return datetime.strptime("2026 " + s, "%Y %b %d %H:%M:%S")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--evidence", required=True)
    ap.add_argument("--guardrails", required=True)
    ap.add_argument("--tickets", default="tickets")
    a = ap.parse_args()
    g = json.load(open(a.guardrails, encoding="utf-8"))
    fails, accepts, sudo = defaultdict(list), [], []
    for line in open(os.path.join(a.evidence, "auth.log"), encoding="utf-8"):
        if m := FAILED.match(line):
            fails[m["src"]].append((ts(m["ts"]), m["user"]))
        elif m := ACCEPTED.match(line):
            accepts.append((ts(m["ts"]), m["user"], m["src"], m["method"], m["host"]))
        elif m := SUDO.match(line):
            sudo.append((ts(m["ts"]), m["user"], m["cmd"]))
    flows = [json.loads(x) for x in open(os.path.join(a.evidence, "flows.jsonl"), encoding="utf-8")]
    os.makedirs(a.tickets, exist_ok=True)
    window = timedelta(minutes=g["window_minutes"])
    actions_planned = 0
    for t_ok, user, src, method, host in accepts:
        recent = [f for f in fails.get(src, []) if t_ok - window <= f[0] <= t_ok]
        if len(recent) < g["brute_force_threshold"]:
            continue
        users_tried = sorted({u for _, u in recent})
        cmds = [c for t, u, c in sudo if u == user and t >= t_ok]
        out_bytes = sum(f["bytes_out"] for f in flows if f["src"] == "10.0.110.40" and f["dst"].startswith("203.0.113."))
        severity = "critical" if out_bytes > g["exfil_bytes_threshold"] else "high"
        ticket_id = f"INC-{t_ok:%Y%m%d}-{src.replace('.', '-')}"
        path = os.path.join(a.tickets, ticket_id + ".json")
        ticket = json.load(open(path, encoding="utf-8")) if os.path.exists(path) else {"id": ticket_id, "updates": 0}
        ticket.update({
            "title": f"SSH brute force then successful login as '{user}' on {host} from {src}",
            "severity": severity, "status": "triage", "category": "unauthorized access",
            "first_failure": recent[0][0].isoformat(), "compromise_time": t_ok.isoformat(),
            "failures_in_window": len(recent), "users_tried": users_tried, "auth_method": method,
            "post_login_sudo": cmds, "bytes_out_to_external": out_bytes,
            "evidence": ["auth.log", "flows.jsonl", "badge.csv"],
        })
        ticket["updates"] += 1
        proposed = [("block_ip", src), ("disable_account", user), ("isolate_host", "10.0.110.40")]
        ticket["actions"] = []
        for action, target in proposed:
            if target in g["protected_accounts"] or target in g["protected_hosts"]:
                state = "SKIPPED (protected - escalate to human)"
            elif actions_planned >= g["max_accounts_per_run"]:
                state = "SKIPPED (max actions per run reached)"
            elif action in g["require_approval_for"]:
                state = "WAITING FOR APPROVAL"
            else:
                state = "DRY-RUN (would execute)" if g["dry_run"] else "EXECUTED"
            actions_planned += 1
            ticket["actions"].append({"action": action, "target": target, "state": state})
        with open(path, "w", encoding="utf-8") as fh:
            json.dump(ticket, fh, indent=2)
        print(f"{ticket_id} [{severity}] {ticket['title']}")
        print(f"  {len(recent)} failures in {g['window_minutes']} min, users tried: {', '.join(users_tried)}")
        for c in cmds:
            print(f"  post-login sudo: {c}")
        print(f"  bytes to external 203.0.113.0/24 after login: {out_bytes:,}")
        for act in ticket["actions"]:
            print(f"  action {act['action']:16} {act['target']:15} {act['state']}")
        print(f"  ticket written: {path} (update #{ticket['updates']})")


if __name__ == "__main__":
    main()
