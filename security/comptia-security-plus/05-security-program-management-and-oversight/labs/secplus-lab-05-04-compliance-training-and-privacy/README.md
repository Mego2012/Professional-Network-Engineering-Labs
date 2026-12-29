# Lab 05-04 — Compliance Training, Attestations, Privacy Rights and Legal Holds

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-05-04-compliance-training-and-privacy` |
| Track / Module | Security — CompTIA Security+ — [05 Security Program Management and Oversight](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 150 minutes |
| Platforms | Any PC with Python 3; optional Moodle VM (VirtualBox, Hyper-V, VMware Workstation) |
| Requirements | Python 3.10+ (free); optional Moodle LMS (free, open source); no emulator images |
| Exam mapping | CompTIA Security+ SY0-801 V8 — 5.4.a compliance training, 5.4.b compliance monitoring, 5.4.c consequences, 5.4.d privacy, 5.4.e legal compliance |
| Validation status | Static review — `compliance_tracker.py` was run here on the supplied synthetic data; Moodle steps not executed |

> **Not legal advice.** Privacy and retention rules differ by country and sector. The scenarios assume a
> GDPR-like law to teach the concepts; confirm real obligations with your legal team.

## 1. Objective

- Define audiences and frequencies for compliance training: data handling, AML/CTF and anti-bribery.
- Monitor compliance with **acknowledgements** (each person confirms a policy version) and **attestations**
  (an accountable manager formally states that a control operated during a period).
- Classify privacy requests: right to be forgotten, opt-in/opt-out, data correction, processing restriction,
  processing prevention; distinguish **controller vs processor**; explain data **ownership**.
- Apply legal compliance: **legal hold**, **legal orders**, **data retention requirements**.
- Describe the consequences of non-compliance: reputational, financial, legal, contractual, sanctions, loss of
  licence.

## 2. Scenario

*Example Logistics Ltd* (fictional) runs a customs brokerage unit, so its customs and finance staff need AML/CTF
training, and its buyers and sales staff deal with tenders where bribery risk is real. The Compliance Officer
wants a monthly compliance report that shows training status, policy acknowledgements and management
attestations, and wants the new privacy team to practise on real-looking privacy and legal requests. All data
is synthetic.

## 3. Required Devices

| Device | Role | Suggested image | Qty | Free option |
|---|---|---|---|---|
| ANALYST01 | Compliance analyst | Ubuntu 24.04 LTS Desktop or Windows 11 with Python 3 | 1 | Yes |
| LMS01 (optional) | LMS | Ubuntu Server 24.04 LTS + Moodle | 1 | Yes (GPL) |
| GRC-NET | Lab segment | VirtualBox internal network / Hyper-V private switch | 1 | Yes |

## 4. Topology

```mermaid
flowchart LR
    A["ANALYST01<br/>10.0.105.10/24<br/>compliance_tracker.py"] --- N(("GRC-NET<br/>10.0.105.0/24"))
    L["LMS01 (optional)<br/>10.0.105.40/24<br/>Moodle HTTPS"] --- N
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| ANALYST01 | ens3 | 10.0.105.10/24 | Analyst |
| LMS01 | ens3 | 10.0.105.40/24 | Moodle (optional) |

## 6. VLAN Table

Not applicable — single untagged lab segment.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/compliance_tracker.py](scripts/compliance_tracker.py) | Training status by audience, current-version acknowledgements, attestation status |
| [data/roster.csv](data/roster.csv) | 17 synthetic staff with department, groups, start date, status |
| [data/courses.csv](data/courses.csv) | Courses, audience, renewal frequency, due days for new starters, pass mark |
| [data/completions.csv](data/completions.csv) | LMS export (attempts with score) |
| [data/policies.csv](data/policies.csv), [data/acknowledgements.csv](data/acknowledgements.csv) | Current policy versions and who acknowledged what |
| [data/attestations.csv](data/attestations.csv) | Quarterly management attestations |
| [data/privacy-scenarios.md](data/privacy-scenarios.md) | Ten privacy and legal scenarios |
| [data/retention-schedule.csv](data/retention-schedule.csv) | Retention schedule |
| [data/legal-hold-notice-template.md](data/legal-hold-notice-template.md) | Legal hold notice template |
| [solution/](solution/) | Remediation plan, privacy answers, consequences matrix |

## 8. Implementation Steps

**Task 1 — Design the training matrix (5.4.a)**

Read `data/courses.csv`. Explain, for each course, *why* that audience: AML/CTF for finance and customs (they
handle payments on behalf of customers and could be used to move illicit funds), anti-bribery for procurement,
sales and management (they award or win contracts), data handling for everyone. Add one row of your own (for
example a privacy course for HR and the service desk).

Optional (LMS01): create the four courses in Moodle, enrol users by cohort (one cohort per audience), complete a
few attempts and export the completion report as CSV with the same columns as `data/completions.csv`.

**Task 2 — Run the compliance report (5.4.b)**

```bash
python3 scripts/compliance_tracker.py data --detail
```

For every gap decide the action, deadline and escalation. Note the subtle cases: a **failed** attempt does not
count; an acknowledgement of an **old version** does not count; a **leaver** is excluded; a new starter is not
yet late.

**Task 3 — Attestations vs acknowledgements (5.4.b)**

