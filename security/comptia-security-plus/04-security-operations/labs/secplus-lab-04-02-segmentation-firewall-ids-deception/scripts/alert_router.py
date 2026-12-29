#!/usr/bin/env python3
"""Lab 04-02: turn Suricata EVE alerts and honeypot events into routed, de-duplicated notifications.

  alert_router.py --eve /var/log/suricata/eve.json --honeypot honeypot.jsonl [--webhook URL]

Routing: priority 1 or any honeypot/honeyfile event -> "page" (webhook/chat), priority 2 -> "ticket",
anything else -> "daily-report". Identical (signature, source) pairs within 10 minutes are suppressed.
The optional webhook URL is read from the command line or the ALERT_WEBHOOK environment variable.
"""
import argparse
import json
import os
import urllib.request
from datetime import datetime

DEDUP_SECONDS = 600


def parse_ts(value):
    return datetime.fromisoformat(value.replace("Z", "+00:00"))


def load_events(eve_path, honeypot_path):
    events = []
    if eve_path and os.path.exists(eve_path):
        with open(eve_path, encoding="utf-8") as fh:
            for line in fh:
                rec = json.loads(line)
                if rec.get("event_type") != "alert":
                    continue
                events.append({
                    "ts": parse_ts(rec["timestamp"]),
                    "source": "suricata",
                    "name": rec["alert"]["signature"],
                    "priority": rec["alert"].get("severity", 3),
                    "src": rec.get("src_ip"),
                    "dst": f'{rec.get("dest_ip")}:{rec.get("dest_port")}',
                })
    if honeypot_path and os.path.exists(honeypot_path):
        with open(honeypot_path, encoding="utf-8") as fh:
            for line in fh:
                rec = json.loads(line)
                events.append({
                    "ts": parse_ts(rec["ts"]),
                    "source": "honeypot",
                    "name": f'Honeypot {rec["service"]} connection',
                    "priority": 1,
                    "src": rec["src_ip"],
                    "dst": f'honeypot:{rec["dst_port"]}',
                })
    return sorted(events, key=lambda e: e["ts"])


def route(event):
    if event["source"] == "honeypot" or event["priority"] == 1:
        return "page"
    return "ticket" if event["priority"] == 2 else "daily-report"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--eve")
    ap.add_argument("--honeypot")
    ap.add_argument("--webhook", default=os.environ.get("ALERT_WEBHOOK"))
    args = ap.parse_args()
    if args.webhook and not args.webhook.startswith(("http://", "https://")):
        raise SystemExit("webhook must be an http(s) URL")
    last_seen = {}
    counts = {"page": 0, "ticket": 0, "daily-report": 0, "suppressed": 0}
    for ev in load_events(args.eve, args.honeypot):
        key = (ev["name"], ev["src"])
        if key in last_seen and (ev["ts"] - last_seen[key]).total_seconds() < DEDUP_SECONDS:
            counts["suppressed"] += 1
            continue
        last_seen[key] = ev["ts"]
        dest = route(ev)
        counts[dest] += 1
        line = f'{ev["ts"].isoformat()} {dest.upper():12} P{ev["priority"]} {ev["name"]} src={ev["src"]} dst={ev["dst"]}'
        print(line)
        if dest == "page" and args.webhook:
            body = json.dumps({"text": line}).encode()
            req = urllib.request.Request(args.webhook, data=body,  # noqa: S310 - scheme checked above
                                         headers={"Content-Type": "application/json"})
            urllib.request.urlopen(req, timeout=5)  # noqa: S310 - scheme checked above
    print("summary:", counts)


if __name__ == "__main__":
    main()
