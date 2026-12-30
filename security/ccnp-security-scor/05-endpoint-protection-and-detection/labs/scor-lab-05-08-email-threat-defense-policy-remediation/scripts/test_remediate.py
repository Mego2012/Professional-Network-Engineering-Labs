"""pytest: remediation over a temporary Maildir with the lab messages."""
from __future__ import annotations

import mailbox
from pathlib import Path

import pytest
import yaml

from remediate import run

BASE = Path(__file__).parent.parent


def build_maildir(tmp_path: Path) -> str:
    md = mailbox.Maildir(str(tmp_path / "Maildir"), create=True)
    for eml in sorted((BASE / "data").glob("*.eml")):
        md.add(eml.read_bytes())
    return str(tmp_path / "Maildir")


def pol(name: str) -> dict:
    return yaml.safe_load((BASE / "configs" / name).read_text(encoding="utf-8"))


@pytest.fixture()
def maildir(tmp_path):
    return build_maildir(tmp_path)


def test_good_policy_moves_threats(maildir):
    res = {s: (v, a, m) for s, v, a, m in run(maildir, pol("etd-policy.yaml"))}
    assert res["Action required: confirm your portal login"] == ("Phishing", "quarantine", "Quarantine")
    assert res["Quick favour before my flight"] == ("BEC", "quarantine", "Quarantine")
    assert res["Shared file - password needed"][1] == "quarantine"          # internal phishing scanned
    assert res["Winter sale - 30% off"][1] == "safe-sender"
    md = mailbox.Maildir(maildir, create=False)
    assert len(md.get_folder("Quarantine")) == 3 and len(md) == 2  # invoice + newsletter stay


def test_broken_policy_misses_everything(maildir):
    res = {s: (v, a, m) for s, v, a, m in run(maildir, pol("etd-policy-broken.yaml"))}
    assert res["Shared file - password needed"][1] == "skipped-direction"
    assert res["Quick favour before my flight"][1] == "safe-sender"
    assert res["Action required: confirm your portal login"][1] == "safe-sender"
    assert all(m == "-" for _, _, m in res.values())                         # visibility mode: nothing moved


def test_report_only_never_moves(maildir):
    run(maildir, pol("etd-policy.yaml"), report_only=True)
    assert len(mailbox.Maildir(maildir, create=False)) == 5
