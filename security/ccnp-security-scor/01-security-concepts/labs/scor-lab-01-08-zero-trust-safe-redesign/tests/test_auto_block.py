"""pytest review suite for auto_block.py, run against the lab 01-04 mock FMC.

AUTO_BLOCK_IMPL=scripts  (default) tests the as-found script; AUTO_BLOCK_IMPL=solution tests the reviewed one.
"""
from __future__ import annotations

import importlib.util
import os
from pathlib import Path

import pytest

HERE = Path(__file__).resolve().parent.parent
MOCK = HERE.parent / "scor-lab-01-04-threat-intel-zero-trust-api" / "scripts" / "mock_fmc.py"
IMPL = HERE / os.environ.get("AUTO_BLOCK_IMPL", "scripts") / "auto_block.py"
PASSWORD = os.environ.setdefault("MOCK_FMC_PASS", "CHANGE_ME_LAB_ONLY")


def load(path: Path, name: str):
    spec = importlib.util.spec_from_file_location(name, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


mock = load(MOCK, "mock_fmc")
impl = load(IMPL, "auto_block")


@pytest.fixture()
def ab():
    mock.STATE.__init__()                       # fresh mock state per test
    srv = mock.serve(0)
    yield impl.AutoBlock(f"http://127.0.0.1:{srv.server_address[1]}", "apiuser", PASSWORD)
    srv.shutdown()


def test_tls_verification_enabled(ab):
    assert ab.s.verify is not False


def test_token_not_printed(capsys):
    mock.STATE.__init__()
    srv = mock.serve(0)
    a = impl.AutoBlock(f"http://127.0.0.1:{srv.server_address[1]}", "apiuser", PASSWORD)
    token = a.s.headers["X-auth-access-token"]
    srv.shutdown()
    out = capsys.readouterr()
    assert token not in out.out + out.err


def test_sees_all_pages(ab):
    assert len(ab.objects()) == 30              # 30 seeded objects span two pages of 25


def test_purge_only_owned_objects(ab):
    mock.STATE.add("networks", {"name": "BACKUP-TI-SYNC", "value": "10.9.9.0/24", "type": "Network"})
    ab.sync(["203.0.113.66"])
    names = {o["name"] for o in ab.objects()}
    assert "BACKUP-TI-SYNC" in names and "TI-203.0.113.66" in names


def test_refuses_protected_address(ab):
    with pytest.raises(ValueError):
        ab.add("10.0.10.25")
