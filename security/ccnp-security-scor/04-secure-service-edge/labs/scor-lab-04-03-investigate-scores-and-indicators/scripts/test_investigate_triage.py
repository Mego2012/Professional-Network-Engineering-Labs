"""pytest for investigate_triage.py using the synthetic samples."""
from __future__ import annotations

import datetime as dt
import json
from pathlib import Path

from investigate_triage import explain

DATA = json.loads((Path(__file__).parent.parent / "data" / "investigate-samples.json").read_text(encoding="utf-8"))
TODAY = dt.date(2026, 12, 30)


def verdict(name: str) -> dict:
    return explain(name, DATA[name], TODAY)


def test_benign_popular_domain_allowed():
    assert verdict("www.example.com")["action"] == "allow"


def test_known_c2_dga_blocked_with_reasons():
    v = verdict("x7f3kq9zt2.example.net")
    assert v["action"] == "block"
    assert any("DGA" in r for r in v["reasons"])


def test_unclassified_lookalike_blocked_on_combined_evidence():
    v = verdict("secure-login-example.org")
    assert v["status"] == "unclassified" and v["action"] == "block"


def test_fast_flux_cdn_is_not_blocked_on_one_signal():
    assert verdict("cdn-77.example.net")["action"] == "allow"


def test_newly_seen_domain_needs_investigation():
    v = verdict("newshop.example.org")
    assert v["action"] == "investigate" and v["age_days"] == 1
