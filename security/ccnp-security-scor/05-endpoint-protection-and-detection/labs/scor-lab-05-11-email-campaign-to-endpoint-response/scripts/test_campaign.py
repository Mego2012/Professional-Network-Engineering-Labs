"""pytest for campaign.py."""
from __future__ import annotations

from pathlib import Path

from campaign import cluster, read, related_domains, respond

B = Path(__file__).parent.parent
MSGS = read(str(B / "data" / "etd-messages.csv"))
EVS = read(str(B / "data" / "endpoint-events.csv"))
R = {r: (h, w) for r, h, w in respond(MSGS, EVS)}


def test_clusters():
    c = cluster(MSGS)
    assert len(c["partner-example.net|file:333333333333"]) == 5
    assert related_domains(c) == {"partner-example.net"}


def test_neutral_copy_is_in_scope():
    host, what = R["sami@corp.example.com"]
    assert host == "WS-AP-01" and "MAIL STILL IN MAILBOX (verdict Neutral" in what and "remove + block" in what


def test_failed_remediation_and_execution():
    host, what = R["lina@corp.example.com"]
    assert host == "WS-HR-05" and "remediation quarantine/failed" in what and "EXECUTED" in what


def test_shared_mailbox_and_url():
    assert "remediation none" in R["ap-shared@corp.example.com"][1]
    assert "URL lure" in R["rana@corp.example.com"][1]
    assert "nora@corp.example.com" in R and "news@shop.example.org" not in str(R)
