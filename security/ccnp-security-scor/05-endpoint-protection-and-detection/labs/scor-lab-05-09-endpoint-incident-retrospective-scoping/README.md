# Lab 05-09 — Endpoint Incident End to End: Retrospective Detection, Scoping and Policy Defects

| Item | Value |
|---|---|
| Lab ID | `scor-lab-05-09-endpoint-incident-retrospective-scoping` |
| Track / Module | Security — CCNP Security SCOR — [05 Endpoint Protection and Detection](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Expert |
| Estimated time | 240 minutes |
| Platforms | Any analyst workstation; optional Wazuh lab (05-01) and Secure Endpoint evaluation |
| Requirements | Python 3.10+, PyYAML, pytest (free) |
| Exam mapping | CCNP Security SCOR 350-701 v2.0 — 5.1, 5.4, 5.5, 5.6 |
| Validation status | Static review — `incident_scope.py` and its 4 tests were run here on synthetic data (section 10 is real output) |

## 1. Objective

- Read an EDR event stream as a **story**: delivery → execution → drop → command-and-control → retrospective conviction.
- Use **retrospective security**: the cloud re-scores files after they were seen; a hash that was *Unknown* yesterday
  can be *Malicious* today, and the connector acts on the files it still sees.
- **Scope** with prevalence and file trajectory: every computer that saw each hash, what it did there.
- Choose containment per host: **isolate**, **remove**, **monitor**.
- Find the **policy defects** (engine modes, exclusions, outbreak lists, isolation) and write the corrected policy.

**Success criteria (measurable):** `pytest -q` prints `4 passed`; your host table matches section 12 (1 isolate,
1 remove, 1 monitor); you list all five policy findings; your corrected Finance policy makes `review()` return an empty
list (`test_corrected_policy_is_clean`); your report explains why WS-FIN-22 shows *Quarantine Failure* but WS-HR-05
*Threat Quarantined* for the same hash.

## 2. Scenario

Finance asked for "fewer pop-ups", so last quarter an engineer moved the Finance group to an audit-only policy and
excluded the Temp folder and the in-house `invoice_tool.exe`. On 28 December a look-alike `invoice_tool.exe` arrived by
web download and by e-mail. Nothing was blocked. On 29 December the loader it dropped was convicted retrospectively.
You lead the response.

> **Legal/ethics:** the data set is synthetic. If you reproduce it on the Wazuh lab, use EICAR and the benign
> `simulate_activity.sh` from lab 05-01 only, on lab VMs you own.

## 3. Required Devices

| Device | Role | Suggested image | Free option | Qty |
|---|---|---|---|---|
| SOC-WS | Analyst workstation | Ubuntu 24.04 + Python 3 | Yes | 1 |
| Wazuh lab | Optional telemetry reproduction | lab 05-01 topology | Yes | 0–1 |
| Secure Endpoint console | Optional comparison with Device/File Trajectory | Evaluation / dCloud, if offered to you | Evaluation only | 0–1 |

## 4. Topology

```mermaid
flowchart LR
    W["web download"] --> F22["WS-FIN-22<br/>Finance-Audit"]
    M["e-mail attachment"] --> F31["WS-FIN-31<br/>Finance-Audit"]
    T["Teams file share"] --> H05["WS-HR-05<br/>Protect"]
    F22 -->|"invoice_tool.exe executes<br/>drops svc_update.exe"| C2["203.0.113.66:443"]
    CLOUD["Secure Endpoint cloud<br/>retrospective conviction 29 Dec"] -.-> F22
    CLOUD -.-> H05
```

## 5. IP Addressing Table

| Item | Address | Note |
|---|---|---|
| Finance / HR endpoints | 10.0.10.0/24 | synthetic |
| Isolation allow-list (Protect) | 10.0.100.10 (IR server), 10.0.100.53 (DNS) | keep during isolation |
| Command-and-control | 203.0.113.66 | documentation range |

## 6. VLAN Table

Not applicable — analysis lab.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/events.json](data/events.json) | Synthetic event stream (10 events, 3 hosts, 2 hashes) |
| [configs/policies.yaml](configs/policies.yaml) | Lab representation of the two policies and exclusion sets |
| [scripts/incident_scope.py](scripts/incident_scope.py), [scripts/test_incident_scope.py](scripts/test_incident_scope.py) | Timeline, prevalence, host actions, policy review; tests |

