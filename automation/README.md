# Network Automation Track

Practical automation projects for network engineers, from SSH scripting to
GitOps. Every project runs **offline first**: sample inventories, configs and
command outputs are included, so you can learn the code before you touch a device.

| # | Project | Tools | What you learn |
|---|---|---|---|
| 01 | [Concurrent device backups](01-device-backup-netmiko/README.md) | Netmiko, ThreadPoolExecutor, Git | Inventory-driven SSH, concurrency, timestamped backups, optional git commit |
| 02 | [Configuration compliance audit](02-config-audit/README.md) | Python, YAML policy | Required/forbidden lines and regexes, CSV/Markdown/JSON compliance reports |
| 03 | [Network inventory](03-network-inventory-napalm/README.md) | NAPALM | Vendor-neutral getters (`get_facts`, `get_interfaces`) → CSV/JSON |
| 04 | [Interface status report](04-interface-status-report/README.md) | Netmiko + TextFSM (ntc-templates) | Structured parsing of `show` output; down/err-disabled detection |
| 05 | [Ping monitor](05-ping-monitor/README.md) | subprocess (no shell) | Reachability, latency/loss statistics, alert thresholds, CSV logging |
| 06 | [Configuration diff](06-config-diff/README.md) | difflib, ciscoconfparse2 | Running vs golden comparison, hierarchy-aware diffs, HTML output |
| 07 | [VLAN deployment](07-vlan-deployment-ansible/README.md) | Ansible `cisco.ios` | Data-model-driven VLANs, `ios_vlans` (merged), verification, backups, Vault |
| 08 | [Device health report](08-device-health-report/README.md) | Netmiko, Jinja2 | CPU/memory/uptime/interface errors with thresholds → HTML report |
| 09 | [RESTCONF client](09-restconf-client/README.md) | requests, YANG (`ietf-interfaces`) | CRUD on IOS-XE via RESTCONF, TLS verification, timeouts |
| 10 | [GitOps CI pipeline](10-gitops-ci-pipeline/README.md) | Jinja2, GitHub Actions | Render configs from data, lint and audit in CI, PR review flow |
| 11 | [Paramiko SSH basics](11-paramiko-ssh-basics/README.md) | Paramiko | Raw SSH, host-key verification (RejectPolicy by default) |

## Quick start

```bash
cd automation/02-config-audit
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
python3 config_audit.py --help        # every project documents an offline example in its README
```

## Safety rules used throughout

| Rule | Implementation |
|---|---|
| No secrets in files | `NET_USERNAME` / `NET_PASSWORD` environment variables (project 09: `RESTCONF_*`) or a `getpass` prompt; Ansible Vault for playbooks |
| Change safety | `--dry-run` on every change-making script; Ansible `--check --diff` first |
| Bounded execution | Connection and read timeouts on every SSH/HTTP call; limited worker pools |
| Host verification | TLS verification on by default; SSH host keys verified (lab-only overrides are explicit and warn) |
| No shell injection | `subprocess` with fixed argument lists, never `shell=True` |
| Exit codes | Non-zero on failure or non-compliance, so the scripts can gate CI |

## Testing

All projects ship offline pytest suites with mocked Netmiko, NAPALM, Paramiko,
requests and subprocess calls. They run in CI on every push:

```bash
pip install -r tools/requirements.txt
python3 -m pytest -q automation
```

Ansible playbooks are syntax-checked in CI with the `cisco.ios`,
`ansible.netcommon` and `ansible.utils` collections. No script has been run
against real devices as part of this repository's validation. Sample outputs
are representative and labelled as such.

## Related modules

[CCNA 17 — Automation and Programmability](../ccna/17-automation-and-programmability/README.md) ·
[ENCOR 15–19 — Automation, Python, REST, NETCONF/RESTCONF, YANG](../ccnp-enterprise/encor/README.md) ·
[Windows PowerShell library](../windows-server/scripts/README.md)
