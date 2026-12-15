"""Offline tests for Lab 17-10 - run from the lab directory: python3 -m pytest -q tests"""
from __future__ import annotations

from pathlib import Path

import yaml
from agent_gateway import Gateway
from guardrails import (
    change_history,
    check_policy,
    check_syntax,
    config_lines,
    decide,
    features,
    parse_sandbox,
    risk,
    train_risk_model,
)

LAB = Path(__file__).resolve().parent.parent
POLICY = yaml.safe_load((LAB / "policy" / "rules.yaml").read_text(encoding="utf-8"))
AI = (LAB / "proposals" / "chg-1710-ai-proposal.txt").read_text(encoding="utf-8")
FIXED = (LAB / "proposals" / "chg-1710-fixed.txt").read_text(encoding="utf-8")
MODEL = train_risk_model(change_history())


def test_ai_proposal_is_blocked_for_the_right_reasons():
    findings = check_policy(config_lines(AI), POLICY) + check_syntax(config_lines(AI), POLICY)
    reasons = " | ".join(f["reason"] for f in findings)
    for expected in ("Telnet", "read-write community", "protected interface", "removes an access list",
                     "unknown command shape", "without an access list"):
        assert expected in reasons
    assert decide(findings, risk(MODEL, features(AI, POLICY, False))) == "BLOCK"


def test_fixed_proposal_needs_sandbox_then_passes():
    lines = config_lines(FIXED)
    assert check_policy(lines, POLICY) == [] and check_syntax(lines, POLICY) == []
    untested = risk(MODEL, features(FIXED, POLICY, False))
    tested = risk(MODEL, features(FIXED, POLICY, True))
    assert tested < untested
    assert decide([], untested) == "HUMAN-REVIEW" and decide([], tested) == "APPROVE"


def test_sandbox_transcript():
    ok, bad = parse_sandbox((LAB / "sandbox" / "sbx1-session-example.txt").read_text(encoding="utf-8"))
    assert bad == {"snmp-server enable traps all-events"}
    assert "permit 10.0.99.150" in ok and "logging trap informational" in ok


def test_risk_model_learns_protective_factors():
    w = MODEL["weights"]
    assert w["touches_protected"] > 1 and w["sandbox_tested"] < 0 and w["has_rollback"] < 0


def test_gateway_enforces_read_only_budget_and_redaction():
    gw = Gateway(lambda d, c: "snmp-server community CHANGE_ME_LAB_ONLY RO\n" * 3, budget=2, max_lines=2)
    assert gw.call("R1", "configure terminal")["result"] == "DENIED"
    assert gw.call("R1", "show run | redirect flash:x")["result"] == "DENIED"
    assert gw.call("R1", "show tech-support")["result"] == "DENIED"
    res = gw.call("R1", "show running-config | include snmp")
    assert res["result"] == "ALLOWED" and "CHANGE_ME_LAB_ONLY" not in res["output"] and "truncated" in res["output"]
    gw.call("R1", "show version")
    assert gw.call("R1", "show version")["detail"].startswith("call budget")
    assert len(gw.audit) == 6
