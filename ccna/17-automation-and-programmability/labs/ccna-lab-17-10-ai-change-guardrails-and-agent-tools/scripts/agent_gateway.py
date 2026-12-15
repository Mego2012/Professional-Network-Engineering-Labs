"""Lab 17-10 - a tool gateway for an AI agent that may READ a router but never change it.

An agent decides on its own which tools to call. The gateway, not the agent's prompt, is what
enforces the limits: an allow-list of read-only commands, explicit denials, a call budget,
output truncation, redaction of secrets in what is returned, and an audit log.
"""
from __future__ import annotations

import json
import re
import time

ALLOW = [
    r"show ip interface brief",
    r"show interfaces( \S+)?( \| include .+)?",
    r"show ip route( \S+)*",
    r"show running-config( \| (include|section) .+)?",
    r"show logging( \| include .+)?",
    r"show snmp (user|group|host|view)",
    r"show ip access-lists( \S+)?",
    r"show version",
]
DENY = [
    (r"\|\s*(redirect|tee|append)\b", "output redirection writes files on the device"),
    (r"^(conf(igure)?|copy|write|reload|erase|delete|clear|debug|undebug|no |test |send )", "not read-only"),
    (r"^show tech", "too large and contains sensitive data"),
]
SECRET_RE = re.compile(r"\b(secret|password|community|auth sha|auth md5|priv aes \d+|priv des)\s+(\d\s+)?\S+", re.I)


class Gateway:
    def __init__(self, run, budget: int = 8, max_lines: int = 40, audit_path: str | None = None):
        self.run, self.budget, self.max_lines, self.audit_path = run, budget, max_lines, audit_path
        self.calls = 0
        self.audit: list[dict] = []

    def check(self, command: str) -> str | None:
        """Return a refusal reason, or None if the command may run."""
        cmd = " ".join(command.split())
        for pattern, reason in DENY:
            if re.search(pattern, cmd, re.I):
                return reason
        if not any(re.fullmatch(p, cmd) for p in ALLOW):
            return "not on the read-only allow-list"
        if self.calls >= self.budget:
            return f"call budget of {self.budget} exhausted"
        return None

    def call(self, device: str, command: str, why: str = "") -> dict:
        reason = self.check(command)
        record = {"time": round(time.time(), 1), "device": device, "command": command, "agent_reason": why}
        if reason:
            record.update(result="DENIED", detail=reason)
            output = f"DENIED: {reason}"
        else:
            self.calls += 1
            lines = self.run(device, " ".join(command.split())).splitlines()
            text = "\n".join(lines[: self.max_lines]) + (f"\n... {len(lines) - self.max_lines} more line(s) truncated"
                                                         if len(lines) > self.max_lines else "")
            output = SECRET_RE.sub(lambda m: m.group(0).split()[0] + " <REDACTED>", text)
            record.update(result="ALLOWED", detail=f"{len(lines)} line(s)")
        self.audit.append(record)
        if self.audit_path:
            with open(self.audit_path, "a", encoding="utf-8") as fh:
                fh.write(json.dumps(record) + "\n")
        return {"command": command, "output": output, **{k: record[k] for k in ("result", "detail")}}
