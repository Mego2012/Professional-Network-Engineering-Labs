# 08 — Device Health Report (Netmiko + Jinja2)

| Item | Value |
|---|---|
| Language / libraries | Python 3.10+, Netmiko, Jinja2, PyYAML |
| Devices | Cisco IOS / IOS-XE routers and switches |
| Offline demo | Yes — `--offline sample-input` |
| Changes devices? | No |
| Validation status | Static review + offline unit tests |

## Purpose

A daily "is anything unhealthy?" report. For each device the script collects four
read-only commands, extracts the numbers that matter and rates them against
thresholds:

| Metric | Source command | Default WARN / CRIT | Why it matters |
|---|---|---|---|
| CPU 5-minute | `show processes cpu \| include CPU utilization` | 60 % / 85 % | Sustained high CPU delays routing-protocol hellos and SSH |
| Memory used | `show processes memory \| include Processor Pool` | 75 % / 90 % | Leaks end in `%SYS-2-MALLOCFAIL` and crashes |
| Uptime | `show version` | < 24 h = WARN | Unplanned reloads hide in plain sight |
| CRC errors | `show interfaces` | ≥ 1 / ≥ 100 | Duplex mismatch, bad cable/optic, EMI |
| Input / output errors | `show interfaces` | ≥ 10 | Physical or congestion problems |

Output: a self-contained HTML report (Jinja2 template, light/dark aware) and JSON
for further processing.

## Requirements

- Python 3.10+, `pip install -r requirements.txt` (Netmiko only for live mode).
- A read-only account allowed to run the four `show` commands.

## Usage

Offline:

```bash
cd automation/08-device-health-report
python3 device_health.py --offline sample-input -o /tmp/health
xdg-open /tmp/health/health-report.html        # macOS: open
```

Live:

```bash
export NET_USERNAME=netadmin
read -rs NET_PASSWORD && export NET_PASSWORD
python3 device_health.py -i inventory.yml --thresholds thresholds.yml -o reports/output
```

Exit codes: `0` every device OK, `1` any WARN/CRIT or unreachable device, `2` usage
error. Run it from cron and mail the HTML on non-zero.

## Sample Input

- [`inventory.yml`](inventory.yml), [`thresholds.yml`](thresholds.yml)
- [`sample-input/HQ-R1/`](sample-input/HQ-R1/) — healthy IOS-XE router.
- [`sample-input/BR1-R1/`](sample-input/BR1-R1/) — recently reloaded, 88 % CPU,
  81 % memory, CRC errors plus collisions on a half-duplex WAN port.
- File names = keys of `COMMANDS` in the script (`show_version.txt`, ...).

## Sample Output

Representative files in [`sample-output/`](sample-output/README.md):
`health-report.html`, `health-report.json`.

```text
OK    HQ-R1      17.09.04a    all checks OK
CRIT  BR1-R1     15.9(3)M8    uptime=3 hours, 41 minutes(WARN); cpu_5min=88%(CRIT); memory_used=81.3%(WARN); errors GigabitEthernet0/0=in 1532 / crc 1488 / out 212(CRIT)
```

## Safe Execution

- Read-only `show` commands only. `show processes cpu` itself costs a little CPU;
  avoid polling every few seconds — use SNMP/streaming telemetry for that.
- Credentials via `NET_USERNAME`/`NET_PASSWORD` or `getpass`; none in files.
- The Jinja2 environment uses **autoescaping**, so device-supplied strings
  (interface descriptions, hostnames) cannot inject HTML/JS into the report.
- Interface counters are cumulative since the last `clear counters` or reload;
  compare two runs (or the JSON history) to see whether errors are still increasing.

## Extending

- Add `show environment` (temperature, power, fans) or `show platform resources` (IOS-XE).
- Use ntc-templates (`use_textfsm=True`) for `show interfaces` on large fleets.
- Store the JSON per day and graph trends.

## Tests

```bash
python3 -m pytest -q automation/08-device-health-report
```
