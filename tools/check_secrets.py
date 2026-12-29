#!/usr/bin/env python3
"""Fail if anything that looks like a real secret is committed.

Rules
1. High-confidence token patterns (cloud keys, GitHub/Slack tokens, private keys)
   anywhere in the repository.
2. Cisco configs (*.cfg, *.txt under configs/broken/fixed): every value following
   a secret-bearing keyword must be the placeholder CHANGE_ME_LAB_ONLY.
3. PowerShell: no ConvertTo-SecureString with a literal plaintext string.
4. Python/YAML/INI: no literal password/token assignments (placeholders allowed).

Usage: python3 tools/check_secrets.py [paths...]
"""
from __future__ import annotations

import re

from common import Reporter, iter_files, main_guard, rel, roots_from_argv

PLACEHOLDER = "CHANGE_ME_LAB_ONLY"

TOKEN_PATTERNS = {
    "AWS access key": re.compile(r"\bAKIA[0-9A-Z]{16}\b"),
    "GitHub token": re.compile(r"\bgh[pousr]_[A-Za-z0-9]{36,}\b"),
    "GitHub fine-grained token": re.compile(r"\bgithub_pat_[A-Za-z0-9_]{50,}\b"),
    "Slack token": re.compile(r"\bxox[abprs]-[A-Za-z0-9-]{10,}\b"),
    "Google API key": re.compile(r"\bAIza[0-9A-Za-z_\-]{35}\b"),
    "Private key block": re.compile(r"-----BEGIN (?:RSA |EC |DSA |OPENSSH |ENCRYPTED )?PRIVATE KEY-----"),
    "Azure storage key": re.compile(r"AccountKey=[A-Za-z0-9+/=]{40,}"),
}

# Cisco keywords that are followed by a secret value.
CISCO_SECRET_RE = re.compile(
    r"\b(secret|password|key-string|pre-shared-key|authentication-key|community|"
    r"md5|key|server-key|wpa-psk ascii|ascii)\s+(?:[0-9]\s+)?(\S+)", re.I)
CISCO_SAFE_VALUES = {
    PLACEHOLDER.lower(), "encryption", "aes", "min-length", "local", "remote", "address",
    "chain", "config-key", "ring", "rsa", "ec", "generate", "zeroize", "exchange",
    "authentication", "export", "import", "label", "storage", "modulus", "usage-keys",
    "general-keys", "ascii", "hidden", "mode", "keyring", "encrypted", "unencrypted",
    "pubkey-chain", "lifetime", "send-lifetime", "accept-lifetime", "message-digest",
    "hash", "sha256", "sha512", "md5", "type", "default", "strength", "level", "expire",
    "management", "secure", "recovery", "key-string", "key-chain", "keychain", "6", "7", "0", "1",
}
CISCO_SKIP_LINE = re.compile(
    r"^\s*(!|service password-encryption|no service password-encryption|security passwords|"
    r"password encryption aes|key chain|crypto key generate|crypto key zeroize|"
    r"ip ssh pubkey-chain|key config-key|ip ospf authentication message-digest|"
    r"ip ospf authentication$|area \S+ authentication|authentication mode|"
    r"ip authentication mode|ip authentication key-chain|ntp authentication-key \d+ md5 "
    + PLACEHOLDER + r"|ntp authenticate|ntp trusted-key|login block-for|"
    r"no password|crypto pki|crypto isakmp policy|hash )", re.I)

PS_PLAINTEXT_RE = re.compile(r"ConvertTo-SecureString\s+(-String\s+)?['\"][^'\"]+['\"]\s+.*-AsPlainText", re.I)
PS_PLAINTEXT_RE2 = re.compile(r"ConvertTo-SecureString\s+.*-AsPlainText.*['\"][^'\"$]{4,}['\"]", re.I)
GENERIC_ASSIGN_RE = re.compile(
    r"(?i)\b(password|passwd|pwd|secret|token|api[_-]?key)\b\s*[:=]\s*['\"]([^'\"]{4,})['\"]")
GENERIC_SAFE = re.compile(r"(?i)(change_me|changeme|<[^>]+>|\$\{|\{\{|\$env|os\.environ|example|placeholder|xxxx|redacted|\*\*\*)")


def check_cisco(path, rep: Reporter) -> None:
    for n, line in enumerate(path.read_text(encoding="utf-8", errors="replace").splitlines(), 1):
        if CISCO_SKIP_LINE.match(line):
            continue
        for kw, value in CISCO_SECRET_RE.findall(line):
            v = value.lower()
            # Only SNMP community strings are secrets; BGP communities are routing attributes.
            if kw.lower() == "community" and not re.match(r"^\s*snmp-server community\b", line, re.I):
                continue
            if v in CISCO_SAFE_VALUES or PLACEHOLDER.lower() in v:
                continue
            # 'key' and 'md5' are common words; only flag when line is crypto/auth related
            if kw.lower() in {"key", "md5", "ascii"} and not re.search(
                    r"(isakmp|neighbor|authentication|message-digest|tacacs|radius|keyring|key-string|psk)", line, re.I):
                continue
            rep.error(f"{rel(path)}:{n}: secret value must be {PLACEHOLDER}: '{line.strip()}'")


def run(argv: list[str]) -> int:
    rep = Reporter("secrets")
    count = 0
    for path in iter_files(roots_from_argv(argv)):
        if path.suffix.lower() in {".png", ".jpg", ".jpeg", ".gif", ".ico", ".pdf", ".zip"}:
            continue
        if path.name == "check_secrets.py":
            continue
        count += 1
        try:
            text = path.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            rep.warn(f"{rel(path)}: binary/non-UTF-8 file skipped")
            continue
        for label, pattern in TOKEN_PATTERNS.items():
            if pattern.search(text):
                rep.error(f"{rel(path)}: possible {label}")
        suffix = path.suffix.lower()
        if (suffix in {".cfg", ".ios"} and path.name not in {"ansible.cfg", "setup.cfg", "tox.cfg"}) or (suffix == ".txt" and any(p in path.parts for p in ("configs", "broken", "fixed"))):
            check_cisco(path, rep)
        elif suffix in {".ps1", ".psm1"}:
            for n, line in enumerate(text.splitlines(), 1):
                if PS_PLAINTEXT_RE.search(line) or PS_PLAINTEXT_RE2.search(line):
                    rep.error(f"{rel(path)}:{n}: plaintext SecureString literal; use Get-Credential/Read-Host -AsSecureString")
        elif suffix in {".py", ".yml", ".yaml", ".ini", ".cfg", ".json", ".env", ".toml", ".conf"}:
            for n, line in enumerate(text.splitlines(), 1):
                m = GENERIC_ASSIGN_RE.search(line)
                if m and not GENERIC_SAFE.search(m.group(2)):
                    rep.error(f"{rel(path)}:{n}: literal credential assignment ({m.group(1)})")
        if path.name in {".env", "id_rsa", "id_ed25519"} or suffix in {".pem", ".key", ".pfx", ".p12"}:
            rep.error(f"{rel(path)}: credential/key file must not be committed")
    return rep.finish(count, "files")


if __name__ == "__main__":
    main_guard(run)
