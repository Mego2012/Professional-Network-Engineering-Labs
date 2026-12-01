# 05 — ICMP Ping Monitor

| Item | Value |
|---|---|
| Language / libraries | Python 3.10+ standard library; OS `ping` command |
| Platforms | Linux (iputils), macOS/BSD, Windows |
| Offline demo | Yes — `--simulate` (no packets sent) |
| Changes devices? | No |
| Validation status | Static review + offline unit tests (subprocess mocked) |

## Purpose

A lightweight reachability and latency monitor for management addresses,
gateways and servers — useful in labs, during change windows ("is everything
still reachable after the reload?") and as a teaching example of **calling
external commands safely from Python**.

For each target it records packet loss and min/avg/max round-trip time, appends
a row to a CSV log, and raises an `ALERT` when:

| Status | Condition |
|---|---|
| `DOWN` | 100 % loss |
| `LOSS` | loss ≥ `--loss-threshold` (default 20 %) |
| `SLOW` | average RTT ≥ `--rtt-threshold` (default 100 ms) |

## Requirements

- Python 3.10+; no third-party packages (pytest for the tests).
- The `ping` utility in `PATH` for live mode. On Linux, unprivileged ICMP is
  allowed via `net.ipv4.ping_group_range` or the setuid/capability bit on `ping`;
  the script never needs root itself.

## Usage

Offline / simulated:

```bash
cd automation/05-ping-monitor
python3 ping_monitor.py --simulate                        # one round
python3 ping_monitor.py --simulate -r 5 -n 2 --seed 7     # 5 rounds, 2 s apart
```

Live:

```bash
python3 ping_monitor.py -T sample-input/targets.csv -c 5 -W 1 -r 0 -n 60 \
    --loss-threshold 10 --rtt-threshold 50 -l reports/output/ping-log.csv
```

`-r 0` runs until Ctrl+C (exit code 130). Otherwise the exit code reflects the
**final** round: `0` no alerts, `1` alerts, `2` usage error — so a single round
can gate a post-change check: `python3 ping_monitor.py -r 1 || echo "rollback?"`.

## Sample Input

[`sample-input/targets.csv`](sample-input/targets.csv) — `name,address,group`.
Lines starting with `#` are comments. The `group` column is free text; in
simulation, `flaky` targets lose packets and `down` targets never answer.

## Sample Output

Simulated, representative files in [`sample-output/`](sample-output/README.md):

```text
INFO    HQ-R1-MGMT     10.0.99.1       loss   0.0%  avg 4.3 ms
WARNING ALERT LOSS BR1-R1-MGMT    10.1.99.1       loss  50.0%  avg 8.5 ms
WARNING ALERT DOWN ISP1-GW        203.0.113.1     loss 100.0%  avg -
```

## Safe Execution

- **No shell:** `subprocess.run([...])` with a list; `shell=True` is never used, so
  shell metacharacters in a target are inert. (Ruff rules S603/S607 are
  deliberately ignored in this repository for exactly this fixed-argument call.)
- **Input validation:** each address must parse as an IPv4/IPv6 address or a
  valid DNS hostname; values such as `-f` (flood ping) or `10.0.0.1; reboot` are
  rejected before any process starts.
- **Bounded resources:** count 1–20, timeout 1–10 s, plus a hard subprocess
  timeout, so a stuck ping cannot hang the monitor.
- Only ping devices you are authorised to probe; ICMP may be rate-limited or
  blocked by firewalls (CoPP on Cisco devices deprioritises ICMP to the control
  plane, which can inflate RTT to router addresses — ping *through* a router for
  path latency).

## How it works

`build_command()` chooses OS-specific flags (`-c/-W` seconds on Linux, `-W` in
milliseconds on macOS, `-n/-w` on Windows). `parse_output()` understands the
three summary formats. Each round is appended to the CSV, so the log can be
graphed later in a spreadsheet or Grafana CSV data source.

## Tests

```bash
python3 -m pytest -q automation/05-ping-monitor
```
