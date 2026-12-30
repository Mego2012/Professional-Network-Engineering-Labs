"""pytest for summarize_xccdf.py."""
from __future__ import annotations

from pathlib import Path

from summarize_xccdf import results, verdict

BASE = Path(__file__).parent.parent
MANDATORY = [ln.strip() for ln in (BASE / "configs" / "mandatory-rules.txt").read_text(encoding="utf-8").splitlines()
             if ln.strip() and not ln.startswith("#")]


def test_before_is_noncompliant_with_three_failures():
    rr, score = results(str(BASE / "data" / "results-before.xml"))
    status, failed = verdict(rr, MANDATORY)
    assert status == "NonCompliant" and len(failed) == 3 and score == 48.2


def test_after_is_compliant_even_with_a_non_mandatory_failure():
    rr, score = results(str(BASE / "data" / "results-after.xml"))
    assert rr["xccdf_org.ssgproject.content_rule_partition_for_tmp"] == "fail"
    assert verdict(rr, MANDATORY) == ("Compliant", []) and score > 80


def test_missing_rule_counts_as_failure():
    assert verdict({}, MANDATORY)[0] == "NonCompliant"
