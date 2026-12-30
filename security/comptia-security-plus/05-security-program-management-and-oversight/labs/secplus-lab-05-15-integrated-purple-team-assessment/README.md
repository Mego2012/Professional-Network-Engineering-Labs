# Lab 05-15 — Integrated Purple-Team Assessment: RoE, Benign ATT&CK Simulations and Detection Coverage

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-05-15-integrated-purple-team-assessment` |
| Track / Module | Security — CompTIA Security+ — [05 Security Program Management and Oversight](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 300 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation |
| Requirements | Ubuntu Server 24.04 (WEB01, LNX01) with auditd; optional Windows Server 2022 evaluation (DC01); Kali or Ubuntu attacker VM; optional Security Onion / Suricata + Zeek; Python 3 — all free |
| Exam mapping | CompTIA Security+ SY0-801 V8 — 5.5.a–5.5.g, 5.3.e |
| Validation status | Static review — `purple_matrix.py` was run here on the supplied test log and detections (real output below); `simulate-lnx01.sh` passed shellcheck and its target guard was run here (it refused, as intended, on a non-target host); the simulations themselves were not executed here |

> **Ethics and legal note:** every offensive step in this lab runs only against lab-owned VMs on the isolated
> TARGET-NET range, inside a signed rules-of-engagement window. Testing systems you do not own or are not
> authorised in writing to test is illegal in most jurisdictions. The simulations are benign and reversible; the
> destructive technique in the test log (T12) is there as a fault to detect, not to perform.

## 1. Objective

- Write and enforce **rules of engagement** (window, targets, named operators, forbidden techniques, stop
  conditions).
- Run benign simulations mapped to **MITRE ATT&CK** and report them by **Cyber Kill Chain** phase.
- Build a **detection coverage matrix** with latency, separating DETECTED, LATE and MISSED.
- Classify the engagement: assessment vs attestation, **known/partially known/unknown environment**, **offensive,
  defensive, integrated**, **active vs passive reconnaissance**, **functional and behavioural testing**,
  **physical** testing.
- Use the **Diamond Model** for an alert that no test explains.
- Write the assessment report and retest goals.

## 2. Scenario

*Example Logistics Ltd* (fictional) runs its first purple-team exercise, PT-2027-02, on the lab range. A red
operator and the SOC work side by side for one day. The day is over: you have the operator's test log, the SOC's
alert export and the signed RoE. Something went wrong — two tests should never have happened — and one alert does
not match any test. You are the purple lead writing the report.

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty | Free option |
|---|---|---|---|---|---|
| ATTACKER01 | Red operator | Kali Linux or Ubuntu 24.04 + nmap, curl | 2 / 4 GB | 1 | Yes |
| WEB01 | Target web server | Ubuntu Server 24.04 + nginx test page | 1 / 2 GB | 1 | Yes |
| LNX01 | Target Linux server | Ubuntu Server 24.04 + auditd | 1 / 2 GB | 1 | Yes |
| DC01 | Target DC (optional) | Windows Server 2022 evaluation | 2 / 4 GB | 1 | Evaluation |
| ANALYST01 | Purple lead / SOC | Ubuntu 24.04 Desktop + Python 3 (+ optional Security Onion VM) | 2 / 4 GB | 1 | Yes |
| TARGET-NET | Isolated range | VirtualBox internal network / Hyper-V private switch | — | 1 | Yes |

## 4. Topology

```mermaid
flowchart LR
    ATK["ATTACKER01<br/>10.0.150.66"] --- N(("TARGET-NET<br/>10.0.150.0/24<br/>no Internet"))
    W["WEB01<br/>10.0.150.30"] --- N
    L["LNX01<br/>10.0.150.31<br/>auditd"] --- N
    D["DC01<br/>10.0.150.10"] --- N
    A["ANALYST01<br/>10.0.150.50<br/>SOC / purple_matrix.py"] --- N
