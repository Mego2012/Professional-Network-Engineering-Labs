# 06 — Configuration Diff (Text and Hierarchy-Aware)

| Item | Value |
|---|---|
| Language / libraries | Python 3.10+ standard library (`difflib`); optional `ciscoconfparse2`, Netmiko |
| Devices | Cisco IOS / IOS-XE configuration text |
| Offline demo | Yes — golden vs running samples in `sample-input/` |
| Changes devices? | No |
| Validation status | Static review + offline unit tests |

## Purpose

"What changed?" is the first question in every incident review and the core of
configuration drift detection. A plain line diff answers it poorly for Cisco
configs because a line such as `spanning-tree portfast` means nothing without
its parent `interface`, and a reordered section looks like a big change.
`config_diff.py` offers three views:

| Mode | Best for |
|---|---|
| `hierarchical` (default) | Drift reports: each change is shown under its parent; section order ignored |
| `unified` | Code review / Git-style patches |
| `html` | Side-by-side visual review for change-advisory boards |

With `--remediation` it also prints the commands that would bring the running
config back to the golden one — **for review, not for blind pasting**.

## Requirements

- Python 3.10+. No third-party packages for file comparisons.
- Optional: `pip install ciscoconfparse2` for `--engine ciscoconfparse2`;
  `netmiko` for `--running-from HOST`.

## Usage

Offline:

```bash
cd automation/06-config-diff
python3 config_diff.py sample-input/golden/HQ-ASW1.cfg sample-input/running/HQ-ASW1.cfg
python3 config_diff.py sample-input/golden/HQ-ASW1.cfg sample-input/running/HQ-ASW1.cfg --remediation
python3 config_diff.py sample-input/golden/HQ-ASW1.cfg sample-input/running/HQ-ASW1.cfg -m unified
python3 config_diff.py sample-input/golden/HQ-ASW1.cfg sample-input/running/HQ-ASW1.cfg -m html -o diff.html
```

Live (running config fetched read-only over SSH and compared with the golden file):

```bash
export NET_USERNAME=netadmin
read -rs NET_PASSWORD && export NET_PASSWORD
python3 config_diff.py golden/HQ-ASW1.cfg --running-from 10.0.99.11 --device-type cisco_ios
```

Exit codes follow `diff`: `0` equivalent, `1` different, `2` error. Use it in
cron to alert on drift, or compare two backups from
[01-device-backup-netmiko](../01-device-backup-netmiko/README.md).

## Sample Input

- [`sample-input/golden/HQ-ASW1.cfg`](sample-input/golden/HQ-ASW1.cfg) — approved configuration.
- [`sample-input/running/HQ-ASW1.cfg`](sample-input/running/HQ-ASW1.cfg) — drifted running config:
  a temporary VLAN, a re-assigned port, PortFast removed, Telnet re-enabled on
  VTY 5-15 and the HTTP server turned back on. It also contains the volatile
  `Building configuration...` header lines, which are ignored.

## Sample Output

Representative files in [`sample-output/`](sample-output/README.md). Hierarchical view:

```text
interface GigabitEthernet0/2
  - switchport access vlan 10
  + description TEMP contractor laptop
  + switchport access vlan 20

line vty 5 15
  - transport input ssh
  + transport input ssh telnet
```

## Safe Execution

- Read-only. The remediation block is printed, never sent to a device.
- Remediation heuristics are deliberately conservative: when a golden value
  replaces a drifted one in the same section (`switchport access vlan 10`
  replacing `... vlan 20`) the drifted line is **not** negated, because
  `no switchport access vlan 20` would move the port to VLAN 1. Commands whose
  `no` form differs from their positive form still need human review.
- Credentials for `--running-from` come from `NET_USERNAME`/`NET_PASSWORD` or a prompt.
- Diffs may expose secrets present in configs (hashes, communities) — handle
  output files accordingly.

## How it works

1. `normalise()` removes volatile header lines, blank lines and `!` comments.
2. `build_tree()` turns indentation into a nested dictionary of any depth
   (`router bgp` → `address-family` → `neighbor ... activate`).
3. `diff_tree()` walks both trees: keys only in the golden tree are `-`, keys only
   in the running tree are `+`, common keys are compared recursively. Because
   dictionaries are compared by key, the order of sections does not matter.
4. Within a section, line order is also ignored. That is correct for most IOS
   sections but **not** for ACL entries without sequence numbers or route-map
   ordering — use `-m unified` when order matters.

## Tests

```bash
python3 -m pytest -q automation/06-config-diff
```
