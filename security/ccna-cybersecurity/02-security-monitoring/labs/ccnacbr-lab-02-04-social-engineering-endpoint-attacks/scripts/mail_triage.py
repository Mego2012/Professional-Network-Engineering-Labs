#!/usr/bin/env python3
"""Score .eml files for social-engineering indicators (teaching heuristics, not a mail filter).

Checks: sender authentication results (SPF/DKIM/DMARC), From vs Reply-To vs Return-Path domains, lookalike
domains, display-name impersonation, link text vs real target, urgency/payment/credential language, risky
attachment types and signs of AI-written or AI-assisted pretexts (which are hard to spot from wording alone,
so the script flags process red flags instead).

Usage: python3 mail_triage.py data/*.eml
"""
from __future__ import annotations

import re
import sys
from email import policy
from email.parser import BytesParser
from email.utils import parseaddr

ORG_DOMAIN = "corp.example.com"
URGENT = re.compile(r"\b(urgent|immediately|today|within \d+ hours?|final notice|suspended|overdue)\b", re.I)
MONEY = re.compile(r"\b(wire|bank details|gift cards?|invoice|payment|iban|transfer)\b", re.I)
CREDS = re.compile(r"\b(password|verify your account|log ?in|mfa code|one-time code)\b", re.I)
SECRECY = re.compile(r"\b(confidential|do not (tell|discuss)|keep this between us|in a meeting)\b", re.I)
LINK = re.compile(r'<a\s+href="([^"]+)"[^>]*>([^<]+)</a>', re.I)
RISKY_EXT = (".html", ".htm", ".iso", ".img", ".lnk", ".js", ".vbs", ".hta", ".docm", ".xlsm", ".zip", ".exe", ".scr")


def domain(addr: str) -> str:
    return parseaddr(addr)[1].rpartition("@")[2].lower()


def lookalike(d: str) -> bool:
    plain = d.replace("-", ".").replace("0", "o").replace("1", "l")
    return d != ORG_DOMAIN and (ORG_DOMAIN.replace(".", "") in plain.replace(".", "") or "corp-example" in d)


def triage(path: str) -> None:
    msg = BytesParser(policy=policy.default).parse(open(path, "rb"))
    findings: list[tuple[int, str]] = []
    frm, reply, rpath = msg.get("From", ""), msg.get("Reply-To", ""), msg.get("Return-Path", "")
    auth = (msg.get("Authentication-Results") or "").lower()
    for mech in ("spf", "dkim", "dmarc"):
        m = re.search(mech + r"=(\w+)", auth)
        if m and m.group(1) not in ("pass",):
            findings.append((3 if mech == "dmarc" else 2, f"{mech.upper()}={m.group(1)}"))
    if reply and domain(reply) != domain(frm):
        findings.append((3, f"Reply-To domain {domain(reply)} differs from From domain {domain(frm)}"))
    if rpath and domain(rpath) != domain(frm):
        findings.append((1, f"Return-Path domain {domain(rpath)} differs from From"))
    if lookalike(domain(frm)):
        findings.append((4, f"lookalike sender domain {domain(frm)}"))
    name = parseaddr(frm)[0]
    if name and domain(frm) != ORG_DOMAIN and re.search(r"(ceo|cfo|it support|helpdesk|payroll|hr)", name, re.I):
        findings.append((3, f"display name '{name}' impersonates an internal role from an external domain"))
    body = msg.get_body(preferencelist=("html", "plain"))
    text = body.get_content() if body else ""
    for href, label in LINK.findall(text):
        target = re.sub(r"^https?://", "", href).split("/")[0]
        if re.search(r"[a-z0-9-]+\.[a-z]{2,}", label) and target not in label:
            findings.append((4, f"link text '{label.strip()}' points to {target}"))
    for rx, why, w in ((URGENT, "urgency", 1), (MONEY, "payment/finance request", 2), (CREDS, "credential request", 3),
                       (SECRECY, "secrecy/authority pressure", 2)):
        hit = rx.search(text) or rx.search(msg.get("Subject", ""))
        if hit:
            findings.append((w, f"{why}: '{hit.group(0)}'"))
    for part in msg.iter_attachments():
        fn = (part.get_filename() or "").lower()
        if fn.endswith(RISKY_EXT):
            findings.append((3, f"risky attachment type: {fn}"))
    if msg.get("X-Lab-Channel"):
        findings.append((2, f"channel hand-off: {msg['X-Lab-Channel']} (verify out of band)"))
    score = sum(w for w, _ in findings)
    level = "HIGH" if score >= 8 else "MEDIUM" if score >= 4 else "LOW"
    print(f"== {path}  subject='{msg.get('Subject', '')}'  score={score} {level}")
    for w, f in sorted(findings, reverse=True):
        print(f"   +{w} {f}")


def main() -> None:
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    for p in sys.argv[1:]:
        triage(p)


if __name__ == "__main__":
    main()
