"""pytest for incident_timeline.py on the synthetic incident data."""
from __future__ import annotations

from pathlib import Path

from incident_timeline import build

DATA = Path(__file__).parent.parent / "data"


def test_timeline_sorted_and_filtered():
    events, _ = build(DATA, "erin@corp.example.com")
    assert [e[0] for e in events] == sorted(e[0] for e in events)
    assert {e[1] for e in events} == {"erin@corp.example.com"}


def test_finds_uninspected_upload_to_new_domain():
    _, findings = build(DATA)
    hit = [f for f in findings if f.startswith("UNINSPECTED BULK UPLOAD")]
    assert len(hit) == 1 and "api.summarize-pro.example.net" in hit[0] and "not decrypted" in hit[0]


def test_finds_allowed_c2():
    _, findings = build(DATA)
    assert any(f.startswith("ALLOWED TO KNOWN-BAD") and "q9zk2v7x1m.example.net" in f for f in findings)


def test_monitor_only_dlp_reported_for_both_users():
    _, findings = build(DATA)
    assert len([f for f in findings if f.startswith("DLP MONITOR ONLY")]) == 2
