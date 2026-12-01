# 02 — Configuration Compliance Audit

| Item | Value |
|---|---|
| Language / libraries | Python 3.10+, PyYAML (Netmiko only for live collection) |
| Devices | Cisco IOS / IOS-XE configuration text |
| Offline demo | Yes — default input is [`sample-configs/`](sample-configs/) |
| Changes devices? | No |
| Validation status | Static review + offline unit tests |

## Purpose

Hardening standards only help if they are checked continuously. `config_audit.py`
compares each configuration against a **policy written as data** ([`policy.yml`](policy.yml))
and produces a compliance report in CSV (for spreadsheets), Markdown (for pull
requests and wikis) and JSON (for dashboards and pipelines). Typical rules:

| Rule | Type | What it enforces |
|---|---|---|
| SEC-001 | `required` | `service password-encryption` present |
| SEC-002 | `forbidden_regex` | no reversible `enable password` |
| SEC-004 | `forbidden_regex` | `ip http server` disabled (running config then shows `no ip http server`) |
| SEC-005 | `forbidden_regex` | no SNMP `RW` communities |
| MGMT-001 | `child_required` | every `line vty` block has `transport input ssh` |
| MGMT-002 | `child_required` | every `line vty` block has an `access-class ... in` |
| IF-001 | `child_required` | physical interfaces have a `description` |

`child_*` rules understand the IOS indentation hierarchy: the check is applied to
**each** block whose parent line matches, so `line vty 0 4` can pass while
`line vty 5 15` fails — a classic gap that a plain `grep` misses.

## Requirements

- Python 3.10+, `pip install -r requirements.txt`.
- Live collection (`--inventory`) needs Netmiko, SSH reachability and a read-only account.

## Usage

Offline (audits the three sample configs):

```bash
cd automation/02-config-audit
python3 config_audit.py                                  # reports in reports/output/
python3 config_audit.py -f md -o /tmp/audit              # Markdown only
python3 config_audit.py --fail-on high                   # CI gate: only high/critical fail the job
python3 config_audit.py -c ../01-device-backup-netmiko/backups/output/latest   # audit fresh backups
```

Live (collects `show running-config` first; same inventory format as project 01):

```bash
export NET_USERNAME=netadmin
read -rs NET_PASSWORD && export NET_PASSWORD
python3 config_audit.py --inventory ../01-device-backup-netmiko/inventory.yml -o reports/output
```

Exit codes: `0` compliant (no failure at or above `--fail-on`), `1` non-compliant,
`2` policy/usage error. Project [10-gitops-ci-pipeline](../10-gitops-ci-pipeline/README.md)
uses this exit code to block pull requests.

### Writing rules

```yaml
- id: MGMT-001                 # unique, appears in every report
  description: VTY lines accept SSH only
  type: child_required         # required | forbidden | required_regex | forbidden_regex | child_required | child_forbidden
  severity: high               # low | medium | high | critical
  parent: '^line vty'          # child_* only: regex for the parent line
  child: '^transport input ssh$'
  remediation: line vty 0 15 ; transport input ssh
```

`required`/`forbidden` compare exact top-level lines; `*_regex` search the whole
config in multiline mode (anchor with `^`). Invalid regexes are rejected when the
policy is loaded, before any device is touched.

## Sample Input

- [`policy.yml`](policy.yml) — 14 baseline rules.
- [`sample-configs/HQ-R1.cfg`](sample-configs/HQ-R1.cfg) — fully compliant reference.
- [`sample-configs/HQ-ASW1.cfg`](sample-configs/HQ-ASW1.cfg) — three subtle gaps (no syslog host,
  VTY 5-15 without access-class, undocumented port).
- [`sample-configs/BR1-R1.cfg`](sample-configs/BR1-R1.cfg) — **deliberately non-compliant**
  (Telnet, `enable password`, HTTP server, RW community). Training material only.

## Sample Output

Representative reports from the offline run (see [`sample-output/README.md`](sample-output/README.md)):
[`compliance-report.md`](sample-output/compliance-report.md),
[`compliance-report.csv`](sample-output/compliance-report.csv),
[`compliance-report.json`](sample-output/compliance-report.json).

```text
BR1-R1       passed=0   failed=14  score=0.0%
HQ-ASW1      passed=11  failed=3   score=78.6%
HQ-R1        passed=14  failed=0   score=100.0%
```

## Safe Execution

- The audit is **read-only**; remediation strings are advice, never pushed.
  Apply fixes through your change process (or project 07's Ansible playbooks).
- Reports quote matching config lines. If a policy targets lines that contain
  secrets (communities, keys), treat the reports as sensitive.
- Credentials for live mode come from `NET_USERNAME`/`NET_PASSWORD` or a prompt;
  inventories hold no secrets.
- Policies run with Python `re`; keep regexes simple and anchored to avoid slow
  backtracking on very large configs.

## Design notes

- Policy-as-data separates *what* is checked (reviewed by security) from *how*
  (the engine, reviewed by developers).
- A rule that finds no matching parent block (e.g. no physical interfaces) passes
  with detail "not applicable" — record that explicitly in reports so auditors can
  distinguish "compliant" from "not present".
- For full hierarchical parsing (nested sections such as `router bgp` →
  `address-family`), consider `ciscoconfparse2`; the simple two-level parser here
  covers the vast majority of hardening checks.

## Tests

```bash
python3 -m pytest -q automation/02-config-audit
```
