# Lab 05-16 — Awareness Programme Effectiveness Review: Misleading Metrics, Broken Reporting and a BEC Tabletop

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-05-16-awareness-effectiveness-review` |
| Track / Module | Security — CompTIA Security+ — [05 Security Program Management and Oversight](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | Any PC with Python 3 (VM optional) |
| Requirements | Python 3.10+ (free); labs 05-06 and 05-12 recommended; no emulator images |
| Exam mapping | CompTIA Security+ SY0-801 V8 — 5.6.a–5.6.d |
| Validation status | Static review — `awareness_review.py` was run here on the supplied synthetic data; output is real |

## 1. Objective

- Evaluate an awareness programme's **execution** and **reporting** by recomputing metrics from raw sources.
- Recognise how metrics mislead: auto-completed training, wrong denominators, broken reporting paths.
- Prefer **outcome** metrics (real phishing reported first by a user, time to report) over activity metrics.
- Run a **business email compromise** tabletop for a high-risk team, including an emerging threat (voice
  cloning), and score it.
- Rewrite the programme: training types, delivery mechanisms, behaviour risk focus, metrics.

## 2. Scenario

The Q4 board dashboard of *Example Logistics Ltd* (fictional) says: completion 95%, click rate 16.3% "and falling",
report rate 21.2%, "programme effective". The new CFO doubts it: two real BEC attempts reached Finance this quarter
and nobody reported them quickly. You lead the awareness programme and must tell the board the truth with data,
then run a BEC tabletop with Finance.

## 3. Required Devices

| Device | Role | Suggested image | Qty | Free option |
|---|---|---|---|---|
| ANALYST01 | Awareness lead | Ubuntu 24.04 LTS Desktop or Windows 11 with Python 3 | 1 | Yes |
| GRC-NET | Lab segment (if run in a VM) | VirtualBox internal network / Hyper-V private switch | 1 | Yes |

## 4. Topology

```mermaid
flowchart LR
    A["ANALYST01<br/>10.0.105.10/24<br/>awareness_review.py"] --- N(("GRC-NET<br/>10.0.105.0/24"))
```

Where each metric comes from and where it broke:

```mermaid
flowchart LR
    LMS["LMS<br/>(SCORM auto-complete)"] --> D["Board dashboard"]
    SIM["Simulation platform"] --> GW["Mail gateway<br/>(quarantines 25%)"] --> U["Users"]
    U -- "report button<br/>(misrouted address)" --> SOC["SOC mailbox"]
    SIM --> D
    SOC --> D
    INC["Real incidents"] -.-> D
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| ANALYST01 | ens3 | 10.0.105.10/24 | Only if run as a VM |

## 6. VLAN Table

Not applicable — analysis lab on a single untagged segment.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/awareness_review.py](scripts/awareness_review.py) | Recomputes completion, click and report rates; checks report routing; outcome metric |
| [data/dashboard.json](data/dashboard.json) | Board dashboard claims |
| [data/lms.csv](data/lms.csv) | LMS completions with start/finish times and quiz scores |
| [data/sim-delivery.csv](data/sim-delivery.csv), [data/sim-results.csv](data/sim-results.csv) | Simulation delivery verdicts and results |
| [data/report-button.csv](data/report-button.csv) | Report-button log with destination mailbox |
| [data/incidents.csv](data/incidents.csv) | Real phishing per quarter |
| [data/bec-exercise.md](data/bec-exercise.md) | BEC tabletop injects |
| [solution/effectiveness-review.md](solution/effectiveness-review.md) | Answer key and scoring guide |

## 8. Implementation Steps

**Task 1 — Predict before you compute (5.6.d)**

Write down what each dashboard number measures, its denominator, and what could inflate or deflate it.

**Task 2 — Recompute**

```bash
python3 scripts/awareness_review.py data
python3 scripts/awareness_review.py data --min-duration 600    # sensitivity: stricter time-on-task
```

**Task 3 — Investigate each distortion**

