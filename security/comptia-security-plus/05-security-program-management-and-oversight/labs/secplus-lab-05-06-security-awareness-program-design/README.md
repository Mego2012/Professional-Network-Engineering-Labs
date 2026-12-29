# Lab 05-06 — Design a Security Awareness Programme and Measure It

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-05-06-security-awareness-program-design` |
| Track / Module | Security — CompTIA Security+ — [05 Security Program Management and Oversight](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 150 minutes |
| Platforms | Any PC with Python 3; optional Moodle VM (VirtualBox, Hyper-V, VMware Workstation) |
| Requirements | Python 3.10+ (free); optional Moodle LMS (free); no emulator images |
| Exam mapping | CompTIA Security+ SY0-801 V8 — 5.6.a types of training, 5.6.b delivery mechanisms, 5.6.c reporting and monitoring of effectiveness, 5.6.d common training topics |
| Validation status | Static review — `awareness_metrics.py` was run here on the supplied synthetic data; Moodle steps not executed |

## 1. Objective

- Choose the right **type of training** for each need: initial/onboarding, ongoing, targeted, corrective.
- Choose a **delivery mechanism**: LMS, self-service portal, one-to-one, one-to-many.
- Cover the **common training topics**: social engineering, emerging topics, password and credential management,
  remote/hybrid work, BYOD, BEC, removable media and cables, situational awareness, operational security.
- Measure effectiveness with **metrics**, produce a **managerial report** and compute a transparent
  **personnel behaviour risk score**.

## 2. Scenario

The CISO of *Example Logistics Ltd* (fictional) has run training "because the auditors ask for it" for years:
one yearly video and a few phishing simulations. The Executive Committee now asks whether it works. You will
design a proper programme and build the first quarterly programme report from one year of synthetic data
(40 staff, 110 training assignments, three simulation campaigns, 23 real reports from the report button).

## 3. Required Devices

| Device | Role | Suggested image | Qty | Free option |
|---|---|---|---|---|
| ANALYST01 | Programme analyst | Ubuntu 24.04 LTS Desktop or Windows 11 with Python 3 | 1 | Yes |
| LMS01 (optional) | LMS and self-service portal | Ubuntu Server 24.04 LTS + Moodle | 1 | Yes |
| GRC-NET | Lab segment | VirtualBox internal network / Hyper-V private switch | 1 | Yes |

## 4. Topology

```mermaid
flowchart LR
    A["ANALYST01<br/>10.0.105.10/24"] --- N(("GRC-NET<br/>10.0.105.0/24"))
    L["LMS01 (optional)<br/>10.0.105.40/24<br/>Moodle"] --- N
```

Programme feedback loop:

```mermaid
flowchart LR
    P["Plan<br/>topics x audiences"] --> D["Deliver<br/>LMS, portal,<br/>1:1, 1:many"] --> M["Measure<br/>completion, click,<br/>report, risk score"] --> R["Report<br/>managers, execs"] --> AD["Adjust<br/>targeted + corrective"] --> P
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
| [scripts/awareness_metrics.py](scripts/awareness_metrics.py) | Metrics by training type and delivery, simulation rates, departmental report, behaviour risk score |
| [data/staff.csv](data/staff.csv) | `emp_id, dept, role, remote, byod, privileged, finance_approver, start_date` |
| [data/training.csv](data/training.csv) | `emp_id, module, type, delivery, assigned_on, due_on, completed_on, minutes_spent, quiz_score` |
| [data/simulations.csv](data/simulations.csv) | `campaign, emp_id, sent_on, clicked, submitted, reported` |
| [data/reports.csv](data/reports.csv) | Real suspicious e-mails reported with the SOC verdict |
| [data/program-plan-template.md](data/program-plan-template.md) | Goals, training matrix and reporting template |
| [solution/awareness-program-plan.md](solution/awareness-program-plan.md) | Answer key |

## 8. Implementation Steps

**Task 1 — Goals and baseline**

Fill section 1 of the plan template. A good programme measures *behaviour* (report rate, real reports, risky
actions) not only *activity* (completions). Decide which metric is a leading indicator (report rate) and which is
lagging (incidents caused by social engineering).

**Task 2 — Training matrix (5.6.a, 5.6.b, 5.6.d)**

Fill the nine topic rows. For each choose audience, type, delivery and frequency, and justify. Hints:
onboarding happens before access; targeted training goes to roles with special exposure (finance approvers for
BEC, remote staff for hybrid work, BYOD users); corrective training follows a risky action, quickly and without
shaming; one-to-many suits emerging-threat briefings and shift workers; one-to-one suits repeat clickers and
executives; self-service portals hold just-in-time guides (how to report, how to verify a bank-detail change).

