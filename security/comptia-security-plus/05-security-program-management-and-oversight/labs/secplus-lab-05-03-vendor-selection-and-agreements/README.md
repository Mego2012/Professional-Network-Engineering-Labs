# Lab 05-03 — Third-Party Selection: Scoring, Due Diligence, Agreements and Rules of Engagement

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-05-03-vendor-selection-and-agreements` |
| Track / Module | Security — CompTIA Security+ — [05 Security Program Management and Oversight](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 180 minutes |
| Platforms | Any PC with Python 3 (VM optional) |
| Requirements | Python 3.10+ and a spreadsheet (free); no emulator images |
| Exam mapping | CompTIA Security+ SY0-801 V8 — 5.3.a vendor selection, 5.3.b agreement types, 5.3.c vendor monitoring, 5.3.d limitations/constraints, 5.3.e rules of engagement |
| Validation status | Static review — `vendor_eval.py` was run here on the supplied data (with and without the conflict-of-interest declaration); outputs below are real |

## 1. Objective

- Choose the right solicitation document — **EOI, RFI, RFP or RFQ** — for each stage of a purchase.
- Apply **due diligence** knock-outs before scoring, and handle a **conflict of interest** correctly.
- Compare vendors on weighted score, 3-year TCO, **ROI** and **vendor lock-in**, and write down the other
  **limitations/constraints** (staffing, resources, environment, legal/regulatory, geography, assurance).
- Place contract terms in the right agreement: **MSA, SOW, SLA, SLO, NDA, MOU, MOA**.
- Plan **vendor monitoring**: vendor registry, right to audit, service-level monitoring, vendor assessment,
  compliance attestation, penetration testing.
- Draft **rules of engagement** for testing a third-party service.

## 2. Scenario

*Example Logistics Ltd* (fictional) has 0.5 FTE of security operations capacity and wants a 24×7 managed
detection and response (MDR) service. Procurement ran an EOI (who is interested?), then an RFI to learn the
market ([data/rfi.md](data/rfi.md)), and finally an RFP to three shortlisted, fictional vendors: Alder MDR,
Birch Cyber and Cedar Defence. Three evaluators scored the RFP responses. One of them declared a family link
with a vendor after scoring had started. You must produce the recommendation, the contract structure, the
vendor registry entry and the rules of engagement for an acceptance test.

## 3. Required Devices

| Device | Role | Suggested image | Qty | Free option |
|---|---|---|---|---|
| ANALYST01 | Procurement analyst | Ubuntu 24.04 LTS Desktop or Windows 11 with Python 3 and LibreOffice | 1 | Yes |
| GRC-NET | Lab segment (only if run in a VM) | VirtualBox internal network / Hyper-V private switch | 1 | Yes |

## 4. Topology

```mermaid
flowchart LR
    A["ANALYST01<br/>10.0.105.10/24"] --- N(("GRC-NET<br/>10.0.105.0/24"))
```

Procurement flow used in the lab:

```mermaid
flowchart LR
    EOI["EOI<br/>who is interested?"] --> RFI["RFI<br/>what exists? non-binding"] --> NDA["Mutual NDA"] --> RFP["RFP<br/>how would you solve it?<br/>scored"] --> DD["Due diligence<br/>knock-outs"] --> RFQ["RFQ<br/>price for a fixed spec<br/>(if needed)"] --> C["Contract<br/>MSA + SOW + SLA"] --> M["Onboard + monitor<br/>vendor registry"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| ANALYST01 | ens3 | 10.0.105.10/24 | Only when run as a VM |

## 6. VLAN Table

Not applicable — single untagged segment; no network configuration is part of this lab.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/vendor_eval.py](scripts/vendor_eval.py) | Knock-outs, COI recusal, weighted scores, TCO, ROI, lock-in flags, recommendation |
| [data/criteria.csv](data/criteria.csv) | Six scored criteria with weights (sum 100) |
| [data/scores.csv](data/scores.csv) | Scores 0–5 per evaluator, vendor and criterion |
| [data/facts.csv](data/facts.csv) | Due-diligence facts and pricing per vendor |
| [data/coi.csv](data/coi.csv) | Conflict-of-interest declarations |
| [data/rfi.md](data/rfi.md) | The RFI that was sent |
| [data/clauses.md](data/clauses.md) | Ten contract clauses to classify |
| [solution/](solution/) | Clause mapping, recommendation memo, vendor registry entry and monitoring plan, rules of engagement |

## 8. Implementation Steps

**Task 1 — Pick the solicitation document (5.3.a)**

For each situation write EOI, RFI, RFP or RFQ: (a) "We do not know which MDR models exist" → RFI;
(b) "Is anyone interested in bidding for a 3-year contract?" → EOI; (c) "Here is our problem; propose your
solution, method and price" → RFP; (d) "We want 400 licences of product X with 3 years of support; quote" → RFQ.
Then read [data/rfi.md](data/rfi.md) and mark which questions are *due diligence* (A2, A3, C7, D9) and which
are *requirements discovery*.

**Task 2 — Due diligence and conflict of interest (5.3.a)**

1. Run `python3 scripts/vendor_eval.py data`. Read the knock-out section: Cedar fails on jurisdiction and on
   the right-to-audit refusal; Birch passes only because its ISO/IEC 27001 certificate is valid while its SOC 2
   report is older than 12 months.
