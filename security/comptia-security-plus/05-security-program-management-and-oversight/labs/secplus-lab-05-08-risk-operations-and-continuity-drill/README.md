# Lab 05-08 — Risk Operations: Quarterly Review, KRIs, Management Reporting and a Measured DR Drill

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-05-08-risk-operations-and-continuity-drill` |
| Track / Module | Security — CompTIA Security+ — [05 Security Program Management and Oversight](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 210 minutes |
| Platforms | Any PC with Python 3; optional PostgreSQL VM (VirtualBox, Hyper-V, VMware Workstation) |
| Requirements | Python 3.10+ (free); optional Ubuntu Server 24.04 with PostgreSQL 16 (free); no emulator images |
| Exam mapping | CompTIA Security+ SY0-801 V8 — 5.2.a–5.2.f, 5.1.d |
| Validation status | Static review — `risk_review.py` and `dr_drill.py` were run here (outputs below are real; drill timings vary by machine); the PostgreSQL variant was not executed |

## 1. Objective

- Operate the risk register over time: compare quarters, spot movement and hygiene faults (deleted risks, missing
  owners, risks closed without evidence).
- Use **key risk indicators** (KRIs) with amber/red thresholds to challenge likelihood and impact ratings.
- Link incidents, near-misses, audit findings and regulatory events to risks — and create new risks when nothing
  matches (**risk identification** never stops).
- Escalate residual risk above **risk appetite** for **management oversight** and write the decision paper.
- Run a timed **disaster recovery** drill, measure achieved **RPO** and **RTO**, compare them with the **BIA** and
  update the continuity and recovery **plans**.

## 2. Scenario

Three months after the first register (lab 05-02), *Example Logistics Ltd* (fictional) holds its Q4 risk review.
Owners updated the register themselves, the SOC delivered KRI values, and the quarter brought a supplier
incident, a vishing near-miss, an audit report and a new customs-data rule. The Executive Committee wants a short,
decision-oriented report. In the same week IT must prove that the order database can be restored within the BIA
targets (RTO 30, RPO 10 time units).

## 3. Required Devices

| Device | Role | Suggested image | Qty | Free option |
|---|---|---|---|---|
| ANALYST01 | Risk analyst and drill operator | Ubuntu 24.04 LTS Desktop with Python 3 | 1 | Yes |
| DB01 (optional) | PostgreSQL order database | Ubuntu Server 24.04 LTS + PostgreSQL 16 | 1 | Yes |
| GRC-NET | Lab segment | VirtualBox internal network / Hyper-V private switch | 1 | Yes |

## 4. Topology

```mermaid
flowchart LR
    A["ANALYST01<br/>10.0.105.10/24<br/>risk_review.py, dr_drill.py"] --- N(("GRC-NET<br/>10.0.105.0/24"))
    D["DB01 (optional)<br/>10.0.105.50/24<br/>PostgreSQL 16"] --- N
```

Quarterly review cycle:

```mermaid
flowchart LR
    E["Events<br/>incidents, near-misses,<br/>audit, regulatory"] --> R["Review<br/>register Q3 vs Q4"]
    K["KRIs<br/>RAG thresholds"] --> R
    R --> D["Decisions<br/>Executive Committee"] --> T["Treatment plans<br/>+ plan updates (BCP/DRP)"] --> E
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| ANALYST01 | ens3 | 10.0.105.10/24 | Analyst |
| DB01 | ens3 | 10.0.105.50/24 | Optional PostgreSQL drill target |

## 6. VLAN Table

Not applicable — single untagged lab segment.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/risk_review.py](scripts/risk_review.py) | Movement table, KRI RAG status, event linkage, hygiene and appetite checks, action list (Markdown) |
| [scripts/dr_drill.py](scripts/dr_drill.py) | Live insert workload, periodic online backups, disaster, restore, integrity check, achieved RPO/RTO |
| [data/register-q3.csv](data/register-q3.csv), [data/register-q4.csv](data/register-q4.csv) | Two register versions (Q4 contains the faults) |
| [data/kris.csv](data/kris.csv) | Five KRIs with direction and thresholds |
| [data/events.csv](data/events.csv) | Quarter's events |
| [data/risk-appetite.csv](data/risk-appetite.csv) | Appetite per category (same as lab 05-02) |
| [solution/](solution/) | Reviewed register, linked events, board memo |

