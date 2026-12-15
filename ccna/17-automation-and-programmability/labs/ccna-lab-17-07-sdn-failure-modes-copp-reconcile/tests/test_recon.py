"""Offline tests for the reconciler - run from the lab directory: python3 -m pytest -q tests"""
from __future__ import annotations

from pathlib import Path

import yaml
from recon_core import (
    AUTH_FAILED,
    IN_SYNC,
    QUARANTINED,
    UNREACHABLE,
    DeviceState,
    parse_running,
    plan,
    release,
    transition,
)
from reconciler import Reconciler, SimSouthbound

LAB = Path(__file__).resolve().parent.parent
DESIRED = yaml.safe_load((LAB / "intent" / "desired.yaml").read_text(encoding="utf-8"))


def cfg(which: str, name: str) -> str:
    return (LAB / "configs" / which / f"{name}.cfg").read_text(encoding="utf-8")


def test_parse_keeps_nesting_and_collapses_spaces():
    _, blocks = parse_running(cfg("final", "R1"))
    assert blocks["policy-map PM-COPP"][3] == " police 32000 conform-action transmit exceed-action drop"


def test_final_is_in_sync_initial_is_not():
    assert plan(DESIRED, cfg("final", "R1")) == []
    assert plan(DESIRED, cfg("final", "R2")) == []
    commands = plan(DESIRED, cfg("initial", "R1"))
    assert commands[:2] == ["ntp server 10.0.99.123", "logging host 10.0.99.100"]
    assert commands[-2:] == ["control-plane", " service-policy input PM-COPP"]


def test_wrong_values_are_replaced():
    text = cfg("final", "R1").replace("logging host 10.0.99.100", "logging host 10.0.99.200")
    text = text.replace(" permit ospf any any", " permit ip any any")
    commands = plan(DESIRED, text)
    assert "no logging host 10.0.99.200" in commands
    assert "no ip access-list extended ACL-COPP-ROUTING" in commands


def test_state_machine():
    dev = DeviceState()
    assert transition(dev, "unreachable", 0) == UNREACHABLE and dev.next_attempt == 30
    transition(dev, "unreachable", 30)
    assert dev.next_attempt == 90                       # 30 s, then 60 s backoff
    assert transition(dev, "remediated", 100) == IN_SYNC
    transition(dev, "remediated", 200)
    assert transition(dev, "remediated", 300) == QUARANTINED   # 3 fixes within 10 minutes
    assert not dev.may_push()
    assert transition(dev, "in_sync", 400) == QUARANTINED
    release(dev)
    assert transition(dev, "auth_failed", 500) == AUTH_FAILED and not dev.due(10_000)


def test_reconcile_cycle_with_simulated_devices():
    sb = SimSouthbound(["R1", "R2"])
    rec = Reconciler(DESIRED, sb)
    sb.down.add("R2")
    rec.reconcile_once(now=0)
    assert rec.devices["R1"].state == IN_SYNC
    assert plan(DESIRED, sb.configs["R1"]) == []
    assert rec.devices["R2"].state == UNREACHABLE
    sb.down.clear()
    rec.reconcile_once(now=10)                          # backoff: R2 not retried yet
    assert rec.devices["R2"].state == UNREACHABLE
    rec.reconcile_once(now=31)
    assert rec.devices["R2"].state == IN_SYNC
    for t in (100, 200):                                 # something keeps removing the syslog host
        sb.configs["R1"] = sb.configs["R1"].replace("\nlogging host 10.0.99.100\n", "\n")
        rec.reconcile_once(now=t)
    assert rec.devices["R1"].state == QUARANTINED
    sb.configs["R1"] = sb.configs["R1"].replace("\nlogging host 10.0.99.100\n", "\n")
    rec.reconcile_once(now=300)
    assert "logging host 10.0.99.100" in rec.devices["R1"].last_plan   # reported, not pushed
    assert "\nlogging host 10.0.99.100\n" not in sb.configs["R1"]
    sb.bad_auth.add("R2")
    sb.configs["R2"] = sb.configs["R2"].replace("ntp server", "ntp server-x")
    rec.reconcile_once(now=400)
    assert rec.devices["R2"].state == AUTH_FAILED
