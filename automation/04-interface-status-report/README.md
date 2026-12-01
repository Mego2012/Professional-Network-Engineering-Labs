# 04 — Interface Status Report (TextFSM)

| Item | Value |
|---|---|
| Language / libraries | Python 3.10+, Netmiko, ntc-templates/TextFSM, PyYAML |
| Devices | Cisco IOS / IOS-XE switches and routers |
| Offline demo | Yes — `--offline sample-input` (built-in parsers, no TextFSM needed) |
| Changes devices? | No |
| Validation status | Static review + offline unit tests |

## Purpose

Screen-scraping `show` output is fragile; structured parsing is not. This project
collects `show interfaces status` and `show ip interface brief`, turns them into
lists of dictionaries and highlights what an operator must act on:

| Severity | Condition | Typical cause |
|---|---|---|
| CRITICAL | `err-disabled` switchport | port-security violation, BPDU Guard, UDLD, link-flap |
| CRITICAL | interface **up / down** (line up, protocol down) | keepalive or encapsulation mismatch, far end err-disabled |
| WARNING | `notconnect` port **with** a description | expected device unplugged |
| WARNING | addressed L3 interface down/down | no carrier on a routed link |
| INFO | administratively down / disabled | intentional shutdown |

## Requirements

- Python 3.10+, `pip install -r requirements.txt` for live mode
  (`netmiko`, `ntc-templates`, `textfsm`).
- Offline mode needs only PyYAML.

## Usage

Offline:

```bash
cd automation/04-interface-status-report
python3 interface_report.py --offline sample-input -o /tmp/ifreport
```

Live:

```bash
export NET_USERNAME=netadmin
read -rs NET_PASSWORD && export NET_PASSWORD
python3 interface_report.py -i inventory.yml -o reports/output -t 20
```

Exit code `1` when any CRITICAL finding exists — schedule it from cron or a
monitoring system and alert on non-zero. `2` means usage/inventory error.

## Sample Input

- [`inventory.yml`](inventory.yml) — `role: router` skips `show interfaces status`
  (the command does not exist on routed-only platforms).
- [`sample-input/HQ-ASW1_show_interfaces_status.txt`](sample-input/HQ-ASW1_show_interfaces_status.txt)
- [`sample-input/HQ-ASW1_show_ip_interface_brief.txt`](sample-input/HQ-ASW1_show_ip_interface_brief.txt)
- [`sample-input/HQ-R1_show_ip_interface_brief.txt`](sample-input/HQ-R1_show_ip_interface_brief.txt)

## Sample Output

Representative report in [`sample-output/`](sample-output/README.md):

```text
CRITICAL HQ-R1      GigabitEthernet4       up/down        10.255.0.1
CRITICAL HQ-ASW1    Gi0/2                  err-disabled   USER PC-102
WARNING  HQ-ASW1    Gi0/3                  notconnect     PRINTER 2F
```

## Safe Execution

- Only two `show` commands are executed; nothing is changed. The "next step"
  column is advice — recovering an err-disabled port (`shutdown` / `no shutdown`
  or `errdisable recovery`) remains a human decision after fixing the cause.
- Credentials from `NET_USERNAME`/`NET_PASSWORD` or `getpass`.
- An unreachable device becomes a `collection-failed` CRITICAL row instead of
  silently disappearing from the report.

## How it works

- **Live:** `send_command(cmd, use_textfsm=True)` asks Netmiko to run the
  ntc-templates TextFSM template for the platform/command. If no template
  matches, Netmiko returns the raw string, and the script falls back to its own
  parser. Field names follow ntc-templates (`port`, `name`, `status`, `vlan_id`,
  `interface`, `ip_address`, `proto`); older template versions used `protocol`,
  which `analyse()` also accepts.
- **Offline / fallback parser:** `show interfaces status` has a free-text *Name*
  column that may contain spaces, so splitting on whitespace breaks. The parser
  uses the **header column offsets** instead and repairs rows where a long name
  shifts the status column. `show ip interface brief` uses one anchored regex
  that handles the two-word `administratively down` state.

## Tests

```bash
python3 -m pytest -q automation/04-interface-status-report
```
