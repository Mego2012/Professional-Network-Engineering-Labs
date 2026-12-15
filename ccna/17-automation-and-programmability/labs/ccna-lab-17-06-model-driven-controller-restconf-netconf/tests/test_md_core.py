"""Offline tests for md_core.py - run from the lab directory: python3 -m pytest -q tests"""
from __future__ import annotations

from pathlib import Path

import yaml
from md_core import (
    desired_model,
    diff,
    netconf_config,
    normalise_netconf,
    normalise_restconf,
    restconf_body,
    validate_service,
)

INV = yaml.safe_load((Path(__file__).resolve().parent.parent / "scripts" / "inventory.yaml").read_text(encoding="utf-8"))
WEB = {"device": "R2", "loopback": 230, "address": "10.2.30.1"}


def test_validation_rules():
    assert validate_service("WEB", WEB, {}, INV) == []
    services = {"WEB": WEB}
    assert any("Loopback230 on R2" in e for e in validate_service("API", {**WEB, "address": "10.2.30.2"}, services, INV))
    assert any("service pool" in e for e in validate_service("MAIL", {"device": "R1", "loopback": 211,
                                                                     "address": "10.2.40.25"}, services, INV))
    assert any("200-299" in e for e in validate_service("LOG", {**WEB, "loopback": 150}, services, INV))
    assert any("already used by service WEB" in e for e in validate_service("WEB2", {**WEB, "loopback": 231}, services, INV))
    assert validate_service("CACHE", {"device": "R3", "loopback": 220, "address": "10.3.20.1"}, services, INV)
    assert validate_service("Backup", {**WEB, "loopback": 240}, services, INV)


def test_both_encodings_normalise_to_the_same_model():
    want = desired_model("R2", {"WEB": WEB})
    rc = {"ietf-interfaces:interfaces": {"interface": [
        restconf_body("Loopback230", want["Loopback230"])["ietf-interfaces:interface"],
        {"name": "GigabitEthernet1", "description": "MGMT"}]}}
    ops = diff(want, {})
    xml = netconf_config(ops).replace("<config ", "<data ").replace("</config>", "</data>")
    assert normalise_restconf(rc) == want
    assert normalise_netconf(xml) == want


def test_diff_create_update_delete_noop():
    want = desired_model("R2", {"WEB": WEB})
    assert [o["op"] for o in diff(want, {})] == ["create"]
    assert diff(want, want) == []
    drifted = {"Loopback230": {**want["Loopback230"], "ipv4": "10.2.30.9/32"}}
    assert diff(want, drifted)[0]["op"] == "update"
    assert diff({}, want) == [{"op": "delete", "interface": "Loopback230"}]


def test_netconf_delete_uses_operation_attribute():
    xml = netconf_config([{"op": "delete", "interface": "Loopback230"}])
    assert 'nc:operation="delete"' in xml and "<name>Loopback230</name>" in xml
