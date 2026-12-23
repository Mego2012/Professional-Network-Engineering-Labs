# Lab 05-02 — Incident Response Policy, Plan and Procedures with Compliance Notification Duties

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-05-02-ir-plan-and-compliance-basics` |
| Track / Module | Security — CCST Cybersecurity — [05 Incident Handling](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 150 minutes |
| Platforms | Any workstation (VM or physical) with Python 3 |
| Requirements | Text editor, Python 3.10+, free NIST/GDPR/HHS reading; no lab images needed |
| Exam mapping | CCST Cybersecurity 100-160 — 5.3, 5.4 |
| Validation status | Static review — `notify_deadlines.py` was run here with the sample inputs; the document exercises are learner deliverables |

> **Not legal advice.** Notification rules are summarised for training. Real incidents need
> the current legal text and the organisation's counsel.

## 1. Objective

- Write an incident response **policy**, **plan** and two **procedures** for a small organisation and score them against the elements in NIST SP 800-61 Rev. 2 section 2.3.
- Place every IR activity in the life-cycle phase where it belongs (3.1 Preparation, 3.2 Detection and Analysis, 3.3 Containment, Eradication and Recovery, 3.4 Post-Incident Activity).
- Map the organisation's data sets to GDPR, HIPAA, PCI DSS, FERPA and FISMA and list who must be notified, by when, and what must be reported.
- Compute notification deadlines from a discovery time and run a 45-minute tabletop with a decision log.

## 2. Scenario

*Riverbend Community Clinic* (fictional, US-based) treats patients including some EU residents,
takes card payments, hosts student nurses from a partner university and runs a small research
grant system on behalf of a federal agency. It has never written an incident response document.
The board asks for a first version — short, approved and usable at 3 a.m. — and a check that
staff know which laws start a clock.

## 3. Required Devices

| Device | Role | Suggested image | Qty |
|---|---|---|---|
| ANALYST01 | Writing and running the deadline script | Ubuntu 24.04 Desktop VM, or your own computer with Python 3 | 1 |

Team of 2–4 recommended (one plays management/legal during the tabletop).

## 4. Topology

```mermaid
flowchart LR
    A["ANALYST01<br/>documents + notify_deadlines.py"] --> D["Deliverables:<br/>policy, plan, 2 procedures,<br/>compliance map, decision log"]
