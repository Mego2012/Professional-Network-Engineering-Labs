"""Offline tests for mdprov.py: python3 -m pytest tests/ (from the lab directory)."""
from __future__ import annotations

import sys
import xml.dom.minidom
from pathlib import Path

import pytest

LAB = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(LAB / "scripts"))

import mdprov  # noqa: E402

INTENT = mdprov.load_intent(LAB / "scripts" / "intent.yaml")


def test_restconf_loopback_is_put_to_list_entry():
    method, path, body = mdprov.rc_loopback(INTENT["devices"]["R1"]["loopbacks"][0])
    assert method == "PUT"
    assert path == "ietf-interfaces:interfaces/interface=Loopback10"
    assert body["ietf-interfaces:interface"]["ietf-ip:ipv4"]["address"][0]["ip"] == "10.10.10.1"


def test_route_delete_url_uses_both_keys():
    _, path, _ = mdprov.rc_route_delete("10.9.9.0", "255.255.255.0")
    assert path.endswith("ip-route-interface-forwarding-list=10.9.9.0,255.255.255.0")


def test_netconf_config_is_well_formed_and_marks_operations():
    text = mdprov.nc_config(INTENT["devices"]["R2"], delete=[("10.9.9.0", "255.255.255.0")])
    xml.dom.minidom.parseString(text)  # trusted, locally generated XML  # noqa: S318
    assert 'nc:operation="replace"' in text and 'nc:operation="delete"' in text


def test_drift_reports_missing_and_extra():
    dev = INTENT["devices"]["R1"]
    problems = mdprov.drift(dev, {"Loopback10": "10.10.10.1"},
                            {("10.20.20.1", "255.255.255.255"): "10.255.12.2", ("10.9.9.0", "255.255.255.0"): "10.255.12.2"})
    assert problems == ["extra route 10.9.9.0/255.255.255.0 via 10.255.12.2 (not in intent)"]
    assert len(mdprov.drift(dev, {}, {})) == 2


def test_intent_rejects_host_bits(tmp_path):
    bad = tmp_path / "bad.yaml"
    bad.write_text("devices:\n  R1: {host: 10.0.99.11, api: restconf, static_routes: "
                   "[{prefix: 10.9.9.1, mask: 255.255.255.0, next_hop: 10.255.12.2}]}\n", encoding="utf-8")
    with pytest.raises(ValueError):
        mdprov.load_intent(bad)
