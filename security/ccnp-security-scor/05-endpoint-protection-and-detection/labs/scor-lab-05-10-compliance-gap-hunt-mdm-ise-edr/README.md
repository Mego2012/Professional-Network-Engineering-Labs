# Lab 05-10 — Compliance Gap Hunt: MDM × ISE Posture × EDR

| Item | Value |
|---|---|
| Lab ID | `scor-lab-05-10-compliance-gap-hunt-mdm-ise-edr` |
| Track / Module | Security — CCNP Security SCOR — [05 Endpoint Protection and Detection](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Expert |
| Estimated time | 210 minutes |
| Platforms | Any analyst workstation |
| Requirements | Python 3.10+, PyYAML, pytest (free); optional real exports from a lab tenant |
| Exam mapping | CCNP Security SCOR 350-701 v2.0 — 5.2, 5.3 |
| Validation status | Static review — `gap_hunt.py` and its 4 tests were run here on synthetic exports (section 10 is real output) |

## 1. Objective

- Explain what each inventory source knows: **MDM** (ownership, enrolment, compliance flags, encryption, OS version,
  check-in time), **ISE** (who is on the network now, profile, posture status, authorization result), **EDR** (agent
  present, version, policy, last seen).
- Correlate them and classify gaps: **unmanaged**, **unprotected**, **stale**, **wrongly authorised**.
- Trace each gap back to the ISE, MDM or EDR setting that allowed it and fix it.

**Success criteria (measurable):** `pytest -q` prints `4 passed`; you find all 10 findings (7 HIGH, 3 MEDIUM) before
running the tool, or explain any you missed; your fix table (task 4) has a control for every HIGH finding; after your
fixes the authorization design gives **no** full access to Unknown/NonCompliant and **no** mobile access without
`MDM:DeviceCompliantStatus` = compliant.

## 2. Scenario

The auditor asks one question: "Show me that every device with full network access is managed, protected and
compliant today." You have three CSV exports and Corp's rules. You also suspect that the posture rollout (lab 05-06)
left authorization holes.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| SOC-WS | Analyst workstation | Ubuntu 24.04 + Python 3 | Yes | 1 |

## 4. Topology

```mermaid
flowchart LR
    MDM["mdm-export.csv<br/>serial, MAC, owner, compliant, encrypted, last check-in"] --> J["gap_hunt.py<br/>join by MAC / serial"]
    ISE["ise-sessions.csv<br/>MAC, user, profile, posture, authz, dACL, VLAN"] --> J
    EDR["edr-computers.csv<br/>host, MAC, serial, version, last seen"] --> J
    R["compliance-rules.yaml"] --> J
    J --> OUT["findings HIGH / MEDIUM / LOW<br/>exit 1 if any HIGH"]
```

## 5. IP Addressing Table

Not applicable — inventory analysis (MAC/serial keyed). Employee VLAN 20, mobile VLAN 30 appear in the ISE export.

## 6. VLAN Table

| VLAN | Name | Who should be there |
|---|---|---|
| 20 | EMPLOYEE | managed, compliant corporate laptops |
| 30 | MOBILE | MDM-compliant phones (internet + mail only) |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/mdm-export.csv](data/mdm-export.csv), [data/ise-sessions.csv](data/ise-sessions.csv), [data/edr-computers.csv](data/edr-computers.csv) | Synthetic exports |
| [configs/compliance-rules.yaml](configs/compliance-rules.yaml) | Corp thresholds (reassessment 7 days, minimum connector 8.0.0, ...) |
| [scripts/gap_hunt.py](scripts/gap_hunt.py), [scripts/test_gap_hunt.py](scripts/test_gap_hunt.py) | Correlation tool and tests |

## 8. Implementation Steps

**Task 1 — Manual hunt (30 min, no tool).** Open the three CSVs side by side. For each MAC write: managed? protected?
compliant now? what access does it have? Note every mismatch.

**Task 2 — Run the tool.** `cd scripts && python3 gap_hunt.py ../data ../configs/compliance-rules.yaml; echo $?` then
`python3 -m pytest -q`. Compare with your manual list.

**Task 3 — Root causes.** For each HIGH finding, name the control that failed:

| Finding | Root-cause area |
|---|---|
| Unknown MAC with EMPLOYEE-FULL | authorization rule matches on identity/profile only (or a MAB catch-all) without posture/MDM |
| NonCompliant / Unknown with EMPLOYEE-FULL | full-access rule sits **above** the posture rules or has no `Session:PostureStatus EQUALS Compliant` |
| Mobile non-compliant with MOBILE-MDM-OK | rule checks `MDM:DeviceRegisterStatus` only, not `MDM:DeviceCompliantStatus` |
| Silent EDR connector | no alert on connector last-seen; agent disabled or broken |
| macOS laptop without EDR / not encrypted | MDM compliance policy does not require EDR presence or FileVault |

