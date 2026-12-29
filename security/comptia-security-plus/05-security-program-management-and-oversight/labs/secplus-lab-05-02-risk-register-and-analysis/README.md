# Lab 05-02 — Risk Register, Risk Analysis and a First Business Impact Analysis

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-05-02-risk-register-and-analysis` |
| Track / Module | Security — CompTIA Security+ — [05 Security Program Management and Oversight](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 180 minutes |
| Platforms | Any PC with Python 3 (VirtualBox, Hyper-V or VMware Workstation VM optional) |
| Requirements | Python 3.10+ (free), a spreadsheet (LibreOffice Calc is free); no emulator images |
| Exam mapping | CompTIA Security+ SY0-801 V8 — 5.2.a–5.2.f, 5.1.d |
| Validation status | Static review — `risk_tool.py` was run here on the supplied data and on the answer key; the outputs below are real |

## 1. Objective

- Identify assets and name the stakeholder who owns each one (**risk identification**).
- Score risks on a 5 × 5 likelihood × impact matrix and categorise them (**risk assessment**).
- Analyse impact, likelihood, owner and current mitigations, and explain qualitative vs quantitative analysis.
- Maintain a **risk register**, communicate it with a heat map and plan its reviews.
- Choose a **treatment** — transfer, accept, avoid or mitigate — and check residual risk against the risk appetite.
- Calculate **SLE**, **ARO** and **ALE** and decide whether a control is worth its cost.
- Complete a **business impact analysis** (BIA) whose RTO/RPO values feed the continuity and recovery plans.

## 2. Scenario

The CISO of *Example Logistics Ltd* (fictional) must present the first company risk register to the Executive
Committee next month. A junior analyst started it in a spreadsheet (`data/risk-register.csv`) but it has
mistakes. The Executive Committee has approved a risk appetite per category (`data/risk-appetite.csv`). You
also need a first BIA from interviews with process owners (`data/bia.csv`) so that the continuity plan in lab
05-01 gets real RTO and RPO numbers.

## 3. Required Devices

| Device | Role | Suggested image | Qty | Free option |
|---|---|---|---|---|
| ANALYST01 | Risk analyst workstation | Ubuntu 24.04 LTS Desktop or Windows 11 with Python 3 and LibreOffice | 1 | Yes |
| GRC-NET | Lab segment (only if you run it in a VM) | VirtualBox internal network / Hyper-V private switch | 1 | Yes |

## 4. Topology

```mermaid
flowchart LR
    A["ANALYST01<br/>10.0.105.10/24<br/>risk_tool.py + spreadsheet"] --- N(("GRC-NET<br/>10.0.105.0/24"))
```

The "topology" that matters here is the risk workflow:

```mermaid
flowchart LR
    I["Identify<br/>assets + owners"] --> AS["Assess<br/>score + category"] --> AN["Analyse<br/>impact, likelihood,<br/>mitigations, ALE"] --> T["Treat<br/>transfer / accept /<br/>avoid / mitigate"] --> R["Register<br/>communicate + review"] --> I
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| ANALYST01 | ens3 | 10.0.105.10/24 | Only needed if the workstation is a VM on GRC-NET |

## 6. VLAN Table

Not applicable — a paperwork-and-analysis lab on a single untagged segment.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/risk_tool.py](scripts/risk_tool.py) | `register` (scores, bands, appetite and quality checks, heat map), `ale` (SLE/ALE/net value), `bia` (MTD/RTO/RPO checks) |
| [data/assets.csv](data/assets.csv) | Asset inventory with owner, classification and value |
| [data/risk-register.csv](data/risk-register.csv) | Draft register with deliberate faults |
| [data/risk-appetite.csv](data/risk-appetite.csv) | Maximum residual score per category, approved by the Executive Committee |
| [data/quant.csv](data/quant.csv) | Asset value, exposure factor, ARO, proposed control and its cost |
| [data/bia.csv](data/bia.csv) | BIA interview results with deliberate faults |
| [solution/](solution/) | Answer key: corrected register (with two added risks) and BIA |

## 8. Implementation Steps

**Task 1 — Risk identification (5.2.a)**

1. Read `data/assets.csv`. For each asset write one threat and one vulnerability you can think of. Asset owners
   are business roles (Head of Sales Ops owns order data), not IT — IT is the *custodian*.
2. Add two risks of your own to a copy of the register: one on the domain controllers (A08) and one financial
   risk such as business e-mail compromise. Use the next ids, R09 and R10.

