"""Offline tests for interface_report.py (parsers, analysis, mocked Netmiko)."""
from __future__ import annotations

import sys
import types
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(PROJECT))

import interface_report as ir  # noqa: E402

SAMPLES = PROJECT / "sample-input"


def test_parse_interfaces_status_columns():
    rows = ir.parse_interfaces_status((SAMPLES / "HQ-ASW1_show_interfaces_status.txt").read_text())
    by_port = {r["port"]: r for r in rows}
    assert len(rows) == 8
    assert by_port["Gi0/2"]["status"] == "err-disabled"
    assert by_port["Gi0/0"]["name"] == "UPLINK to HQ-R1 Gi"
    assert by_port["Gi1/1"]["vlan_id"] == "666"
    assert by_port["Gi1/0"]["name"] == ""


def test_parse_brief_handles_admin_down():
    rows = ir.parse_ip_interface_brief((SAMPLES / "HQ-R1_show_ip_interface_brief.txt").read_text())
    states = {r["interface"]: (r["status"], r["proto"]) for r in rows}
    assert states["GigabitEthernet5"] == ("administratively down", "down")
    assert states["GigabitEthernet4"] == ("up", "down")


def test_analyse_severities():
    status, brief = ir.collect_offline(SAMPLES, "HQ-ASW1")
    sev = {(f.interface, f.severity) for f in ir.analyse("HQ-ASW1", status, brief)}
    assert ("Gi0/2", "CRITICAL") in sev
    assert ("Gi0/3", "WARNING") in sev
    assert not any(i == "Gi1/0" for i, _ in sev)  # undescribed notconnect is not reported


def test_textfsm_key_variants_supported():
    findings = ir.analyse("R", [], [{"interface": "Gi1", "ip_address": "10.0.0.1", "status": "up", "protocol": "down"}])
    assert findings[0].state == "up/down"


def test_main_offline_exit_code(tmp_path):
    assert ir.main(["--offline", str(SAMPLES), "-o", str(tmp_path)]) == 1
    assert "CRITICAL" in (tmp_path / "interface-report.md").read_text()


def test_live_collection_uses_textfsm(monkeypatch):
    calls = []

    class FakeConn:
        def __init__(self, **kw):
            pass

        def __enter__(self):
            return self

        def __exit__(self, *a):
            return False

        def send_command(self, cmd, use_textfsm=False, read_timeout=0):
            calls.append((cmd, use_textfsm))
            if cmd == ir.BRIEF_CMD:
                return [{"interface": "Vlan99", "ip_address": "10.0.99.11", "status": "up", "proto": "up"}]
            return "% template not found, raw text returned"

    monkeypatch.setitem(sys.modules, "netmiko", types.SimpleNamespace(ConnectHandler=FakeConn))
    status, brief = ir.collect_live({"name": "S", "host": "10.0.99.11"}, "u", "p", 5)
    assert all(flag for _, flag in calls)
    assert brief[0]["interface"] == "Vlan99" and status == []
