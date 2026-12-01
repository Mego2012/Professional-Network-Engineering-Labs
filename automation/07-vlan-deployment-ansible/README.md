# 07 — VLAN Deployment with Ansible

| Item | Value |
|---|---|
| Tooling | ansible-core 2.16+, collections `cisco.ios`, `ansible.netcommon`, `ansible.utils` |
| Devices | Cisco IOS / IOS-XE Catalyst access switches (IOSvL2 in labs) |
| Offline demo | Yes — `playbooks/render_vlans.yml` renders configs locally |
| Changes devices? | **Yes** (`deploy_vlans.yml`); always run with `--check --diff` first |
| Validation status | Static review; `ansible-playbook --syntax-check` in CI; not run against live switches by the authors |

## Purpose

Shows the standard **declarative, data-driven** pattern for network changes:

```mermaid
flowchart LR
    DATA["group_vars / host_vars<br/>(VLAN data model)"] --> VAL[assert: validate model]
    VAL --> CFG["cisco.ios.ios_vlans<br/>state: merged"]
    CFG --> PORTS["cisco.ios.ios_l2_interfaces<br/>state: merged"]
    PORTS --> VERIFY["cisco.ios.ios_facts<br/>gather_network_resources: vlans"]
    VERIFY --> ASSERT[assert: intended == actual]
    ASSERT --> SAVE["ios_config save_when: modified"]
```

The VLAN list lives in one YAML file; the playbook converges every switch to it.
Resource modules are **idempotent**: a second run reports `changed=0`.

| Resource-module state | Effect | Use |
|---|---|---|
| `merged` | Adds/updates listed VLANs, leaves others alone | Safe default (used here) |
| `replaced` | Listed VLANs exactly as defined, others untouched | Fix attributes of specific VLANs |
| `overridden` | Device VLANs become **exactly** the list; others deleted | Only with a complete, reviewed model |
| `deleted` | Removes listed VLANs | Decommissioning |
| `rendered` / `gathered` / `parsed` | Offline transformations | Tooling and tests |

## Requirements

```bash
cd automation/07-vlan-deployment-ansible
python3 -m venv .venv && . .venv/bin/activate
pip install -r requirements.txt
ansible-galaxy collection install -r collections/requirements.yml
```

Switches need SSH, a privilege-15 user (or enable secret) and reachability to
the `ansible_host` addresses in [`inventory/hosts.yml`](inventory/hosts.yml).

## Usage

Offline (no device, no credentials):

```bash
ansible-playbook playbooks/render_vlans.yml          # writes rendered/<host>.txt
ansible-playbook --syntax-check playbooks/deploy_vlans.yml
python3 -m pytest -q tests                           # data-model tests
```

Live — credentials from environment variables:

```bash
export NET_USERNAME=netadmin
read -rs NET_PASSWORD && export NET_PASSWORD
read -rs NET_SECRET && export NET_SECRET
ansible-playbook playbooks/backup.yml                         # 1. backup first
ansible-playbook playbooks/deploy_vlans.yml --check --diff    # 2. dry run
ansible-playbook playbooks/deploy_vlans.yml --limit HQ-ASW1   # 3. canary switch
ansible-playbook playbooks/deploy_vlans.yml                   # 4. the rest, 50 % per batch
```

### Ansible Vault (recommended for shared automation hosts)

`group_vars/all.yml` resolves credentials as
`vault_net_password | default(lookup('ansible.builtin.env', 'NET_PASSWORD'))`, so
you can keep using environment variables or move to Vault without editing it:

```bash
mkdir -p vault
ansible-vault create vault/net-credentials.yml     # AES-256 encrypted file
#   vault_net_username: netadmin
#   vault_net_password: <typed here, stored encrypted>
#   vault_net_enable: <typed here, stored encrypted>
ansible-playbook playbooks/deploy_vlans.yml -e @vault/net-credentials.yml --ask-vault-pass
ansible-vault edit vault/net-credentials.yml
ansible-vault rekey vault/net-credentials.yml      # rotate the vault password
```

In CI use `--vault-password-file` pointing to a file created from a CI secret at
runtime — never commit the vault password, and never commit an unencrypted vault file.

## Sample Input

| File | Content |
|---|---|
| [`ansible.cfg`](ansible.cfg) | Project-local settings; `host_key_checking = True`, persistent-connection timeouts |
| [`inventory/hosts.yml`](inventory/hosts.yml) | Two access switches (management VLAN 99 addresses) |
| [`inventory/group_vars/all.yml`](inventory/group_vars/all.yml) | `network_cli`, `cisco.ios.ios`, credential lookups (no secrets) |
| [`inventory/group_vars/access_switches.yml`](inventory/group_vars/access_switches.yml) | VLAN data model (standard VLANs 10/20/30/40/99/666/999) |
| [`inventory/host_vars/`](inventory/host_vars/) | Per-switch access-port assignments |
| [`templates/vlans.j2`](templates/vlans.j2) | Template used by the offline render |

## Sample Output

[`sample-output/`](sample-output/README.md) holds the rendered configs for both
switches and a **representative** `--check --diff` run.

```text
vlan 666
 name BLACKHOLE
 shutdown
interface GigabitEthernet0/3
 switchport mode access
 switchport access vlan 40
```

## Safe Execution

- **Check mode first:** `--check --diff` shows the commands without sending them;
  verification and save tasks are skipped in check mode.
- **Validate before change:** the model is asserted (ID range, reserved
  1002–1005, unique IDs, legal names) on the control node before any device is touched.
- **Blast radius:** `serial: 50%` plus `max_fail_percentage: 0` stops the rollout
  after the first failed batch; use `--limit` for a canary.
- **`merged`, not `overridden`:** VLANs missing from the model are not deleted.
  Switch to `overridden` only when the model is complete — deleting a VLAN
  silently disables every access port in it.
- **Save only on change:** `save_when: modified` avoids needless NVRAM writes.
- **Backups** (`playbooks/backup.yml`) go to `backups/`, which is git-ignored.
- **Host keys:** `host_key_checking = True`; pre-populate `~/.ssh/known_hosts`
  (`ssh-keyscan` after verifying fingerprints on the console).
- **VTP:** in VTP server/client domains a VLAN created on one switch propagates;
  use `vtp mode transparent` (or VTPv3 with a primary server) so the playbook is the source of truth.

## Tests

`tests/test_vlan_deployment.py` checks the data model, that every access port
references a defined VLAN, that the inventory holds no secrets, and that all
tasks use fully-qualified module names. CI additionally runs
`ansible-playbook --syntax-check` on every playbook.
