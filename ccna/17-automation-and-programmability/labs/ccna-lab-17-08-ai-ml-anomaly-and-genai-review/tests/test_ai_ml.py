"""Offline tests for Lab 17-08 - run from the lab directory: python3 -m pytest -q tests"""
from __future__ import annotations

from pathlib import Path

import yaml
from collect import parse_interface, utilisation
from prompt_guard import build_prompt, check_prompt, classify, redact
from telemetry_ml import detect, evaluate, generate, static_threshold, train

LAB = Path(__file__).resolve().parent.parent


def split():
    rows = generate()
    return [r for r in rows if r["day"] <= 5], [r for r in rows if r["day"] > 5]


def test_generation_is_reproducible_and_labelled():
    assert generate() == generate()
    _, test = split()
    assert sum(r["label"] for r in test) == 23


def test_baseline_beats_static_threshold():
    train_rows, test = split()
    model = train(train_rows)
    learned = evaluate(detect(test, model, k=3.0))
    static = evaluate(static_threshold(test))
    assert learned["recall"] == 1.0 and learned["precision"] >= 0.9
    assert static["recall"] < 0.5
    loose = evaluate(detect(test, model, k=2.0))
    assert loose["fp"] > learned["fp"]                 # lower threshold -> more false alarms


def test_classify_and_redact_running_config():
    raw = (LAB / "data" / "R1-show-running-config.txt").read_text(encoding="utf-8")
    assert classify(raw)["level"] == "restricted"
    clean, mapping = redact(raw)
    assert "CHANGE_ME_LAB_ONLY" not in clean
    assert "10.0.99.41" not in clean and mapping["10.0.99.41"].startswith("IP-")
    assert "noc@example.com" not in clean
    assert classify(clean)["level"] in ("public", "internal")


def test_prompt_guard():
    spec = yaml.safe_load((LAB / "prompts" / "crc-ticket.yaml").read_text(encoding="utf-8"))
    context, _ = redact((LAB / "data" / "R1-log-excerpt.txt").read_text(encoding="utf-8"))
    assert check_prompt(spec, build_prompt(spec, context)) == []
    raw = (LAB / "data" / "R1-log-excerpt.txt").read_text(encoding="utf-8")
    assert any("not pseudonymised" in p or "classified" in p for p in check_prompt(spec, build_prompt(spec, raw)))
    bad = yaml.safe_load((LAB / "prompts" / "quick-question.yaml").read_text(encoding="utf-8"))
    problems = check_prompt(bad, build_prompt({**bad, "instructions": []}, "x"))
    assert sum("missing" in p for p in problems) == 4


def test_parse_show_interfaces():
    sample = parse_interface((LAB / "data" / "R1-show-interface-gi0-1.txt").read_text(encoding="utf-8"))
    assert sample == {"bw_kbps": 1000000, "in_bps": 412000, "in_errors_total": 1841}
    assert utilisation(sample) == 0.041
