"""Offline tests for the controller core - run from the lab directory: python3 -m pytest -q tests"""
from __future__ import annotations

from pathlib import Path

import yaml
from ctrl_core import empty_intent, parse_ip_int_brief, plan, validate_ntp, validate_segment

LAB = Path(__file__).resolve().parent.parent
INV = yaml.safe_load((LAB / "scripts" / "inventory.yaml").read_text(encoding="utf-8"))
APP = {"device": "R2", "prefix": "10.0.30.0/24", "loopback": 30}


def intent_with_app() -> dict:
    intent = empty_intent()
    intent["ntp"]["servers"] = ["10.0.99.123"]
    intent["segments"]["APP"] = dict(APP)
    return intent


def test_valid_segment():
    assert validate_segment("APP", APP, empty_intent(), INV) == []


def test_segment_rules():
    intent = intent_with_app()
    errors = "\n".join(validate_segment("db", {"device": "R9", "prefix": "10.0.99.0/24", "loopback": 0}, intent, INV))
    assert "segment name" in errors
    assert "unknown device" in errors
    assert "integer 1-999" in errors
    assert "reserved range 10.0.99.0/24" in errors
    overlap = validate_segment("DB", {"device": "R2", "prefix": "10.0.30.128/25", "loopback": 30}, intent, INV)
    assert any("overlaps segment APP" in e for e in overlap)
    assert any("Loopback30 on R2" in e for e in overlap)
    assert validate_segment("X", {"device": "R1", "prefix": "10.0.40.1/24", "loopback": 40}, intent, INV)


def test_ntp_validation():
    assert validate_ntp({"servers": ["10.0.99.123"]}) == []
    assert validate_ntp({"servers": []})
    assert validate_ntp({"servers": ["ntp.example.com"]})


def test_plan_from_baseline_and_final():
    intent = intent_with_app()
    initial = (LAB / "configs" / "initial" / "R2.cfg").read_text(encoding="utf-8")
    final = (LAB / "configs" / "final" / "R2.cfg").read_text(encoding="utf-8")
    commands = plan("R2", intent, initial)
    assert commands[0] == "ntp server 10.0.99.123"
    assert "interface Loopback30" in commands
    assert " ip ospf network point-to-point" in commands
    assert plan("R2", intent, final) == []
    r1_final = (LAB / "configs" / "final" / "R1.cfg").read_text(encoding="utf-8")
    assert plan("R1", intent, r1_final) == []


def test_plan_removes_what_left_the_intent():
    final = (LAB / "configs" / "final" / "R2.cfg").read_text(encoding="utf-8")
    intent = empty_intent()
    intent["ntp"]["servers"] = ["10.0.99.124"]
    commands = plan("R2", intent, final)
    assert "no ntp server 10.0.99.123" in commands
    assert "no interface Loopback30" in commands
    assert "no interface Loopback20" not in commands   # not managed by the controller


def test_parse_ip_int_brief():
    text = """Interface                  IP-Address      OK? Method Status                Protocol
GigabitEthernet0/0         10.0.99.12      YES NVRAM  up                    up
GigabitEthernet0/2         unassigned      YES NVRAM  administratively down down"""
    rows = parse_ip_int_brief(text)
    assert rows[0] == {"interface": "GigabitEthernet0/0", "ipv4": "10.0.99.12", "status": "up", "protocol": "up"}
    assert rows[1]["ipv4"] is None
    assert rows[1]["status"] == "administratively down"
