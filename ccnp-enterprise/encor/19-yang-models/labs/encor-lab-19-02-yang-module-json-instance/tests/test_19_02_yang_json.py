"""Offline tests for encor-lab-19-02. Run from the lab directory: python3 -m pytest -q tests"""
from __future__ import annotations

import json
import shutil
import subprocess
from pathlib import Path

import pytest
import render_ios
import yang_json_check as yc

LAB = Path(__file__).resolve().parent.parent
MODEL = LAB / "models" / "campus-vlans.yang"


@pytest.fixture(scope="module")
def schema():
    s = yc.Schema([MODEL])
    assert s.errors == []
    return s


def load(rel: str):
    return json.loads((LAB / rel).read_text(encoding="utf-8"))


def test_reference_instance_is_valid(schema):
    assert yc.validate(schema, load("instances/hq-campus.json")) == []


@pytest.mark.parametrize(("name", "needles"), [
    ("01-unqualified-top-level.json", ["module-qualified"]),
    ("02-json-types.json", ["uint16 must be a JSON number", "boolean must be JSON true/false", "leaf-list must be a JSON array"]),
    ("03-ranges-patterns-enums.json", ["enum not defined", "range error", "pattern mismatch", "ietf-inet-types"]),
    ("04-keys-and-mandatory.json", ["site: mandatory leaf missing", "duplicate list key", "key(s) ['id'] missing",
                                    "name: mandatory leaf missing"]),
    ("05-unknown-members.json", ["did you mean 'stp'", "vlan-name: unknown member", "ip-address: unknown member"]),
])
def test_broken_instances(schema, name, needles):
    errors = "\n".join(yc.validate(schema, load(f"instances/broken/{name}")))
    for needle in needles:
        assert needle in errors


def test_cli_exit_codes(tmp_path):
    assert yc.main(["-m", str(MODEL), str(LAB / "instances" / "hq-campus.json")]) == 0
    assert yc.main(["-m", str(MODEL), str(LAB / "instances" / "broken" / "02-json-types.json")]) == 1
    bad = tmp_path / "x.json"
    bad.write_text("{'campus': 1}", encoding="utf-8")
    assert yc.main(["-m", str(MODEL), str(bad)]) == 1


def test_render_ios(capsys):
    assert render_ios.main([str(LAB / "instances" / "hq-campus.json")]) == 0
    out = capsys.readouterr().out
    assert "spanning-tree vlan 10,20,99,666 priority 24576" in out
    assert "vlan 666\n name BLACKHOLE\n state suspend" in out
    assert " ip address 10.0.10.1 255.255.255.0" in out
    assert render_ios.main([str(LAB / "instances" / "broken" / "03-ranges-patterns-enums.json")]) == 1


@pytest.mark.skipif(shutil.which("pyang") is None, reason="pyang CLI not installed")
def test_module_passes_pyang_lint():
    result = subprocess.run(["pyang", "--lint", str(MODEL)], capture_output=True, text=True, check=False)
    assert result.returncode == 0, result.stderr