## 8. Implementation Steps

**Task 1 — Timeline by hand first.** Read `events.json` and draw the chain for WS-FIN-22 (parent → child). Mark which
events prove **execution** (Executed Malware, process network connection) and which only prove **presence**.

**Task 2 — Run the tool.** `cd scripts && python3 incident_scope.py ../data/events.json ../configs/policies.yaml`;
then `python3 -m pytest -q`.

**Task 3 — Explain the retrospective events.** Why did both hosts get *Retrospective Detection* at 06:00 on 29 Dec?
Why could WS-HR-05 quarantine the file and WS-FIN-22 not? (Finance policy: audit-mode file conviction and the Temp
exclusion; the connector reports the conviction but does not act.) In the real console, open **File Trajectory** for
the loader hash and **Device Trajectory** for WS-FIN-22 and compare with the tool's output.

**Task 4 — Containment decisions (fill, then check section 12).**

| Host | Executed? | Artefacts present? | C2? | Action |
|---|---|---|---|---|
| WS-FIN-22 | | | | |
| WS-FIN-31 | | | | |
| WS-HR-05 | | | | |

Note the blocker: Finance-Audit has isolation disabled — fix the policy (or move WS-FIN-22 to an isolation-enabled
group) before you can isolate from the console; meanwhile block 203.0.113.66 at the firewall/SSE.

**Task 5 — Eradicate and block.** Add both hashes to the simple custom detection list, attach the list to every
policy, add 203.0.113.66 to the network IP block list, submit the first-stage file to Secure Malware Analytics
(lab 05-07) for indicators, and hunt for the indicators on all hosts (Orbital / osquery query from lab 05-02).

**Task 6 — Fix the policy.** Edit a copy of `policies.yaml` so Finance-Audit becomes a protect policy: engines in
protect/quarantine/block, remove the Temp and process exclusions (replace with a **signed-publisher / exact path**
exclusion for the real in-house tool if it is truly needed), attach `LAB-SOC-BLOCK`, enable isolation with the IR
allow-list. Re-run the review and the tests.

## 9. Verification

| Check | Expected |
|---|---|
| `pytest -q` | 4 passed |
| HOST ACTIONS | WS-FIN-22 ISOLATE, WS-FIN-31 REMOVE, WS-HR-05 MONITOR |
| POLICY FINDINGS on the original | 5 findings, all for Finance-Audit |
| POLICY FINDINGS after task 6 | none |

## 10. Expected Output

Real output captured here:

