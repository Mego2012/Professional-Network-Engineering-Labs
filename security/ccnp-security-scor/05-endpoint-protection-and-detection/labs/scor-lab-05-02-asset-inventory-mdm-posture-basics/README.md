# Lab 05-02 — Asset Inventory, MDM and Endpoint Posture Basics

| Item | Value |
|---|---|
| Lab ID | `scor-lab-05-02-asset-inventory-mdm-posture-basics` |
| Track / Module | Security — CCNP Security SCOR — [05 Endpoint Protection and Detection](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | VMware Workstation, VirtualBox or containers |
| Requirements | Ubuntu 24.04 with osquery 5.x, Python 3 + pytest (free); optional MDM trial |
| Exam mapping | CCNP Security SCOR 350-701 v2.0 — 5.2, 5.3 |
| Validation status | Static review — `posture_inventory.py` and its 5 tests were run here on synthetic data (section 10 is real output); the osquery pack was JSON-validated but not run |

## 1. Objective

- Explain what **asset inventory**, **endpoint management (MDM/UEM)** and **posture assessment** each answer: *what do
  we have*, *can we configure and control it*, *is it safe enough right now to get access*.
- Collect inventory and posture facts with osquery; combine them with MDM enrolment data.
- Write a posture policy as testable requirements and classify every endpoint.
- Find unmanaged devices (seen on the network, absent from inventory) — the devices posture cannot see.

**Success criteria (measurable):** `pytest -q` prints `5 passed`; the report shows 1 compliant, 2 non-compliant,
1 BYOD-limited host and 2 unmanaged devices; on a live endpoint `osqueryi --json "SELECT encrypted FROM
disk_encryption"` returns a value that matches what you entered for that host.

## 2. Scenario

Before Corp turns on posture-based network access (labs 05-06 and module 06), the security team needs to know how many
endpoints would fail and why. You build the first inventory from osquery and the MDM export and produce a remediation
list for the desktop team.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| LT-0101 | Sample managed endpoint (live osquery) | Ubuntu 24.04 + osquery | Yes | 1 |
| ADMIN | Runs the analysis | Ubuntu 24.04 + Python 3 | Yes | 1 |
| MDM | Optional comparison | Intune / Meraki Systems Manager trial, if offered to you | Evaluation only | 0–1 |

## 4. Topology

```mermaid
flowchart LR
    EP["Endpoints (osquery)"] -->|"snapshot results"| INV["data/fleet-snapshot.json"]
    MDM["MDM export: enrolled, last check-in, ownership"] --> INV
    DHCP["DHCP / switch tables: devices seen"] --> INV
    INV --> PY["posture_inventory.py"] --> OUT["inventory + posture verdicts + unmanaged list"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| LT-0101 | eth0 | 10.0.10.41/24 | sample endpoint |
| ADMIN | eth0 | 10.0.10.5/24 | analysis host |

## 6. VLAN Table

Not applicable — one flat lab segment.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [configs/osquery-inventory-pack.conf](configs/osquery-inventory-pack.conf) | osquery pack: system, OS, disk encryption, firewall, EDR process, packages, screen lock |
| [data/fleet-snapshot.json](data/fleet-snapshot.json) | Synthetic fleet results + MDM data + DHCP-seen list |
| [scripts/posture_inventory.py](scripts/posture_inventory.py), [scripts/test_posture_inventory.py](scripts/test_posture_inventory.py) | Policy evaluation and tests |

## 8. Implementation Steps

**Task 1 — Vocabulary.**

| System | Question it answers | Examples |
|---|---|---|
| Asset inventory / CMDB | What exists, who owns it, what runs on it | osquery, Wazuh syscollector, Secure Endpoint computer list, ISE endpoint database, CMDB |
| MDM / UEM | Enrol, configure, enforce settings, wipe, deploy apps; report compliance | Microsoft Intune, Meraki Systems Manager, Jamf, Workspace ONE |
| Posture assessment | Is this device compliant **now**, at access time | ISE posture with Secure Client ISE Posture module, Secure Access ZTNA posture, Duo Device Health |

**Task 2 — Live facts.** On LT-0101 install osquery, copy the pack to `/etc/osquery/packs/`, reference it from
`osquery.conf` (`"packs": {"lab-inventory": "/etc/osquery/packs/lab-inventory.conf"}`), and run interactive checks:

```bash
osqueryi --json "SELECT hostname, hardware_serial FROM system_info;"
osqueryi --json "SELECT name, version FROM os_version;"
osqueryi --json "SELECT name, encrypted, type FROM disk_encryption;"
osqueryi --json "SELECT name, pid FROM processes WHERE name='wazuh-agentd';"
```

**Task 3 — Write the policy.** Read the six rules at the top of `posture_inventory.py`. Add a seventh for your
environment on paper (for example "OpenSSL patched to the current security release").

**Task 4 — Evaluate.** `python3 -m pytest -q` then `python3 posture_inventory.py ../data/fleet-snapshot.json --today 2026-12-30`.

**Task 5 — Decide access.** For each status choose the access outcome you will configure later in ISE / Secure Access:
compliant → full access; non-compliant → remediation VLAN/dACL and a grace period; BYOD-limited → Internet + browser-based
ZTNA only; unmanaged printers/cameras → profiling + MAB into an IoT segment (module 06).

**Task 6 — How MDM feeds access control (reading).** Cisco ISE can query an integrated MDM/UEM server during
authorisation and use attributes such as *MDM registered* and *MDM compliant* in authorisation rules (redirecting
unregistered devices to enrolment). Duo can check device health and whether a device is managed. Secure Endpoint's
computer list is another inventory source and can share compliance context through XDR.

## 9. Verification

| Check | Expected |
|---|---|
| `pytest -q` | 5 passed |
| Report | LT-0101 compliant; LT-0102 and LT-0103 non-compliant (3 and 2 failures); BYOD-DAVE byod-limited |
| Unmanaged list | `CAM-LOBBY, PRN-3F-01` |
| Live osquery | values consistent with the record you create for LT-0101 |

## 10. Expected Output

Real output captured here:

```text
$ python3 posture_inventory.py ../data/fleet-snapshot.json --today 2026-12-30
host        owner  os             status         failed requirements
LT-0101     alice  Ubuntu 24.04.1 compliant      -
LT-0102     bob    Ubuntu 22.04.3 non-compliant  R1 unsupported OS version; R2 disk not encrypted; R3 host firewall has no rules
LT-0103     carol  Ubuntu 24.04.1 non-compliant  R4 EDR agent not running; R5 MDM check-in stale
BYOD-DAVE   dave   Ubuntu 24.04.1 byod-limited   R4 EDR agent not running; R5 not MDM-enrolled

seen on the network but not in inventory (unmanaged): CAM-LOBBY, PRN-3F-01

$ python3 -m pytest -q -p no:cacheprovider
5 passed in 0.02s
```

## 11. Troubleshooting Scenarios

**Fault 1 — "Every laptop is compliant."** Break: change `MIN_OS = (24, 4)` to `(22, 4)` and the check-in limit to 60
days. Symptom: LT-0103 passes R5 and LT-0102 passes R1. Lesson: posture is only as strict as the written standard; keep
the policy values under change control.

**Fault 2 — Version compared as text.** Break: replace `version_tuple(...) < MIN_OS` with a string comparison
`host["os"]["version"] < "24.04"`. Symptom: works by accident here, fails for "9.x" vs "24.x". Always compare versions
numerically.

**Fault 3 — osquery shows `encrypted = 0` on an encrypted laptop.** Cause: the query ran in a container or on a host
where the root filesystem is on LVM over LUKS but the table reports the logical volume. Diagnose with `lsblk -f` and
`cryptsetup status`. Lesson: validate each posture fact source on every platform before enforcing it.

## 12. Final Solution

Inventory + posture policy implemented in [posture_inventory.py](scripts/posture_inventory.py); 1/4 compliant; remediation
list: LT-0102 (upgrade OS, enable FDE, enable firewall), LT-0103 (reinstall EDR, fix MDM check-in), BYOD-DAVE (limited
access path), plus two unmanaged IoT devices for profiling.

## 13. Lessons Learned

- Inventory tells you what exists; MDM controls it; posture decides access at that moment. You need all three.
- Unmanaged devices are invisible to posture; profiling and MAB handle them on the network side.
- Posture requirements must be explicit, measurable and versioned.
- BYOD needs a different access path, not an exception to the managed policy.

## 14. Cleanup and Reset

1. On LT-0101 remove the pack and `systemctl stop osqueryd` (or uninstall osquery).
2. Delete `scripts/__pycache__`; revert edits to `posture_inventory.py`.
3. Remove test devices from any MDM trial.