2. Copy `data/` to `work/`, empty `work/coi.csv` except the header and re-run on `work/`. Record how the
   recommendation flips to Birch Cyber. Explain why the declaration had to be honoured even though it came late,
   and what else procurement should do (re-check E2's comments for influence on others; record the recusal).

**Task 3 — Cost, ROI and lock-in (5.3.d)**

1. Verify Alder's TCO by hand: 120,000 + 124,000 + 128,000 + 15,000 onboarding + 10,000 exit + 0.5 FTE ×
   90,000 × 3 years = 532,000.
2. ROI = (benefit × 3 − TCO) / TCO with the default benefit of USD 200,000 per year (expected-loss reduction
   from the risk register). Re-run with `--benefit 150000` and explain what a negative ROI would mean for the
   business case.
3. List Birch's lock-in factors and one contract clause that would reduce each.

**Task 4 — Agreement types (5.3.b)**

Classify the ten clauses in [data/clauses.md](data/clauses.md). Pay special attention to C2 versus C5 (SLA
versus SLO) and C6 versus C7 (MOU versus MOA).

**Task 5 — Vendor monitoring plan (5.3.c)**

Write the vendor registry entry for the winner and a monitoring plan with frequency and evidence for each of:
right to audit, service-level monitoring, vendor assessment, compliance attestation, penetration testing.
Decide the vendor's tier and justify it from the data and access it gets.

**Task 6 — Rules of engagement (5.3.e)**

Draft rules of engagement for an acceptance test that tries to tamper with the MDR agent on lab laptops.
Include parties and written authorisation (the provider owns the cloud console), scope and exclusions,
allowed techniques, window, stop procedure, data handling and reporting.

**Task 7 — Recommendation memo (5.3.d)**

One page: recommendation, why not the others, and a table of every limitation/constraint and its effect.

## 9. Verification

| Check | How | Expected |
|---|---|---|
| Weights | Script runs without `weights add up` error | Criteria sum to 100 |
| Knock-outs | Section "Due diligence knock-outs" | Cedar FAIL (US data, no right to audit); Alder and Birch pass |
| COI handling | Section "Conflict of interest" | E2 recused for Birch only |
| Recommendation | Last line | `Alder MDR` |
| Clause mapping | Compare with [solution/clause-mapping.md](solution/clause-mapping.md) | ≥ 9 of 10 correct with a sound reason |
| Monitoring plan | All six monitoring activities have frequency and evidence | Complete |

## 10. Expected Output

Real output (run here with `--today 2026-12-29`):

```text
$ python3 scripts/vendor_eval.py data
== Conflict of interest
   E2 recused from scoring Birch Cyber: Close family member is a Birch Cyber account manager
== Due diligence knock-outs
   Alder MDR      pass
   Birch Cyber    pass
   Cedar Defence  FAIL: data stored in US (allowed: EU, UK); refuses right-to-audit clause
== Weighted score (0-5 scale -> 0-100), recused evaluators excluded
   Vendor          Score     3y TCO     ROI  Lock-in  Eligible
   Cedar Defence    88.0    511,500     17%  low      no
   Alder MDR        72.3    532,000     13%  low      yes
   Birch Cyber      66.0    530,000     13%  proprietary data, high exit cost, 5-year term  yes
== Recommendation: Alder MDR (highest weighted score among vendors that passed due diligence)
```

Without the COI declaration (Task 2.2) the tail becomes:

```text
   Cedar Defence    88.0    511,500     17%  low      no
   Birch Cyber      77.3    530,000     13%  proprietary data, high exit cost, 5-year term  yes
   Alder MDR        72.3    532,000     13%  low      yes
== Recommendation: Birch Cyber (highest weighted score among vendors that passed due diligence)
```

## 11. Troubleshooting Scenarios

**Fault A — weights do not add up.** *Break:* change `support` weight to 15. *Symptom:* `ERROR: criteria
weights add up to 105.0, not 100`. *Root cause:* a criterion was added without rebalancing — scores would no
longer be comparable with the published evaluation method. *Fix:* rebalance and record the change *before*
opening responses; changing weights after seeing scores is a fairness problem.

**Fault B — attestation too old.** *Break:* delete Birch's `iso27001_expiry`. *Symptom:* Birch now fails with
`no current independent attestation`. *Root cause:* a SOC 2 Type II report covers a past period; 455 days after
period end it says little about today. *Fix:* request a bridge letter and the new report, or keep the vendor out.

**Fault C — the "best" vendor is ineligible.** The highest score belongs to Cedar. *Symptom:* stakeholders ask
to "make an exception". *Root cause analysis:* knock-outs encode legal and assurance requirements that scores
cannot offset. *Fix:* only the business owner with Legal can change a knock-out, formally and for all bidders.

**Fault D — clause in the wrong document.** Putting the right to audit (C8) in a SOW means it disappears when
that SOW ends. Put lasting rights in the MSA.

## 12. Final Solution

Alder MDR is recommended. The contract set is an MSA (legal terms, right to audit, breach notification within
24 hours, exit assistance), SOW-1 for onboarding, an SLA schedule with service credits and reported SLOs, and
the mutual NDA signed before the RFP. See [solution/recommendation-memo.md](solution/recommendation-memo.md),
[solution/clause-mapping.md](solution/clause-mapping.md),
[solution/vendor-registry-entry.md](solution/vendor-registry-entry.md) and
[solution/rules-of-engagement.md](solution/rules-of-engagement.md).

## 13. Lessons Learned

- Due diligence comes before scoring; a brilliant proposal that breaks a legal requirement is not a candidate.
- Conflicts of interest must be declared, recorded and acted on — they can change the outcome.
- TCO includes internal staff, onboarding and exit costs; lock-in is a future cost.
- SLA = contractual commitment with consequences; SLO = target. Rights that must outlive one project belong in
  the MSA.
- Testing a vendor's service needs the vendor's written permission and rules of engagement.

## 14. Cleanup and Reset

1. Delete the `work/` copy created in Task 2; the supplied `data/` files are unchanged.
2. Delete your memo drafts if you repeat the lab. No systems or accounts are created.
