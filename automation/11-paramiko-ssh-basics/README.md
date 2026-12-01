# 11 — Paramiko SSH Basics (Host Keys Done Right)

| Item | Value |
|---|---|
| Language / libraries | Python 3.10+, Paramiko 3.x/4.x |
| Devices | Any SSH server; examples use Cisco IOS / IOS-XE |
| Offline demo | Yes — `--offline sample-input` |
| Changes devices? | No (only single `show ...` commands are accepted) |
| Validation status | Static review + offline unit tests (Paramiko faked) |

## Purpose

Netmiko, NAPALM and Ansible's `network_cli` all sit on top of an SSH library.
This project uses **raw Paramiko** to show what they do underneath and, above all,
how to handle **SSH host keys** correctly — the part most tutorials get wrong by
copying `set_missing_host_key_policy(AutoAddPolicy())`.

| Policy | Behaviour for an unknown host key | Use |
|---|---|---|
| `RejectPolicy` (default here) | Abort with `SSHException` | Production and anything you care about |
| `WarningPolicy` | Log a warning, connect anyway | Not recommended: still vulnerable |
| `AutoAddPolicy` | Silently trust and save the key | **Disposable labs only** (`--lab-trust-on-first-use`) |

A *changed* key for a host already in `known_hosts` always raises
`BadHostKeyException`, whatever the policy — investigate before removing the old entry.

## Requirements

- Python 3.10+, `pip install -r requirements.txt`.
- The device's host key in `~/.ssh/known_hosts` (or a file given with
  `--known-hosts`), verified out-of-band:

```text
HQ-R1# show crypto key mypubkey rsa          ! on the console: key data
$ ssh-keyscan -t rsa 10.0.99.1 > /tmp/k && ssh-keygen -lf /tmp/k   # compare fingerprints, then append
```

## Usage

Offline:

```bash
cd automation/11-paramiko-ssh-basics
python3 ssh_basics.py HQ-R1 --offline sample-input
python3 ssh_basics.py HQ-R1 --offline sample-input -c "show ip interface brief"
```

Live:

```bash
export NET_USERNAME=netadmin
read -rs NET_PASSWORD && export NET_PASSWORD
python3 ssh_basics.py 10.0.99.1 -c "show version" -c "show ip interface brief" -t 10
python3 ssh_basics.py 10.0.99.1 --use-keys                       # agent / ~/.ssh keys
python3 ssh_basics.py 192.168.99.11 --known-hosts lab_known_hosts --lab-trust-on-first-use   # LAB ONLY
```

Exit codes: `0` success, `1` SSH/authentication/host-key failure, `2` usage error.

## Sample Input

[`sample-input/show_version.txt`](sample-input/show_version.txt) and
[`sample-input/show_ip_interface_brief.txt`](sample-input/show_ip_interface_brief.txt) —
representative IOS-XE output used by `--offline` (file name = command with `_`).

## Sample Output

- [`sample-output/offline-run.txt`](sample-output/offline-run.txt) — offline run.
- [`sample-output/unknown-host-key.txt`](sample-output/unknown-host-key.txt) — representative
  error when the key is unknown and `RejectPolicy` is active.

## Safe Execution

- **Strict host-key checking by default** (`load_system_host_keys()` + `RejectPolicy`).
  `AutoAddPolicy` is only reachable through an explicitly named lab flag, logs a
  warning and stores keys in the file you choose, so production `known_hosts` is
  not polluted. Ruff's `S507` finding is suppressed on that one line with the reason.
- **Read-only:** only single commands beginning with `show ` are accepted; newlines
  and `;` are refused.
- **Timeouts:** TCP connect, SSH banner, authentication and each command use `--timeout`.
- **Credentials:** `NET_USERNAME`/`NET_PASSWORD`, `getpass`, or SSH keys/agent with
  `--use-keys`. `look_for_keys`/`allow_agent` are off otherwise, so an unexpected
  key is not offered to the device.
- The client is closed in a `finally` block, so VTY lines are released even on errors.

## How it works

`exec_command()` opens a new SSH **exec channel** per command — simple and
reliable on IOS/IOS-XE for `show` commands. Interactive sequences (enable mode,
configuration mode, paging prompts) need `invoke_shell()` and prompt handling,
which is exactly the work Netmiko does for you; see
[01-device-backup-netmiko](../01-device-backup-netmiko/README.md).

## Tests

```bash
python3 -m pytest -q automation/11-paramiko-ssh-basics
```