## 8. Implementation Steps

**Task 1 — Run the review (5.2.d)**

```bash
python3 scripts/risk_review.py data > q4-review.md
```

Open the Markdown in any viewer. Read section 4 first: these are the issues you must resolve before the report goes
to the Executive Committee.

**Task 2 — Register hygiene (5.2.a, 5.2.d)**

- R07 vanished from Q4. Ask the COO: was it treated, transferred, or deleted by mistake? Deleting history destroys
  the audit trail — reinstate it.
- R05 is "closed" with no evidence. Obtain evidence (change ticket for scanner replacement) or reopen.
- R08 lost its owner. Restore the stakeholder owner.

**Task 3 — KRIs challenge the ratings (5.2.b, 5.2.c)**

Three KRIs are RED while their risks stayed flat or improved. For each, re-score residual likelihood/impact and
write one sentence of rationale (for example: four critical internet-facing vulnerabilities open > 30 days make
exploitation of R01 *possible* (3), not *unlikely* (2)).

**Task 4 — Events (5.2.a, 5.2.c, 5.2.f)**

- The payroll provider incident contradicts R04's likelihood of 2 → raise it.
- The customs-data residency rule has no risk → add R12 (compliance, owner Head of Customs). Regulatory and legal
  changes are risk sources in their own right.

**Task 5 — Appetite and treatment decisions (5.2.e, 5.2.f)**

Re-run with your corrected files:

```bash
python3 scripts/risk_review.py data --current ../solution/register-q4-reviewed.csv --events ../solution/events-reviewed.csv
```

(Use your own files first, then compare with the answer key.) The remaining actions are appetite breaches. For
each write options — mitigate (with cost), transfer, avoid, accept for a limited time — and a recommendation. That is
the board paper ([solution/board-memo.md](solution/board-memo.md)).

**Task 6 — DR drill (5.1.d, 5.2.f)**

```bash
python3 scripts/dr_drill.py ~/drill                                   # run A: backups every 5, disaster at 17
python3 scripts/dr_drill.py ~/drill --backup-every 12 --disaster-after 23   # run B
python3 scripts/dr_drill.py ~/drill --disaster-after 7 --restore-delay 31   # run C: slow manual steps
```

Record achieved RPO/RTO for each run in a table with the targets. Explain: RPO is driven by *backup frequency*
(run B), RTO by *the whole recovery process*, including people and approvals (run C), not only by copy speed.

Optional (DB01): repeat with PostgreSQL — `pg_dump -Fc orders > orders.dump` on a schedule while a loop inserts
rows, drop the database, `createdb orders && pg_restore -d orders orders.dump`, and time it.

**Task 7 — Update the plans**

Update the BIA row for the order database and the DR plan (PLN-002 in lab 05-01): new backup interval, the
documented restore runbook, and who may approve a restore out of hours.

## 9. Verification

| Check | Expected |
|---|---|
| Faulty Q4 review | `_9 action(s)_` |
| Reviewed Q4 | `_4 action(s)_`, all of them "Executive Committee decision needed" |
| R12 exists and the regulatory event links to it | Section 3 shows `→ R12` |
| Drill run A | `RPO ... MET`, `RTO ... MET`, `integrity=ok` |
| Drill run B | `RPO ... MISSED` |
| Drill run C | `RTO ... MISSED` |
| Board memo | Four decisions with options and recommendation; plan updates recorded |

## 10. Expected Output

Real output (abridged) of the faulty Q4 review:

```text
| R07 | Loss of HQ server room halts dispatch | COO | 8 | — | removed | — |
| R08 | Non-compliant tracking cookies on portal | **none** | 4 | 4 | → | open |
| R09 | Credential theft gives attacker domain admin | IT Operations Manager | 8 | 12 | ↑ | open |
| R11 | Loss of the only two SOC analysts | CISO | new | 6 | new | open |
...
| KRI-01 | Critical internet-facing vulnerabilities open > 30 days | R01 | 0 | 4 | RED |
| KRI-02 | Servers patched within 30 days (%) | R06 | 93 | 78 | RED |
| KRI-03 | Backup job success rate (%) | R03 | 97 | 99 | GREEN |
| KRI-04 | Phishing simulation click rate (%) | R10 | 12 | 15 | RED |
| KRI-05 | Tier-1 vendors with an expired attestation | R04 | 0 | 1 | AMBER |
...
## 4. Actions and decisions for management

1. R05: closed without closure evidence — reopen or attach evidence
2. R07: deleted from the register — risks are closed with evidence, never deleted
3. R08: no owner in the current register — assign an accountable stakeholder
4. R09: residual 12 above technical appetite 9 — Executive Committee decision needed
5. R01: KRI KRI-01 is RED but the residual score did not rise — re-assess
6. R06: KRI KRI-02 is RED but the residual score did not rise — re-assess
7. R10: KRI KRI-04 is RED but the residual score did not rise — re-assess
8. R04: an incident occurred although likelihood is rated 2 — re-assess likelihood
9. Event 2026-11-20 'New customs-data residency rule announced for 2027' matches no registered risk — add a new risk

_9 action(s)_
```

