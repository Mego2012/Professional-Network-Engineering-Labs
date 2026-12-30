#!/usr/bin/env python3
"""ETD-style automated remediation over a Maildir (lab 05-08).

Reads every message in INBOX, assigns a verdict (verdict_from_headers.verdict), applies the policy and moves the
message to .Quarantine, .Junk or .Trash - or only reports when mode is "visibility".
Usage: python3 remediate.py <maildir> <policy.yaml> [--report-only]
"""
from __future__ import annotations

import argparse
import mailbox
import sys
from email import message_from_bytes, policy as email_policy
from email.utils import parseaddr

import yaml

from verdict_from_headers import verdict

FOLDERS = {"quarantine": "Quarantine", "junk": "Junk", "trash": "Trash"}


def direction(msg) -> str:
    return str(msg.get("X-Lab-Direction", "inbound")).strip().lower()


def decide(msg, pol: dict) -> tuple[str, str]:
    """Return (verdict, action). action is none|quarantine|junk|trash|skipped-direction|safe-sender."""
    v, _ = verdict(msg)
    if direction(msg) not in pol["scan_directions"]:
        return v, "skipped-direction"
    sender = parseaddr(str(msg.get("From", "")))[1].lower()
    if sender in {s.lower() for s in pol.get("safe_senders", [])} and v in pol.get("safe_senders_bypass", []):
        return v, "safe-sender"
    return v, pol["automated_remediation"].get(v, "none")


def run(maildir: str, pol: dict, report_only: bool = False) -> list[tuple[str, str, str, str]]:
    md = mailbox.Maildir(maildir, create=False)
    out = []
    for key in list(md.keys()):
        msg = message_from_bytes(md.get_bytes(key), policy=email_policy.default)
        v, action = decide(msg, pol)
        moved = "-"
        if action in FOLDERS and pol["mode"] == "remediate" and not report_only:
            folder = md.add_folder(FOLDERS[action]) if FOLDERS[action] not in md.list_folders() else md.get_folder(FOLDERS[action])
            folder.add(md.get_message(key))
            md.remove(key)
            moved = FOLDERS[action]
        out.append((str(msg.get("Subject")), v, action, moved))
    return out


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("maildir")
    ap.add_argument("policy")
    ap.add_argument("--report-only", action="store_true")
    a = ap.parse_args()
    pol = yaml.safe_load(open(a.policy, encoding="utf-8"))
    for subject, v, action, moved in run(a.maildir, pol, a.report_only):
        print(f"{subject[:42]:<42} {v:<9} action={action:<17} moved={moved}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
