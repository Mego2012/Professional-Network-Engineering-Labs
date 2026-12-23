"""Offline tests: the mock returns the status codes the lab worksheet expects (encor-lab-17-02)."""
from __future__ import annotations

import api_explorer
import requests

PW = "lab-test-only"
API = "/dna/intent/api/v1"


def cc_session(base: str, user: str = "netops") -> requests.Session:
    s = requests.Session()
    r = s.post(f"{base}/dna/system/api/v1/auth/token", auth=(user, PW), timeout=5)
    assert r.status_code == 200 and "Token" in r.json()
    s.headers["X-Auth-Token"] = r.json()["Token"]
    return s


def test_catalyst_center_codes(mock_url):
    assert requests.get(f"{mock_url}{API}/network-device", timeout=5).status_code == 401
    assert requests.post(f"{mock_url}/dna/system/api/v1/auth/token", auth=("netops", "bad"), timeout=5).status_code == 401
    s = cc_session(mock_url)
    page = s.get(f"{mock_url}{API}/network-device", params={"offset": 1, "limit": 3}, timeout=5)
    assert page.status_code == 200 and len(page.json()["response"]) == 3
    assert s.get(f"{mock_url}{API}/network-device", params={"offset": 7, "limit": 3}, timeout=5).json()["response"][0][
        "hostname"] == "HQ-WLC1"
    assert s.get(f"{mock_url}{API}/network-device", params={"offset": 0}, timeout=5).status_code == 400
    assert s.get(f"{mock_url}{API}/network-device/nope", timeout=5).status_code == 404
    runner = f"{mock_url}{API}/network-device-poller/cli/read-request"
    assert s.get(runner, timeout=5).status_code == 405
    assert s.post(runner, data="x", headers={"Content-Type": "text/plain"}, timeout=5).status_code == 415
    assert s.post(runner, json={"commands": []}, timeout=5).status_code == 400
    assert s.post(runner, data="{bad json", headers={"Content-Type": "application/json"}, timeout=5).status_code == 400
    dev = page.json()["response"][0]["id"]
    accepted = s.post(runner, json={"commands": ["show clock"], "deviceUuids": [dev]}, timeout=5)
    assert accepted.status_code == 202
    task = s.get(f"{mock_url}{API}/task/{accepted.json()['response']['taskId']}", timeout=5).json()["response"]
    assert "endTime" in task and "fileId" in task["progress"]


def test_read_only_role_gets_403(mock_url):
    s = cc_session(mock_url, "observer")
    r = s.post(f"{mock_url}{API}/network-device-poller/cli/read-request",
               json={"commands": ["show clock"], "deviceUuids": ["x"]}, timeout=5)
    assert r.status_code == 403


def test_sdwan_codes(mock_url):
    s = requests.Session()
    assert s.get(f"{mock_url}/dataservice/device", timeout=5).status_code == 401
    bad = s.post(f"{mock_url}/j_security_check", data={"j_username": "netops", "j_password": "bad"}, timeout=5)
    assert bad.status_code == 200 and bad.headers["Content-Type"] == "text/html" and "JSESSIONID" not in s.cookies
    ok = s.post(f"{mock_url}/j_security_check", data={"j_username": "netops", "j_password": PW}, timeout=5)
    assert ok.status_code == 200 and ok.content == b"" and "JSESSIONID" in s.cookies
    xsrf = s.get(f"{mock_url}/dataservice/client/token", timeout=5).text
    assert len(s.get(f"{mock_url}/dataservice/device", timeout=5).json()["data"]) == 6
    assert s.get(f"{mock_url}/dataservice/device/bfd/sessions", timeout=5).status_code == 400
    body = {"name": "T1", "type": "site", "entries": [{"siteId": "100"}]}
    url = f"{mock_url}/dataservice/template/policy/list/site"
    assert s.post(url, json=body, timeout=5).status_code == 403
    s.headers["X-XSRF-TOKEN"] = xsrf
    created = s.post(url, json=body, timeout=5)
    assert created.status_code == 200 and "listId" in created.json()
    dup = s.post(url, json=body, timeout=5)
    assert dup.status_code == 400 and dup.json()["error"]["message"] == "Duplicate list name"
    assert s.delete(f"{url}/{created.json()['listId']}", timeout=5).status_code == 200
    assert s.delete(f"{url}/{created.json()['listId']}", timeout=5).status_code == 404


def test_explorer_runs_end_to_end(mock_url, capsys):
    assert api_explorer.main(["--base-url", mock_url]) == 0
    out = capsys.readouterr().out
    for marker in ("401 (4xx", "202 (2xx", "415 (4xx", "405 (4xx", "403 (4xx", "text/html"):
        assert marker in out


def test_explorer_observer_stops_after_403(mock_url, capsys):
    assert api_explorer.main(["--base-url", mock_url, "--user", "observer", "--api", "cc"]) == 0
    assert "nothing to poll" in capsys.readouterr().out


def test_status_class():
    assert api_explorer.status_class(204) == "2xx success"
    assert api_explorer.status_class(503) == "5xx server error"