Explain the difference using ATT-01 to ATT-05. Which attestation statements would an auditor test, and how
(for ATT-02: sample ten new-supplier payments and look for call-back evidence)? What does a late or missing
attestation tell the audit committee?

**Task 4 — Privacy scenarios (5.4.d)**

Answer P1–P10 in [data/privacy-scenarios.md](data/privacy-scenarios.md): concept, controller or processor,
action.

**Task 5 — Legal hold and retention (5.4.e)**

1. For scenario P7, fill the legal hold template: matter, custodians (HR Director, payroll specialist, line
   managers), systems (file server timesheet share, payroll SaaS, e-mail), dates.
2. Find the retention schedule entry that would destroy the evidence (timesheets, 3 years) and write the
   change request that suspends that deletion job.
3. For P8, list the checks before disclosing GPS data under a legal order.

**Task 6 — Consequences (5.4.c)**

Build a matrix of four failures × six consequence types. Use one failure you found in Task 2.

## 9. Verification

| Check | Expected |
|---|---|
| Report runs | `Result: 12 compliance gap(s)` on the supplied data |
| Remediation plan | Every gap has owner, action, deadline and escalation; the three "not a gap" cases are explained |
| Privacy answers | Each of P1–P10 names the right concept; compare with [solution/privacy-answers.md](solution/privacy-answers.md) |
| Legal hold | Notice names custodians and systems, and the deletion job is suspended *before* its next run |
| Re-run after fixes | Add the missing completions/acknowledgements to a copy of the data → `0 compliance gap(s)` except unsigned attestations |

## 10. Expected Output

Real output (run here with `--today 2026-12-29 --detail`):

```text
== Training (as of 2026-12-29)
   Course   Title                              In scope Current   Rate
   SEC-100  Security awareness essentials            16      15    94%
      - E015 Operations   expired (last 2025-11-30)
   DH-110   Data handling and classification         16      15    94%
      - E014 Operations   never completed (due 2026-11-19)
   AML-210  Anti-money laundering and counter-        5       4    80%
      - E004 Customs      expired (last 2025-12-01)
   ABC-220  Anti-bribery and corruption               7       5    71%
      - E008 Sales        expired (last 2024-11-15)
      - E010 Sales        never completed (due 2025-11-30)
== Policy acknowledgements (current version only)
   POL-002 v2.2  Acceptable Use Policy          13/16 acknowledged
      - E005 Customs
      - E013 Operations
      - E014 Operations
   POL-010 v1.0  BYOD Policy                    4/6 acknowledged
      - E005 Customs
      - E015 Operations
   POL-013 v1.0  Anti-Bribery Policy            6/7 acknowledged
      - E010 Sales
== Management attestations
   ATT-01 IT Operations Manager    2026-Q3  signed
   ATT-02 Finance Director         2026-Q3  signed LATE
   ATT-03 Procurement Lead         2026-Q3  signed with exceptions: One unregistered dinner invitation (declined)
   ATT-04 HR Director              2026-Q3  OVERDUE
   ATT-05 Privacy Officer          2026-Q4  pending
Result: 12 compliance gap(s)
```

## 11. Troubleshooting Scenarios

**Fault A — rate looks too good.** *Break:* in `completions.csv` change E004's AML-210 score to 60 and add a
new row for E004 dated today with score 60. *Symptom:* E004 still listed. *Root cause:* only passing attempts
count; an LMS report that counts "attempted" instead of "passed" overstates compliance. *Fix:* report on
passed attempts only.

**Fault B — new policy version, old acknowledgements.** *Break:* set POL-002's version to `2.3` in
`policies.csv`. *Symptom:* `0/16 acknowledged`. *Root cause:* acknowledgements are tied to a version; a material
change needs re-acknowledgement. *Fix:* re-assign the acknowledgement campaign in the LMS (and decide whether
a minor edit really needs a new version).

**Fault C — leavers in the denominator.** *Break:* change E017's status to `active`. *Symptom:* E017 appears in
the ABC-220, POL-002 and POL-013 gaps. *Root cause:* stale HR feed. *Fix:* the roster must come from the HR system of
record daily.

**Fault D — retention job runs during a legal hold (P7).** *Symptom:* 2019 timesheets deleted after the
lawsuit notice. *Root cause:* the hold notice went to people, not to the system owners who run deletion jobs.
*Fix:* the hold process must include a "suspend automated deletion" step with IT confirmation.

## 12. Final Solution

[solution/remediation-plan.md](solution/remediation-plan.md) lists the 12 gaps with owners, deadlines and
escalations, and the three cases that are not gaps. [solution/privacy-answers.md](solution/privacy-answers.md)
answers P1–P10 and contains the consequences matrix.

## 13. Lessons Learned

- Compliance training must be targeted to the roles that carry the risk, and measured on *passed*, *current*
  completions.
- Acknowledgements prove individuals know a policy version; attestations make managers accountable for
  controls operating. Both are evidence auditors ask for.
- The right to erasure is not absolute: legal retention requirements and legal holds can override it, and the
  data subject must be told.
- A processor acting outside the controller's instructions is a contract and privacy breach.
- A legal hold overrides the retention schedule and every automatic deletion job.

## 14. Cleanup and Reset

1. Delete any edited copies of the CSV files; `data/` stays unchanged.
2. Optional LMS01: delete the test courses and cohorts or revert the VM to its clean snapshot.