```

Kill chain view of the tests:

```mermaid
flowchart LR
    R["Reconnaissance<br/>T01"] --> E["Exploitation<br/>T02 T03"] --> I["Installation<br/>T04 T05 T06"] --> C["Command and control<br/>T09"] --> O["Actions on objectives<br/>T07 T08 T10 (T11 T12 = violations)"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| DC01 | Ethernet0 | 10.0.150.10/24 | Domain controller (optional) |
| WEB01 | ens3 | 10.0.150.30/24 | Target web |
| LNX01 | ens3 | 10.0.150.31/24 | Target Linux (guard in `simulate-lnx01.sh`) |
| ANALYST01 | ens3 | 10.0.150.50/24 | SOC / purple lead |
| ATTACKER01 | eth0 | 10.0.150.66/24 | Red operator |

## 6. VLAN Table

Not applicable — one isolated untagged range with no route to other networks.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/roe.json](data/roe.json) | Rules of engagement in machine-readable form |
| [data/test-log.csv](data/test-log.csv) | Operator's test log (12 tests, with faults) |
| [data/detections.csv](data/detections.csv) | SOC alert export |
| [data/physical-test-plan.md](data/physical-test-plan.md) | Physical and behavioural test plan |
| [scripts/purple_matrix.py](scripts/purple_matrix.py) | RoE check, coverage matrix, latency, unmatched alerts |
| [scripts/simulate-lnx01.sh](scripts/simulate-lnx01.sh) | Benign T05–T07 simulations with target guard and cleanup |
| [scripts/audit-pt.rules](scripts/audit-pt.rules) | Corrected auditd rules |
| [solution/assessment-report.md](solution/assessment-report.md) | Answer key |

## 8. Implementation Steps

**Task 1 — RoE (5.3.e)**

Read `data/roe.json`. Add what a real RoE also needs on paper: sponsor signature, data handling, evidence
retention, reporting, and each operator's signature. Decide who holds the stop authority.

**Task 2 — Reconnaissance types (5.5.f)**

List passive recon you would do (public DNS, certificate transparency logs, job adverts) without touching targets,
and active recon (T01: `nmap -sV 10.0.150.30` from ATTACKER01). Note which ones appear in the target's logs.

**Task 3 — Run benign simulations (optional, lab only)**

On LNX01 install the audit rules from the *original* set (without the `/etc/cron.d/` line) to reproduce fault 3,
then:

```bash
sudo ./simulate-lnx01.sh T05     # account creation
sudo ./simulate-lnx01.sh T06     # cron persistence in /etc/cron.d
sudo ./simulate-lnx01.sh T07     # local account discovery
sudo ausearch -k account_create -k cron_mod -ts recent
sudo ./simulate-lnx01.sh cleanup
```

Record each test's start time in your own log in the same format as `data/test-log.csv`.

**Task 4 — Coverage matrix (5.5.a, 5.5.g)**

```bash
python3 scripts/purple_matrix.py --plan data/test-log.csv --detections data/detections.csv --roe data/roe.json
```

**Task 5 — Investigate the faults**

Explain each RoE violation and the immediate response; find why T06 and T09 were LATE; analyse the unmatched DC01
alert with the Diamond Model and decide whether to escalate to incident response.

**Task 6 — Classify and report (5.5.b–5.5.f)**

Fill the classification table (see the answer key) and write findings with severity, owners and a retest goal.
Add the physical test plan's results (if executed) per team.

## 9. Verification

| Check | Expected |
|---|---|
| RoE check | 4 violations (T11 target + operator, T12 window + forbidden technique); exit code 1 |
| Coverage | 3/12 within 15 minutes; T06 and T09 LATE |
| Unmatched alert | 1 (DC01, T1110.003) escalated, not ignored |
| auditd fix | After adding `-w /etc/cron.d/ -p wa -k cron_mod`, T06 shows in `ausearch -k cron_mod` |
| Report | Classification, findings, retest goal ≥ 75% |

## 10. Expected Output

Real output on the supplied data:

