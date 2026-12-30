#!/usr/bin/env python3
"""Turn a Veeam ONE "Run script" alarm action into a JSON ticket in a lab spool folder.

Veeam ONE runs the script on the Veeam ONE server and passes positional parameters (Veeam ONE 13 User Guide,
"Alarm Notification Options"): %1 alarm name, %2 affected node, %3 alarm summary, %4 time of trigger,
%5 alarm status, %6 previous status, %7 ID of the node/alarm combination, %8 type of a child alarm object.
(Scripts on the remediation "Actions" tab receive a different order - this script is for the Notifications tab.)
Configure the action as, for example:

    C:\\Python313\\python.exe C:\\VeeamONE\\alarm_ticket.py --spool C:\\VeeamONE\\tickets "%1" "%2" "%3" "%4" "%5" "%6" "%7"

Behaviour
  - Error/Warning  -> open (or update) a ticket keyed by alarm name + node; repeated triggers within --dedup-minutes
                      increase a counter instead of creating new tickets (alarm storms stay readable).
  - Resolved       -> close the open ticket for that key.
  - Routing: tickets for nodes whose name matches a --route PATTERN=QUEUE rule go to that queue (first match wins).
Nothing leaves the machine: the "ticketing system" is a folder of JSON files that the lab inspects.

    python3 alarm_ticket.py --spool ./tickets "Backup job state" "BJ-ERP" "Job failed" "2026-12-30 02:10:00" Error Resolved 42
    python3 alarm_ticket.py --spool ./tickets --summary
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from datetime import datetime, timedelta
from pathlib import Path

TIME_FORMATS = ("%Y-%m-%d %H:%M:%S", "%m/%d/%Y %I:%M:%S %p", "%d/%m/%Y %H:%M:%S", "%Y-%m-%dT%H:%M:%S")


def parse_time(text: str) -> datetime:
    for fmt in TIME_FORMATS:
        try:
            return datetime.strptime(text.strip(), fmt)
        except ValueError:
            continue
    raise ValueError(f"unrecognised alarm time '{text}'")


def ticket_key(alarm: str, node: str) -> str:
    return re.sub(r"[^A-Za-z0-9]+", "_", f"{alarm}__{node}").strip("_").lower()


def route(node: str, rules: list[str]) -> str:
    for rule in rules:
        pattern, _, queue = rule.partition("=")
        if re.search(pattern, node, re.IGNORECASE):
            return queue
    return "backup-team"


def handle(spool: Path, alarm: str, node: str, summary: str, when: str, status: str, previous: str, alarm_id: str,
           dedup_minutes: int, rules: list[str]) -> dict:
    spool.mkdir(parents=True, exist_ok=True)
    ts = parse_time(when)
    key = ticket_key(alarm, node)
    path = spool / f"{key}.json"
    ticket = json.loads(path.read_text(encoding="utf-8")) if path.is_file() else None
    status_l = status.strip().lower()

    if status_l == "resolved":
        if ticket and ticket["state"] == "open":
            ticket.update(state="closed", closed=ts.isoformat(), last_status=status)
            ticket["history"].append({"time": ts.isoformat(), "status": status, "summary": summary})
            path.write_text(json.dumps(ticket, indent=2), encoding="utf-8")
            return {"action": "closed", "ticket": ticket}
        return {"action": "ignored", "reason": "resolved without an open ticket"}

    if status_l not in ("error", "warning"):
        return {"action": "ignored", "reason": f"status {status}"}

    if ticket and ticket["state"] == "open" and ts - datetime.fromisoformat(ticket["last_seen"]) <= timedelta(minutes=dedup_minutes):
        ticket["count"] += 1
        ticket["last_seen"] = ts.isoformat()
        if status_l == "error":
            ticket["severity"] = "error"
        ticket["history"].append({"time": ts.isoformat(), "status": status, "summary": summary})
        action = "updated"
    else:
        ticket = {"key": key, "alarm": alarm, "node": node, "alarm_id": alarm_id, "queue": route(node, rules),
                  "severity": status_l, "state": "open", "opened": ts.isoformat(), "last_seen": ts.isoformat(),
                  "count": 1, "previous_status": previous, "last_status": status,
                  "history": [{"time": ts.isoformat(), "status": status, "summary": summary}]}
        action = "opened"
    ticket["last_status"] = status
    path.write_text(json.dumps(ticket, indent=2), encoding="utf-8")
    return {"action": action, "ticket": ticket}


def summarise(spool: Path) -> list[dict]:
    rows = []
    for p in sorted(spool.glob("*.json")):
        t = json.loads(p.read_text(encoding="utf-8"))
        rows.append({k: t[k] for k in ("queue", "state", "severity", "count", "alarm", "node", "opened")})
    return rows


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--spool", type=Path, required=True, help="folder that holds the JSON tickets")
    ap.add_argument("--dedup-minutes", type=int, default=60)
    ap.add_argument("--route", action="append", default=[], metavar="PATTERN=QUEUE",
                    help="regex on the node name, e.g. 'ERP$=erp-owners' (repeatable)")
    ap.add_argument("--summary", action="store_true", help="print all tickets and exit")
    ap.add_argument("params", nargs="*", help="%%1..%%7 from Veeam ONE")
    args = ap.parse_args(argv)

    if args.summary:
        for row in summarise(args.spool):
            print(json.dumps(row))
        return 0
    if len(args.params) < 5:
        ap.error("expected at least 5 parameters: name node summary time status [previous] [id]")
    alarm, node, summary, when, status = args.params[:5]
    previous = args.params[5] if len(args.params) > 5 else ""
    alarm_id = args.params[6] if len(args.params) > 6 else ""
    result = handle(args.spool, alarm, node, summary, when, status, previous, alarm_id, args.dedup_minutes, args.route)
    print(json.dumps({"action": result["action"], "key": result.get("ticket", {}).get("key"),
                      "queue": result.get("ticket", {}).get("queue"), "count": result.get("ticket", {}).get("count")}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
