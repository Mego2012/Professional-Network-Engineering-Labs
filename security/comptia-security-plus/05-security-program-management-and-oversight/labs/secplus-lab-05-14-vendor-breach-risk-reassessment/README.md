# Lab 05-14 — Vendor Breach: Contract Review, Monte Carlo Risk Reassessment and Treatment Decisions

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-05-14-vendor-breach-risk-reassessment` |
| Track / Module | Security — CompTIA Security+ — [05 Security Program Management and Oversight](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 240 minutes |
| Platforms | Any PC with Python 3 (VM optional) |
| Requirements | Python 3.10+ (free); labs 05-02, 05-03, 05-09 recommended; no emulator images |
| Exam mapping | CompTIA Security+ SY0-801 V8 — 5.2.a–5.2.f, 5.3.a–5.3.e |
| Validation status | Static review — `risk_montecarlo.py` was run here on the supplied and corrected option files (seed 42); outputs are real |

## 1. Objective

- Re-identify and re-assess a third-party risk after a real event, including impact from an accurate data-flow
  inventory.
- Read contract clauses (notification, audit, liability, termination, exit) and an insurance policy as risk
  controls, and find where they fail.
- Recognise **complementary user entity controls**: the customer's half of the vendor's assurance report.
- Compare **accept, mitigate, transfer, avoid** quantitatively with ranges (Monte Carlo) against a P90 risk
  appetite, and explain why single-point ALE misleads.
- Produce a decision paper for **management oversight**, with **rules of engagement** for a for-cause audit and a
  re-tender plan that applies **vendor selection** lessons and **limitations/constraints**.

## 2. Scenario

On 14 October PayGrid (fictional payroll SaaS) e-mailed the HR Director about a "security event". The preliminary
report says 412 employee records of *Example Logistics Ltd* were exported by an attacker who used a stolen
support-engineer password. The register still says the risk is "transferred to insurance". The Executive Committee
wants options with numbers in a week. All companies, people and documents are fictional.

## 3. Required Devices

| Device | Role | Suggested image | Qty | Free option |
|---|---|---|---|---|
| ANALYST01 | Risk and vendor manager | Ubuntu 24.04 LTS Desktop or Windows 11 with Python 3 | 1 | Yes |
| GRC-NET | Lab segment (if run in a VM) | VirtualBox internal network / Hyper-V private switch | 1 | Yes |

## 4. Topology

```mermaid
flowchart LR
    A["ANALYST01<br/>10.0.105.10/24<br/>risk_montecarlo.py"] --- N(("GRC-NET<br/>10.0.105.0/24"))
```

Shared responsibility that failed:

```mermaid
flowchart LR
    subgraph PG["PayGrid (processor)"]
        SP["Support portal<br/>no MFA"] --> EX["Bulk export<br/>logging only"]
    end
    subgraph EL["Example Logistics (controller)"]
        HR["HR admins in PayGrid portal<br/>no MFA (CUEC not operated)"]
        INV["Data-flow inventory<br/>understated"]
    end
    EX -- "412 records" --> ATT["Attacker"]
    PG -- "notice after 5 days<br/>(contract: 24 h)" --> EL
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
| [scripts/risk_montecarlo.py](scripts/risk_montecarlo.py) | Seeded Monte Carlo of treatment options: mean, P90, P99 annual cost vs appetite |
| [data/treatment-options.json](data/treatment-options.json) | Five options as first drafted (contains wrong assumptions) |
| [data/breach-timeline.csv](data/breach-timeline.csv) | Timeline from PayGrid's reports and our records |
| [data/msa-extract.md](data/msa-extract.md) | Contract clauses and CUEC schedule |
| [data/insurance-extract.md](data/insurance-extract.md) | Cyber policy limits, sublimit, conditions |
| [data/data-flow-inventory.csv](data/data-flow-inventory.csv) | Documented vs actual data sent |
| [data/register-extract.csv](data/register-extract.csv) | R04 as it stands |
| [solution/](solution/) | Corrected options, decision paper, rules of engagement for the audit |

## 8. Implementation Steps

**Task 1 — Timeline vs contract (5.3.b, 5.3.c)**

From `breach-timeline.csv` compute: vendor awareness → notification (5 days 7.5 hours; contract 24 hours), our
receipt → CISO (one more day). List the contractual consequences (material breach, termination for cause,
higher liability cap for data-protection breaches) and the obligations that start on *our* awareness (insurer
notice within 72 hours, legal notifications as advised by Legal).

**Task 2 — Re-identify and re-assess (5.2.a, 5.2.b, 5.2.c)**

Compare `data_documented` with `data_actually_sent` in the data-flow inventory. Re-score R04: an incident occurred
(likelihood ≥ 3); bank accounts and national IDs make impact 5. Explain why "transfer" in the register was wrong:
insurance moves part of the financial loss, never the accountability or the reputational and legal impact.

**Task 3 — Assurance gaps (5.3.c)**

Read the CUEC schedule: our HR administrators had no MFA in the PayGrid portal. Read insurance condition 4.2. Explain
how one control gap on *our* side undermines both the vendor's SOC 2 assurance and our insurance cover.