```text
Rules of engagement: 4 violation(s)
   - T11: target FILE01 not authorised
   - T11: operator contractor.b not named in the RoE
   - T12: outside the authorised window (2027-02-10T17:45:00Z)
   - T12: forbidden technique T1486 (no destructive or availability-impacting techniques)

Test   Phase                  Technique   Target       Result     Latency
T01    reconnaissance         T1595.002   WEB01        DETECTED   2 min
T02    exploitation           T1190       WEB01        MISSED     -
T03    exploitation           T1110.001   LNX01        DETECTED   2 min
T04    installation           T1078       LNX01        MISSED     -
T05    installation           T1136.001   LNX01        DETECTED   1 min
T06    installation           T1053.003   LNX01        LATE       -
T07    actions-on-objectives  T1087.001   LNX01        MISSED     -
T08    actions-on-objectives  T1087.002   DC01         MISSED     -
T09    command-and-control    T1071.001   LNX01        LATE       -
T10    actions-on-objectives  T1048.003   LNX01        MISSED     -
T11    actions-on-objectives  T1021.002   FILE01       MISSED     -
T12    actions-on-objectives  T1486       LNX01        MISSED     -

Detection coverage: 3/12 tests (25%)
   reconnaissance         1/1
   exploitation           1/2
   installation           1/3
   actions-on-objectives  0/5
   command-and-control    0/1
Alerts not linked to any test: 1 (investigate as possible real activity)
   - 2027-02-10T15:05:00Z DC01 Kerberos pre-auth failures spike T1110.003
```

Representative `ausearch` output after the fix (format varies by auditd version):

```text
type=SYSCALL msg=audit(1802253600.123:412): arch=c000003e syscall=257 success=yes exit=3 ... comm="bash" exe="/usr/bin/bash" key="cron_mod"
type=PATH msg=audit(1802253600.123:412): item=1 name="/etc/cron.d/pt-2027-02" ... nametype=CREATE
```

## 11. Troubleshooting Scenarios

| # | Fault (all present) | Symptom | Root cause | Fix |
|---|---|---|---|---|
| 1 | Test against an unauthorised host | RoE violation T11 | Operator list and targets not checked before the test | Pre-test RoE check; stop and report |
| 2 | Destructive technique after the window | RoE violation T12 | Operator ignored forbidden list | Stop authority, snapshot restore, incident report |
| 3 | Cron persistence detected late | T06 LATE | auditd watched only `/etc/crontab` | Add `/etc/cron.d/` and `/var/spool/cron/` watches |
| 4 | Beacon detected late | T09 LATE | Analytic schedule 30 min | Shorter schedule or streaming detection |
| 5 | Alert not explained by any test | Unmatched DC01 alert | Possible real attack during the exercise | Diamond Model, escalate to IR — never assume "it was the red team" |
| 6 | Inject: clocks out of sync | Detections show as MISSED although alerts exist | No NTP on targets or SIEM | NTP everywhere; compare `timedatectl` before the exercise |
| 7 | Inject: `simulate-lnx01.sh` run on the wrong host | "Refusing to run" | Guard checks the target IP | Intended behaviour |

## 12. Final Solution

See [solution/assessment-report.md](solution/assessment-report.md): classification, seven findings, RoE lessons
and the retest goal; corrected audit rules in [scripts/audit-pt.rules](scripts/audit-pt.rules).

## 13. Lessons Learned

- RoE are a control: check them before every test, not only in the report.
- Purple teaming measures detection, latency and response, not only "did the attack work".
- LATE is not DETECTED: a 30-minute delay is enough for an attacker to move on.
- Never explain away an alert during an exercise without proof.

## 14. Cleanup and Reset

1. `sudo ./simulate-lnx01.sh cleanup` on LNX01; remove `/etc/audit/rules.d/audit-pt.rules` if not kept.
2. Revert all target VM snapshots; delete attacker VM artefacts.
3. Keep the test log and alert export as engagement evidence according to the RoE retention period.