**Task 3 — Run the metrics (5.6.c)**

```bash
python3 scripts/awareness_metrics.py data
```

Answer: Which training type and which department has the most overdue assignments? Which delivery mechanism has
the lowest completion and why might that be for warehouse staff? How did click and report rates develop across
the three campaigns? Why are only four corrective assignments a problem?

**Task 4 — Managerial report**

Write a one-page report per department head: their numbers, the company average, two actions. Keep individual
names out of department-wide reports.

**Task 5 — Personnel behaviour risk score (5.6.c)**

Read the points model in the script. Discuss: is it fair to add points for *role* (privileged access, finance
approver)? What does the negative weight for reporting encourage? Create `weights.csv` with
`factor,points` rows (for example `reported_simulation,-3`) and re-run with `--weights weights.csv --top 10`.
Write three rules for using the score ethically (purpose limited to support, transparency to staff, no automatic
sanctions).

**Task 6 (optional) — Build it in Moodle**

Create a course per row of your matrix, cohorts per audience, a "Security help" page as the self-service portal,
and a completion report with the columns of `training.csv`.

## 9. Verification

| Check | Expected |
|---|---|
| Matrix | All nine topics covered, every type and every delivery mechanism used at least once |
| Metrics run | Output sections for training, delivery, simulations, departments, risk score |
| Report | Department figures match the script output; actions follow from the data |
| Risk score use | Ethical rules written; weights file changes the ranking as expected |

## 10. Expected Output

Real output (run here with `--today 2026-12-29`):

```text
== Training by type (as of 2026-12-29)
   Type         Assigned  Done Overdue Median days
   onboarding         12     9       2          20
   ongoing            80    69      11          16
   targeted           14    13       1          25
   corrective          4     4       0           2
== Completion by delivery mechanism
   lms                    78% of 55
   one-to-many            95% of 40
   one-to-one            100% of 1
   self-service portal    93% of 14
== Phishing simulations
   2026-06 parcel notice  sent  40  click  12%  submit   8%  report  38%
   2026-09 payroll update sent  40  click  12%  submit   2%  report  28%
   2026-11 invoice BEC    sent  40  click  15%  submit  10%  report  42%
   Real suspicious e-mails reported by staff: 23 (11 confirmed malicious)
== Managerial report by department
   Department   Staff Overdue Click (180d) Report (180d)
   Customs          4       0           0%           12%
   Finance          5       2          30%           30%
   HR               3       0           0%           33%
   IT               5       2          20%           50%
   Management       3       0          17%           33%
   Operations      12       7           8%           38%
   Sales            8       3          19%           38%
== Personnel behaviour risk score (top 5; for targeted support, not discipline)
   E003 Finance      Accounts Payable Clerk     score 14
   E030 IT           Systems Engineer           score 12
   E004 Finance      Accounts Payable Clerk     score 11
   E001 Finance      Finance Director           score 10
   E040 Management   Director                   score  9
```

The 180-day columns include only the September and November campaigns (the June campaign is 202 days old).

## 11. Troubleshooting Scenarios

**Fault A — date window hides history.** *Break:* run with `--today 2027-06-30`. *Symptom:* every 180-day
column shows `n/a` or 0% and all risk scores drop. *Root cause:* no simulation in the last 180 days — the score
decays to "everyone is safe". *Fix:* keep a steady simulation cadence; show "no data" instead of 0%.

**Fault B — a typo in a type.** *Break:* change one row's `type` to `Targeted` (capital T). *Symptom:* the
targeted count drops by one and the row disappears from the type table. *Root cause:* inconsistent LMS
categories. *Fix:* use a controlled list in the LMS; validate exports.

**Fault C — rewarding the wrong behaviour.** *Break:* set `reported_simulation,2` in a weights file.
*Symptom:* good reporters climb the risk ranking. *Root cause:* sign error in the model. *Fix:* review the
model with HR and staff representatives before use; test it on known cases.

## 12. Final Solution

See [solution/awareness-program-plan.md](solution/awareness-program-plan.md): a complete training matrix and the
interpretation of the metrics (refresher overdue in Operations → switch to shift briefings; Finance → targeted BEC
training, one-to-one coaching and a call-back process control; automate corrective assignments; aggregate risk
scores for managers).

## 13. Lessons Learned

- Completion rates measure activity; report rates and real reports measure behaviour.
- Match delivery to the audience: warehouse shifts do not read LMS e-mails.
- Targeted and corrective training are where the risk reduction is; they must be triggered automatically.
- Behaviour risk scores must be transparent, purpose-limited and used for support.

## 14. Cleanup and Reset

1. Delete `weights.csv` and report drafts; `data/` is unchanged.
2. Optional LMS01: delete the test courses/cohorts or revert the VM snapshot.
