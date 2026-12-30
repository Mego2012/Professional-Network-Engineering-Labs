"""pytest: restconf_client.py against the local RESTCONF mock."""
from __future__ import annotations

import os
import sys
from pathlib import Path

import pytest
import requests

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scripts"))
PASSWORD = os.environ.setdefault("MOCK_RC_PASS", "CHANGE_ME_LAB_ONLY")
import mock_restconf  # noqa: E402
import restconf_client  # noqa: E402


@pytest.fixture(scope="module")
def url():
    srv = mock_restconf.serve(0)
    yield f"http://127.0.0.1:{srv.server_address[1]}"
    srv.shutdown()


def test_hostname(url):
    assert restconf_client.Restconf(url, "restconf", PASSWORD).hostname() == "R1"


def test_interfaces_listed(url):
    names = [i["name"] for i in restconf_client.Restconf(url, "restconf", PASSWORD).interfaces()]
    assert names == ["GigabitEthernet1", "GigabitEthernet2", "GigabitEthernet3"]


def test_patch_description(url):
    rc = restconf_client.Restconf(url, "restconf", PASSWORD)
    rc.set_description("GigabitEthernet2", "Inside users - VLAN 10")
    assert any(i["description"] == "Inside users - VLAN 10" for i in rc.interfaces())


def test_wrong_password(url):
    with pytest.raises(restconf_client.RestconfError, match="HTTP 401"):
        restconf_client.Restconf(url, "restconf", "wrong").hostname()


def test_plain_json_accept_is_rejected(url):
    r = requests.get(f"{url}/restconf/data/Cisco-IOS-XE-native:native/hostname", auth=("restconf", PASSWORD),
                     headers={"Accept": "application/json"}, timeout=5)
    assert r.status_code == 406
