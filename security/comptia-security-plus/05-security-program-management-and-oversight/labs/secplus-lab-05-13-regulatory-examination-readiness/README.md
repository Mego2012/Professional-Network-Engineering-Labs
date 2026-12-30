# Lab 05-13 — Regulatory Examination Readiness (Multi-Fault Evidence Pack Review)

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-05-13-regulatory-examination-readiness` |
| Track / Module | Security — CompTIA Security+ — [05 Security Program Management and Oversight](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 240 minutes |
| Platforms | Any PC with Python 3 (VM optional) |
| Requirements | Python 3.10+ (free); labs 05-01, 05-04 and 05-10 recommended; no emulator images |
| Exam mapping | CompTIA Security+ SY0-801 V8 — 5.1.a–5.1.e, 5.4.a–5.4.e, 5.5.c, 5.5.e |
| Validation status | Static review — `exam_readiness.py` was run here on the supplied evidence pack (as shipped and with the altered file restored); outputs are real |

## 1. Objective

- Prepare for an **external regulatory examination** by running an internal readiness review against the
  regulator's request list.
- Test governance artefacts (policies, standards behind them, procedures, plans) and compliance records
  (training, attestations, acknowledgements, privacy requests, legal holds, retention, processors) as an examiner
  would.
- Trace twelve faults to root causes across people, process and technology.
- Decide what may legitimately be fixed before the examination and what must be **disclosed** — and recognise
  evidence tampering.
- Map requests to **region-specific** (data protection law), **industry-based** (customs AML rules) and
  **international** (ISO/IEC 27001 as control reference) frameworks, and weigh the **consequences of
  non-compliance**.

## 2. Scenario

The customs and data-protection supervisor (fictional) announced an on-site examination of *Example Logistics Ltd*
starting 2027-01-25 ([data/request-list.md](data/request-list.md)). The compliance team assembled the evidence pack
in `data/evidence/` and sealed it with a hash manifest on 2026-12-29. Since then, someone "helpfully" edited one
file. You are the compliance lead doing the final readiness review. The Executive Committee meets tomorrow and
needs your list: fix now, disclose, or both.

## 3. Required Devices

| Device | Role | Suggested image | Qty | Free option |
|---|---|---|---|---|
| ANALYST01 | Compliance lead | Ubuntu 24.04 LTS Desktop or Windows 11 with Python 3 | 1 | Yes |
| GRC-NET | Lab segment (if run in a VM) | VirtualBox internal network / Hyper-V private switch | 1 | Yes |

## 4. Topology

```mermaid
flowchart LR
    A["ANALYST01<br/>10.0.105.10/24<br/>exam_readiness.py"] --- N(("GRC-NET<br/>10.0.105.0/24"))
```

Evidence flow:

```mermaid
flowchart LR
    O["Control owners"] -- "records" --> P["Evidence pack<br/>sealed with SHA-256 manifest"] --> R["Readiness review<br/>(internal self-assessment)"] --> E["Regulatory examination<br/>(external)"]
    R -- "fix legitimately / disclose" --> O
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| ANALYST01 | ens3 | 10.0.105.10/24 | Only if run as a VM |

## 6. VLAN Table

Not applicable — single untagged segment; the lab runs locally.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/exam_readiness.py](scripts/exam_readiness.py) | Eight checks, one per request; also writes manifests |
| [data/request-list.md](data/request-list.md) | Regulator's request list with bases |
| [data/evidence/](data/evidence/) | Evidence pack (nine CSV files + manifest) with the faults |
| [solution/readiness-remediation.md](solution/readiness-remediation.md) | Answer key |

## 8. Implementation Steps

**Task 1 — Understand the request list (5.5.c, 5.5.e)**

For each request name the framework family (region-specific law, industry rules, licence condition) and the
governance artefact type behind it (policy, standard, procedure, plan, record).

**Task 2 — Run the readiness check**

```bash
python3 scripts/exam_readiness.py data/evidence --exam-date 2027-01-25
```

**Task 3 — Investigate REQ-08 first**

