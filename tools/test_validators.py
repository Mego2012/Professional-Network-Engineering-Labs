"""Unit tests for the repository validators (run: python3 -m pytest tools)."""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import check_secrets  # noqa: E402
import lint_configs  # noqa: E402
from common import anchors_for, github_slug, headings  # noqa: E402


def test_github_slug_basic():
    assert github_slug("11. Troubleshooting Scenarios") == "11-troubleshooting-scenarios"
    assert github_slug("NAT/PAT `overload`") == "natpat-overload"


def test_duplicate_anchor_suffix():
    anchors = anchors_for("# A\n## Notes\n## Notes\n")
    assert {"a", "notes", "notes-1"} <= anchors


def test_headings_ignore_code_fences():
    md = "# Real\n```text\n# not a heading\n```\n## Also real\n"
    assert headings(md) == [(1, "Real"), (2, "Also real")]


def test_contiguous_masks():
    assert lint_configs.contiguous("255.255.255.0")
    assert lint_configs.contiguous("255.255.255.252")
    assert not lint_configs.contiguous("0.0.0.255")
    assert not lint_configs.contiguous("255.0.255.0")


def _scan_cfg(tmp_path, body):
    cfg = tmp_path / "R1.cfg"
    cfg.write_text(body)
    rep = check_secrets.Reporter("t")
    check_secrets.check_cisco(cfg, rep)
    return rep.errors


def test_cisco_placeholder_accepted(tmp_path):
    assert _scan_cfg(tmp_path, "enable algorithm-type scrypt secret CHANGE_ME_LAB_ONLY\n") == []
    assert _scan_cfg(tmp_path, "service password-encryption\n") == []


def test_cisco_real_secret_rejected(tmp_path):
    assert _scan_cfg(tmp_path, "enable secret Cisco123\n")
    assert _scan_cfg(tmp_path, "crypto isakmp key S3cr3t address 203.0.113.2\n")
    assert _scan_cfg(tmp_path, " neighbor 192.0.2.1 password hunter2\n")


def test_lint_flags_subnet_mask_in_ospf(tmp_path):
    cfg = tmp_path / "R1.cfg"
    cfg.write_text("hostname R1\nrouter ospf 1\n network 10.0.0.0 255.255.255.0 area 0\nend\n")
    assert lint_configs.run([str(cfg)]) == 1


def test_lint_accepts_clean_config(tmp_path):
    cfg = tmp_path / "R1.cfg"
    cfg.write_text("hostname R1\ninterface GigabitEthernet0/0\n ip address 10.0.0.1 255.255.255.252\n"
                   "router ospf 1\n network 10.0.0.0 0.0.0.3 area 0\nend\n")
    assert lint_configs.run([str(cfg)]) == 0


def test_hsrp_md5_key_string_placeholder_accepted(tmp_path):
    assert _scan_cfg(tmp_path, " standby 10 authentication md5 key-string CHANGE_ME_LAB_ONLY\n") == []
    assert _scan_cfg(tmp_path, " standby 10 authentication md5 key-chain HSRP-KEYS\n") == []


def test_overlapping_vrf_addresses_allowed(tmp_path):
    cfg = tmp_path / "PE1.cfg"
    cfg.write_text("hostname PE1\ninterface GigabitEthernet0/1\n vrf forwarding A\n ip address 10.1.1.1 255.255.255.0\n"
                   "interface GigabitEthernet0/2\n vrf forwarding B\n ip address 10.1.1.1 255.255.255.0\nend\n")
    assert lint_configs.run([str(cfg)]) == 0


def test_duplicate_address_same_vrf_rejected(tmp_path):
    cfg = tmp_path / "R1.cfg"
    cfg.write_text("hostname R1\ninterface GigabitEthernet0/1\n ip address 10.1.1.1 255.255.255.0\n"
                   "interface GigabitEthernet0/2\n ip address 10.1.1.1 255.255.255.0\nend\n")
    assert lint_configs.run([str(cfg)]) == 1


def test_bgp_communities_are_not_secrets(tmp_path):
    body = ("ip bgp-community new-format\n set community 64501:70\n match community LOWPREF-70\n"
            " neighbor 192.0.2.1 send-community extended\n")
    assert _scan_cfg(tmp_path, body) == []


def test_snmp_community_must_be_placeholder(tmp_path):
    assert _scan_cfg(tmp_path, "snmp-server community public RO\n")
    assert _scan_cfg(tmp_path, "snmp-server community CHANGE_ME_LAB_ONLY RO 10\n") == []
