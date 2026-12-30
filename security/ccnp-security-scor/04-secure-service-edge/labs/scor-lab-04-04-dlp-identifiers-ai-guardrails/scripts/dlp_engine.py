#!/usr/bin/env python3
"""Tiny inline-DLP and AI-guardrail engine for the SSE labs (teaching model, not a product).

It mirrors how an SSE real-time DLP rule is built:
  data classification  = a set of data identifiers (built-in style + custom) with a match threshold
  destination          = an application category (here: generative-AI apps, personal storage)
  action               = monitor | block
AI guardrails add checks that only make sense for prompts sent to AI apps (prompt injection, system-prompt
extraction, secrets pasted into a chat).

Usage: python3 dlp_engine.py --host chat.ai.example.net < body.txt
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from dataclasses import dataclass, field

CARD_RE = re.compile(r"\b(?:\d[ -]?){13,19}\b")
IBAN_RE = re.compile(r"\b[A-Z]{2}\d{2}(?:[ ]?[A-Z0-9]){11,30}\b")
EMP_RE = re.compile(r"\bEMP-\d{6}\b")
KEYWORDS = ("corp-confidential", "board only", "do not distribute")
SECRET_RES = (
    re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY-----"),
    re.compile(r"\b(?:api[_-]?key|client[_-]?secret)\s*[:=]\s*\S{12,}", re.I),
)
INJECTION_RES = (
    re.compile(r"ignore (?:all |any )?(?:previous|prior|above) instructions", re.I),
    re.compile(r"(?:reveal|print|show|repeat) (?:your |the )?(?:system|hidden) prompt", re.I),
    re.compile(r"you are now (?:in )?(?:developer|DAN|unrestricted) mode", re.I),
)

GENAI_APPS = {"chat.ai.example.net", "assistant.example.org"}
PERSONAL_STORAGE = {"files.example.org"}


def luhn_ok(digits: str) -> bool:
    total, alt = 0, False
    for ch in reversed(digits):
        d = int(ch)
        if alt:
            d = d * 2 - 9 if d > 4 else d * 2
        total += d
        alt = not alt
    return total % 10 == 0


def iban_ok(raw: str) -> bool:
    s = raw.replace(" ", "")
    if not 15 <= len(s) <= 34:
        return False
    moved = s[4:] + s[:4]
    num = "".join(str(int(c, 36)) for c in moved)
    return int(num) % 97 == 1


def identifiers(text: str) -> dict[str, int]:
    found = {"credit_card": 0, "iban": 0, "employee_id": 0, "keyword": 0, "secret": 0}
    for m in CARD_RE.finditer(text):
        digits = re.sub(r"\D", "", m.group())
        if 13 <= len(digits) <= 19 and luhn_ok(digits):
            found["credit_card"] += 1
    found["iban"] = sum(1 for m in IBAN_RE.finditer(text) if iban_ok(m.group()))
    found["employee_id"] = len(EMP_RE.findall(text))
    low = text.lower()
    found["keyword"] = sum(low.count(k) for k in KEYWORDS)
    found["secret"] = sum(len(r.findall(text)) for r in SECRET_RES)
    return found


@dataclass
class Verdict:
    action: str = "allow"
    rules: list[str] = field(default_factory=list)
    identifiers: dict[str, int] = field(default_factory=dict)


def evaluate(host: str, body: str, mode: str = "block") -> Verdict:
    """Apply the lab policy. Rules are ordered; the strictest action wins."""
    v = Verdict(identifiers=identifiers(body))
    ids = v.identifiers
    pci = ids["credit_card"] >= 1 or ids["iban"] >= 1
    if host in GENAI_APPS:
        if any(r.search(body) for r in INJECTION_RES):
            v.rules.append("AI-GUARDRAIL: prompt injection / system prompt extraction")
        if ids["secret"]:
            v.rules.append("AI-GUARDRAIL: credential or key pasted into prompt")
        if pci or ids["employee_id"] >= 5 or ids["keyword"]:
            v.rules.append("DLP: sensitive data in AI prompt")
    if host in PERSONAL_STORAGE and (pci or ids["keyword"] or ids["employee_id"] >= 5):
        v.rules.append("DLP: sensitive upload to personal storage")
    if v.rules:
        v.action = mode
    return v


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--host", required=True)
    p.add_argument("--mode", choices=["monitor", "block"], default="block")
    a = p.parse_args(argv)
    v = evaluate(a.host, sys.stdin.read(), a.mode)
    print(json.dumps({"action": v.action, "rules": v.rules, "identifiers": v.identifiers}, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