```

No network topology — this lab is a document and decision exercise.

## 5. IP Addressing Table

Not applicable — no network configuration in this lab.

## 6. VLAN Table

Not applicable — no network configuration in this lab.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/ir-templates.md](data/ir-templates.md) | Outlines for policy, plan and procedures |
| [data/nist-2-3-checklist.md](data/nist-2-3-checklist.md) | Scoring checklist (pass criteria included) |
| [data/data-inventory.csv](data/data-inventory.csv) | The clinic's data sets |
| [scripts/notify_deadlines.py](scripts/notify_deadlines.py) | Deadline calculator (training aid) |

## 8. Implementation Steps

**Task 1 — Policy, plan, procedures (5.4, NIST §2.3)**

1. Using [ir-templates.md](data/ir-templates.md), write the policy (≤ 2 pages). Be concrete in section 5: *the IR lead may disconnect any system from the network without prior approval when patient safety or regulated data is at risk*.
2. Write the plan (≤ 4 pages), including an external-communication table: regulator, card acquirer, insurer, law enforcement, partner university, federal agency, patients — who contacts them and through which channel.
3. Write PROC-01 *Suspected compromised workstation* and PROC-02 *Possible personal-data breach* as numbered checklists. Each step must say *who* does *what* with *which tool/form*.
4. Swap documents with another learner and score theirs with [nist-2-3-checklist.md](data/nist-2-3-checklist.md). Fix every item scored 0 in your own documents.

**Task 2 — Life-cycle placement (5.4, NIST §3.1–3.4)**

Sort these 16 activities into the four phases and justify any you place in two phases:
jump kit with forensic laptop; on-call rota; SIEM correlation rule fires; analyst checks whether an
alert is a false positive; prioritise by information impact; disconnect infected host; image the
disk before wiping; delete malware and disable compromised accounts; restore from clean backup;
monitor restored system for re-infection; lessons-learned meeting within two weeks; update
procedures; retain evidence per policy; awareness training; collect incident metrics; notify the
privacy officer.

**Task 3 — Compliance map (5.3)**

1. For each row in [data-inventory.csv](data/data-inventory.csv) decide which frameworks apply and why:
   - Patient records → HIPAA (PHI); GDPR for the EU residents' data.
   - Card payments → PCI DSS (even tokenised systems are in scope of the plan; Requirement 12.10).
   - Student nurse records → FERPA applies to the *university's* education records; the clinic handles them under agreement — check contract and state law.
   - Federal grant system → FISMA obligations flow to the clinic via the agency contract.
   - Staff HR files → state breach-notification law (bank details); not one of the five named frameworks.
2. Build a table: *framework — notify whom — deadline — content required — who decides*. Use the module README §6.

**Task 4 — Deadlines (5.3)**

1. Scenario A: ransomware on the EHR server discovered **2026-12-20 14:30 UTC**, 1 200 patients, at most 900 in one state, 40 EU residents:
   ```bash
   python3 scripts/notify_deadlines.py --discovered 2026-12-20T14:30:00+00:00 --frameworks gdpr hipaa --hipaa-individuals 1200 --hipaa-max-state 900
   ```
2. Scenario B: the grant system and the payment gateway logs show unauthorised access, discovered 2026-12-21 08:05 local time (UTC−05:00): run with `--frameworks fisma pci` and `--discovered 2026-12-21T08:05:00-05:00`.
3. Explain why the **discovery time** must be written in the ticket immediately, and what "awareness" means for GDPR (reasonable certainty that a breach occurred, not the first rumour).

**Task 5 — Mini tabletop (5.4)**

A facilitator reads the injects; the team answers using only its new documents and keeps a
decision log (time, decision, owner, document section used):

1. 09:00 — Help desk: "Three nurses can't open files; files end in `.lock`." (Which procedure? Severity?)
2. 09:20 — The EHR share is affected. (Containment choice? Who has authority? Evidence first?)
3. 10:00 — A note claims data was copied out. (Which frameworks now? Who starts the clocks? Discovery time?)
4. 13:00 — Backups are clean, restore will take 6 hours. (Recovery decisions; communication to patients and staff.)
5. Two weeks later — lessons learned. (Agenda, attendees, outputs, which documents change.)

## 9. Verification

| Check | Evidence | Proves |
|---|---|---|
| Documents complete | Checklist scored by a peer: every item ≥ 1, total ≥ 26 | Policy/plan/procedure elements (5.4) |
| Life cycle | 16 activities placed with justification | NIST §3.1–3.4 (5.4) |
| Compliance map | Table for all five data sets | GDPR/HIPAA/PCI/FERPA/FISMA impact (5.3) |
| Deadlines | Script output for scenarios A and B, discovery time recorded | Reporting and notification (5.3) |
| Tabletop | Decision log with section references | Plan usability (5.4) |

## 10. Expected Output

Scenario A (output produced by running the script here):

```text
Discovery (UTC): 2026-12-20T14:30:00+00:00   -- training aid, not legal advice
GDPR     Supervisory authority (Art. 33)                                2026-12-23T14:30:00+00:00
HIPAA    Affected individuals (no later than)                           2027-02-18T14:30:00+00:00
HIPAA    HHS Secretary (>= 500 individuals)                             2027-02-18T14:30:00+00:00
HIPAA    Prominent media in the state (> 500 residents)                 2027-02-18T14:30:00+00:00
GDPR     Data subjects if high risk (Art. 34)                           without undue delay (no fixed time)
```

Scenario B expected deadlines: FISMA 2026-12-21T14:05Z (1 h after 13:05Z), PCI planning value 2026-12-22T13:05Z.

Life-cycle placement (key): Preparation — jump kit, on-call rota, awareness training; Detection and
Analysis — SIEM rule, false-positive check, prioritisation, notify privacy officer; Containment,
Eradication and Recovery — disconnect, image disk, delete malware/disable accounts, restore,
monitor; Post-Incident — lessons learned, update procedures, retain evidence, metrics.

## 11. Troubleshooting Scenarios

**Fault A — "`--discovered must include a UTC offset`"** — a time without offset is ambiguous; always record incident times with time zone (or in UTC).

**Fault B — peer scores your policy 0 on P5 (authority)** — "IT will handle it" is not an authority statement. Name the role and the action it may take without further approval.

**Fault C — the team cannot decide who calls the regulator during the tabletop** — the plan's communication section is missing; add a named role and a backup.

## 12. Final Solution

An approved-ready policy, plan and two procedures that pass the §2.3 checklist, a correct
life-cycle mapping, a five-row compliance map with notification parties and deadlines, script
outputs for both scenarios, and a tabletop decision log with references to document sections.

## 13. Lessons Learned

- Policy says *who may decide*, plan says *how the capability works*, procedures say *what to do now*.
- Regulatory clocks start at discovery/awareness — record it precisely and in UTC.
- One incident can trigger several frameworks with different recipients and deadlines.
- A short plan used in a tabletop beats a long plan nobody has read.

## 14. Cleanup and Reset

Nothing to reset. Keep your documents: labs 05-05 to 05-07 reuse the policy, plan, procedures and the deadline script.
