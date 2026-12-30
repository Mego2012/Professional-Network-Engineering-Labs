#!/usr/bin/env python3
"""Email campaign -> endpoint response correlation (lab 05-11).

1. Cluster ETD messages into campaigns (sender domain + attachment hash or URL host).
2. Per campaign: recipients, verdict mix, remediation coverage (success / failed / none).
3. Join recipients to endpoint events by user: who received, who opened, who executed.
4. Response list per recipient.
Usage: python3 campaign.py ../data/etd-messages.csv ../data/endpoint-events.csv
"""
from __future__ import annotations

import csv
import sys
from collections import defaultdict
from urllib.parse import urlparse

THREATS = {"Malicious", "Phishing", "BEC", "Scam"}


def read(path: str) -> list[dict]:
    with open(path, encoding="utf-8") as fh:
        return list(csv.DictReader(fh))


def campaign_key(m: dict) -> str:
    dom = m["from"].split("@")[-1].lower()
    if m["attachment_sha256"]:
        return f"{dom}|file:{m['attachment_sha256'][:12]}"
    if m["url"]:
        return f"{dom}|url:{urlparse(m['url']).hostname}"
    return f"{dom}|other"


def cluster(msgs: list[dict]) -> dict[str, list[dict]]:
    c: dict[str, list[dict]] = defaultdict(list)
    for m in msgs:
        c[campaign_key(m)].append(m)
    return dict(c)


def related_domains(campaigns: dict[str, list[dict]]) -> set[str]:
    """Sender domains with at least one threat verdict - every message from them belongs to the incident."""
    return {k.split("|")[0] for k, ms in campaigns.items() if any(m["verdict"] in THREATS for m in ms)}


def respond(msgs: list[dict], events: list[dict]) -> list[tuple[str, str, str]]:
    camps = cluster(msgs)
    bad = related_domains(camps)
    ev_by_user: dict[str, list[dict]] = defaultdict(list)
    for e in events:
        ev_by_user[e["user"]].append(e)
    out = []
    for key, ms in sorted(camps.items()):
        if key.split("|")[0] not in bad:
            continue
        for m in ms:
            user = m["recipient"].split("@")[0]
            evs = [e for e in ev_by_user.get(user, []) if not m["attachment_sha256"] or e["sha256"] == m["attachment_sha256"]]
            kinds = {e["event_type"] for e in evs}
            mail = "mail removed" if m["remediation_status"] == "success" else \
                f"MAIL STILL IN MAILBOX (verdict {m['verdict']}, remediation {m['remediation'] or 'none'}"\
                f"{'/' + m['remediation_status'] if m['remediation_status'] else ''})"
            if "Executed Malware" in kinds or "Network connection" in kinds:
                ep = "EXECUTED -> isolate host, reset credentials, forensic triage"
            elif "Created file" in kinds and "Threat Quarantined" not in kinds:
                ep = "file on disk, not executed -> remove + block hash"
            elif "Threat Quarantined" in kinds:
                ep = "endpoint quarantined"
            elif m["url"]:
                ep = "URL lure -> check proxy/DNS logs for clicks, reset password if clicked"
            else:
                ep = "no endpoint activity seen"
            host = evs[0]["hostname"] if evs else "-"
            out.append((m["recipient"], host, f"{mail}; {ep}"))
    return out


def main() -> int:
    msgs, events = read(sys.argv[1]), read(sys.argv[2])
    camps = cluster(msgs)
    print("CAMPAIGNS")
    for key, ms in sorted(camps.items()):
        verdicts = defaultdict(int)
        rem = defaultdict(int)
        for m in ms:
            verdicts[m["verdict"]] += 1
            rem[m["remediation_status"] or "none"] += 1
        print(f"  {key:<45} msgs={len(ms)} verdicts={dict(verdicts)} remediation={dict(rem)}")
    print("RESPONSE")
    for rcpt, host, what in respond(msgs, events):
        print(f"  {rcpt:<28} {host:<10} {what}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
