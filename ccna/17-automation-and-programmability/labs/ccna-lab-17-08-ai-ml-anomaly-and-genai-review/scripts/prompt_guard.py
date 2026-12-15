"""Lab 17-08 - guard-rails for sending network data to a generative-AI assistant.

classify()  find what the text contains (secrets, identities, addresses) and its data class
redact()    replace secrets, pseudonymise users and addresses consistently (10.0.99.41 -> IP-1 everywhere)
build_prompt() assemble a prompt from persona, task, instructions, output format and redacted context
check_prompt() refuse a prompt that is missing a component or still contains a secret

No AI service is called by this module.
"""
from __future__ import annotations

import ipaddress
import re

SECRET_RE = re.compile(
    r"\b(secret|password|community|key-string|pre-shared-key|authentication-key|key)\s+(?:\d\s+)?(\S+)", re.I)
USER_RE = re.compile(r"^(username)\s+(\S+)|(\[user:)\s*([^\]\s]+)|(by)\s+(\S+)\s+on\s+vty", re.I | re.M)
SERIAL_RE = re.compile(r"(Processor board ID|[Ss]erial [Nn]umber\s*:?)\s+(\S+)")
EMAIL_RE = re.compile(r"\b[\w.+-]+@[\w-]+\.[\w.]+\b")
IPV4_RE = re.compile(r"\b(?:\d{1,3}\.){3}\d{1,3}\b")
SIMULATED_PUBLIC = [ipaddress.ip_network(n) for n in ("192.0.2.0/24", "198.51.100.0/24", "203.0.113.0/24")]
NOT_SECRET_VALUES = {"encryption", "level", "chain", "generate", "local", "0", "7"}
ALIAS_RE = re.compile(r"^(<[A-Z]+>|(USER|IP)-\d+)$")
REQUIRED = ("persona", "task", "instructions", "output_format", "data_classification")


def _ip_kind(text: str) -> str | None:
    try:
        ip = ipaddress.IPv4Address(text)
    except ValueError:
        return None
    if ip.is_reserved or ip.packed[0] == 0 or str(ip).startswith("255."):
        return None                      # masks and wildcards, not hosts
    if any(ip in n for n in SIMULATED_PUBLIC) or ip.is_global:
        return "public-ip"
    if ip.is_private:
        return "internal-ip"
    return None


def classify(text: str) -> dict:
    findings = []
    for n, line in enumerate(text.splitlines(), 1):
        for _, value in SECRET_RE.findall(line):
            if value.lower() not in NOT_SECRET_VALUES and not ALIAS_RE.match(value):
                findings.append({"line": n, "category": "secret", "value": value})
        for m in USER_RE.finditer(line):
            user = m.group(2) or m.group(4) or m.group(6)
            if not ALIAS_RE.match(user):
                findings.append({"line": n, "category": "username", "value": user})
        for m in SERIAL_RE.finditer(line):
            if not ALIAS_RE.match(m.group(2)):
                findings.append({"line": n, "category": "serial", "value": m.group(2)})
        for m in EMAIL_RE.finditer(line):
            findings.append({"line": n, "category": "email", "value": m.group(0)})
        for m in IPV4_RE.finditer(line):
            kind = _ip_kind(m.group(0))
            if kind:
                findings.append({"line": n, "category": kind, "value": m.group(0)})
    cats = {f["category"] for f in findings}
    level = "restricted" if "secret" in cats else "confidential" if cats & {"username", "serial", "email", "public-ip"} \
        else "internal" if cats else "public"
    return {"level": level, "findings": findings}


def redact(text: str) -> tuple[str, dict[str, str]]:
    """Return redacted text and the mapping (kept locally, never sent) to translate answers back."""
    mapping: dict[str, str] = {}

    def alias(value: str, prefix: str) -> str:
        if value not in mapping:
            mapping[value] = f"{prefix}-{sum(1 for v in mapping.values() if v.startswith(prefix)) + 1}"
        return mapping[value]

    def secret_sub(m: re.Match) -> str:
        if m.group(2).lower() in NOT_SECRET_VALUES:
            return m.group(0)
        return m.group(0)[: m.start(2) - m.start(0)] + "<REDACTED>"

    out = SECRET_RE.sub(secret_sub, text)
    def user_sub(m: re.Match) -> str:
        keyword = m.group(1) or m.group(3) or m.group(5)
        user = m.group(2) or m.group(4) or m.group(6)
        if ALIAS_RE.match(user):
            return m.group(0)
        tail = " on vty" if m.group(5) else ""
        return f"{keyword} {alias(user, 'USER')}{tail}"

    out = USER_RE.sub(user_sub, out)
    out = SERIAL_RE.sub(lambda m: f"{m.group(1)} <REDACTED>", out)
    out = EMAIL_RE.sub("<EMAIL>", out)
    out = IPV4_RE.sub(lambda m: alias(m.group(0), "IP") if _ip_kind(m.group(0)) else m.group(0), out)
    return out, mapping


def build_prompt(spec: dict, context: str) -> str:
    instructions = "\n".join(f"- {i}" for i in spec["instructions"])
    return (f"ROLE: {spec['persona']}\n\nTASK: {spec['task']}\n\nINSTRUCTIONS:\n{instructions}\n\n"
            f"OUTPUT FORMAT: {spec['output_format']}\n\nDATA CLASSIFICATION: {spec['data_classification']} "
            f"(identifiers are pseudonymised; do not ask for the real values)\n\nCONTEXT:\n{context}\n")


def check_prompt(spec: dict, prompt: str, allowed_level: str = "internal") -> list[str]:
    problems = [f"prompt component '{k}' is missing or empty" for k in REQUIRED if not spec.get(k)]
    order = ["public", "internal", "confidential", "restricted"]
    result = classify(prompt)
    if order.index(result["level"]) > order.index(allowed_level):
        problems.append(f"prompt is classified '{result['level']}', policy allows at most '{allowed_level}': "
                        + ", ".join(sorted({f['category'] for f in result['findings']})))
    real_ips = [f["value"] for f in result["findings"] if f["category"] == "internal-ip"]
    if real_ips:
        problems.append(f"{len(real_ips)} real internal address(es) not pseudonymised, e.g. {real_ips[0]}")
    if spec.get("data_classification") and spec["data_classification"] not in order:
        problems.append(f"data_classification must be one of {order}")
    return problems
