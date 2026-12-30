"""pytest for incident_scope.py."""
from __future__ import annotations

from pathlib import Path

from incident_scope import action, host_state, load, prevalence, review

B = Path(__file__).parent.parent
EV, POL = load(str(B / "data" / "events.json"), str(B / "configs" / "policies.yaml"))


def test_prevalence():
    prev = prevalence(EV)
    assert prev["1" * 64] == {"WS-FIN-22", "WS-FIN-31"}
    assert prev["2" * 64] == {"WS-FIN-22", "WS-HR-05"}


def test_actions():
    st, rel = host_state(EV), set(prevalence(EV))
    assert action(st["WS-FIN-22"], rel).startswith("ISOLATE") and "C2" in action(st["WS-FIN-22"], rel)
    assert action(st["WS-FIN-31"], rel).startswith("REMOVE")
    assert action(st["WS-HR-05"], rel).startswith("MONITOR")


def test_policy_findings():
    f = review(POL, EV)
    assert any("audit mode" in x and "file_conviction_mode" in x for x in f)
    assert any("AppData\\Local\\Temp" in x for x in f)
    assert any("process 'invoice_tool.exe'" in x for x in f)
    assert any("Finance-Audit: no simple custom detection" in x for x in f)
    assert any("Finance-Audit: endpoint isolation disabled" in x for x in f)
    assert not any(x.startswith("Protect:") for x in f)


def test_corrected_policy_is_clean():
    import copy
    pol = copy.deepcopy(POL)
    pol["policies"]["Finance-Audit"] = copy.deepcopy(pol["policies"]["Protect"])
    assert review(pol, EV) == []
