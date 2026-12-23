"""Offline tests for encor-lab-16-02. Run from the lab directory: python3 -m pytest -q tests"""
from __future__ import annotations

import json
from pathlib import Path

import intf_inventory as inv
import json_doctor
import pytest
import vlan_plan_builder as vpb
from jsonschema import Draft202012Validator

SCRIPTS = Path(__file__).resolve().parent.parent / "scripts"


@pytest.mark.parametrize(("mask", "prefix"), [("255.255.255.0", 24), ("255.255.255.252", 30),
                                              ("255.255.255.255", 32), ("255.255.240.0", 20)])
def test_mask_to_prefix(mask, prefix):
    assert inv.mask_to_prefix(mask) == prefix


def test_report_from_fixture_matches_schema():
    report = inv.build_report(inv.load_offline(inv.DEFAULT_FIXTURE), "R1")
    assert report["interface_count"] == 4
    assert report["admin_down"] == ["GigabitEthernet3"]
    assert report["interfaces"][1]["ipv4"] == "10.255.1.1/30"
    schema = json.loads((SCRIPTS / "schemas" / "intf-report.schema.json").read_text(encoding="utf-8"))
    assert not list(Draft202012Validator(schema).iter_errors(report))


def test_classify_and_missing_ipv4():
    assert inv.classify({"name": "Gi9", "enabled": True, "ietf-ip:ipv4": {}}) == "up-no-ip"
    assert inv.first_ipv4({"name": "Gi9"}) == "-"


def test_main_writes_json(tmp_path, capsys):
    out = tmp_path / "report.json"
    assert inv.main(["-o", str(out)]) == 0
    assert json.loads(out.read_text(encoding="utf-8"))["device"] == "R1"
    assert "admin-down: GigabitEthernet3" in capsys.readouterr().out


def test_main_reports_bad_input(tmp_path):
    bad = tmp_path / "bad.json"
    bad.write_text('{"wrong": 1}', encoding="utf-8")
    assert inv.main(["--fixture", str(bad)]) == 2


def test_built_plan_equals_solution():
    plan = vpb.build_plan(SCRIPTS / "fixtures" / "vlan_plan.csv", "HQ")
    solution = json.loads((SCRIPTS / "solutions" / "vlan_plan.json").read_text(encoding="utf-8"))
    assert plan == solution
    assert vpb.schema_errors(plan) == [] and vpb.address_errors(plan) == []
    assert isinstance(plan["vlans"][0]["id"], int) and plan["vlans"][0]["dhcp"] is True


def test_wrong_types_file_is_rejected():
    plan = json.loads((SCRIPTS / "broken" / "06-valid-syntax-wrong-types.json").read_text(encoding="utf-8"))
    errors = vpb.schema_errors(plan) + vpb.address_errors(plan)
    joined = "\n".join(errors)
    for needle in ("vlans/0/id", "vlans/0/dhcp", "'vrf' was unexpected", "not inside 10.0.20.0/24", "overlaps VLAN 10"):
        assert needle in joined


def test_bad_gateway_format_is_rejected():
    plan = {"site": "HQ", "schema_version": 1,
            "vlans": [{"id": 10, "name": "USERS", "subnet": "10.0.10.0/24", "gateway": "10.0.10.300", "dhcp": True}]}
    assert any("gateway" in e for e in vpb.schema_errors(plan))


@pytest.mark.parametrize("name", sorted(p.name for p in (SCRIPTS / "broken").glob("*.json.broken")))
def test_every_broken_file_fails_with_a_location(name):
    message = json_doctor.diagnose(SCRIPTS / "broken" / name)
    assert message is not None and "line " in message and "^" in message


def test_doctor_accepts_valid_file():
    assert json_doctor.diagnose(SCRIPTS / "solutions" / "vlan_plan.json") is None
