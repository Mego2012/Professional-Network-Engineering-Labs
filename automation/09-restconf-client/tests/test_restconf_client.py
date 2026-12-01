"""Offline tests for restconf_client.py — no HTTP request leaves the machine."""
from __future__ import annotations

import sys
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(PROJECT))

import restconf_client as rc  # noqa: E402

DATA = PROJECT / "sample-input" / "interfaces.json"


class RecordingSession:
    def __init__(self, status=204, payload=None):
        self.calls = []
        self.status, self.payload = status, payload

    def request(self, method, url, **kw):
        self.calls.append((method, url, kw))
        return rc.FakeResponse(self.status, self.payload)


def test_list_from_offline_data():
    client = rc.RestconfClient("r1", rc.OfflineSession(DATA))
    names = [i["name"] for i in client.list_interfaces()]
    assert names == ["GigabitEthernet1", "GigabitEthernet2", "GigabitEthernet3", "Loopback0"]


def test_get_encodes_slash_in_name():
    s = RecordingSession(200, {"ietf-interfaces:interface": [{"name": "GigabitEthernet1/0/1"}]})
    rc.RestconfClient("r1", s).get_interface("GigabitEthernet1/0/1")
    assert s.calls[0][1].endswith("interface=GigabitEthernet1%2F0%2F1")


def test_create_loopback_put_body_headers_timeout_verify():
    s = RecordingSession(201)
    rc.RestconfClient("r1", s, timeout=(3, 9), verify="/etc/ca.pem").create_loopback(
        100, "10.0.0.100", "255.255.255.255", "demo")
    method, url, kw = s.calls[0]
    assert method == "PUT" and url == "https://r1:443/restconf/data/ietf-interfaces:interfaces/interface=Loopback100"
    body = kw["json"]["ietf-interfaces:interface"]
    assert body["type"] == "iana-if-type:softwareLoopback"
    assert body["ietf-ip:ipv4"]["address"] == [{"ip": "10.0.0.100", "netmask": "255.255.255.255"}]
    assert kw["headers"]["Content-Type"] == rc.MEDIA and kw["timeout"] == (3, 9) and kw["verify"] == "/etc/ca.pem"


def test_dry_run_sends_nothing(capsys):
    s = RecordingSession()
    client = rc.RestconfClient("r1", s, dry_run=True)
    client.create_loopback(5, "10.0.0.5", "255.255.255.255", "x")
    client.delete_loopback(5)
    assert s.calls == []
    assert "DRY-RUN DELETE" in capsys.readouterr().out


def test_http_error_gives_exit_1():
    assert rc.main(["--offline", str(DATA), "delete-loopback", "77"]) == 1


def test_invalid_ip_is_usage_error():
    assert rc.main(["--offline", str(DATA), "create-loopback", "1", "--ip", "10.0.0.300"]) == 2


def test_verify_resolution(caplog):
    assert rc.resolve_verify(None, False) is True
    assert rc.resolve_verify(Path("ca.pem"), False) == "ca.pem"
    assert rc.resolve_verify(None, True) is False
    assert "DISABLED" in caplog.text


def test_offline_save_and_list_exit_0(capsys):
    assert rc.main(["--offline", str(DATA), "save"]) == 0
    assert rc.main(["--offline", str(DATA), "--json", "get", "Loopback0"]) == 0
    assert '"Loopback0"' in capsys.readouterr().out
