"""Offline tests for ping_monitor.py — subprocess is mocked, no packets are sent."""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path

import pytest

PROJECT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(PROJECT))

import ping_monitor as pm  # noqa: E402

LINUX_OUT = """PING 10.0.99.1 (10.0.99.1) 56(84) bytes of data.
--- 10.0.99.1 ping statistics ---
4 packets transmitted, 3 received, 25% packet loss, time 3004ms
rtt min/avg/max/mdev = 1.105/1.482/2.010/0.373 ms
"""
MAC_OUT = """--- 10.0.99.1 ping statistics ---
4 packets transmitted, 4 packets received, 0.0% packet loss
round-trip min/avg/max/stddev = 0.912/1.204/1.620/0.260 ms
"""
WIN_OUT = """Ping statistics for 10.0.99.1:
    Packets: Sent = 4, Received = 4, Lost = 0 (0% loss),
Approximate round trip times in milli-seconds:
    Minimum = 1ms, Maximum = 3ms, Average = 2ms
"""
DOWN_OUT = "4 packets transmitted, 0 received, 100% packet loss, time 3060ms\n"


@pytest.mark.parametrize("text,expected", [
    (LINUX_OUT, (25.0, 1.105, 1.482, 2.010)),
    (MAC_OUT, (0.0, 0.912, 1.204, 1.620)),
    (WIN_OUT, (0.0, 1.0, 2.0, 3.0)),
    (DOWN_OUT, (100.0, None, None, None)),
    ("", (100.0, None, None, None)),
])
def test_parse_output(text, expected):
    assert pm.parse_output(text) == expected


@pytest.mark.parametrize("addr,ok", [
    ("10.0.99.1", True), ("2001:db8::1", True), ("syslog.lab.example.com", True),
    ("-f", False), ("10.0.0.1; reboot", False), ("$(id)", False), ("", False),
])
def test_target_validation(addr, ok):
    assert pm.valid_target(addr) is ok


def test_build_command_is_list_per_os():
    linux = pm.build_command("10.0.99.1", 3, 2, "Linux")
    assert linux[1:] == ["-c", "3", "-W", "2", "10.0.99.1"]
    win = pm.build_command("10.0.99.1", 3, 2, "Windows")
    assert win[1:] == ["-n", "3", "-w", "2000", "10.0.99.1"]
    assert pm.build_command("2001:db8::1", 1, 1, "Linux")[-2:] == ["-6", "2001:db8::1"]


def test_ping_uses_subprocess_without_shell(monkeypatch):
    seen = {}

    def fake_run(cmd, **kw):
        seen["cmd"], seen["kw"] = cmd, kw
        return subprocess.CompletedProcess(cmd, 0, LINUX_OUT, "")

    monkeypatch.setattr(pm.subprocess, "run", fake_run)
    r = pm.ping(pm.Target("R1", "10.0.99.1"), 4, 2)
    assert isinstance(seen["cmd"], list) and "shell" not in seen["kw"]
    assert r.loss_pct == 25.0 and r.rtt_avg_ms == 1.482


def test_classify_thresholds():
    r = pm.PingResult("t", "n", "a", 4, 0.0, 1.0, 150.0, 200.0)
    assert pm.classify(r, 20, 100) == "SLOW"
    r.loss_pct = 25.0
    assert pm.classify(r, 20, 100) == "LOSS"
    r.loss_pct = 100.0
    assert pm.classify(r, 20, 100) == "DOWN"


def test_bad_targets_file_rejected(tmp_path):
    f = tmp_path / "t.csv"
    f.write_text("name,address,group\nevil,-f,\n")
    assert pm.main(["-T", str(f), "--simulate", "-l", str(tmp_path / "l.csv")]) == 2


def test_simulate_run_writes_csv_and_alerts(tmp_path):
    log = tmp_path / "log.csv"
    assert pm.main(["--simulate", "-r", "1", "-l", str(log)]) == 1
    lines = log.read_text().splitlines()
    assert lines[0].startswith("timestamp,name") and len(lines) == 6
    assert any(",DOWN" in ln for ln in lines)
