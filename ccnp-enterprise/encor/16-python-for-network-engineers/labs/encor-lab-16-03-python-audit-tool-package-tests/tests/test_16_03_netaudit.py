"""Offline tests for the netaudit package (encor-lab-16-03). Run: python3 -m pytest -q tests"""
from __future__ import annotations

import json
from datetime import datetime, timezone
from pathlib import Path

import pytest
from netaudit import cli, collect, report, rules
from netaudit.model import Finding, Severity
from netaudit.parser import ParseError, iter_blocks, parse_config

SCRIPTS = Path(__file__).resolve().parent.parent / "scripts"
RUNNING = SCRIPTS / "fixtures" / "running"
POLICY = json.loads((SCRIPTS / "policy" / "baseline-policy.json").read_text(encoding="utf-8"))


def cfg(name: str):
    return parse_config((RUNNING / f"{name}.txt").read_text(encoding="utf-8"))


def ids(findings):
    return sorted(f.rule_id for f in findings)


def test_parser_blocks_and_globals():
    r1 = cfg("R1")
    assert r1.hostname == "R1"
    assert "no ip http server" in r1.global_lines
    assert [b.header for b in r1.blocks_starting("line vty")] == ["line vty 0 4", "line vty 5 15"]
    assert r1.blocks_starting("interface GigabitEthernet2")[0].children[0] == "description P2P to R2"


def test_iter_blocks_is_lazy():
    gen = iter_blocks("hostname X\ninterface Gi1\n ip address 10.0.0.1 255.255.255.0\n")
    assert next(gen).header == "hostname X"
    assert next(gen).children == ["ip address 10.0.0.1 255.255.255.0"]


def test_parse_error_without_hostname():
    with pytest.raises(ParseError):
        parse_config("interface Gi1\n shutdown\n")


@pytest.mark.parametrize(("device", "expected"), [
    ("R1", []),
    ("R2", ["AUD-001", "AUD-002", "AUD-003", "AUD-004", "AUD-005"]),
    ("SW1", ["POL-001", "POL-002", "POL-003", "POL-004"]),
])
def test_rules_per_device(device, expected):
    assert ids(rules.run_rules(cfg(device), POLICY)) == expected


def test_policy_closures_bind_their_own_pattern():
    generated = list(rules.policy_rules(POLICY))
    sw1 = cfg("SW1")
    messages = [next(iter(func(sw1)), "") for _, _, _, func in generated]
    assert len({m for m in messages if m}) == len(messages)  # every rule reports its own pattern


def test_duplicate_rule_id_rejected():
    with pytest.raises(ValueError):
        rules.rule("AUD-001", Severity.LOW, "duplicate")(lambda c: [])


def test_severity_ordering():
    assert Severity.HIGH > Severity.MEDIUM > Severity.LOW
    assert Finding("R9", "AUD-001", Severity.HIGH, "x").to_dict()["severity"] == "HIGH"


def test_report_valid_against_schema():
    findings = rules.run_rules(cfg("R2"), POLICY)
    doc = report.build_report(["R1", "R2"], findings, datetime(2026, 1, 1, tzinfo=timezone.utc))
    assert report.validate(doc, "report.schema.json") == []
    assert doc["summary"]["compliant"] == ["R1"]
    assert doc["summary"]["findings"] == {"HIGH": 2, "MEDIUM": 2, "LOW": 1}
    assert json.loads(report.dumps(doc)) == doc


def test_policy_file_valid_and_bad_policy_rejected():
    assert report.validate(POLICY, "policy.schema.json") == []
    bad = {"policy": "x", "rules": [{"id": "P-1", "title": "short", "severity": "CRITICAL",
                                     "mode": "required", "pattern": "a"}]}
    assert len(report.validate(bad, "policy.schema.json")) >= 3


@pytest.mark.parametrize(("args", "code"), [
    ([], 1),
    (["--fail-on", "HIGH", "--configs", str(RUNNING)], 1),
    (["--configs", "/nonexistent-dir"], 2),
])
def test_cli_exit_codes(args, code, capsys):
    assert cli.main(args) == code


def test_cli_compliant_only(tmp_path):
    (tmp_path / "R1.txt").write_text((RUNNING / "R1.txt").read_text(encoding="utf-8"), encoding="utf-8")
    out = tmp_path / "report.json"
    assert cli.main(["--configs", str(tmp_path), "--fail-on", "LOW", "-o", str(out)]) == 0
    assert json.loads(out.read_text(encoding="utf-8"))["summary"]["compliant"] == ["R1"]


def test_cli_invalid_policy(tmp_path):
    bad = tmp_path / "policy.json"
    bad.write_text('{"policy": "x", "rules": []}', encoding="utf-8")
    assert cli.main(["--policy", str(bad)]) == 2


def test_live_collection_reports_failures(monkeypatch, caplog):
    monkeypatch.setenv("LAB_SSH_USER", "netadmin")
    monkeypatch.setenv("LAB_SSH_PASSWORD", "from-test-env")

    def fake_fetch(host, user, password):
        if host == "10.0.99.13":
            raise TimeoutError("TCP 22 timed out")
        return f"hostname {host}\n"

    monkeypatch.setattr(collect, "_fetch_one", fake_fetch)
    result = collect.from_devices(["10.0.99.11", "10.0.99.12", "10.0.99.13"])
    assert sorted(result) == ["10.0.99.11", "10.0.99.12"]
    assert "10.0.99.13: collection failed" in caplog.text
