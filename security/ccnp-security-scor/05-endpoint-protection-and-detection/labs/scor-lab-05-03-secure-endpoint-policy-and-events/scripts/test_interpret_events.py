"""pytest for interpret_events.py."""
from __future__ import annotations

import json
from pathlib import Path

from interpret_events import outcomes

EVENTS = json.loads((Path(__file__).parent.parent / "data" / "events-export.json").read_text(encoding="utf-8"))["data"]
R = outcomes(EVENTS)


def test_protect_policy_prevented_eicar():
    assert R["WS-PROTECT-01"][0].startswith("PREVENTED")


def test_audit_policy_detected_but_not_prevented_and_executed():
    assert R["WS-AUDIT-07"][0].startswith("NOT PREVENTED")
    assert R["WS-AUDIT-07"][1].startswith("EXECUTED")


def test_retrospective_detection_needs_scoping():
    assert R["WS-PROTECT-03"][0].startswith("RETROSPECTIVE")


def test_vulnerable_application_reported():
    assert any(x.startswith("VULNERABLE") for x in R["WS-PROTECT-01"])
