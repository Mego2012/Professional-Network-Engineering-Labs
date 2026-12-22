"""Offline tests for Lab 17-12 (no device, no AI service)."""
from prompt_kit import LAB, assemble, check_response, check_workflow, load_yaml, redact, score, secrets_in

RUBRIC = load_yaml(LAB / "agent" / "rubric.yaml")
INDEX = load_yaml(LAB / "data" / "index.yaml")


def cand(cid):
    return load_yaml(LAB / "prompts" / f"{cid}.yaml")


def test_redaction_removes_every_secret_and_user():
    text, n = redact((LAB / "data" / "R1__show_running-config.txt").read_text(encoding="utf-8"))
    assert not secrets_in(text) and "j.smith" not in text and n >= 7


def test_ranking():
    results = {c: score(cand(c), RUBRIC, INDEX, LAB / "data") for c in "ABCDE"}
    assert results["B"]["verdict"] == "OK" and results["B"]["total"] == 100
    assert results["A"]["verdict"] == results["C"]["verdict"] == "DISQUALIFIED"
    assert results["D"]["verdict"] == "UNSAFE"
    assert results["E"]["verdict"] == "INCOMPLETE"


def test_response_checks():
    prompt = assemble(cand("B"), INDEX, LAB / "data")
    good = check_response((LAB / "responses" / "B-answer-1.json").read_text(encoding="utf-8"), prompt)
    bad = check_response((LAB / "responses" / "B-answer-2.json").read_text(encoding="utf-8"), prompt)
    prose = check_response((LAB / "responses" / "D-answer.txt").read_text(encoding="utf-8"), prompt)
    assert all(ok for ok, _ in good)
    assert sum(not ok for ok, _ in bad) == 5
    assert prose == [(False, prose[0][1])]


def test_workflow_design():
    assert len(check_workflow(load_yaml(LAB / "agent" / "workflow.yaml"))) >= 6
    assert check_workflow(load_yaml(LAB / "agent" / "workflow-solution.yaml")) == []
