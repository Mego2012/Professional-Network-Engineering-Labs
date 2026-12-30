#!/usr/bin/env python3
"""Correlate DNS, web-proxy and DLP exports with Investigate data into one incident timeline + findings.

Usage: python3 incident_timeline.py ../data [--user erin@corp.example.com]
"""
from __future__ import annotations

import argparse
import csv
import json
import sys
from pathlib import Path
from urllib.parse import urlparse

BIG_UPLOAD = 1_000_000  # bytes: lab threshold for "bulk upload"


def read_csv(p: Path) -> list[dict]:
    with p.open(newline="", encoding="utf-8") as fh:
        return list(csv.DictReader(fh))


def build(data: Path, user: str | None = None) -> tuple[list[tuple], list[str]]:
    dns, web, dlp = (read_csv(data / f) for f in ("dns.csv", "web.csv", "dlp.csv"))
    intel = {k: v for k, v in json.loads((data / "investigate.json").read_text(encoding="utf-8")).items()
             if not k.startswith("_")}
    events: list[tuple] = []
    for r in dns:
        events.append((r["timestamp"], r["identity"], "DNS", f"{r['domain']} {r['action']}"))
    for r in web:
        host = urlparse(r["url"]).hostname or ""
        events.append((r["timestamp"], r["identity"], "WEB",
                       f"{r['method']} {host} out={r['bytes_out']} decrypted={r['decrypted']} rule={r['rule']}"))
    for r in dlp:
        events.append((r["timestamp"], r["identity"], "DLP", f"{r['destination']} {r['matches']} {r['action']} ({r['rule']})"))
    if user:
        events = [e for e in events if e[1] == user]
    events.sort()

    findings: list[str] = []
    dlp_seen = {(r["identity"], r["destination"]) for r in dlp}
    for r in web:
        host = urlparse(r["url"]).hostname or ""
        info = intel.get(host, {})
        if user and r["identity"] != user:
            continue
        if r["method"] == "POST" and int(r["bytes_out"]) >= BIG_UPLOAD and (r["identity"], host) not in dlp_seen:
            why = "not decrypted" if r["decrypted"] == "no" else "no DLP rule for this destination"
            findings.append(f"UNINSPECTED BULK UPLOAD: {r['identity']} sent {r['bytes_out']} bytes to {host} ({why}); "
                            f"Investigate: status={info.get('status')} risk={info.get('risk_score')} "
                            f"categories={info.get('security_categories')} created={info.get('created')}")
        if info.get("status") == -1 and r["action"] == "Allowed":
            findings.append(f"ALLOWED TO KNOWN-BAD: {r['identity']} reached {host} ({', '.join(info['security_categories'])}) "
                            f"via rule {r['rule']}; DNS was allowed too -> check rule order / identity / policy timing")
    for r in dlp:
        if r["action"] == "Monitored" and (not user or r["identity"] == user):
            findings.append(f"DLP MONITOR ONLY: {r['rule']} matched {r['matches']} for {r['identity']} -> data left")
    return events, findings


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("data")
    ap.add_argument("--user")
    a = ap.parse_args()
    events, findings = build(Path(a.data), a.user)
    for ts, who, src, text in events:
        print(f"{ts}  {src:<3}  {who:<24} {text}")
    print("\nFINDINGS")
    for f in findings:
        print(f"- {f}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