```text
$ python3 incident_scope.py ../data/events.json ../configs/policies.yaml
TIMELINE
  12-28T08:02 WS-FIN-22  Threat Detected         invoice_tool.exe  C:\Users\nora\Downloads\invoice_tool.exe
  12-28T08:02 WS-FIN-22  Executed Malware        invoice_tool.exe  C:\Users\nora\Downloads\invoice_tool.exe
  12-28T08:03 WS-FIN-22  Created file            svc_update.exe    C:\Users\nora\AppData\Local\Temp\svc_update.exe
  12-28T08:03 WS-FIN-22  Network connection      svc_update.exe    203.0.113.66:443
  12-28T09:15 WS-FIN-31  Created file            invoice_tool.exe  C:\Users\omar\Downloads\invoice_tool.exe
  12-28T10:40 WS-HR-05   Created file            svc_update.exe    C:\Users\lina\AppData\Local\Temp\svc_update.exe
  12-29T06:00 WS-FIN-22  Retrospective Detection svc_update.exe    W32.Lab.Loader
  12-29T06:00 WS-HR-05   Retrospective Detection svc_update.exe    W32.Lab.Loader
  12-29T06:00 WS-HR-05   Threat Quarantined      svc_update.exe    C:\Users\lina\AppData\Local\Temp\svc_update.exe
  12-29T06:00 WS-FIN-22  Quarantine Failure      svc_update.exe    C:\Users\nora\AppData\Local\Temp\svc_update.exe
PREVALENCE
  111111111111... on 2 host(s): WS-FIN-22, WS-FIN-31
  222222222222... on 2 host(s): WS-FIN-22, WS-HR-05
HOST ACTIONS
  WS-FIN-22  ISOLATE + forensic triage (executed, artefacts still present, C2 seen)
  WS-FIN-31  REMOVE file + scan (present, not executed)
  WS-HR-05   MONITOR (quarantined / no artefact left)
POLICY FINDINGS
  - Finance-Audit: engines in audit mode: file_conviction_mode, process_protection, malicious_activity_protection, script_protection, exploit_prevention
  - Finance-Audit: exclusion Finance-Custom path 'C:\Users\*\AppData\Local\Temp' covers incident files (2 events)
  - Finance-Audit: exclusion Finance-Custom process 'invoice_tool.exe' covers incident files (3 events)
  - Finance-Audit: no simple custom detection list attached - SOC hash blocks never reach this group
  - Finance-Audit: endpoint isolation disabled - cannot contain from the console

$ python3 -m pytest -q -p no:cacheprovider
4 passed in 0.05s
```

## 11. Troubleshooting Scenarios

Injected defects (the "faults" of this lab are in the policy and in analyst shortcuts):

| # | Fault | How it shows | Where |
|---|---|---|---|
| 1 | All engines in audit | detections without quarantine/block | policy |
| 2 | Path exclusion `C:\Users\*\AppData\Local\Temp` | dropped loader not scanned/acted on | exclusion set |
| 3 | Process exclusion by **name** `invoice_tool.exe` | any file with that name is trusted | exclusion set |
| 4 | No simple custom detection list on Finance | SOC hash block never applies there | policy |
| 5 | Isolation disabled | console cannot isolate WS-FIN-22 | policy |
| 6 | Analyst shortcut: "WS-HR-05 quarantined it, done" | WS-FIN-22 and WS-FIN-31 missed | scoping |

## 12. Final Solution

| Host | Executed? | Present? | C2? | Action |
|---|---|---|---|---|
| WS-FIN-22 | yes | yes (quarantine failed) | yes, 203.0.113.66:443 | isolate (after enabling isolation) + forensic triage + reimage decision |
| WS-FIN-31 | no | yes (first-stage file) | no | remove + full scan; user awareness |
| WS-HR-05 | no evidence | no (quarantined) | no | monitor; confirm no persistence |

Policy fix: Finance gets the Protect settings; exclusions only by exact path + signer for the real in-house tool;
`LAB-SOC-BLOCK` attached; isolation on with allow-list 10.0.100.10, 10.0.100.53. WS-HR-05 succeeded because its policy
quarantines retrospectively and has no Temp exclusion; WS-FIN-22 failed because Finance was audit-only with the folder
excluded.

## 13. Lessons Learned

- EDR value is in the **after**: retrospective verdicts, trajectory and prevalence scope the incident.
- "Audit for comfort" and broad exclusions are the root cause of many endpoint breaches.
- Process exclusions by name are trivially abused; prefer signer + exact path, reviewed regularly.
- Prepare containment (isolation enabled, allow-lists, lists attached) **before** the incident.

## 14. Cleanup and Reset

1. Delete your edited copy of `policies.yaml` and `scripts/__pycache__`.
2. Optional real tenant: restore lab group policies, remove lab hashes from lists, stop any isolation.
