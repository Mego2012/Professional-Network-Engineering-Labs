"""Offline tests for device_health.py."""
from __future__ import annotations

import json
import sys
import types
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(PROJECT))

import device_health as dh  # noqa: E402

SAMPLES = PROJECT / "sample-input"


def test_uptime_parsing():
    raw, hours = dh.parse_uptime_hours("R1 uptime is 1 year, 2 weeks, 3 days, 4 hours, 30 minutes\n")
    assert raw.startswith("1 year") and hours == 8760 + 336 + 72 + 4 + 0.5


def test_cpu_and_memory_parsing():
    assert dh.parse_cpu("CPU utilization for five seconds: 97%/41%; one minute: 92%; five minutes: 88%") == {
        "five_sec": 97, "one_min": 92, "five_min": 88}
    assert dh.parse_cpu("CPU utilization for five seconds: 5%; one minute: 3%; five minutes: 2%")["five_min"] == 2
    mem = dh.parse_memory("Processor Pool Total:  1000 Used:  250 Free:  750")
    assert mem["used_pct"] == 25.0


def test_interface_error_parsing():
    rows = dh.parse_interfaces((SAMPLES / "BR1-R1" / "show_interfaces.txt").read_text())
    assert rows[0] == {"interface": "GigabitEthernet0/0", "status": "up", "protocol": "up",
                       "input_errors": 1532, "crc": 1488, "output_errors": 212}
    assert rows[1]["crc"] == 0


def test_evaluate_ratings():
    healthy = dh.evaluate("HQ-R1", "10.0.99.1", dh.collect_offline(SAMPLES, "HQ-R1"), dh.DEFAULT_THRESHOLDS)
    sick = dh.evaluate("BR1-R1", "10.1.99.1", dh.collect_offline(SAMPLES, "BR1-R1"), dh.DEFAULT_THRESHOLDS)
    assert healthy.status == "OK"
    assert sick.status == "CRIT"
    by_metric = {c.metric: c.status for c in sick.checks}
    assert by_metric["uptime"] == "WARN" and by_metric["cpu_5min"] == "CRIT"


def test_main_offline_renders_escaped_html(tmp_path):
    assert dh.main(["--offline", str(SAMPLES), "-o", str(tmp_path)]) == 1
    html = (tmp_path / "health-report.html").read_text()
    assert "<h1>Device Health Report</h1>" in html and "BR1-R1" in html
    data = json.loads((tmp_path / "health-report.json").read_text())
    assert {d["name"] for d in data["devices"]} == {"HQ-R1", "BR1-R1"}
    res = dh.DeviceHealth("<script>", "x", "CRIT", error="<b>")
    assert "<script>" not in dh.render_html([res], PROJECT / "templates", "now")


def test_live_collection_mocked(monkeypatch):
    class FakeConn:
        def __init__(self, **kw):
            pass

        def __enter__(self):
            return self

        def __exit__(self, *a):
            return False

        def send_command(self, cmd, read_timeout=0):
            return f"output of {cmd}"

    monkeypatch.setitem(sys.modules, "netmiko", types.SimpleNamespace(ConnectHandler=FakeConn))
    out = dh.collect_live({"name": "R", "host": "10.0.99.1"}, "u", "p", 5)
    assert set(out) == set(dh.COMMANDS)
