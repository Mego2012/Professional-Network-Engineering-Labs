"""Offline checks of the Ansible project: data model, inventory hygiene, playbook structure."""
from __future__ import annotations

import re
from pathlib import Path

import yaml

PROJECT = Path(__file__).resolve().parents[1]
RESERVED = {1, 1002, 1003, 1004, 1005}
IOS_VLANS_KEYS = {"vlan_id", "name", "state", "shutdown", "mtu", "remote_span", "private_vlan"}


def load(rel: str):
    return yaml.safe_load((PROJECT / rel).read_text())


def test_vlan_model_valid_and_unique():
    vlans = load("inventory/group_vars/access_switches.yml")["vlans"]
    ids = [v["vlan_id"] for v in vlans]
    assert len(ids) == len(set(ids))
    for v in vlans:
        assert 2 <= v["vlan_id"] <= 4094 and v["vlan_id"] not in RESERVED
        assert re.fullmatch(r"[A-Za-z0-9_-]{1,32}", v["name"])
        assert set(v) <= IOS_VLANS_KEYS, f"unsupported ios_vlans key in {v}"


def test_access_ports_reference_defined_vlans():
    defined = {v["vlan_id"] for v in load("inventory/group_vars/access_switches.yml")["vlans"]}
    for hv in (PROJECT / "inventory" / "host_vars").glob("*.yml"):
        for port in yaml.safe_load(hv.read_text()).get("access_ports", []):
            assert port["access"]["vlan"] in defined, f"{hv.name}: {port}"


def test_inventory_hosts_have_host_vars_and_no_secrets():
    hosts = load("inventory/hosts.yml")["all"]["children"]["access_switches"]["hosts"]
    for name, hv in hosts.items():
        assert (PROJECT / "inventory" / "host_vars" / f"{name}.yml").is_file()
        assert set(hv) == {"ansible_host"}
    common = (PROJECT / "inventory" / "group_vars" / "all.yml").read_text()
    for line in common.splitlines():
        if "password" in line and not line.lstrip().startswith("#"):
            assert "lookup('ansible.builtin.env'" in line and "vault_" in line


def test_playbooks_use_fqcn_modules():
    for pb in (PROJECT / "playbooks").glob("*.yml"):
        for play in yaml.safe_load(pb.read_text()):
            for task in play["tasks"]:
                module_keys = [k for k in task if "." in k]
                assert module_keys, f"{pb.name}: task '{task['name']}' does not use an FQCN module"


def test_deploy_uses_merged_and_verifies():
    play = load("playbooks/deploy_vlans.yml")[0]
    tasks = {next(k for k in t if "." in k): t for t in play["tasks"]}
    assert tasks["cisco.ios.ios_vlans"]["cisco.ios.ios_vlans"]["state"] == "merged"
    assert "vlans" in tasks["cisco.ios.ios_facts"]["cisco.ios.ios_facts"]["gather_network_resources"]
    assert play["max_fail_percentage"] == 0
