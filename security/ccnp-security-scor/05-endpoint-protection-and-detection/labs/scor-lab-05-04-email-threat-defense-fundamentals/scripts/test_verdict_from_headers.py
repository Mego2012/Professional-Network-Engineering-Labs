"""pytest for verdict_from_headers.py."""
from __future__ import annotations

from email import policy
from email.parser import BytesParser
from pathlib import Path

from verdict_from_headers import auth_results, verdict

DATA = Path(__file__).parent.parent / "data"


def load(name: str):
    return BytesParser(policy=policy.default).parse((DATA / name).open("rb"))


def test_auth_results_parsed():
    assert auth_results(load("02-spoofed-partner-login.eml")) == {"spf": "fail", "dkim": "none", "dmarc": "fail"}


def test_expected_verdicts():
    expected = {"01-partner-invoice.eml": "Neutral", "02-spoofed-partner-login.eml": "Phishing",
                "03-ceo-display-name.eml": "BEC", "04-eicar-attachment.eml": "Malicious",
                "05-newsletter.eml": "Graymail"}
    assert {n: verdict(load(n))[0] for n in expected} == expected


def test_bec_passes_authentication():
    # BEC from a look-alike/freemail account authenticates fine: SPF/DKIM/DMARC alone do not stop it
    assert auth_results(load("03-ceo-display-name.eml"))["dmarc"] == "pass"
