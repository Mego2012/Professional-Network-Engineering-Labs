"""Offline tests for config_audit.py."""
from __future__ import annotations

import csv
import json
import sys
from pathlib import Path

import pytest

PROJECT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(PROJECT))

import config_audit as ca  # noqa: E402

RULES = ca.load_policy(PROJECT / "policy.yml")


def status(findings, rule_id):
    return next(f.status for f in findings if f.rule_id == rule_id)


def test_policy_loads_and_ids_unique():
    assert len(RULES) >= 10
    assert len({r.id for r in RULES}) == len(RULES)


def test_compliant_reference_passes_everything():
    text = (PROJECT / "sample-configs" / "HQ-R1.cfg").read_text()
    assert all(f.status == "PASS" for f in ca.evaluate("HQ-R1", text, RULES))


def test_noncompliant_branch_router_fails_key_rules():
    text = (PROJECT / "sample-configs" / "BR1-R1.cfg").read_text()
    findings = ca.evaluate("BR1-R1", text, RULES)
    for rule in ("SEC-001", "SEC-002", "SEC-004", "SEC-005", "MGMT-001", "MGMT-003"):
        assert status(findings, rule) == "FAIL", rule


def test_child_rule_flags_only_offending_block():
    cfg = "line vty 0 4\n transport input ssh\nline vty 5 15\n transport input telnet\n"
    rule = next(r for r in RULES if r.id == "MGMT-001")
    [finding] = ca.evaluate("X", cfg, [rule])
    assert finding.status == "FAIL" and "vty 5 15" in finding.detail and "vty 0 4" not in finding.detail


def test_parse_blocks_ignores_bang_lines():
    blocks = ca.parse_blocks("!\ninterface Gi1\n description x\n!\nend\n")
    assert blocks == [("interface Gi1", ["description x"]), ("end", [])]


def test_invalid_policy_rejected(tmp_path):
    bad = tmp_path / "p.yml"
    bad.write_text("rules:\n  - {id: X, description: d, type: required_regex, pattern: '(['}\n")
    with pytest.raises(ca.PolicyError):
        ca.load_policy(bad)


def test_main_writes_reports_and_exit_codes(tmp_path):
    assert ca.main(["-o", str(tmp_path), "-q"]) == 1
    data = json.loads((tmp_path / "compliance-report.json").read_text())
    assert data["summary"]["HQ-R1"]["score"] == 100.0
    rows = list(csv.DictReader((tmp_path / "compliance-report.csv").open()))
    assert any(r["device"] == "BR1-R1" and r["status"] == "FAIL" for r in rows)
    assert "# Configuration Compliance Report" in (tmp_path / "compliance-report.md").read_text()
    # only HQ-R1 -> exit 0; HQ-ASW1 has only medium/low failures -> exit 0 with --fail-on high
    one = tmp_path / "one"
    one.mkdir()
    (one / "HQ-ASW1.cfg").write_text((PROJECT / "sample-configs" / "HQ-ASW1.cfg").read_text())
    assert ca.main(["-c", str(one), "-o", str(tmp_path / "r"), "--fail-on", "high", "-q"]) == 0
    assert ca.main(["-c", str(one), "-o", str(tmp_path / "r"), "-q"]) == 1


def test_missing_config_dir_is_usage_error(tmp_path):
    assert ca.main(["-c", str(tmp_path / "nope"), "-o", str(tmp_path), "-q"]) == 2
