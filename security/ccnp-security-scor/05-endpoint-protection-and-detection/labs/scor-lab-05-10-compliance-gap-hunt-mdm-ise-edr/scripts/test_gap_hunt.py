"""pytest for gap_hunt.py."""
from __future__ import annotations

from pathlib import Path

import yaml

from gap_hunt import hunt

B = Path(__file__).parent.parent
RULES = yaml.safe_load((B / "configs" / "compliance-rules.yaml").read_text(encoding="utf-8"))
F = hunt(B / "data", RULES)


def msgs(mac: str) -> str:
    return " | ".join(m for _, x, m in F if x == mac)


def test_counts():
    assert [s for s, _, _ in F].count("HIGH") == 7
    assert len(F) == 10


def test_rogue_and_authz_gap():
    assert "unknown to MDM" in msgs("00:50:56:cc:00:09")
    assert "authorization rule gap" in msgs("00:50:56:aa:00:03")


def test_stale_and_edr():
    assert "stale" in msgs("00:50:56:aa:00:02")
    assert "silent since 2026-10-15" in msgs("00:50:56:aa:00:04") and "7.1.0" in msgs("00:50:56:aa:00:04")
    assert "no EDR connector" in msgs("00:50:56:aa:00:03") and "not encrypted" in msgs("00:50:56:aa:00:03")


def test_mobile_mdm_not_enforced():
    assert "MDM attribute not used" in msgs("00:50:56:bb:00:02")
    assert msgs("00:50:56:bb:00:01") == ""
