"""Offline tests for scripts/opsstd.py - run from the lab directory with: python3 -m pytest -q tests"""
from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "scripts"))

from opsstd import compliance, load_standard, read_timings, render_lines, summarise, validate_standard  # noqa: E402

DOC = load_standard(HERE.parent / "standard" / "ops-standard.yaml")
FINAL = (HERE.parent / "configs" / "final" / "R1.cfg").read_text(encoding="utf-8")
INITIAL = (HERE.parent / "configs" / "initial" / "R1.cfg").read_text(encoding="utf-8")


def test_standard_is_valid():
    assert validate_standard(DOC) == []


def test_invalid_standard_is_reported():
    bad = {"standard": {"ntp_servers": ["10.0.99.300"], "logging_trap": "informational"}, "devices": {"R9": {}}}
    text = "\n".join(validate_standard(bad))
    assert "not an IPv4 address" in text
    assert "IOS default" in text
    assert "'host' is missing" in text


def test_render_uses_per_device_values():
    lines = render_lines(DOC, "R2")
    assert "snmp-server location HQ rack 2" in lines
    assert "ntp server 10.0.99.123" in lines
    assert "no ip domain lookup" in lines


def test_final_config_is_compliant_and_initial_is_not():
    assert compliance(DOC, "R1", FINAL)["compliant"]
    result = compliance(DOC, "R1", INITIAL)
    assert result["deviations"] == len(render_lines(DOC, "R1"))


def test_typo_is_both_missing_and_unexpected():
    typo = FINAL.replace("ntp server 10.0.99.123", "ntp server 10.0.99.132")
    result = compliance(DOC, "R1", typo)
    assert result["missing"] == ["ntp server 10.0.99.123"]
    assert result["unexpected"] == ["ntp server 10.0.99.132"]


def test_summary_projection():
    timings = read_timings(HERE.parent / "results" / "timings-example.csv")
    rows = {r["method"]: r for r in summarise(timings, {"manual": {"R3": 1}}, fleet=500, workers=10)}
    assert rows["manual"]["error_rate"] == 0.33
    assert rows["netmiko"]["error_rate"] == 0.0
    assert rows["manual"]["projected_hours"] > rows["netmiko"]["projected_hours"] * 100
