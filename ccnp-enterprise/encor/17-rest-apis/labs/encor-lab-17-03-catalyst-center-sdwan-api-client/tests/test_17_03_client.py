"""Offline tests for the resilient controller clients and the reconciliation report (encor-lab-17-03)."""
from __future__ import annotations

import json

import pytest
import reconcile
from ccsd_client import ApiError, CatalystCenter, SdwanManager
from conftest import MOCK_LOGIN


def cc(url: str, sleeps: list | None = None, **kw) -> CatalystCenter:
    record = sleeps if sleeps is not None else []
    return CatalystCenter(url, "netops", MOCK_LOGIN, sleep=record.append, **kw)


@pytest.mark.parametrize("page_size", [1, 2, 3, 7, 500])
def test_pagination_returns_every_device_once(start_mock, page_size):
    names = [d["hostname"] for d in cc(start_mock()).devices(page_size=page_size)]
    assert len(names) == 7 and len(set(names)) == 7


def test_retry_after_is_honoured(start_mock):
    sleeps: list[float] = []
    client = cc(start_mock({"rate-limit", "busy-once"}), sleeps)
    assert len(list(client.devices(page_size=2))) == 7
    assert sleeps and all(s == 1.0 for s in sleeps)        # Retry-After: 1 from both 503 and 429


def test_expired_token_is_renewed_once(start_mock):
    client = cc(start_mock({"expire-token"}))
    for _ in range(4):
        assert len(list(client.devices(page_size=3))) == 7
    assert client.token is not None


def test_client_errors_are_not_retried(start_mock):
    sleeps: list[float] = []
    client = cc(start_mock(), sleeps)
    with pytest.raises(ApiError) as info:
        client.request("GET", "/network-device", params={"limit": 1000})
    assert info.value.status == 400 and "limit" in str(info.value) and sleeps == []
    with pytest.raises(ApiError) as info:
        client.request("GET", "/network-device/does-not-exist")
    assert info.value.status == 404


def test_retries_are_bounded(start_mock, monkeypatch):
    client = cc(start_mock(), max_retries=2)
    client.login()
    calls = {"n": 0}
    real = client.session.request

    def always_busy(method, url, **kw):
        calls["n"] += 1
        resp = real(method, url, **kw)
        resp.status_code = 503
        return resp

    monkeypatch.setattr(client.session, "request", always_busy)
    with pytest.raises(ApiError) as info:
        client.request("GET", "/network-device/count")
    assert info.value.status == 503 and calls["n"] == 3


def test_command_runner_polls_until_end(start_mock):
    sleeps: list[float] = []
    client = cc(start_mock({"slow-task"}), sleeps)
    dev = next(client.devices(hostname="BR2-CE1"))
    result = client.run_commands([dev["id"]], ["show version"], interval=0.5)
    assert result[0]["commandResponses"]["SUCCESS"]["show version"].startswith("BR2-CE1#")
    assert sleeps == [0.5, 0.5]


def test_command_runner_deadline(start_mock):
    client = cc(start_mock({"slow-task"}))
    dev = next(client.devices(hostname="BR1-CE1"))
    with pytest.raises(TimeoutError):
        client.run_commands([dev["id"]], ["show clock"], deadline=0.5, interval=0.5)


def test_read_only_role(start_mock):
    client = CatalystCenter(start_mock(), "observer", MOCK_LOGIN)
    with pytest.raises(ApiError) as info:
        client.run_commands(["x"], ["show clock"])
    assert info.value.status == 403


def test_sdwan_login_failure_detected_despite_200(start_mock):
    with pytest.raises(ApiError, match="login failed"):
        SdwanManager(start_mock(), "netops", "wrong").login()


def test_sdwan_session_and_csrf(start_mock):
    with SdwanManager(start_mock(), "netops", MOCK_LOGIN) as vm:
        assert "X-XSRF-TOKEN" in vm.session.headers
        assert len(vm.get("/device")) == 6
        created = vm.post("/template/policy/list/site", {"name": "T", "type": "site", "entries": [{"siteId": "1"}]})
        assert "listId" in created
        with pytest.raises(ApiError, match="Duplicate list name"):
            vm.post("/template/policy/list/site", {"name": "T", "type": "site", "entries": [{"siteId": "1"}]})
    assert "JSESSIONID" not in vm.session.cookies


def test_reconcile_logic():
    cc_rows = [{"hostname": "A", "managementIpAddress": "10.1.99.1", "softwareVersion": "17.9.4",
                "reachabilityStatus": "Reachable"}]
    vm_rows = [{"host-name": "A", "system-ip": "10.255.1.1", "version": "17.12.2", "reachability": "reachable"},
               {"host-name": "B", "system-ip": "10.255.2.1", "version": "17.9.4", "reachability": "unreachable"}]
    rows = reconcile.reconcile(cc_rows, vm_rows)
    assert rows[0]["issues"] == ["version mismatch: Catalyst Center 17.9.4, SD-WAN 17.12.2"]
    assert "not managed by Catalyst Center" in rows[1]["issues"] and "unreachable in at least one controller" in rows[1]["issues"]


def test_reconcile_end_to_end(start_mock, monkeypatch, tmp_path):
    url = start_mock()
    monkeypatch.setenv("LAB_CC_PASSWORD", MOCK_LOGIN)
    monkeypatch.setenv("LAB_VM_PASSWORD", MOCK_LOGIN)
    out = tmp_path / "report.json"
    assert reconcile.main(["--cc-url", url, "--vm-url", url, "--page-size", "1", "--collect", "-o", str(out)]) == 1
    report = json.loads(out.read_text(encoding="utf-8"))
    assert reconcile.schema_errors(report) == []
    assert report["summary"] == {"devices": 3, "in_both": 2, "with_issues": ["BR2-CE1", "BR3-CE1"]}
    assert list(report["evidence"]) == ["BR2-CE1"]


def test_schema_rejects_wrong_types():
    bad = {"generated": "now", "sources": {"catalyst_center": "ftp://x", "sdwan_manager": "http://x"},
           "summary": {"devices": "3", "in_both": 0, "with_issues": []}, "devices": [], "evidence": {}}
    errors = reconcile.schema_errors(bad)
    assert any("summary/devices" in e for e in errors) and any("catalyst_center" in e for e in errors)


def test_unreachable_controller_exit_code(monkeypatch):
    monkeypatch.setenv("LAB_CC_PASSWORD", MOCK_LOGIN)
    monkeypatch.setenv("LAB_VM_PASSWORD", MOCK_LOGIN)
    assert reconcile.main(["--cc-url", "http://127.0.0.1:9", "--vm-url", "http://127.0.0.1:9"]) == 2