Reviewed register:

```text
1. R01: residual 12 above technical appetite 9 — Executive Committee decision needed
2. R04: residual 9 above third-party appetite 8 — Executive Committee decision needed
3. R09: residual 12 above technical appetite 9 — Executive Committee decision needed
4. R10: residual 9 above financial appetite 8 — Executive Committee decision needed

_4 action(s)_
```

DR drill runs A and B (real; order counts and decimals vary slightly per machine):

```text
[t=  5.0s] backup orders-005.04.db (98 orders)
[t= 10.1s] backup orders-010.06.db (195 orders)
[t= 15.1s] backup orders-015.11.db (293 orders)
[t= 17.0s] DISASTER: production database destroyed after 329 orders
Restored orders-015.11.db: integrity=ok, orders recovered=293, lost=36
Achieved RPO   1.9s (target 10s) -> MET
Achieved RTO   0.0s (target 30s) -> MET

[t= 12.0s] backup orders-012.04.db (234 orders)
[t= 23.0s] DISASTER: production database destroyed after 446 orders
Restored orders-012.04.db: integrity=ok, orders recovered=234, lost=212
Achieved RPO  11.0s (target 10s) -> MISSED
```

Run C ends with `Achieved RTO  31.0s (target 30s) -> MISSED`.

## 11. Troubleshooting Scenarios

| # | Fault | Symptom | Root cause | Fix |
|---|---|---|---|---|
| 1 | R07 missing from Q4 (in data) | `deleted from the register` | Owner removed a row instead of closing it | Reinstate; close only with a decision and evidence |
| 2 | R05 closed without evidence (in data) | `closed without closure evidence` | Status changed on a promise | Attach change ticket / disposal certificate |
| 3 | KRIs RED, scores flat (in data) | `re-assess` lines | Owners rate risk on feeling, not indicators | Re-score with KRI evidence; agree KRI ↔ risk mapping |
| 4 | Event without a risk (in data) | `matches no registered risk` | Register only updated from IT findings | Add R12; Legal and Compliance feed the register |
| 5 | Inject: swap `threshold_amber`/`threshold_red` of KRI-02 | KRI-02 shows AMBER at 78% | Thresholds reversed for a lower-is-bad indicator | For `lower_bad`, red threshold < amber threshold |
| 6 | Drill: `--disaster-after 4` | `No backup exists` | Disaster before the first backup | Take a backup at go-live; monitor "last good backup age" as a KRI |

## 12. Final Solution

[solution/register-q4-reviewed.csv](solution/register-q4-reviewed.csv) fixes hygiene, re-scores R01, R04, R06 and
R10, reinstates R07 and adds R12; [solution/events-reviewed.csv](solution/events-reviewed.csv) links every event.
The remaining four appetite breaches go to the Executive Committee with options in
[solution/board-memo.md](solution/board-memo.md), which also records the DR-drill lessons and plan updates.

## 13. Lessons Learned

- A register is a living record: changes need evidence, and history is never deleted.
- KRIs turn "how do we feel about this risk?" into data; a RED KRI with a flat score is a red flag.
- Every incident, audit finding and regulatory change is a risk-identification event.
- Management oversight means decisions on appetite breaches, recorded with options and costs.
- Drills reveal that RPO depends on backup frequency and RTO on the whole recovery process, including people.

## 14. Cleanup and Reset

1. `rm -rf ~/drill q4-review.md` and your edited CSV copies; `data/` is not modified by the scripts.
2. Optional DB01: `dropdb orders`, delete dumps, or revert the VM snapshot.
