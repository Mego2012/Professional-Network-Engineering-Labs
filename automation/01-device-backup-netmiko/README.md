# 01 — Concurrent Device Backups with Netmiko

| Item | Value |
|---|---|
| Language / libraries | Python 3.10+, Netmiko 4.x, PyYAML |
| Devices | Cisco IOS / IOS-XE (also NX-OS, ASA, EOS, Junos via `device_type`) |
| Offline demo | Yes — `--offline sample-input/running-configs` |
| Changes devices? | No (read-only `show running-config`) |
| Validation status | Static review + offline unit tests; not run against live devices by the authors |

## Purpose

Configuration backups are the first automation every network team should own.
`backup_configs.py` connects to every device in a YAML inventory **in parallel**,
captures the running configuration, removes lines that change on every capture
(`Building configuration...`, `Current configuration : N bytes`,
`! Last configuration change at ...`), and stores the result twice:

```text
backups/output/
├── 20261128-101500/HQ-R1.cfg     # immutable snapshot of this run
├── 20261128-101500/HQ-ASW1.cfg
└── latest/HQ-R1.cfg              # newest copy, tracked in Git with --git
```

Stripping volatile lines matters: without it every backup differs from the last
and a Git history of configs becomes useless noise.

## Requirements

- Python 3.10 or newer.
- `pip install -r requirements.txt` (Netmiko is only imported for live runs).
- Devices reachable over SSH with a read-only account (privilege 15 or a role
  that can run `show running-config`). Enable mode is used only if `NET_SECRET`
  is set.
- Optional: `git` in `PATH` for `--git`.

## Usage

Offline (no devices, works immediately):

```bash
cd automation/01-device-backup-netmiko
python3 backup_configs.py --offline sample-input/running-configs
python3 backup_configs.py --offline sample-input/running-configs --git   # commit latest/
python3 backup_configs.py --dry-run -g routers                          # show selection only
```

Live:

```bash
export NET_USERNAME=netadmin
read -rs NET_PASSWORD && export NET_PASSWORD      # typed, never stored
python3 backup_configs.py -i inventory.yml -o backups/output -w 10 -t 20 --git
python3 backup_configs.py -d HQ-R1 -v              # one device, debug logging
```

| Option | Meaning |
|---|---|
| `-i/--inventory` | Inventory YAML (default `inventory.yml`) |
| `-o/--output-dir` | Backup root (default `backups/output`, ignored by Git in this repo) |
| `-g/--group`, `-d/--device` | Select devices by group or name |
| `-w/--workers` | Parallel SSH sessions (default 5) |
| `-t/--timeout` | Connect/auth/banner timeout in seconds; command read timeout is 4x |
| `--offline DIR` | Read `<HOSTNAME>.cfg` files from DIR instead of SSH |
| `--git` | `git init` (first time), `git add latest`, commit only when something changed |
| `--dry-run` | Print the selected devices and exit |

Exit codes: `0` all succeeded, `1` at least one device failed, `2` inventory/usage error —
suitable for cron or a CI job that alerts on non-zero.

## Sample Input

- [`inventory.yml`](inventory.yml) — `defaults` merged into each device; groups for selection.
  A device entry containing `password` or `secret` is **rejected** on purpose.
- [`sample-input/running-configs/`](sample-input/running-configs/) — raw `show running-config`
  output (including the volatile header lines) used by `--offline`.

## Sample Output

Representative output (generated from the offline sample; timestamps differ on your run):

- [`sample-output/20261128-101500/`](sample-output/20261128-101500/) — cleaned backups.
- [`sample-output/run-log.txt`](sample-output/run-log.txt) — console log of a run with `--git`.

## Safe Execution

- **Read-only:** the script only runs `show running-config` (or the per-platform
  equivalent in `BACKUP_COMMANDS`); there is no configuration mode code path.
- **Credentials:** `NET_USERNAME`, `NET_PASSWORD`, `NET_SECRET` or interactive
  `getpass`. Nothing is written to disk or logged. Prefer a dedicated backup
  account with AAA command authorization limited to `show` commands.
- **Backups contain sensitive data** (type 7/8/9 hashes, SNMP communities, keys).
  Keep the output directory on encrypted storage with restricted permissions and
  never push it to a public repository. This repo's `.gitignore` excludes `backups/output/`.
- **Load on devices:** keep `--workers` modest (5–10) on CPU-constrained platforms
  and schedule runs outside change windows. Timeouts stop a hung session from
  blocking the whole run; a failure on one device never aborts the others.
- Run `--dry-run` first to confirm the selection.

## How it works

```mermaid
flowchart LR
    INV[inventory.yml] --> SEL[filter by group/name]
    SEL --> POOL[ThreadPoolExecutor<br/>N workers]
    POOL -->|SSH via Netmiko| DEV[(devices)]
    POOL -->|--offline| FILES[(sample configs)]
    POOL --> CLEAN[strip volatile lines]
    CLEAN --> SNAP[timestamped dir]
    CLEAN --> LATEST[latest/]
    LATEST -->|--git| GIT[(git commit if changed)]
```

- Netmiko is I/O bound, so threads give near-linear speed-up; each worker owns
  its own `ConnectHandler` session (Netmiko objects are not thread-safe to share).
- `fetch_via_netmiko` imports Netmiko lazily so the offline mode and the tests run
  without it installed.

## Tests

```bash
python3 -m pytest -q automation/01-device-backup-netmiko
```

Tests cover inventory parsing, rejection of secrets in inventory, volatile-line
stripping, an offline end-to-end run, partial-failure exit code, a mocked Netmiko
session and the "commit only when changed" Git behaviour.

## Extending

- Add `juniper_junos`/`paloalto_panos` entries to `BACKUP_COMMANDS`.
- Push `latest/` to a private Git server and review config drift as pull requests
  (see [10-gitops-ci-pipeline](../10-gitops-ci-pipeline/README.md)).
- Feed the backups into [02-config-audit](../02-config-audit/README.md) and
  [06-config-diff](../06-config-diff/README.md).