**Task 2 — Assessment and analysis (5.2.b, 5.2.c)**

1. Use the scales below to score likelihood and impact for your two risks; record current mitigations.

   | Score | Likelihood (next 12 months) | Impact |
   |---|---|---|
   | 1 | Rare (< 5%) | Negligible: < USD 10k, no customer effect |
   | 2 | Unlikely (5–20%) | Minor: < USD 100k, internal disruption < 4 h |
   | 3 | Possible (20–50%) | Moderate: < USD 500k, customers affected < 1 day |
   | 4 | Likely (50–80%) | Major: < USD 2M, regulator notified, outage < 3 days |
   | 5 | Almost certain (> 80%) | Severe: > USD 2M, licence or survival at risk |

2. Run the register check and heat map:

   ```bash
   python3 scripts/risk_tool.py register data/risk-register.csv \
       --assets data/assets.csv --appetite data/risk-appetite.csv --heatmap
   ```

3. Explain in two sentences why a 5 × 5 score is *qualitative* even though it is a number (ordinal scales:
   a 4 is not "twice" a 2).

**Task 3 — Quantitative analysis (5.2.f)**

1. `python3 scripts/risk_tool.py ale data/quant.csv`
2. Verify R01 by hand: SLE = 2,000,000 × 0.40 = 800,000; ALE = 800,000 × 0.25 = 200,000.
3. Explain why the laptop-tracking control for R02 is rejected even though it reduces risk, and what cheaper
   control would close the real gap (finish BitLocker rollout to the remaining 20%).

**Task 4 — Treatment and appetite (5.2.e, 5.2.f)**

For each risk, justify the treatment: R04 *transfer* (cyber insurance and contract indemnity move the financial
impact but not the accountability), R05 *accept* (who may accept?), R08 *avoid* (stop loading tags before
consent), the rest *mitigate*. Any residual above the category appetite must be treated further or accepted by
the Executive Committee — this is **management oversight**.

**Task 5 — Fix the register (5.2.d)**

Correct every ERROR the tool reports and re-run until `0 error(s)`. Then write a one-page summary for the
Executive Committee: top five risks by inherent score, residual position against appetite, decisions needed.
Agree a review rhythm: high and critical risks monthly, others quarterly, whole register yearly and after any
major incident or change.

**Task 6 — Business impact analysis (5.2.f, 5.1.d)**

1. `python3 scripts/risk_tool.py bia data/bia.csv`
2. Fix the three issues. Remember: RTO must be shorter than MTD, and backups must run at least as often as the
   RPO. The sorted output is your recovery priority list for the disaster recovery plan; regulatory and legal
   impacts (late pay breaches employment law) belong in the impact columns.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Register clean | `python3 scripts/risk_tool.py register <your file> --assets data/assets.csv --appetite data/risk-appetite.csv` | `0 error(s)` |
| Every risk owned | Owner column has no `-` | Accountability assigned |
| Residual within appetite | No `exceeds ... appetite` lines | Oversight satisfied or formally accepted |
| BIA consistent | `python3 scripts/risk_tool.py bia <your file>` | `0 issue(s)` |
| Answer key | Same commands on `solution/*.csv` | `0 error(s), 1 warning(s)` and `0 issue(s)` |

## 10. Expected Output

Real output from the supplied data (run here with `--today 2026-12-29`):

```text
ID     Category      Owner                  Inh Band     Res Band     Treatment
R01    technical     Head of Digital         20 Critical   8 Medium   mitigate
R02    operational   IT Operations Manager   12 High       4 Low      mitigate
R03    technical     -                       15 High      15 High     mitigate
R04    third-party   HR Director              8 Medium     6 Medium   transfer
R05    operational   Warehouse Manager        6 Medium     6 Medium   accept
R06    technical     IT Operations Manager    9 Medium    12 High     mitigate
R07    operational   COO                     10 High       8 Medium   mitigate
R08    compliance    Privacy Officer         12 High       4 Low      avoid

Inherent heat map (rows = likelihood 5..1, columns = impact 1..5)
  L5 |  .  .  .  .  .
  L4 |  .  .  1  .  1
  L3 |  .  1  1  1  1
  L2 |  .  .  .  1  1
  L1 |  .  .  .  .  .
       I1 I2 I3 I4 I5

ERROR R03: no risk owner — nobody is accountable for treatment
WARN  R03: 'mitigate' but residual equals inherent — no control effect recorded
ERROR R03: residual 15 exceeds technical appetite 9 — treat further or escalate for executive acceptance
ERROR R05: risk accepted but no acceptance authority recorded
ERROR R06: residual score 12 is higher than inherent 9
ERROR R06: residual 12 exceeds technical appetite 9 — treat further or escalate for executive acceptance
ERROR R07: review overdue since 2026-06-30
WARN  R08: owner 'Privacy Officer' differs from asset owner 'Head of Digital' — confirm stakeholder ownership
WARN  R08: current mitigations not recorded
Result: 8 risk(s), 6 error(s), 3 warning(s)
```

