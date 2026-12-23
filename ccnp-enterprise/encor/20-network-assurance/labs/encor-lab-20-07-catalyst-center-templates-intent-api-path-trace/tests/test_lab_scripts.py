"""Offline tests for the lab scripts: python3 -m pytest tests/ (from the lab directory)."""
from __future__ import annotations

import sys
from pathlib import Path

LAB = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(LAB / "scripts"))

import cc_api  # noqa: E402
import render_template  # noqa: E402


def test_path_trace_finds_blocking_acl(capsys):
    rc = cc_api.main(["--offline", str(LAB / "fixtures"), "path-trace", "--src", "10.0.10.10",
                      "--dst", "10.0.100.10", "--dport", "443", "--interval", "0"])
    out = capsys.readouterr().out
    assert rc == 2
    assert "BLOCKED at HQ-R2 GigabitEthernet0/1 outbound, ACL DC-PROTECT" in out


def test_issues_sorted_by_priority(capsys):
    assert cc_api.main(["--offline", str(LAB / "fixtures"), "issues"]) == 0
    rows = [ln for ln in capsys.readouterr().out.splitlines()[1:] if ln.strip()]
    assert rows[0].startswith("P1")


def test_template_renders_clean():
    import yaml

    variables = yaml.safe_load((LAB / "templates" / "vars-br1.yaml").read_text(encoding="utf-8"))
    text = render_template.render(LAB / "templates" / "branch-day-n.j2", variables)
    assert "ntp server 10.0.99.50" in text
    assert render_template.lint(text) == []


def test_lint_catches_telnet():
    assert any("forbidden" in p for p in render_template.lint("line vty 0 4\n transport input telnet\n"))
