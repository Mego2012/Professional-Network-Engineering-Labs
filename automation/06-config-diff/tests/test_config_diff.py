"""Offline tests for config_diff.py."""
from __future__ import annotations

import sys
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(PROJECT))

import config_diff as cd  # noqa: E402

GOLDEN = PROJECT / "sample-input" / "golden" / "HQ-ASW1.cfg"
RUNNING = PROJECT / "sample-input" / "running" / "HQ-ASW1.cfg"


def test_normalise_drops_volatile_and_comments():
    lines = cd.normalise("Building configuration...\n!\n! Last configuration change at x\nhostname R1\n")
    assert lines == ["hostname R1"]


def test_tree_nesting_any_depth():
    tree = cd.build_tree(["router bgp 65001", " address-family ipv4", "  network 10.0.0.0", "hostname R1"])
    assert tree["router bgp 65001"]["address-family ipv4"] == {"network 10.0.0.0": {}}
    assert "hostname R1" in tree


def test_section_order_is_ignored():
    a = cd.build_tree(["interface Gi1", " description A", "interface Gi2", " description B"])
    b = cd.build_tree(["interface Gi2", " description B", "interface Gi1", " description A"])
    assert cd.diff_tree(a, b) == []


def test_changes_attributed_to_parent():
    changes = cd.diff_tree(cd.build_tree(cd.normalise(GOLDEN.read_text())),
                           cd.build_tree(cd.normalise(RUNNING.read_text())))
    assert ("-", ("interface GigabitEthernet0/1",), "spanning-tree portfast") in changes
    assert ("+", ("line vty 5 15",), "transport input ssh telnet") in changes


def test_remediation_does_not_negate_replaced_value():
    changes = [("-", ("interface Gi0/2",), "switchport access vlan 10"),
               ("+", ("interface Gi0/2",), "switchport access vlan 20")]
    text = cd.remediation(changes)
    assert "no switchport access vlan 20" not in text
    assert "interface Gi0/2\n switchport access vlan 10" in text


def test_exit_codes(tmp_path, capsys):
    assert cd.main([str(GOLDEN), str(GOLDEN)]) == 0
    assert cd.main([str(GOLDEN), str(RUNNING), "-m", "unified"]) == 1
    assert "+ip http server" in capsys.readouterr().out
    out = tmp_path / "d.html"
    assert cd.main([str(GOLDEN), str(RUNNING), "-m", "html", "-o", str(out)]) == 1
    assert "<table" in out.read_text()
    assert cd.main([str(GOLDEN)]) == 2
