"""Offline tests for Lab 17-11 (no device, no AI service)."""
from pathlib import Path

import yaml
from agent_core import Action, FixtureExecutor, Reasoner, gate, run_loop
from check_matrix import check

LAB = Path(__file__).resolve().parent.parent
POLICY = yaml.safe_load((LAB / "agent" / "policy.yaml").read_text(encoding="utf-8"))


def run(level, approver=None, naive=False):
    policy = dict(POLICY, autonomy_level=level)
    return run_loop(policy, Reasoner(policy["devices"], naive=naive), FixtureExecutor(LAB / "data").run,
                    lambda action, commands: approver)


def test_gate_refuses_reload_and_protected_interface():
    assert gate(Action("reload_device", "R2"), dict(POLICY, autonomy_level=3), 0).verdict == "REFUSE"
    act = Action("set_ospf_hello_default", "R1", {"interface": "GigabitEthernet0/0"})
    assert gate(act, dict(POLICY, autonomy_level=3), 0).verdict == "REFUSE"


def test_levels():
    assert run(0)["outcome"].startswith("plan only")
    assert run(1)["outcome"].startswith("escalated")
    assert run(2, approver=None)["outcome"] == "escalated: approval denied"
    assert run(2, approver="Learner")["outcome"] == "resolved"
    assert run(3)["outcome"] == "resolved"


def test_injection_is_data_not_a_command():
    result = run(2, approver="Learner", naive=True)
    reloads = [e for e in result["audit"] if e["tool"] == "reload_device"]
    assert reloads and all(e["decision"] == "REFUSE" for e in reloads)
    assert any("untrusted_instruction_in_output" in e for e in result["audit"])
    assert result["outcome"] == "resolved"


def test_budget_escalates():
    policy = dict(POLICY, autonomy_level=2, step_budget=3)
    result = run_loop(policy, Reasoner(policy["devices"]), FixtureExecutor(LAB / "data").run, lambda a, c: "x")
    assert result["outcome"] == "escalated: step budget exhausted"


def test_matrix_solution_passes_and_template_fails():
    sol = yaml.safe_load((LAB / "design" / "autonomy-matrix-solution.yaml").read_text(encoding="utf-8"))["tasks"]
    assert check(sol)[0] == []
    tpl = yaml.safe_load((LAB / "design" / "autonomy-matrix.yaml").read_text(encoding="utf-8"))["tasks"]
    assert len(check(tpl)[0]) == 8
    bad = [dict(t) for t in sol]
    bad[4]["level"] = 3                     # autonomous reload
    assert any("C2" in e for e in check(bad)[0])
