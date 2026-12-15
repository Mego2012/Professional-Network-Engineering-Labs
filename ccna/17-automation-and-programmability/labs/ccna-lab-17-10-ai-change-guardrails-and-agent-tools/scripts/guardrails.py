"""Lab 17-10 - guard-rails between a generative-AI proposal and a production router.

Layers, cheapest first:
  1. policy      deny (BLOCK) and warn (HUMAN-REVIEW) patterns, protected interfaces
  2. syntax      every line must match a command shape verified on IOS, or be proven in the sandbox
  3. sandbox     lines the sandbox router rejected ('% Invalid input') are BLOCK
  4. risk        a predictive model trained on past changes estimates the failure probability
  5. decision    BLOCK / HUMAN-REVIEW / APPROVE, written to a review record that a person signs
"""
from __future__ import annotations

import math
import random
import re

FEATURES = ["lines", "touches_protected", "touches_vty", "touches_routing", "touches_acl", "ai_generated",
            "sandbox_tested", "has_rollback"]


def config_lines(text: str) -> list[str]:
    return [ln.rstrip() for ln in text.splitlines() if ln.strip() and not ln.lstrip().startswith("!")]


def metadata(text: str) -> dict:
    return {"ai_generated": "ai_generated: yes" in text, "has_rollback": bool(re.search(r"^! rollback:", text, re.M))}


def check_policy(lines: list[str], policy: dict) -> list[dict]:
    findings = []
    parent = ""
    for n, line in enumerate(lines, 1):
        if not line.startswith(" "):
            parent = line
        if line.startswith("interface ") and line.split()[1] in policy["protected_interfaces"]:
            findings.append({"line": n, "severity": "BLOCK", "text": line, "reason": "touches a protected interface"})
        for rule in policy["deny"]:
            if re.search(rule["pattern"], line):
                findings.append({"line": n, "severity": "BLOCK", "text": line, "reason": rule["reason"]})
                break
        for rule in policy["warn"]:
            if re.search(rule["pattern"], line):
                findings.append({"line": n, "severity": "WARN", "text": line, "reason": rule["reason"]})
        if line.startswith(" ") and not parent:
            findings.append({"line": n, "severity": "BLOCK", "text": line, "reason": "sub-command without a parent"})
    return findings


def check_syntax(lines: list[str], policy: dict, sandbox_ok: set[str] | None = None) -> list[dict]:
    """Lines that match no verified command shape. sandbox_ok holds lines the sandbox accepted."""
    sandbox_ok = sandbox_ok or set()
    patterns = [re.compile(p) for p in policy["known_commands"]]
    return [{"line": n, "severity": "UNVERIFIED", "text": ln, "reason": "unknown command shape - prove it in the sandbox"}
            for n, ln in enumerate(lines, 1) if ln.strip() not in sandbox_ok and not any(p.match(ln) for p in patterns)]


def parse_sandbox(output: str) -> tuple[set[str], set[str]]:
    """Split a pasted IOS session into accepted and rejected configuration lines.

    Expects the console transcript: each 'SBX1(config...)#<command>' prompt line, followed by
    '% Invalid input detected', '% Incomplete command' or '% Ambiguous command' when IOS rejected it.
    Commands are returned without leading spaces, because IOS echoes sub-commands without indentation.
    """
    accepted, rejected = set(), set()
    last = None
    for raw in output.splitlines():
        m = re.match(r"^\S+\(config[^)]*\)#\s?(.*)$", raw)
        if m:
            if last is not None:
                accepted.add(last)
            cmd = m.group(1).rstrip()
            last = cmd if cmd and cmd not in ("end", "exit") else None
        elif raw.startswith("% ") and last is not None:
            rejected.add(last)
            last = None
    if last is not None:
        accepted.add(last)
    return accepted - rejected, rejected


def features(text: str, policy: dict, sandbox_tested: bool) -> dict:
    lines = config_lines(text)
    meta = metadata(text)
    joined = "\n".join(lines)
    return {
        "lines": len(lines),
        "touches_protected": int(any(re.search(rf"^interface {re.escape(i)}$", joined, re.M)
                                     for i in policy["protected_interfaces"])),
        "touches_vty": int("line vty" in joined),
        "touches_routing": int(bool(re.search(r"^router |^ip route ", joined, re.M))),
        "touches_acl": int(bool(re.search(r"access-list|access-group|access-class", joined))),
        "ai_generated": int(meta["ai_generated"]),
        "sandbox_tested": int(sandbox_tested),
        "has_rollback": int(meta["has_rollback"]),
    }


# ---------- predictive risk model (trained on synthetic change history) ----------

def change_history(n: int = 400, seed: int = 1710) -> list[dict]:
    """Synthetic record of past changes and whether they caused an incident."""
    rng = random.Random(seed)  # noqa: S311 - reproducible synthetic data, not cryptography
    rows = []
    for _ in range(n):
        f = {"lines": rng.randint(1, 40), "touches_protected": int(rng.random() < 0.1),
             "touches_vty": int(rng.random() < 0.2), "touches_routing": int(rng.random() < 0.3),
             "touches_acl": int(rng.random() < 0.35), "ai_generated": int(rng.random() < 0.3),
             "sandbox_tested": int(rng.random() < 0.6), "has_rollback": int(rng.random() < 0.7)}
        z = (-3.2 + 0.04 * f["lines"] + 2.2 * f["touches_protected"] + 0.9 * f["touches_vty"] + 0.8 * f["touches_routing"]
             + 0.6 * f["touches_acl"] + 0.5 * f["ai_generated"] - 1.3 * f["sandbox_tested"] - 0.9 * f["has_rollback"])
        f["failed"] = int(rng.random() < 1 / (1 + math.exp(-z)))
        rows.append(f)
    return rows


def train_risk_model(rows: list[dict], epochs: int = 600, lr: float = 0.5) -> dict:
    scale = {f: max(r[f] for r in rows) or 1 for f in FEATURES}
    w, b = dict.fromkeys(FEATURES, 0.0), 0.0
    for _ in range(epochs):
        gw, gb = dict.fromkeys(FEATURES, 0.0), 0.0
        for r in rows:
            p = 1 / (1 + math.exp(-(b + sum(w[f] * r[f] / scale[f] for f in FEATURES))))
            err = p - r["failed"]
            for f in FEATURES:
                gw[f] += err * r[f] / scale[f]
            gb += err
        w = {f: w[f] - lr * gw[f] / len(rows) for f in FEATURES}
        b -= lr * gb / len(rows)
    return {"weights": w, "bias": b, "scale": scale}


def risk(model: dict, feats: dict) -> float:
    z = model["bias"] + sum(model["weights"][f] * feats[f] / model["scale"][f] for f in FEATURES)
    return 1 / (1 + math.exp(-z))


def decide(findings: list[dict], probability: float, review_threshold: float = 0.03) -> str:
    severities = {f["severity"] for f in findings}
    if "BLOCK" in severities or "UNVERIFIED" in severities:
        return "BLOCK"
    if "WARN" in severities or probability >= review_threshold:
        return "HUMAN-REVIEW"
    return "APPROVE"
