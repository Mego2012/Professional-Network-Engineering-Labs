"""pytest for posture_inventory.py."""
from __future__ import annotations

import datetime as dt
import json
from pathlib import Path

from posture_inventory import assess, unmanaged

DATA = json.loads((Path(__file__).parent.parent / "data" / "fleet-snapshot.json").read_text(encoding="utf-8"))
TODAY = dt.date(2026, 12, 30)
HOSTS = {h["hostname"]: h for h in DATA["hosts"]}


def test_compliant_host():
    assert assess(HOSTS["LT-0101"], TODAY) == ("compliant", [])


def test_old_os_unencrypted_no_firewall():
    status, failed = assess(HOSTS["LT-0102"], TODAY)
    assert status == "non-compliant" and len(failed) == 3


def test_stale_mdm_and_missing_edr():
    status, failed = assess(HOSTS["LT-0103"], TODAY)
    assert status == "non-compliant"
    assert "R4 EDR agent not running" in failed and "R5 MDM check-in stale" in failed


def test_byod_gets_limited_access():
    assert assess(HOSTS["BYOD-DAVE"], TODAY)[0] == "byod-limited"


def test_unmanaged_devices_found():
    assert unmanaged(DATA) == ["CAM-LOBBY", "PRN-3F-01"]
