# Lab 05-10 — Privacy Operations: Data Subject Requests, Consent, Retention and Legal Holds

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-05-10-privacy-requests-and-legal-hold` |
| Track / Module | Security — CompTIA Security+ — [05 Security Program Management and Oversight](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | Any PC with Python 3 (VM optional) |
| Requirements | Python 3.10+ (free); optional DB Browser for SQLite (free); no emulator images |
| Exam mapping | CompTIA Security+ SY0-801 V8 — 5.4.a–5.4.e |
| Validation status | Static review — every `privacy_ops.py` command below was run here on the synthetic database; outputs are real |

> **Not legal advice.** Deadlines and exemptions are modelled on GDPR-like laws to teach the concepts. Confirm
> real obligations with your legal team.

## 1. Objective

- Execute data subject requests end to end: access, **data correction**, **right to be forgotten**,
  **processing restriction**, **processing prevention** (objection), **opt-in/opt-out**.
- Prove that downstream uses — the **processor** export and the profiling job — honour every flag
  (**controller vs processor**).
- Apply **data retention requirements** and **legal holds** in erasure and in automated purges.
- Keep **compliance monitoring** evidence (audit log, handling log) and explain the **consequences of
  non-compliance**.
- Identify the **compliance training** privacy staff need (identity verification, holds, deadlines).

## 2. Scenario

The privacy team of *Example Logistics Ltd* (fictional) has seven open requests in its queue
([data/dsar-queue.csv](data/dsar-queue.csv)). Legal opened litigation matter MATTER-2026-014 involving customer
C002 on 9 December. The nightly retention purge was recently rewritten by a contractor. You process the queue on
the customer database, check the purge before tonight's run, and produce the handling log the Privacy Officer will
attest to (attestation ATT-05 in lab 05-04).

## 3. Required Devices

| Device | Role | Suggested image | Qty | Free option |
|---|---|---|---|---|
| ANALYST01 | Privacy analyst | Ubuntu 24.04 LTS Desktop or Windows 11 with Python 3 | 1 | Yes |
| GRC-NET | Lab segment (if run in a VM) | VirtualBox internal network / Hyper-V private switch | 1 | Yes |

## 4. Topology

```mermaid
flowchart LR
    A["ANALYST01<br/>10.0.105.10/24<br/>privacy_ops.py + customers.db"] --- N(("GRC-NET<br/>10.0.105.0/24"))
```

Data flows that the flags must control:

```mermaid
flowchart LR
    DB[("customers.db<br/>controller")] -- "campaign: consent=1, not objected,<br/>not restricted, not erased" --> MP["Mailing service<br/>(processor)"]
    DB -- "score: skips restricted/objected/erased" --> SC["Credit scoring job"]
    DB -- "purge: retention rules,<br/>skip legal holds" --> X["Deleted"]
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
| [scripts/privacy_ops.py](scripts/privacy_ops.py) | Database creation, request handling, campaign export, scoring, holds, purge, audit log |
| [data/dsar-queue.csv](data/dsar-queue.csv) | Seven requests |
| [data/retention.json](data/retention.json) | Purge rules (contains the fault) |
| [solution/retention-fixed.json](solution/retention-fixed.json) | Corrected rules |
| [solution/dsar-handling-log.md](solution/dsar-handling-log.md) | Answer key |

## 8. Implementation Steps

Set an alias in a working directory: `P="python3 /path/to/lab/scripts/privacy_ops.py --as-of 2026-12-29"`.

**Task 1 — Create the database and baseline the flows**

```bash
$P init
$P campaign | tail -1      # how many customers the processor would receive
$P score
```

**Task 2 — Legal hold first (5.4.e)**

Litigation exists before you touch C002's erasure request, so place the hold now:
`$P hold add MATTER-2026-014 --customer C002`. Write the hold notice (template in lab 05-04) for the custodians:
Finance (invoices), Operations (delivery photos), Sales (orders).

**Task 3 — Work the queue (5.4.d)**

| Ticket | Command |
|---|---|
| DSR-101 | `$P consent C004 out`, then `$P campaign \| tail -1` |
| DSR-102 | `$P correct C002 email alex.new@example.com` |
| DSR-103 | `$P restrict C007`, then `$P score` |
| DSR-104 | `$P object C010`, then `$P score` |
| DSR-105 | `$P erase C030` |
| DSR-106 | `$P erase C002` |
| DSR-107 | Do **not** run `access` yet: identity not verified. Write the verification reply instead |

Before DSR-105 run `$P access C030` and keep the export: it shows what the person had and what the erasure removed.

**Task 4 — Retention purge review (5.4.e)**

```bash
$P purge --today 2026-12-29
$P purge --today 2026-12-29 --retention /path/to/lab/solution/retention-fixed.json
```

Find why the first run would destroy C002's held invoices, fix the rule and only then run with `--apply`.

**Task 5 — Evidence and monitoring (5.4.b)**

