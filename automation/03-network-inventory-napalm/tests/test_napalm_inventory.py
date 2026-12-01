"""Offline tests for napalm_inventory.py; NAPALM itself is mocked."""
from __future__ import annotations

import json
import sys
import types
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(PROJECT))

import napalm_inventory as ni  # noqa: E402

RECORDED = PROJECT / "sample-input" / "napalm-getters.json"


def test_flatten_counts_interfaces():
    data = json.loads(RECORDED.read_text())
    dev, rows = ni.flatten("HQ-ASW1", data["HQ-ASW1"])
    assert dev["interface_count"] == 4 and dev["interfaces_up"] == 3
    assert dev["uptime_days"] == 40.0
    assert {r["interface"] for r in rows} >= {"GigabitEthernet0/2", "Vlan99"}


def test_offline_run_reports_missing_device(tmp_path):
    rc = ni.main(["--offline", str(RECORDED), "-o", str(tmp_path)])
    assert rc == 1
    out = json.loads((tmp_path / "inventory.json").read_text())
    assert [d["name"] for d in out["devices"]] == ["HQ-R1", "HQ-ASW1"]
    assert "BR1-R1" in out["errors"]
    assert (tmp_path / "devices.csv").read_text().startswith("name,hostname")


def test_live_getter_uses_napalm_driver(monkeypatch):
    seen = {}

    class FakeDriver:
        def __init__(self, **kwargs):
            seen.update(kwargs)

        def __enter__(self):
            return self

        def __exit__(self, *exc):
            return False

        def get_facts(self):
            return {"hostname": "R9", "uptime": 86400}

        def get_interfaces(self):
            return {}

    fake = types.SimpleNamespace(get_network_driver=lambda name: FakeDriver)
    monkeypatch.setitem(sys.modules, "napalm", fake)
    result = ni.napalm_getter({"name": "R9", "host": "10.0.99.9", "driver": "ios", "port": 2222},
                              {"username": "lab", "password": "example-only", "secret": ""}, 7)
    assert result["facts"]["hostname"] == "R9"
    assert seen["timeout"] == 7 and seen["optional_args"]["port"] == 2222


def test_inventory_rejects_passwords(tmp_path):
    inv = tmp_path / "i.yml"
    inv.write_text("devices:\n  - {name: R1, host: 10.0.0.1, password: x}\n")
    try:
        ni.load_inventory(inv)
    except ValueError:
        return
    raise AssertionError("expected ValueError")
