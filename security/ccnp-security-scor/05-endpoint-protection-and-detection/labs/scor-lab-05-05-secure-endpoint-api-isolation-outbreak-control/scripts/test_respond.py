"""pytest: se_api + respond playbook against the local Secure Endpoint mock."""
from __future__ import annotations

import pytest
import requests

from mock_se_api import EICAR, LOADER, serve
from respond import plan, run
from se_api import SecureEndpoint

SINCE = "2026-12-30T00:00:00+00:00"


@pytest.fixture()
def env():
    srv, st = serve(0, "lab-client", "example-lab-key")
    api = SecureEndpoint(f"http://127.0.0.1:{srv.server_address[1]}", "lab-client", "example-lab-key")
    yield api, st
    srv.shutdown()


def test_paging_returns_all_trigger_events(env):
    api, _ = env
    assert len(api.events(["Executed Malware", "Threat Detected", "Threat Quarantined", "Quarantine Failure"], SINCE)) == 5


def test_plan_skips_prevented_host(env):
    api, _ = env
    hosts, hashes = plan(api.events(["Executed Malware", "Threat Detected", "Threat Quarantined", "Quarantine Failure"], SINCE))
    assert hosts == {"WS-AUDIT-07", "WS-FIN-22"} and hashes == {EICAR, LOADER}


def test_dry_run_changes_nothing(env):
    api, st = env
    out = run(api, SINCE, "LAB-SOC-BLOCK", apply=False)
    assert st.isolate_calls == 0 and st.scd["guid-scd-1"]["files"] == []
    assert "WS-FIN-22: already isolated" in out


def test_apply_isolates_and_blocks_idempotently(env):
    api, st = env
    run(api, SINCE, "LAB-SOC-BLOCK", apply=True)
    run(api, SINCE, "LAB-SOC-BLOCK", apply=True)
    assert st.isolate_calls == 1                       # second run sees pending_start
    assert sorted(st.scd["guid-scd-1"]["files"]) == sorted([EICAR, LOADER])


def test_unknown_event_type_and_bad_hash(env):
    api, _ = env
    with pytest.raises(ValueError):
        api.event_type_ids(["Threat Detcted"])
    with pytest.raises(ValueError):
        api.scd_add("guid-scd-1", "abc", "x")


def test_wrong_key_401(env):
    api, _ = env
    api.s.auth = ("lab-client", "wrong-example")
    with pytest.raises(requests.HTTPError):
        api.event_type_ids(["Threat Detected"])