An integrity failure undermines every other item. Compare the changed file with your own records (in a real pack:
the copy in the evidence portal or the backup): `diff` the restored version against the current one. Identify the
change (E015's AML completion date added after sealing). Decide what happens to the file and who must be told.
Re-run on a restored copy and note that REQ-02 is a real gap (90%).

**Task 4 — Root causes (5.1, 5.4)**

For each finding fill *finding → root cause → owner*. Expected root causes include a missing review calendar,
no LMS automation for new starters, no deadline tracking for privacy requests, a purge rule that ignored holds,
no deputy for attestations, test reports not reviewed by management, and vendor registry gaps.

**Task 5 — Fix or disclose (5.4.c, 5.4.e)**

Classify each item: *legitimately completable before the exam* (with its real date), *cannot be undone* (disclose
with root cause and remediation), or *both*. Rank by severity: destruction of held records is the most serious.

**Task 6 — Executive Committee brief**

One page: readiness 1/8, the three most serious items, decisions needed (self-disclosure of the purge to Legal and
the regulator, budget for continuity remediation, DPA with RouteCloud), and the consequences of doing nothing.

## 9. Verification

| Check | Expected |
|---|---|
| Shipped pack | `Readiness: 1/8 requests ready`, REQ-08 GAP for `aml-training.csv` |
| Restored file | REQ-02 GAP (90%), REQ-08 READY |
| Root causes | One per finding, with owner |
| Fix/disclose table | No backdated or altered record anywhere in the plan |
| Brief | Decisions, consequences, timeline to 2027-01-25 |

## 10. Expected Output

Real output on the shipped pack:

```text
REQ-01 GAP
   - POL-005 review overdue on exam date (2027-01-15)
   - POL-012 status draft
   - required policy missing: vulnerability-disclosure
REQ-02 READY
REQ-03 GAP
   - DSR-088 closed after 41 days
   - DSR-107 still open after 44 days
REQ-04 GAP
   - purge on 2026-12-20 deleted 3 record(s) of held matter MATTER-2026-014
REQ-05 GAP
   - 2026-Q2 attestation missing or unsigned
   - 2026-Q3 exception without action: One unregistered dinner invitation (declined)
REQ-06 GAP
   - 2026-11-10 Dispatch application failover: RTO 11 h > target 8 h, remediation: NONE
REQ-07 GAP
   - PayGrid Payroll SaaS: attestation not current on exam date
   - RouteCloud: no signed data processing agreement
REQ-08 GAP
   - aml-training.csv changed after the manifest was created
Readiness: 1/8 requests ready
```

After restoring E015's original row (`E015,Finance,yes,`):

```text
REQ-02 GAP
   - AML/CTF completion 90% (18/20) below 95%
...
REQ-08 READY
Readiness: 1/8 requests ready
```

## 11. Troubleshooting Scenarios

| # | Fault (all present) | Symptom | Root cause | Correct response |
|---|---|---|---|---|
| 1 | Evidence altered after sealing | REQ-08 GAP, REQ-02 falsely READY | Pressure to look compliant | Restore, report internally, never backdate |
| 2 | IR policy review lapses before the exam | REQ-01 overdue line | No review calendar | Complete the review now with the real date |
| 3 | VDP still draft | REQ-01 missing policy | Stuck in legal review | Approve at the next Executive Committee |
| 4 | Late and stalled privacy requests | REQ-03 | No deadline tracking | Close/pause per law; disclose lateness |
| 5 | Purge destroyed held records | REQ-04 | Purge rule ignored holds | Fix rule, attempt restore, Legal-led disclosure |
| 6 | Missing quarter attestation | REQ-05 | No deputy | Cannot be recreated; test the control now and explain |
| 7 | Exception without action | REQ-05 | No follow-up process | Record the action and owner |
| 8 | RTO missed, no remediation | REQ-06 | Test report never reviewed | Remediation plan and retest date |
| 9 | Processor attestation expired | REQ-07 | Registry not monitored | Bridge letter / new report |
| 10 | Processor without DPA | REQ-07 | Contract gap | Sign DPA now (real date); disclose |
| 11 | Inject: delete `manifest-sha256.csv` | `manifest-sha256.csv missing` | Pack never sealed | Seal at assembly time, store the manifest separately |
| 12 | Inject: run with `--exam-date 2027-03-15` | More review dates overdue | Readiness depends on the date examiners look | Review calendars must cover the examination window |

## 12. Final Solution

[solution/readiness-remediation.md](solution/readiness-remediation.md) gives each finding's root cause, the
legitimate pre-exam action and the disclosure, with the evidence-tampering incident handled first.

## 13. Lessons Learned

- Run your own examination first: internal readiness reviews are cheap; regulatory surprises are not.
- Evidence integrity is foundational; a hash manifest turns "trust me" into proof.
- Some gaps can be closed; others can only be disclosed and remediated. Altering records is never an option.
- Governance artefacts and compliance records fail at the hand-offs: calendars, deputies, automation, follow-up.

## 14. Cleanup and Reset

1. Delete working copies of the evidence pack; `data/evidence/` ships with the altered file on purpose — do not
   "fix" the shipped copy.
2. To repeat, start from the repository version of `data/evidence/`.