1. Training: group the suspicious completions by course; what does the start-to-finish time tell you about the
   SCORM package?
2. Simulations: which campaign was quarantined and why would the gateway do that? What is the honest denominator?
3. Report button: compare the destination column with the SOC mailbox; when did it change?
4. Outcome: what happened to real-phishing user reports in Q4, and why did the dashboard not show it?

**Task 4 — BEC tabletop (5.6.a, 5.6.b)**

Run [data/bec-exercise.md](data/bec-exercise.md) with a small group (or answer it yourself). Score with the guide in
the answer key. Identify which answers depend on a process (call-back, dual approval) rather than on spotting
clues.

**Task 5 — Board paper and next-year plan (5.6.c, 5.6.d)**

One page: corrected metrics, root causes, the outcome metric as headline, and next year's programme (training
types, delivery mechanisms, targeted modules, behaviour-risk focus).

## 9. Verification

| Check | Expected |
|---|---|
| Completion | Dashboard 95% vs genuine 70% |
| Rates | Click 16.3% (sent) vs 21.7% (delivered); report 21.2% vs 28.3% |
| Quarantine | 20 of 80 simulation e-mails |
| Report button | 4 reports misrouted since 2026-11-18 |
| Outcome | User-first-report share 36% (Q3) → 17% (Q4) |
| Tabletop | Scored, with process gaps identified |

## 10. Expected Output

Real output on the supplied data:

```text
Training completion
  dashboard 95%; LMS raw 95%; genuine (>= 300s and quiz taken) 70%
Simulations
  sent 80, quarantined by the mail gateway 20, delivered 60
  click rate: dashboard 16.3% (clicks / sent) vs 21.7% (clicks / delivered)
  report rate: dashboard 21.2% vs 28.3% (reports / delivered)
Report button
  17 reports, 4 sent to a mailbox other than phish-report@corp.example.com
Outcome metric: real phishing reported first by a user
  2026-Q2: 22% of 9 real campaigns, median 95 min to first report
  2026-Q3: 36% of 11 real campaigns, median 61 min to first report
  2026-Q4: 17% of 12 real campaigns, median 140 min to first report

Findings: 3
  - 10 completion(s) under 300s and 10 without a quiz score (possible auto-completion: ['Mobile device security'])
  - 20/80 simulation e-mails quarantined: rates computed on 'sent' are diluted; allow-list the simulation platform for simulations only
  - report button misrouted 4 report(s) since 2026-11-18 to ['phish-report@example.com']
```

## 11. Troubleshooting Scenarios

| # | Fault (all present) | Symptom | Root cause | Fix |
|---|---|---|---|---|
| 1 | Auto-completing course | Completions in seconds, no quiz | SCORM completion set to "on launch" | Completion on quiz pass; re-assign learners |
| 2 | Simulations quarantined | Low "click rate" | Gateway blocked the platform; denominator "sent" | Allow-list for simulations only; use delivered |
| 3 | Misrouted report button | SOC sees fewer reports | Typo in add-in configuration after update | Fix; synthetic monthly report test; zero-report alert |
| 4 | Activity metrics as headline | "Programme effective" while outcomes worsen | Dashboard design | Outcome metric first |
| 5 | Inject: allow-list the simulation platform for *all* mail | Real phishing from the same provider bypasses filtering | Overbroad exception | Narrow by sending IP + header, time-boxed, change-controlled |

## 12. Final Solution

See [solution/effectiveness-review.md](solution/effectiveness-review.md) for the distortion table, BEC scoring
guide and next-year programme changes.

## 13. Lessons Learned

- Metrics measure the system that produces them; audit the pipeline before trusting the number.
- Denominators matter: delivered, not sent.
- The report path is a control: test it end to end.
- BEC defence is mostly process (call-back on a known number, dual approval), supported by awareness.

## 14. Cleanup and Reset

1. Delete any output or edited copies of the data; `data/` is unchanged by the script.
2. Collect and destroy tabletop answer sheets after scoring (keep only team-level scores).