```text
$ python3 scripts/risk_tool.py ale data/quant.csv
ID             AV    EF        SLE   ARO        ALE |  ALE after Control/yr  Net value  Decision
R01     2,000,000  0.40    800,000  0.25    200,000 |     40,000     60,000    100,000  control pays off
R02         2,500  1.00      2,500 12.00     30,000 |     18,000     40,000    -28,000  control costs more than the risk it removes
R03     1,500,000  0.30    450,000  0.20     90,000 |     15,000     25,000     50,000  control pays off
R06       300,000  0.50    150,000  0.50     75,000 |     15,000     10,000     50,000  control pays off

$ python3 scripts/risk_tool.py bia data/bia.csv
Process                      MTD   RTO   RPO Backup  Check
Order intake                   8     4  0.25   0.25  ok
Dispatch scheduling           12     8     1     24  backup every 24 h cannot meet RPO 1 h
Customer portal               24    12     4      4  ok
Internal file shares          48    24    24     24  no process owner
Driver payroll                72    96    24     24  RTO exceeds MTD
Result: 3 issue(s); recovery priority = ascending MTD (top row first)
```

## 11. Troubleshooting Scenarios

| # | Fault (already in the data) | Symptom | Root cause | Fix (answer key) |
|---|---|---|---|---|
| 1 | R03 has no owner | `no risk owner` | Risk raised by IT, never assigned to the business | Owner = Head of Sales Ops (asset owner); IT is custodian |
| 2 | R03 residual = inherent, above appetite | Two findings | Treatment "mitigate" chosen but no new control planned | Plan immutable off-domain backups → residual 3 × 3 = 9 |
| 3 | R05 accepted without authority | `no acceptance authority` | Warehouse manager "accepted" informally | Record the COO's acceptance (residual 6 is inside appetite 9) |
| 4 | R06 residual higher than inherent | `residual ... higher than inherent` | Analyst swapped residual and target columns | Residual 2 × 3 = 6 after automated patching |
| 5 | R07 review overdue | `review overdue` | No review rhythm | Review date 2027-03-31 and a monthly review for high risks |
| 6 | BIA: RTO 96 h > MTD 72 h | `RTO exceeds MTD` | Recovery estimate taken from IT, not the business | RTO 48 h |
| 7 | BIA: daily backup vs 1 h RPO | `cannot meet RPO` | Backup schedule never compared with RPO | Hourly log shipping (backup interval 1 h) |

**Extra fault to inject:** change R02 `likelihood` to `High`. Symptom: `values must be integers 1-5`. Cause:
mixing qualitative labels with the numeric scale; keep labels in a separate column if needed.

## 12. Final Solution

[solution/risk-register.csv](solution/risk-register.csv) has ten owned, scored and treated risks, all
inside appetite (one deliberate warning remains: R10's owner differs from the asset owner because BEC is owned
by Finance — acceptable and documented). [solution/bia.csv](solution/bia.csv) passes all checks and gives the
recovery order: order intake → dispatch → portal → file shares → payroll.

## 13. Lessons Learned

- A risk without an owner is a wish, not a risk. Owners are business stakeholders.
- The 5 × 5 matrix is quick and good for communication; ALE is better for spending decisions, but only as good
  as its estimates — show the assumptions.
- A control can reduce risk and still be a bad investment (R02).
- Residual risk above appetite requires a management decision; that decision must be recorded.
- BIA numbers drive the continuity and DR plans: RTO < MTD, backup interval ≤ RPO.

## 14. Cleanup and Reset

1. Delete your working copies of the CSV files; the supplied `data/` files are never modified by the script.
2. If you used a VM, revert ANALYST01 to its clean snapshot. Nothing else is created.
