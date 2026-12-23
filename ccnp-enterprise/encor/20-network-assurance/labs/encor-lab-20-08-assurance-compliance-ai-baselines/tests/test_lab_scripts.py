"""Offline tests for the lab scripts: python3 -m pytest tests/ (from the lab directory)."""
from __future__ import annotations

import sys
from pathlib import Path

LAB = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(LAB / "scripts"))

import baseline  # noqa: E402
import readiness_check  # noqa: E402


def test_draft_design_fails_every_criterion():
    assert readiness_check.main(["validate", str(LAB / "design" / "assurance-intent-draft.yaml")]) == 1


def test_reference_design_validates():
    assert readiness_check.main(["validate", str(LAB / "design" / "assurance-intent.yaml")]) == 0


def test_final_configs_are_compliant():
    caps = [str(LAB / "configs" / "final" / n) for n in ("R1.cfg", "SW1.cfg")]
    assert readiness_check.main(["audit", str(LAB / "design" / "assurance-intent.yaml"), *caps]) == 0


def test_sample_captures_have_findings(tmp_path):
    caps = sorted(str(p) for p in (LAB / "captures").glob("*.txt"))
    rc = readiness_check.main(["audit", str(LAB / "design" / "assurance-intent.yaml"), *caps, "--out", str(tmp_path)])
    assert rc == 1
    fix = (tmp_path / "BR1-R1-remediation.txt").read_text(encoding="utf-8")
    assert " transport udp 6007" in fix and "netconf-yang" in fix


def test_baseline_catches_night_anomaly_static_misses():
    rows = baseline.load(LAB / "data" / "hq-onboarding-hourly.csv")
    result = baseline.analyse(rows, days=7, k=3, min_rise=0.2, threshold=3000)
    learned = {ts.strftime("%m-%d %H") for ts, *_ in result["learned"]}
    static = {ts.strftime("%m-%d %H") for ts, *_ in result["static"]}
    assert "12-22 03" in learned and "12-22 03" not in static
    assert static and all(ts.hour == 8 for ts, *_ in result["static"])
