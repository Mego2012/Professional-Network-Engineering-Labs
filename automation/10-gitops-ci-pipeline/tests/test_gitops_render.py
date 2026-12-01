"""Offline tests for render_configs.py and its integration with the 02-config-audit policy."""
from __future__ import annotations

import copy
import importlib.util
import shutil
import sys
from pathlib import Path

import yaml

PROJECT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(PROJECT))

import render_configs as rc  # noqa: E402

AUDIT_FILE = PROJECT.parent / "02-config-audit" / "config_audit.py"


def load_audit():
    spec = importlib.util.spec_from_file_location("gitops_config_audit", AUDIT_FILE)
    mod = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = mod  # dataclasses need the module registered
    spec.loader.exec_module(mod)
    return mod


def test_render_all_devices():
    rendered, errors = rc.render_all(PROJECT)
    assert errors == []
    assert set(rendered) == {"HQ-ASW1", "HQ-ASW2"}
    cfg = rendered["HQ-ASW1"]
    assert "hostname HQ-ASW1\n" in cfg and cfg.rstrip().endswith("end")
    assert "switchport voice vlan 20" in cfg
    assert "interface GigabitEthernet0/3\n description UNUSED" in cfg


def test_rendered_configs_pass_compliance_policy():
    audit = load_audit()
    rules = audit.load_policy(AUDIT_FILE.parent / "policy.yml")
    rendered, _ = rc.render_all(PROJECT)
    for host, text in rendered.items():
        failed = [f.rule_id for f in audit.evaluate(host, text, rules) if f.status == "FAIL"]
        assert failed == [], f"{host}: {failed}"


def test_committed_sample_output_is_current():
    assert rc.main(["--check", "-o", str(PROJECT / "sample-output")]) == 0


def test_validation_catches_bad_data():
    common = yaml.safe_load((PROJECT / "data" / "common.yml").read_text())
    dev = yaml.safe_load((PROJECT / "data" / "devices" / "HQ-ASW1.yml").read_text())
    bad = copy.deepcopy(dev)
    bad["access_ports"][0]["vlan"] = 55
    bad["default_gateway"] = "10.9.9.9"
    bad["unused_ports"].append("GigabitEthernet0/1")
    errors = " ".join(rc.validate(common, bad))
    assert "vlan 55" in errors and "default gateway" in errors and "more than once" in errors
    assert rc.validate(common, dev) == []


def test_check_detects_drift(tmp_path):
    out = tmp_path / "out"
    assert rc.main(["-o", str(out)]) == 0
    (out / "HQ-ASW1.cfg").write_text("hand edited\n")
    assert rc.main(["--check", "-o", str(out)]) == 1


def test_missing_template_variable_is_error(tmp_path):
    base = tmp_path / "proj"
    shutil.copytree(PROJECT / "data", base / "data")
    shutil.copytree(PROJECT / "templates", base / "templates")
    tpl = base / "templates" / "access-switch.j2"
    tpl.write_text(tpl.read_text() + "{{ c.not_defined }}\n")
    assert rc.main(["-b", str(base), "-o", str(tmp_path / "o")]) == 2