**Task 4 — Fix design.** Write the corrected ISE authorization policy (top-down) and posture/MDM settings:

1. Posture-Compliant AND employee AND (optional) MDM compliant → EMPLOYEE-FULL.
2. Posture-NonCompliant → remediation dACL.
3. Posture-Unknown → redirect to client provisioning.
4. Mobile: `MDM:DeviceRegisterStatus EQUALS Registered` AND `MDM:DeviceCompliantStatus EQUALS Compliant` → MOBILE-MDM-OK;
   registered but not compliant → MDM remediation portal; not registered → MDM onboarding redirect.
5. Default → deny or guest, **never** employee.

Posture settings: reassessment enabled for the employee group (7 days); MDM compliance policy requires EDR app and
disk encryption; EDR alert when a connector is silent > 7 days; connector update policy ≥ 8.0.0.

**Task 5 — Re-test with fixed data.** Edit copies of the CSVs to reflect the fixed state (for example lina's laptop
→ remediation dACL, unknown MAC → denied) and run the tool until it exits 0.

## 9. Verification

| Check | Expected |
|---|---|
| `pytest -q` | 4 passed |
| Tool on original data | `total 10: HIGH=7, MEDIUM=3, LOW=0`, exit code 1 |
| Tool on your fixed copies | no HIGH, exit code 0 |

## 10. Expected Output

Real output captured here:

```text
$ python3 gap_hunt.py ../data ../configs/compliance-rules.yaml; echo rc=$?
HIGH   00:50:56:aa:00:03  disk not encrypted
HIGH   00:50:56:aa:00:03  macos device of lina has no EDR connector
HIGH   00:50:56:aa:00:03  posture NonCompliant but full access (EMPLOYEE-FULL) - authorization rule gap
HIGH   00:50:56:aa:00:04  EDR connector silent since 2026-10-15 (disabled or broken)
HIGH   00:50:56:bb:00:02  MDM says non-compliant but ISE gave MOBILE-MDM-OK - MDM attribute not used in policy
HIGH   00:50:56:cc:00:09  on the network as guest-host with EMPLOYEE-FULL but unknown to MDM
HIGH   00:50:56:cc:00:09  posture Unknown but full access (EMPLOYEE-FULL) - authorization rule gap
MEDIUM 00:50:56:aa:00:02  Compliant result is stale (last assessed 2026-12-21) - reassessment not enforced
MEDIUM 00:50:56:aa:00:04  EDR connector 7.1.0 below 8.0.0
MEDIUM 00:50:56:aa:00:04  MDM last check-in 2026-11-02 - compliance flag is stale
total 10: HIGH=7, MEDIUM=3, LOW=0
rc=1

$ python3 -m pytest -q -p no:cacheprovider
4 passed in 0.03s
```

## 11. Troubleshooting Scenarios

| # | Injected gap (in the data) | Device | Failing control |
|---|---|---|---|
| 1 | Unknown device with employee access | 00:50:56:cc:00:09 | authorization default/catch-all |
| 2 | NonCompliant with full access | lina laptop | rule order / missing posture condition |
| 3 | Mobile non-compliant allowed | rana phone | MDM compliant attribute not used |
| 4 | Stale Compliant (9 days) | omar laptop | posture reassessment off |
| 5 | Silent connector since October, old version, stale MDM | sami laptop (WS-DEV-04) | EDR health monitoring, update policy |
| 6 | macOS without EDR and encryption | lina laptop | MDM compliance policy scope |

Tool fault to try: change the join to MAC only (remove the serial fallback) and explain which device you would
mis-report if a laptop's dock MAC differs from the MDM MAC.

## 12. Final Solution

The 10 findings in section 10 are the complete answer set. Fixes: ordered authorization policy (task 4) with posture
and MDM compliance conditions and a deny/guest default; reassessment every 7 days; MDM compliance requires EDR +
encryption; EDR silent-connector alert and update policy. sami's laptop gets posture Unknown (redirect) today — correct
— but its EDR and MDM staleness show the device is likely off-policy or rebuilt; reimage or re-enrol.

## 13. Lessons Learned

- Each source is partial: MDM knows ownership, ISE knows access, EDR knows protection. Truth needs all three.
- "Compliant" is a timestamped claim; enforce reassessment and freshness.
- Most posture/MDM failures are **authorization policy** failures, not agent failures.
- Automate the correlation and make HIGH findings fail a pipeline or open a ticket.

## 14. Cleanup and Reset

1. Delete your edited CSV copies and `scripts/__pycache__`.
2. If you used real exports, delete them — they contain personal data (users, device identifiers).
