"""Offline tests for encor-lab-19-03 (augment, deviation, feature, must, revision compatibility)."""
from __future__ import annotations

import json
import shutil
import subprocess
from pathlib import Path

import capabilities_report as caps
import pytest
import yang_instance_check as yc

LAB = Path(__file__).resolve().parent.parent
MODELS = LAB / "models"
BASE, QOS = MODELS / "campus-vlans.yang", MODELS / "campus-vlans-qos.yang"
DEV = MODELS / "campus-vlans-legacy-sw-deviations.yang"


def load(name: str):
    return json.loads((LAB / "instances" / name).read_text(encoding="utf-8"))


def test_base_plus_augment_accepts_reference():
    schema = yc.Schema([BASE, QOS])
    assert schema.errors == []
    assert yc.validate(schema, load("hq-qos.json")) == []


def test_augment_members_must_be_qualified_and_must_is_evaluated():
    errors = "\n".join(yc.validate(yc.Schema([BASE, QOS]), load("qos-problems.json")))
    assert "did you mean 'campus-vlans-qos:qos'" in errors
    assert "A policy needs a trusted marking" in errors      # must with default trust=untrusted
    assert 'value "printers": pattern mismatch' in errors


def test_without_augment_module_qos_is_unknown():
    errors = yc.validate(yc.Schema([BASE]), load("hq-qos.json"))
    assert any("campus-vlans-qos:qos: unknown member" in e for e in errors)


def test_deviation_and_feature_change_the_schema():
    schema = yc.Schema([BASE, QOS], deviations=[DEV], exclude_features=["campus-vlans:private-vlan"])
    errors = "\n".join(yc.validate(schema, load("hq-qos.json")))
    assert "member-ports: unknown member" in errors
    assert "private-vlan: unknown member" in errors
    assert "vlan[id=2000]/id: value 2000: range error" in errors


def test_unsupported_must_is_reported_as_note():
    schema = yc.Schema([BASE, QOS])
    leaf = next(c for c in yc.data_children(next(c for c in yc.data_children(
        next(c for c in yc.data_children(schema.by_name["campus-vlans"]) if c.arg == "campus")) if c.arg == "vlan"))
        if c.arg == "qos")
    policy = next(c for c in yc.data_children(leaf) if c.arg == "policy-name")
    must = policy.search_one("must")
    original = must.arg
    try:
        must.arg = "count(../../member-ports) > 0"
        yc.NOTES.clear()
        assert yc.check_must(policy, {"policy-name": "X"}, {"policy-name": policy}, "/p") == []
        assert yc.NOTES and "not evaluated" in yc.NOTES[0]
    finally:
        must.arg = original


@pytest.mark.skipif(shutil.which("pyang") is None, reason="pyang CLI not installed")
def test_revision_compatibility():
    import pyang

    bundled = Path(pyang.__file__).resolve().parents[4] / "share" / "yang" / "modules" / "ietf"
    candidates = [p for p in (bundled, Path("/usr/share/yang/modules/ietf")) if p.is_dir()]
    if not candidates:
        pytest.skip("IETF modules shipped with pyang not found")
    old = MODELS / "previous" / "campus-vlans@2026-12-01.yang"
    ok = subprocess.run(["pyang", "--check-update-from", str(old), "-P", str(candidates[0]), str(BASE)],
                        capture_output=True, text=True, check=False)
    assert ok.returncode == 0, ok.stderr
    bad = subprocess.run(["pyang", "--check-update-from", str(old), "-P", str(candidates[0]),
                          str(MODELS / "candidates" / "breaking" / "campus-vlans.yang")],
                         capture_output=True, text=True, check=False)
    assert bad.returncode != 0
    for needle in ("illegally removed", "illegally restricted", "mandatory node owner is illegally added"):
        assert needle in bad.stderr


@pytest.mark.skipif(shutil.which("pyang") is None, reason="pyang CLI not installed")
@pytest.mark.parametrize("module", ["campus-vlans.yang", "campus-vlans-qos.yang", "campus-vlans-legacy-sw-deviations.yang"])
def test_modules_lint_clean(module):
    result = subprocess.run(["pyang", "--lint", "-p", str(MODELS), str(MODELS / module)],
                            capture_output=True, text=True, check=False)
    assert result.returncode == 0, result.stderr


def test_capability_parsing():
    report = caps.summarise((LAB / "scripts" / "fixtures" / "hello-capabilities-sample.txt").read_text(
        encoding="utf-8").splitlines())
    assert report["modules_with_deviations"]["ietf-ip"] == ["cisco-xe-ietf-ip-deviation"]
    assert "ipv6-privacy-autoconf" in report["modules_with_features"]["ietf-ip"]
    assert caps.parse_capability("urn:ietf:params:netconf:base:1.1") is None
    assert caps.summarise(["x?module=foo-bar&revision=2020-01-01"], "zzz")["module_count"] == 0