**Task 4 — Quantify the options (5.2.e, 5.2.f)**

```bash
python3 scripts/risk_montecarlo.py data/treatment-options.json
```

Then correct the two wrong assumptions in a copy: the provider-event **sublimit** is USD 250,000, not the
USD 1,000,000 aggregate limit; the exit option costs more (proprietary export, 30-day exit window → annual equivalent
USD 95,000). Re-run and compare. Explain why "Point ALE" (frequency × most likely loss) is lower than the simulated
mean for every option.

**Task 5 — Decide (5.2.d, 5.2.e, 5.2.f, 5.3.d)**

Write the decision paper: faults, options table with mean/P90, recommendation, register update, constraints
(staffing, resource availability, legal retention of payroll data, geography, ROI, lock-in, assurance mechanisms).

**Task 6 — For-cause audit and re-tender (5.3.a, 5.3.e)**

Draft rules of engagement for the audit under MSA 12.6 (10 business days after an incident; no active testing
without separate permission). Draft the EOI/RFP knock-outs for a replacement provider based on what failed.

## 9. Verification

| Check | Expected |
|---|---|
| Timeline | Vendor delay 5 d 7.5 h vs 24 h; internal delay 1 day |
| Register | R04 likelihood ≥ 3, impact 5, treatment no longer "transfer" alone |
| Simulation, drafted inputs | Transfer within appetite (P90 285,311) — a false comfort |
| Simulation, corrected inputs | Transfer **NO** (P90 1,035,311); mitigate, avoid and mitigate+transfer within appetite |
| Paper | Seven faults, options, recommendation, constraints, RoE, RFP knock-outs |

## 10. Expected Output

Real output (seed 42, 20,000 trials), drafted inputs:

```text
20000 simulated years per option, seed 42; appetite: P90 annual cost <= 600,000
Option                       Treatment  Point ALE       Mean        P90         P99  Within appetite
Accept (status quo)          accept       120,000    295,789  1,240,311   2,605,425  NO
Mitigate (contract + control mitigate     105,000    157,360    494,722   1,308,578  yes
Transfer (cyber insurance)   transfer     165,000    148,542    285,311   1,650,425  yes
Avoid (exit to new provider) avoid         80,000    102,154     60,000     812,065  yes
Mitigate + transfer          mitigate     150,000    124,275    205,000     353,578  yes
```

Corrected inputs ([solution/treatment-options-corrected.json](solution/treatment-options-corrected.json)):

```text
Accept (status quo)          accept       120,000    295,789  1,240,311   2,605,425  NO
Mitigate (contract + control mitigate     105,000    157,360    494,722   1,308,578  yes
Transfer (cyber insurance)   transfer     165,000    278,583  1,035,311   2,400,425  NO
Avoid (exit to new provider) avoid        115,000    137,154     95,000     847,065  yes
Mitigate + transfer          mitigate     150,000    168,685    289,918   1,103,578  yes
```

## 11. Troubleshooting Scenarios

| # | Fault (all present) | Where | Root cause | Fix |
|---|---|---|---|---|
| 1 | Late vendor notification | Timeline vs MSA 12.3 | Vendor process | Enforce the clause; termination-for-cause option |
| 2 | Slow internal escalation | Timeline | Vendor notices go to the business owner only | Security contact in every contract; forward rule |
| 3 | Register says "transferred" with likelihood 2 | Register | Treatment misunderstood; no post-incident review | Re-assess; combine treatments |
| 4 | Impact underestimated | Data-flow inventory | Export grew over time, inventory never updated | Minimise data sent; inventory review per change |
| 5 | Insurance limit assumed wrong | Options JSON vs policy | Nobody read the sublimit | Model the real limit (250k) |
| 6 | CUEC not operated | MSA schedule 3 | SOC 2 report filed, not read | Map every CUEC to an internal control owner |
| 7 | Exit cost underestimated | MSA 16.1 | Lock-in ignored at selection | Exit clauses and open formats in the next RFP |
| 8 | Inject: `--seed` changed per option | Option ranking changes slightly between runs | Different random streams | Same seed per option (common random numbers) for fair comparison |

## 12. Final Solution

See [solution/decision-paper.md](solution/decision-paper.md) (faults, corrected quantification, recommendation:
mitigate now + keep insurance + prepare exit via RFP; R04 residual 8), and
[solution/rules-of-engagement-forensic-audit.md](solution/rules-of-engagement-forensic-audit.md).

## 13. Lessons Learned

- Third-party risk is shared: the vendor's controls, your complementary controls and your contracts all matter.
- Transfer reduces financial loss within limits and conditions; read the sublimits and conditions.
- Ranges beat point estimates; decide against an appetite expressed as a percentile.
- Incidents are the best time to fix registers, inventories and contracts — and to plan the exit you should have
  negotiated at selection.

## 14. Cleanup and Reset

1. Delete your edited copies of the options file and the paper drafts; `data/` is unchanged.
2. Nothing else is created.
