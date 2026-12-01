# 03 — Network Inventory with NAPALM

| Item | Value |
|---|---|
| Language / libraries | Python 3.10+, NAPALM 4.x/5.x, PyYAML |
| Devices | Any NAPALM driver: `ios` (IOS/IOS-XE), `nxos_ssh`, `eos`, `junos` |
| Offline demo | Yes — `--offline sample-input/napalm-getters.json` |
| Changes devices? | No (getters only) |
| Validation status | Static review + offline unit tests |

## Purpose

An accurate inventory (models, serial numbers, software versions, interface
counts) is the foundation for lifecycle planning, support contracts and
vulnerability management. NAPALM gives **vendor-neutral getters**: the same call
`get_facts()` returns the same dictionary keys on Cisco, Arista and Juniper, so
the reporting code never parses CLI text.

The script produces `devices.csv`, `interfaces.csv` and `inventory.json`.

## Requirements

- Python 3.10+, `pip install -r requirements.txt` (NAPALM pulls in Netmiko and
  driver dependencies; only needed for live runs).
- For the `ios` driver: SSH enabled, a privilege-15 account (or `NET_SECRET` for
  enable), and `archive`/`file prompt quiet` are **not** required for getters.

## Usage

Offline:

```bash
cd automation/03-network-inventory-napalm
python3 napalm_inventory.py --offline sample-input/napalm-getters.json -o /tmp/inv
```

Live:

```bash
export NET_USERNAME=netadmin
read -rs NET_PASSWORD && export NET_PASSWORD
python3 napalm_inventory.py -i inventory.yml -o reports/output -w 5 -t 20
```

Exit codes: `0` every device collected, `1` some devices failed (listed under
`errors` in the JSON), `2` usage/inventory error.

## Sample Input

- [`inventory.yml`](inventory.yml) — `driver` and `optional_args` per device
  (defaults merged). No credentials.
- [`sample-input/napalm-getters.json`](sample-input/napalm-getters.json) — recorded
  results of `get_facts()` and `get_interfaces()` in exactly the structure NAPALM returns:

```json
"facts": {"uptime": 1209600.0, "vendor": "Cisco", "model": "C8000V",
          "serial_number": "9ABCDEF1234", "os_version": "...17.9.4a", "hostname": "HQ-R1", ...}
```

## Sample Output

Representative files in [`sample-output/`](sample-output/README.md):

```text
HQ-R1      Cisco  C8000V   9ABCDEF1234  Virtual XE Software ... up 4/4
HQ-ASW1    Cisco  IOSv     9KLMNOP5678  vios_l2 Software ...    up 3/4
ERROR BR1-R1: 'no recorded getter data for BR1-R1'
2 device(s) collected, 1 failed -> sample-output
```

## Safe Execution

- Only NAPALM **getters** are called; no `load_merge_candidate`/`commit_config`
  code exists in this script.
- Credentials from `NET_USERNAME`/`NET_PASSWORD`/`NET_SECRET` or `getpass`;
  inventory entries with `password` are rejected.
- Serial numbers and versions are useful to attackers — store reports internally.
- `timeout` is passed to the driver so an unresponsive device fails fast;
  each device is collected independently, so one failure does not stop the run.

## How it works

1. `load_inventory()` merges `defaults` into each device.
2. `collect()` runs the getter for each device in a thread pool.
3. `flatten()` converts NAPALM dictionaries to flat rows (speed is reported by
   NAPALM 4+ in Mbit/s as a float; `-1`/`0` means unknown and is left blank).
4. `write_outputs()` writes CSV + JSON.

## Extending

- Add `get_lldp_neighbors()` to build a topology map, or `get_environment()` for
  power/fans/temperature.
- Compare `os_version` against an approved-software list and fail on drift.

## Tests

```bash
python3 -m pytest -q automation/03-network-inventory-napalm
```
