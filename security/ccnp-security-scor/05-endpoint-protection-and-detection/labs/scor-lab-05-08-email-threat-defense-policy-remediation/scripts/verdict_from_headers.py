#!/usr/bin/env python3
"""Read delivered messages (.eml or Maildir files) and map their authentication results and filter symbols to
ETD-style verdicts. Teaching model for labs 05-04/05-08 (05-08 version: phishing content wins even when
the sender authenticates, e.g. a compromised internal account), not the Cisco algorithm.

Verdict order (first match): Malicious > Phishing > BEC > Scam > Spam > Graymail > Neutral
Usage: python3 verdict_from_headers.py ../data/*.eml
"""
from __future__ import annotations

import re
import sys
from email import policy
from email.parser import BytesParser
from pathlib import Path

AUTH_RE = re.compile(r"\b(spf|dkim|dmarc)=(\w+)", re.I)


def auth_results(msg) -> dict[str, str]:
    out = {"spf": "none", "dkim": "none", "dmarc": "none"}
    for value in msg.get_all("Authentication-Results", []):
        for mech, res in AUTH_RE.findall(str(value)):
            out[mech.lower()] = res.lower()
    return out


def symbols(msg) -> set[str]:
    raw = str(msg.get("X-Spamd-Result", ""))
    return set(re.findall(r"\b([A-Z][A-Z0-9_]{2,})\(", raw))


def verdict(msg) -> tuple[str, list[str]]:
    a, s = auth_results(msg), symbols(msg)
    why = [f"spf={a['spf']} dkim={a['dkim']} dmarc={a['dmarc']}"]
    subject = str(msg.get("Subject", "")).lower()
    if "CLAM_VIRUS" in s:
        return "Malicious", why + ["attachment matched antivirus signature"]
    if "PHISHING" in s:
        return "Phishing", why + ["credential-phishing URL/content (authentication results do not matter)"]
    if a["dmarc"] == "fail" and ("login" in subject or "password" in subject):
        return "Phishing", why + ["sender domain failed DMARC; credential lure"]
    if "VIP_DISPLAY_NAME_EXTERNAL" in s:
        return "BEC", why + ["external sender impersonates an executive display name"]
    if ("gift card" in subject or "wire" in subject) and a["dmarc"] != "pass":
        return "Scam", why + ["financial request without authenticated sender"]
    if "BAYES_SPAM" in s or "add header" in str(msg.get("X-Spam-Action", "")):
        return "Spam", why + ["content scored as spam"]
    if msg.get("List-Unsubscribe"):
        return "Graymail", why + ["bulk/marketing mail with List-Unsubscribe"]
    return "Neutral", why


def main(paths: list[str]) -> int:
    for p in paths:
        msg = BytesParser(policy=policy.default).parse(Path(p).open("rb"))
        v, why = verdict(msg)
        print(f"{Path(p).name:<28} {v:<9} {msg['From']!s:<44} | {'; '.join(why)}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
