"""Offline tests for ssh_basics.py — paramiko is replaced by a fake module."""
from __future__ import annotations

import sys
import types
from pathlib import Path

import pytest

PROJECT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(PROJECT))

import ssh_basics as sb  # noqa: E402


class RejectPolicy:
    pass


class AutoAddPolicy:
    pass


class FakeStream:
    def __init__(self, data: bytes):
        self.data = data
        self.channel = types.SimpleNamespace(recv_exit_status=lambda: 0)

    def read(self):
        return self.data


class FakeClient:
    def __init__(self):
        self.policy = None
        self.loaded = []
        self.connect_kwargs = {}
        self.closed = False

    def load_system_host_keys(self):
        self.loaded.append("system")

    def load_host_keys(self, path):
        self.loaded.append(path)

    def set_missing_host_key_policy(self, policy):
        self.policy = policy

    def connect(self, **kw):
        self.connect_kwargs = kw

    def exec_command(self, cmd, timeout=None):
        return None, FakeStream(f"output of {cmd}".encode()), FakeStream(b"")

    def close(self):
        self.closed = True


@pytest.fixture
def fake_paramiko(monkeypatch):
    mod = types.SimpleNamespace(SSHClient=FakeClient, RejectPolicy=RejectPolicy, AutoAddPolicy=AutoAddPolicy)
    monkeypatch.setitem(sys.modules, "paramiko", mod)
    return mod


def test_reject_policy_is_default(fake_paramiko):
    client = sb.make_client(None, False)
    assert isinstance(client.policy, RejectPolicy) and client.loaded == ["system"]


def test_lab_mode_uses_autoadd_and_warns(fake_paramiko, tmp_path, caplog):
    kh = tmp_path / "lab_known_hosts"
    client = sb.make_client(kh, True)
    assert isinstance(client.policy, AutoAddPolicy) and kh.exists()
    assert "LAB" in caplog.text.upper()


def test_run_commands_sets_timeouts_and_closes(fake_paramiko):
    client = sb.make_client(None, False)
    out = sb.run_commands(client, "10.0.99.1", 22, "u", "p", ["show clock"], 7, False)
    assert out == {"show clock": "output of show clock"}
    assert client.connect_kwargs["timeout"] == 7 and client.connect_kwargs["look_for_keys"] is False
    assert client.closed


@pytest.mark.parametrize("cmd", ["reload", "conf t", "show run; reload", "show ver\nreload"])
def test_only_show_commands_allowed(cmd):
    with pytest.raises(ValueError):
        sb.validate_commands([cmd])


def test_offline_mode(capsys):
    assert sb.main(["HQ-R1", "--offline", str(PROJECT / "sample-input")]) == 0
    assert "uptime is" in capsys.readouterr().out
