"""Offline tests for backup_configs.py (no device, no Netmiko required)."""
from __future__ import annotations

import shutil
import sys
import types
from pathlib import Path

import pytest

PROJECT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(PROJECT))

import backup_configs as bc  # noqa: E402


def test_load_inventory_applies_defaults():
    devices = bc.load_inventory(PROJECT / "inventory.yml")
    names = {d.name: d for d in devices}
    assert set(names) == {"HQ-R1", "HQ-ASW1"}
    assert names["HQ-ASW1"].device_type == "cisco_ios"
    assert names["HQ-R1"].device_type == "cisco_xe"
    assert names["HQ-R1"].port == 22


def test_inventory_with_secret_is_rejected(tmp_path):
    inv = tmp_path / "inv.yml"
    inv.write_text("devices:\n  - name: R1\n    host: 10.0.0.1\n    secret: x\n")
    with pytest.raises(bc.InventoryError):
        bc.load_inventory(inv)


def test_clean_config_strips_volatile_lines():
    raw = "Building configuration...\n\nCurrent configuration : 99 bytes\n!\n! Last configuration change at x\nhostname R1\nend\n"
    assert bc.clean_config(raw) == "!\nhostname R1\nend\n"


def test_filter_by_group():
    devices = bc.load_inventory(PROJECT / "inventory.yml")
    assert [d.name for d in bc.filter_devices(devices, "switches", None)] == ["HQ-ASW1"]


def test_offline_run_writes_timestamped_and_latest(tmp_path):
    rc = bc.main(["--offline", str(PROJECT / "sample-input" / "running-configs"), "-o", str(tmp_path)])
    assert rc == 0
    assert (tmp_path / "latest" / "HQ-R1.cfg").read_text().startswith("!")
    runs = [p for p in tmp_path.iterdir() if p.name != "latest"]
    assert len(runs) == 1 and (runs[0] / "HQ-ASW1.cfg").is_file()


def test_missing_offline_config_gives_exit_1(tmp_path):
    src = tmp_path / "src"
    src.mkdir()
    shutil.copy(PROJECT / "sample-input" / "running-configs" / "HQ-R1.cfg", src)
    assert bc.main(["--offline", str(src), "-o", str(tmp_path / "out")]) == 1


def test_netmiko_fetch_is_mocked(monkeypatch):
    calls = {}

    class FakeConn:
        def __init__(self, **kwargs):
            calls.update(kwargs)

        def __enter__(self):
            return self

        def __exit__(self, *exc):
            return False

        def check_enable_mode(self):
            return True

        def send_command(self, command, read_timeout=0):
            calls["command"] = command
            return "hostname R1\nend\n"

    monkeypatch.setitem(sys.modules, "netmiko", types.SimpleNamespace(ConnectHandler=FakeConn))
    dev = bc.Device(name="R1", host="10.0.99.1", device_type="cisco_xe")
    out = bc.fetch_via_netmiko(dev, bc.Credentials("lab", "example-only"), timeout=5)
    assert out.startswith("hostname R1")
    assert calls["command"] == "show running-config"
    assert calls["conn_timeout"] == 5


@pytest.mark.skipif(shutil.which("git") is None, reason="git not installed")
def test_git_commit_only_when_changed(tmp_path):
    (tmp_path / "latest").mkdir()
    (tmp_path / "latest" / "R1.cfg").write_text("hostname R1\nend\n")
    assert bc.git_commit(tmp_path, "first") is True
    assert bc.git_commit(tmp_path, "second") is False


def test_dry_run_does_not_connect(capsys):
    assert bc.main(["--dry-run", "-g", "routers"]) == 0
    assert "HQ-R1" in capsys.readouterr().out
