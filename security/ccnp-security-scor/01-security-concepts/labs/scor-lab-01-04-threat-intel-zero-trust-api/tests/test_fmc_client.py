"""pytest: exercise fmc_client.py against the local mock FMC (no network, no real product)."""
from __future__ import annotations

import os
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scripts"))
os.environ.setdefault("MOCK_FMC_PASS", "CHANGE_ME_LAB_ONLY")
import fmc_client  # noqa: E402
import mock_fmc  # noqa: E402


@pytest.fixture(scope="module")
def fmc():
    srv = mock_fmc.serve(0)
    client = fmc_client.FMC(f"http://127.0.0.1:{srv.server_address[1]}", "apiuser", os.environ["MOCK_FMC_PASS"])
    client.login()
    yield client
    srv.shutdown()


def test_login_sets_domain_and_token(fmc):
    assert fmc.domain == mock_fmc.DOMAIN
    assert fmc.s.headers["X-auth-access-token"]


def test_wrong_password_is_rejected():
    srv = mock_fmc.serve(0)
    bad = fmc_client.FMC(f"http://127.0.0.1:{srv.server_address[1]}", "apiuser", "wrong")
    with pytest.raises(fmc_client.FMCError, match="HTTP 401"):
        bad.login()
    srv.shutdown()


def test_pagination_returns_all_objects(fmc):
    objs = fmc.list_objects(limit=25)
    assert len(objs) >= 30                     # 30 seeded objects span two pages
    assert all("value" in o for o in objs)     # expanded=true returns values


def test_add_is_idempotent(fmc):
    a = fmc.add_network("TI-203.0.113.66", "203.0.113.66")
    b = fmc.add_network("TI-203.0.113.66", "203.0.113.66")
    assert a["id"] == b["id"]


def test_expired_token_is_refreshed(fmc):
    fmc.s.headers["X-auth-access-token"] = "expired"
    assert len(fmc.list_objects()) >= 30


def test_block_group(fmc):
    g = fmc.block_group("TI-BLOCK", ["198.51.100.77", "192.0.2.0/28"])
    assert g["name"] == "TI-BLOCK" and len(g["objects"]) == 2
