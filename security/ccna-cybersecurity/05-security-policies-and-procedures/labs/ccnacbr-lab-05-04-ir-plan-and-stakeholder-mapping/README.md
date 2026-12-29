# Lab 05-04 — NIST SP 800-61 Incident Response Plan, Phase Mapping and Stakeholder RACI

| Item | Value |
|---|---|
| Lab ID | `ccnacbr-lab-05-04-ir-plan-and-stakeholder-mapping` |
| Track / Module | Security — CCNA Cybersecurity — [05 Security Policies and Procedures](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | Python 3 anywhere; optional Windows VM on VirtualBox, VMware Workstation, Hyper-V, GNS3 or CML |
| Requirements | Python 3; optional Windows 11 / Server 2022 evaluation with Defender — all free |
| Exam mapping | CCNA Cybersecurity 200-201 v1.2 — 5.2, 5.3, 5.4.a–d, 5.5.a–d |
| Validation status | Static review — `ir_plan_check.py` was run on the starter and answer-key files (section 10); the optional Windows EICAR steps were not executed |

## 1. Objective

- List the elements NIST SP 800-61 Rev. 2 expects in an incident response **policy**, **plan** and **procedures**, and write the plan elements for an organisation.
- Place incident-handling activities in the correct life-cycle phase: preparation; detection and analysis; containment, eradication and recovery; post-incident activity.
- Map stakeholders (internal and external, including CMMC/DFARS reporting duties) to each phase with a RACI matrix.
- Apply the whole process to one harmless event and record each decision with a timestamp.

## 2. Scenario

Harbor Health Partners (fictional) has a SOC but no written incident response plan; its new
research unit also holds a US Department of Defense grant, so CMMC and DFARS 252.204-7012
incident-reporting duties apply to that enclave. The CISO wants: (1) a plan that covers every
NIST plan element, (2) a RACI matrix that the board can read, and (3) proof that the process
works on a real — if harmless — event: an antivirus detection of the EICAR test file.

## 3. Required Devices

| Device | Role | Suggested image | Licence | Qty |
|---|---|---|---|---|
| SOC01 | Analyst workstation | Any OS with Python 3.10+ | Free | 1 |
| WS01 (optional) | Event source | Windows 11 Enterprise evaluation with Microsoft Defender | Free 90-day evaluation | 0–1 |
| LAB-NET | Isolated segment | Hypervisor internal network | — | 1 |

## 4. Topology

```mermaid
flowchart LR
    SOC01["SOC01 analyst<br/>172.20.99.10"] --- N(("LAB-NET<br/>172.20.99.0/24"))
    WS01["WS01 Windows 11<br/>172.20.99.41<br/>Defender"] --- N
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| SOC01 | ens3 | 172.20.99.10/24 | Analyst |
| WS01 | Ethernet | 172.20.99.41/24 | Optional event source |

## 6. VLAN Table

Not applicable — one isolated segment.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/ir-plan-template.md](data/ir-plan-template.md) | Plan skeleton: one heading per NIST plan element, TODO prompts |
| [data/raci-matrix.csv](data/raci-matrix.csv) | Starter RACI with deliberate gaps |
| [data/phase-cards.csv](data/phase-cards.csv) | Fifteen activities to sort into phases |
| [scripts/ir_plan_check.py](scripts/ir_plan_check.py) | Checks plan completeness, RACI rules and card answers |
| [data/answer-key/](data/answer-key/) | Example plan, solved RACI and card key — open only after Task 4 |

## 8. Implementation Steps

**Task 1 — Policy, plan, procedure (5.2).** In your notes, separate the three documents: the **policy** says
*what* and *who has authority* (management commitment, purpose, scope, definitions, roles and authority,
severity ratings, performance measures, reporting forms); the **plan** says *how the capability is built and
run* (the eight elements in the template); **procedures** are step-by-step SOPs and playbooks. Run the
checker on the empty template to see the gaps:

```bash
python3 scripts/ir_plan_check.py --plan data/ir-plan-template.md
```

**Task 2 — Write the plan (5.2).** Copy the template to `my-ir-plan.md` and replace every TODO with
organisation-specific text (at least 12 words per element). Re-run the checker until all eight elements pass.

**Task 3 — Sort the phase cards (5.4.a–d).** Fill the `your_phase` column of a copy of `phase-cards.csv` with
`preparation`, `detection_and_analysis`, `containment_eradication_recovery` or `post_incident`, then:

```bash
cp data/phase-cards.csv my-cards.csv   # edit my-cards.csv
python3 scripts/ir_plan_check.py --cards my-cards.csv --key data/answer-key/phase-cards-solution.csv
```

Discuss the two cards most often misplaced: memory/disk acquisition belongs to *containment* in SP 800-61 Rev. 2
(evidence gathering is described there, because you collect before you change the host), and evidence
retention belongs to *post-incident activity*.

**Task 4 — Complete the RACI (5.5.a–d).** Copy `raci-matrix.csv` to `my-raci.csv` and fill every blank with
R (does the work), A (owns the outcome — exactly one per phase), C (consulted) or I (informed). Consider:
who must be informed by law or contract (law enforcement, regulators, and for the DoD enclave the DoD
through the DFARS 252.204-7012 rapid-reporting process within 72 hours of discovery); which internal roles
CMMC expects to exist for the Incident Response practices (an operational capability that is tracked,
reported and tested). Check:

```bash
python3 scripts/ir_plan_check.py --raci my-raci.csv
```

**Task 5 — Apply the process to an event (5.3).** On WS01 (optional, or use the narrative in section 10):

1. *Preparation check:* confirm Defender real-time protection is on: `Get-MpComputerStatus | Select-Object RealTimeProtectionEnabled, AntivirusSignatureLastUpdated`.
2. *Event:* in Edge on WS01, download the EICAR test file from <https://www.eicar.org/download-anti-malware-testfile/>. Defender blocks it. Note the time.
3. *Detection and analysis:* collect the detection: `Get-MpThreatDetection | Select-Object InitialDetectionTime, ThreatID, ActionSuccess, Resources` and `Get-WinEvent -LogName 'Microsoft-Windows-Windows Defender/Operational' -MaxEvents 20 | Where-Object Id -in 1116,1117`. Decide: is this an *event* or an *incident*? (A blocked test file on a lab VM with a known cause is an event; the same detection on a clinic PC from an unknown download would be an incident to analyse.) Assign a category and severity using your plan.
4. *Containment, eradication, recovery:* document what would be done for a real detection (isolate host via EDR or switch port, confirm quarantine, full scan, check for other hosts with the same file hash).
5. *Post-incident:* write three lines of lessons learned and compute time from download to detection and from detection to your "close" decision.

**Task 6 — Compare with the answer key.** Run the checker on your files, then read `data/answer-key/` and
note every difference you would defend and every one you would change.

## 9. Verification

| Check | Command / evidence | Proves |
|---|---|---|
| Plan | `--plan my-ir-plan.md` reports `8/8 elements complete` | 5.2 |
| Cards | `--cards ... --key ...` reports at least 13/15, with written reasons for misses | 5.4.a–d |
| RACI | `--raci my-raci.csv` reports OK for all four phases | 5.5.a–d |
| Event record | Timestamped record through all four phases, with the event/incident decision | 5.3 |

## 10. Expected Output

Actual output on the starter files (truncated after the first card line):

```text
  plan: INCOMPLETE 'Mission' (14 words, TODO=True)
  plan: INCOMPLETE 'Strategies and Goals' (13 words, TODO=True)
  ...
plan ir-plan-template.md: 0/8 elements complete
  raci preparation                       no role for: External: law enforcement; External: regulator or contracting authority (e.g. DoD via DFARS 252.204-7012)
  raci detection_and_analysis            no role for: Legal counsel; Physical security / facilities; External: regulator or contracting authority (e.g. DoD via DFARS 252.204-7012)
  raci containment_eradication_recovery  no role for: IR lead (CSIRT manager); Public affairs / communications
  raci post_incident                     no role for: Human resources; External: law enforcement; External: regulator or contracting authority (e.g. DoD via DFARS 252.204-7012)
  card: 'Maintain a jump kit with a forensic laptop and write blockers' -> '(blank)' (expected preparation)
cards: 0/15 correct
RESULT: 27 problem(s)
```

Actual output on the answer-key files:

```text
plan ir-plan-example.md: 8/8 elements complete
  raci preparation                       OK
  raci detection_and_analysis            OK
  raci containment_eradication_recovery  OK
  raci post_incident                     OK
cards: 15/15 correct
RESULT: PASS
```

Representative Defender evidence on WS01 (Task 5):

```text
PS> Get-MpThreatDetection | Select-Object InitialDetectionTime, ThreatID, ActionSuccess
InitialDetectionTime   ThreatID ActionSuccess
--------------------   -------- -------------
12/28/2026 10:14:07 AM   2147519003          True
```

Example event record (Task 5):

| Time (UTC) | Phase | Record |
|---|---|---|
| 10:14:05 | — | User downloads `eicar.com` (test) |
| 10:14:07 | Detection | Defender event 1116, then 1117 (action taken: quarantine) |
| 10:16 | Analysis | Known test file, lab VM, no other hosts with the hash → *event*, not incident; severity: informational |
| 10:18 | Containment/eradication/recovery | None needed — quarantine confirmed (`ActionSuccess True`); would isolate if unknown |
| 10:25 | Post-incident | Time to detect 2 s; time to close 11 min; lesson: alert forwarding to the SIEM was not configured |

## 11. Troubleshooting Scenarios

**Fault A — RACI phase shows `2 Accountable (need exactly 1)`.** *Inject:* set both the CISO and the IR lead
to `A` for containment. *Root cause:* shared accountability means nobody can make the final call during an
outage. *Fix:* one A per phase; the other becomes R or C.

**Fault B — the plan check still fails after you removed every TODO.** *Symptom:* `INCOMPLETE ... (6 words,
TODO=False)`. *Root cause:* the element is too thin to be usable. *Fix:* write concrete content (names, times, numbers).

**Fault C — `KeyError: 'containment_eradication_recovery'`.** *Root cause:* a renamed CSV column or a spreadsheet
program that added a BOM or changed the delimiter. *Fix:* keep the header exactly as supplied; save as UTF-8 CSV with commas.

**Fault D — Defender does not detect the EICAR download.** Real-time protection disabled, a lab exclusion, or
the file was saved inside an archive with scanning of archives turned off. Check `Get-MpPreference | Select ExclusionPath`.

## 12. Final Solution

The answer key in [data/answer-key/](data/answer-key/) holds an example plan that passes all eight elements,
a RACI with exactly one Accountable per phase and a role for every stakeholder in every phase, and the
card-sort key. A complete submission also has a timestamped event record through all four phases.

## 13. Lessons Learned

- The plan is not the procedure: the plan defines the capability; playbooks tell an analyst what to type.
- Every phase needs one accountable owner; ambiguity costs the most time during containment.
- External duties (law enforcement, regulators, DoD rapid reporting for CMMC-covered contracts) belong in the plan *before* an incident.
- Not every event is an incident; the decision and its reason must be written down.
- Metrics are only possible if every phase records timestamps.

## 14. Cleanup and Reset

1. Delete `my-ir-plan.md`, `my-cards.csv`, `my-raci.csv` (or keep them as your record).
2. WS01: `Remove-MpThreat` to clear the quarantined test file, delete the download folder copy if any, or revert the VM checkpoint.
