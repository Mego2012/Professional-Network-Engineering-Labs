"""pytest: triage_pipeline against the local mock APIs."""
from __future__ import annotations

from pathlib import Path

import pytest
import requests

from mock_apis import INV_TOKEN, serve
from triage_pipeline import Investigate, Policies, decide, load, run

CSV = str(Path(__file__).parent.parent / "data" / "dns-activity-export.csv")


@pytest.fixture()
def mock():
    srv, st = serve(0)
    yield f"http://127.0.0.1:{srv.server_address[1]}", st
    srv.shutdown()


def test_load_normalises_and_groups():
    seen = load(CSV)
    assert seen["www.example.com"]["hits"] == 2          # "WWW.Example.com." folded in
    assert seen["x7f3kq9zt2.example.net"]["blocked"]


def test_decide_rules():
    assert decide({"status": -1, "security_categories": [], "dga_score": 0, "securerank2": 0, "risk_score": 0}) == "already-known-bad"
    assert decide({"status": 0, "security_categories": [], "dga_score": -90, "securerank2": -20, "risk_score": 10}) == "block"
    assert decide({"status": 0, "security_categories": [], "dga_score": 0, "securerank2": 5, "risk_score": 38}) == "allow"


def test_pipeline_dry_run_and_apply(mock):
    base, st = mock
    inv = Investigate(base, INV_TOKEN)
    pol = Policies(base, "lab-key", "example-lab-secret")
    rows = {d: dec for d, dec, _ in run(CSV, inv, pol, 7, "2026-12-30")}
    assert rows["secure-login-example.org"] == "block"
    assert rows["q9zk2v7x1m.example.net"] == "block"
    assert rows["newshop.example.org"] == "investigate"
    assert rows["x7f3kq9zt2.example.net"].startswith("skip")
    assert st.lists[7] == ["q9zk2v7x1m.example.net", "secure-login-example.org"]
    run(CSV, inv, pol, 7, "2026-12-30")                   # idempotent second run
    assert len(st.lists[7]) == 2
    assert st.throttled                                   # the 429 was met and retried


def test_bad_token_raises(mock):
    base, _ = mock
    with pytest.raises(requests.HTTPError):
        Investigate(base, "wrong-example").record("www.example.com")
