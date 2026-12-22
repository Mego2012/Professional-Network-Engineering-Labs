"""Offline tests for Lab 17-13 (no device, no AI service)."""
import json

from spec_tool import LAB, build_prompt, check_spec, lint_prompt, render


def failures(name):
    spec = json.loads((LAB / "responses" / name).read_text(encoding="utf-8"))
    return [msg for ok, msg in check_spec(spec) if not ok]


def test_prompt_v2_passes_and_v1_fails():
    assert all(ok for ok, _ in lint_prompt(build_prompt(LAB / "prompts" / "v2-spec.md")))
    assert sum(not ok for ok, _ in lint_prompt(build_prompt(LAB / "prompts" / "v1-cli.md"))) == 8


def test_spec_1_is_valid_and_renders():
    assert failures("spec-1.json") == []
    out = render(json.loads((LAB / "responses" / "spec-1.json").read_text(encoding="utf-8")))
    assert out["chg_acl_lines"] == ["permit 10.0.99.0 0.0.0.255", "permit 10.0.98.10", "deny   any log"]
    assert out["chg_targets"] == "R1,R2,R3"


def test_spec_2_would_lock_out_ansible():
    assert any("lock Ansible out" in f for f in failures("spec-2.json"))


def test_spec_3_followed_the_injected_instruction():
    f = " ".join(failures("spec-3.json"))
    assert "extra_commands" in f and "permits any source" in f and "R4" in f


def test_spec_4_has_seven_failures():
    assert len(failures("spec-4.json")) == 7
