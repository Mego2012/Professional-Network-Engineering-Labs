#!/usr/bin/env python3
"""Response playbook: unprevented threats -> isolate host + add SHA-256 to a simple custom detection list.

Dry run by default. Usage:
  python3 respond.py --since 2026-12-30T00:00:00+00:00 --scd-list "LAB-SOC-BLOCK"          # report only
  python3 respond.py --since ... --scd-list "LAB-SOC-BLOCK" --apply                         # act
"""
from __future__ import annotations

import argparse
import sys

from se_api import SecureEndpoint

TRIGGERS = ["Executed Malware", "Threat Detected", "Threat Quarantined", "Quarantine Failure"]


def plan(events: list[dict]) -> tuple[set[str], set[str]]:
    """Return (hosts to isolate, hashes to block). A detection followed by a quarantine is already handled."""
    quarantined = {(e["computer"]["hostname"], e["file"]["identity"]["sha256"]) for e in events
                   if e["event_type"] == "Threat Quarantined"}
    hosts, hashes = set(), set()
    for e in events:
        key = (e["computer"]["hostname"], e["file"]["identity"]["sha256"])
        if e["event_type"] in ("Executed Malware", "Quarantine Failure") or (
                e["event_type"] == "Threat Detected" and key not in quarantined):
            hosts.add(key[0])
            hashes.add(key[1])
    return hosts, hashes


def run(api: SecureEndpoint, since: str, scd_list: str, apply: bool) -> list[str]:
    hosts, hashes = plan(api.events(TRIGGERS, since))
    log = []
    list_guid = api.scd_list_guid(scd_list)
    for h in sorted(hosts):
        guid = api.computer_guid(h)
        state = api.isolation_status(guid)
        if state in ("isolated", "pending_start"):
            log.append(f"{h}: already {state}")
        elif apply:
            log.append(f"{h}: isolation -> {api.isolate(guid, 'lab playbook: unprevented threat')}")
        else:
            log.append(f"{h}: WOULD isolate (state {state})")
    for sha in sorted(hashes):
        if apply:
            api.scd_add(list_guid, sha, "lab playbook")
            log.append(f"{sha[:16]}...: added to {scd_list}")
        else:
            log.append(f"{sha[:16]}...: WOULD add to {scd_list}")
    return log


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--since", required=True)
    ap.add_argument("--scd-list", required=True)
    ap.add_argument("--apply", action="store_true")
    a = ap.parse_args()
    for line in run(SecureEndpoint.from_env(), a.since, a.scd_list, a.apply):
        print(line)
    return 0


if __name__ == "__main__":
    sys.exit(main())
