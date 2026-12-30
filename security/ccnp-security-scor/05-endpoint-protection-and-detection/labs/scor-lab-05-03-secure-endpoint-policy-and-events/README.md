# Lab 05-03 — Secure Endpoint Fundamentals: Policies and Detection Events

| Item | Value |
|---|---|
| Lab ID | `scor-lab-05-03-secure-endpoint-policy-and-events` |
| Track / Module | Security — CCNP Security SCOR — [05 Endpoint Protection and Detection](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | VMware Workstation, VirtualBox or Hyper-V |
| Requirements | Python 3 + pytest, Ubuntu 24.04 + ClamAV (free); optional Secure Endpoint evaluation + Windows 11 evaluation VM |
| Exam mapping | CCNP Security SCOR 350-701 v2.0 — 5.5, 5.6 |
| Validation status | Static review — `interpret_events.py` and its tests were run here on synthetic events (section 10 is real output); console steps were written from documentation, not executed |

## 1. Objective

- Configure the Secure Endpoint building blocks: **groups**, **policies** per OS, **modes and engines**, **exclusion
  sets**, connector deployment.
- Explain the difference between **Audit**, **Protect** and **Triage**-style policies and when each is used.
- Run the EICAR test and read the resulting events: who, what file, which parent process, which policy, what action.
- Interpret the main event types — Threat Detected, Threat Quarantined, Executed Malware, Retrospective Detection,
  Vulnerable Application Detected — and choose the next action for each.

> **Legal/ethics:** EICAR only, on VMs you own.

**Success criteria (measurable):** `pytest -q` prints `4 passed`; your table in task 6 classifies the six events exactly
as section 12; (optional console) WIN-EP in group `Corp-Protect` shows *Threat Detected* + *Threat Quarantined* for the
EICAR file and the file is absent from Downloads; in `Corp-Pilot-Audit` only *Threat Detected* appears and the file
remains.

## 2. Scenario

Corp is rolling out Secure Endpoint. The pilot group runs an Audit policy for two weeks to find conflicts; production
gets Protect. On day one the SOC receives the event export in `data/events-export.json` and must explain why one host
"detected but did not stop" the test file, and what the retrospective event means.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| WIN-EP | Secure Endpoint connector (optional) | Windows 11 evaluation | Evaluation | 0–1 |
| LNX-EP | ClamAV audit/protect analogue, Python analysis | Ubuntu 24.04 | Yes | 1 |
| Secure Endpoint console | Policy and events (optional) | Evaluation / dCloud, if offered to you | Evaluation only | 0–1 |

## 4. Topology

```mermaid
flowchart LR
    WIN["WIN-EP 10.0.10.51<br/>Secure Endpoint connector"] -->|"HTTPS to the regional cloud"| CON["Secure Endpoint console<br/>groups, policies, events"]
    CON -->|"API /v1/events export"| DATA["data/events-export.json"]
    DATA --> PY["interpret_events.py (LNX-EP 10.0.10.52)"]
    LNX["LNX-EP ClamAV audit vs protect"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| WIN-EP | eth0 | 10.0.10.51/24 | needs HTTPS to the Secure Endpoint cloud |
| LNX-EP | eth0 | 10.0.10.52/24 | analysis host |

## 6. VLAN Table

Not applicable — one flat lab segment.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/events-export.json](data/events-export.json) | Synthetic events (shape of API v1 `/v1/events` items) |
| [scripts/interpret_events.py](scripts/interpret_events.py), [scripts/test_interpret_events.py](scripts/test_interpret_events.py) | Event interpretation and tests |
| [configs/clamd-modes.conf](configs/clamd-modes.conf) | Audit vs protect in ClamAV terms |

## 8. Implementation Steps

**Task 1 — Design groups and policies (paper, then console).** Labels from the Secure Endpoint console at the time of
writing; check the user guide for your release.

| Group | Windows policy | Purpose |
|---|---|---|
| Corp-Pilot-Audit | based on the **Audit** template | detect and log only; find conflicts before enforcing |
| Corp-Protect | based on the **Protect** template | production enforcement |
| Corp-Servers | Protect-based with server exclusions | servers, with application exclusions |
| Corp-Triage | **Triage** template (aggressive) | hosts under investigation |

**Task 2 — Policy settings (Management > Policies > edit Windows policy).**

| Setting | Audit pilot | Protect |
|---|---|---|
| Modes and Engines — Files | Audit | Quarantine |
| Network (Device Flow Correlation) | Audit | Block |
| Malicious Activity Protection | Audit | Quarantine |
| Exploit Prevention, Script Protection, System Process Protection, Behavioral Protection | Audit | Block / Protect |
| Engines — TETRA (offline engine) | on | on |
| Exclusions | Cisco-maintained sets for the OS + custom set for the line-of-business app | same |
| Advanced — Administrative features | connector protection (password to stop/uninstall the connector) | on |
| Advanced — Endpoint Isolation | allow-list the management IPs you need during isolation | same |
| Outbreak Control lists | simple custom detections, application blocking, allowed applications, network block/allow lists | same |

Exclusion rules: exclude by the narrowest type (process or path for a specific application), never whole drives or
user folders; prefer Cisco-maintained exclusions; document owner and reason.

**Task 3 — Groups and deployment.** **Management > Groups**: create the groups and assign policies; **Management >
Download Connector**: choose the group, download the installer (the group and policy are embedded), install on WIN-EP.
Verify the computer appears under **Management > Computers** with the right group and policy serial.

**Task 4 — Test.** On WIN-EP create the EICAR file in Downloads (copy the 68-byte EICAR string into Notepad, save as
`invoice.com`). Then move WIN-EP to the Audit group, wait for the policy update, repeat.

**Task 5 — Open-source analogue.** On LNX-EP apply `clamd-modes.conf` with `OnAccessPrevention no` (audit) then `yes`
(protect) and repeat the EICAR test; compare log lines and whether the file remains.

**Task 6 — Interpret the export.** Without the script, classify each event in `events-export.json` (prevented / not
prevented / executed / retrospective / vulnerability) and write the next action. Then run:

```bash
cd scripts && python3 -m pytest -q && python3 interpret_events.py ../data/events-export.json
```

**Task 7 — Read an event like an analyst.** For event 1003 answer: Which user? Which parent process delivered the
file (outlook.exe → e-mail vector)? Which policy mode? Was it stopped? Where in the console would you go next (device
trajectory for WS-AUDIT-07, file trajectory for the SHA-256)?

## 9. Verification

| Check | Expected |
|---|---|
| `pytest -q` | 4 passed |
| Script output | WS-PROTECT-01 PREVENTED + VULNERABLE; WS-AUDIT-07 NOT PREVENTED + EXECUTED; WS-PROTECT-03 RETROSPECTIVE |
| Console (optional) Events, filter Computer = WIN-EP | Protect: Threat Detected + Threat Quarantined; Audit: Threat Detected only |
| `ls ~/Downloads` (LNX-EP) | protect mode: file moved; audit mode: file present |

## 10. Expected Output

Real output captured here:

```text
$ python3 interpret_events.py ../data/events-export.json
WS-PROTECT-01
  PREVENTED   invoice.com (Lab.EICAR-Test-File) via msedge.exe, policy protect
  VULNERABLE  legacyviewer.exe: LAB-CVE-0001 (8.8) -> patch, or block with application control until patched
WS-AUDIT-07
  NOT PREVENTED invoice.com: detected only (policy audit) -> move group to a Protect policy, quarantine manually, review trajectory
  EXECUTED    invoice.com run by cmd.exe -> isolate host, check trajectory for child activity
WS-PROTECT-03
  RETROSPECTIVE pdf-tools-setup.exe now Malicious -> file trajectory: which other hosts have 111111111111..., add to simple custom detection if not yet convicted everywhere

$ python3 -m pytest -q -p no:cacheprovider
4 passed in 0.01s
```

## 11. Troubleshooting Scenarios

**Fault 1 — "Detected but not quarantined" in production.** Break: assign `Corp-Protect` the Audit policy. Symptom:
production hosts show Threat Detected without Threat Quarantined. Diagnose: computer details show the policy name and
serial; event shows the policy. Fix: correct group→policy assignment; check the policy serial updated on the
connector.

**Fault 2 — EICAR never detected.** Break: add a custom path exclusion `C:\Users\*\Downloads\`. Symptom: no event at
all. Diagnose: policy → Exclusions; the file path matches. Fix: remove broad exclusions; exclusions are the most
common cause of silent misses.

**Fault 3 — Connector not in the expected group.** Break: install the connector downloaded for the default group.
Symptom: computer appears in the default group with its policy. Fix: move the computer (Management > Computers > Move
to group) and in future download the installer for the correct group.

## 12. Final Solution

| Event | Classification | Next action |
|---|---|---|
| 1001 + 1002 (WS-PROTECT-01) | Prevented (detected + quarantined) | none beyond review; user awareness |
| 1003 (WS-AUDIT-07) | Detected, not prevented (Audit) | quarantine, move host to Protect at the end of the pilot |
| 1004 (WS-AUDIT-07) | Executed malware | isolate, device trajectory, scope children/network |
| 1005 (WS-PROTECT-03) | Retrospective detection | file trajectory to find every host with the file; confirm cloud recall/quarantine; hunt |
| 1006 (WS-PROTECT-01) | Vulnerable application | patch or block with application control |

## 13. Lessons Learned

- Groups carry policies; a wrong group is a wrong policy.
- Audit mode is a temporary phase; it detects but does not protect.
- Parent process and file path tell you the delivery vector (browser vs e-mail client vs command shell).
- Retrospective detections are the cloud telling you about the past: always scope with trajectory.
- Exclusions must be narrow and owned.

## 14. Cleanup and Reset

1. Delete the EICAR file and empty quarantine on both endpoints.
2. In the console: uninstall the connector from WIN-EP (with the connector protection password), delete the lab groups
   and policies.
3. Revert `clamd.conf`; delete `scripts/__pycache__`; revert VM snapshots.