`$P log` prints the audit log. Build the handling log (ticket, right, action, outcome, dates) the Privacy Officer
can attest to. Which entries would an auditor sample?

**Task 6 — Training and consequences (5.4.a, 5.4.c)**

List three things the privacy team must be trained on, based on today's mistakes-that-nearly-happened (sending
data to an unverified requester, purging under a hold, sharing opted-out customers with a processor). For each,
name the consequence types (reputational, financial, legal, contractual, sanctions, loss of licence).

## 9. Verification

| Check | Expected |
|---|---|
| Opt-out | Campaign count drops from 13 to 12 |
| Restriction / objection | `score` skips 1, then 2 customers |
| Erasure with retention | `C030: erased; 1 invoice(s) kept ...` |
| Erasure under hold | `C002: erasure REFUSED — legal hold 'MATTER-2026-014'` |
| Purge (faulty) | `WARNING: rule for invoices ignores legal holds` |
| Purge (fixed) | `invoices ... 0 to delete, 2 on hold`, `Dry run: 58 record(s)` |
| Audit log | One line per action, UTC timestamps |

## 10. Expected Output

Real output (run here):

```text
$ $P init
initialised 30 synthetic customers
$ $P campaign | tail -1
# 13 recipient(s) may be shared with the mailing processor
$ $P consent C004 out
C004: marketing_consent set to 0
$ $P campaign | tail -1
# 12 recipient(s) may be shared with the mailing processor
$ $P restrict C007 ; $P score
C007: restricted set to 1
scored 29 customers; skipped 1 (restricted, objected or erased)
$ $P object C010 ; $P score
C010: objected set to 1
scored 28 customers; skipped 2 (restricted, objected or erased)
$ $P correct C002 email alex.new@example.com
C002: email corrected; notify processors holding a copy
$ $P hold add MATTER-2026-014 --customer C002
legal hold 'MATTER-2026-014' placed on C002
$ $P erase C002
C002: erasure REFUSED — legal hold 'MATTER-2026-014'. Restrict processing and inform the requester.
$ $P erase C030
C030: erased; 1 invoice(s) kept under the 7-year retention requirement and restricted
$ $P purge --today 2026-12-29
delivery_photos  older than 2026-09-30:  60 record(s),  58 to delete, 2 on hold
orders           older than 2019-12-29:   2 record(s),   0 to delete, 2 on hold
invoices         older than 2019-12-29:   2 record(s),   2 to delete, 0 on hold
  WARNING: rule for invoices ignores legal holds — held records would be destroyed
Dry run: 60 record(s)
$ $P purge --today 2026-12-29 --retention solution/retention-fixed.json
delivery_photos  older than 2026-09-30:  60 record(s),  58 to delete, 2 on hold
orders           older than 2019-12-29:   2 record(s),   0 to delete, 2 on hold
invoices         older than 2019-12-29:   2 record(s),   0 to delete, 2 on hold
Dry run: 58 record(s)
```

(In this sequence the hold was placed after the correction; in Task 2 you place it first — the results are the same.)

## 11. Troubleshooting Scenarios

| # | Fault | Symptom | Root cause | Fix |
|---|---|---|---|---|
| 1 | In data: `"honour_legal_hold": false` for invoices | Purge warning; held invoices counted for deletion | Contractor optimised the purge and bypassed holds | Remove the override; holds are checked by every deletion path |
| 2 | Inject: erase C002 **before** placing the hold | Erasure succeeds, evidence gone | Hold process lagged behind the litigation notice | Legal → privacy queue integration; check holds before every erasure |
| 3 | Inject: `$P consent C007 in` after restricting C007 | C007 still absent from `campaign` | Restriction outranks consent — correct behaviour | Explain to Marketing; lift restriction only after the dispute |
| 4 | Inject: `$P --keep-invoice-years 3 erase C...` | More invoices deleted than allowed | Retention period configured below the legal requirement | Take retention from the Legal-owned schedule, not a CLI default |
| 5 | DSR-107 answered by e-mail to the new address | Personal data disclosed to a possible impostor | Identity not verified | Verify via known contact details; training topic |

## 12. Final Solution

All seven requests are handled or properly pending (DSR-107 awaits verification), the purge rule honours legal
holds, and the audit log plus [solution/dsar-handling-log.md](solution/dsar-handling-log.md) give the Privacy
Officer the evidence to sign the quarterly attestation.

## 13. Lessons Learned

- Every privacy right maps to a concrete data operation and must flow to every system and processor.
- Restriction and objection are flags that downstream jobs must read — test them, do not assume them.
- Erasure is limited by retention requirements and legal holds; tell the requester what was kept and why.
- Every automated deletion path must check legal holds; dry-run purges after any new hold.
- Audit logs turn privacy work into compliance evidence.

## 14. Cleanup and Reset

1. `rm customers.db` in your working directory (re-run `init` to start over; it recreates the same data with seed 7).
2. Delete exported JSON files from `access` — they contain (synthetic) personal data and must not be left lying around.
