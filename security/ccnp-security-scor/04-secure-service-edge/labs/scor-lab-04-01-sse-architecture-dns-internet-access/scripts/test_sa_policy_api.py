"""pytest: run sa_policy_api.py against the local mock (no Internet, no real tenant)."""
from __future__ import annotations

import pytest
import requests

from mock_sa_api import serve
from sa_policy_api import SecureAccessClient


@pytest.fixture()
def api():
    srv, state = serve(0, key="lab-key", secret="example-lab-secret")  # noqa: S106 - mock test value
    client = SecureAccessClient(f"http://127.0.0.1:{srv.server_address[1]}", "lab-key", "example-lab-secret")
    yield client, state
    srv.shutdown()


def test_lists_global_lists(api):
    client, _ = api
    names = {d["name"] for d in client.list_destination_lists()}
    assert {"Global Block List", "Global Allow List"} <= names


def test_create_and_add_normalises_and_deduplicates(api):
    client, state = api
    dl = client.create_destination_list("LAB-BLOCK-DNS", "block")
    out = client.add_destinations(dl["id"], ["Bad.Example.NET.", "bad.example.net", "phish.example.org"])
    assert out["meta"]["destinationCount"] == 2
    assert state.lists[dl["id"]]["destinations"] == ["bad.example.net", "phish.example.org"]


def test_token_is_reused(api):
    client, state = api
    client.list_destination_lists()
    client.list_destination_lists()
    assert state.token_requests == 1


def test_wrong_secret_fails_cleanly(api):
    client, _ = api
    client.secret = "wrong-example"  # noqa: S105 - mock test value
    with pytest.raises(requests.HTTPError):
        client.list_destination_lists()


def test_invalid_access_rejected_locally(api):
    client, _ = api
    with pytest.raises(ValueError):
        client.create_destination_list("X", "warn")
