# Lab 05-09 — Third-Party Monitoring: Independent SLA Measurement, Registry and Assessments

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-05-09-third-party-monitoring-and-sla` |
| Track / Module | Security — CompTIA Security+ — [05 Security Program Management and Oversight](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 210 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation (GNS3 optional) |
| Requirements | Ubuntu 24.04 analyst VM (Python 3, curl, OpenSSL) and Ubuntu Server 24.04 vendor VM — all free |
| Exam mapping | CompTIA Security+ SY0-801 V8 — 5.3.a–5.3.e |
| Validation status | Static review — `tprm_tool.py` (sla, registry, questionnaire) was run here on the supplied data; `vendor-service.sh` and `probe.sh` were run locally on 127.0.0.1 (service answered 200, probe logged the outage); the two-VM setup was not built |

## 1. Objective

- Measure a vendor's service yourself (**service-level monitoring**) and recompute availability with the
  contract's rules instead of trusting the vendor's report.
- Apply **SLA** versus **SLO**: contractual breach and service credits versus internal error budget.
- Keep the **vendor registry** healthy: owner, tier, assessment cycle, **compliance attestation**,
  **penetration testing** evidence, **right to audit**, contract end, exit plan.
- Score a **vendor assessment** questionnaire and identify critical gaps.
- Turn monitoring results into decisions (renew, re-tender with an RFP, exit) under real
  **limitations/constraints**, and prepare a right-to-audit notice with **rules of engagement**.

## 2. Scenario

*Example Logistics Ltd* (fictional) depends on RouteCloud's route-optimisation API (SLA 99.9% per month, credits
in MSA schedule 2) and on PayGrid for payroll. RouteCloud's November report claims 99.93%. The SOC ran its own
probe and disagrees. The CISO also asks for the quarterly registry review and PayGrid's overdue assessment.

## 3. Required Devices

| Device | Role | Suggested image | Qty | Free option |
|---|---|---|---|---|
| ANALYST01 | Vendor manager | Ubuntu 24.04 LTS Desktop (Python 3, curl) | 1 | Yes |
| VENDOR01 | Simulated vendor API | Ubuntu Server 24.04 LTS (OpenSSL) | 1 | Yes |
| GRC-NET | Lab segment | VirtualBox internal network / Hyper-V private switch | 1 | Yes |

## 4. Topology

```mermaid
flowchart LR
    A["ANALYST01<br/>10.0.105.10/24<br/>probe.sh, tprm_tool.py"] -- "HTTPS 8443 /health every 30 s" --- N(("GRC-NET<br/>10.0.105.0/24"))
    V["VENDOR01<br/>10.0.105.60/24<br/>openssl s_server -WWW"] --- N
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| ANALYST01 | ens3 | 10.0.105.10/24 | Probe and analysis |
| VENDOR01 | ens3 | 10.0.105.60/24 | `https://10.0.105.60:8443/health` |

## 6. VLAN Table

Not applicable — single untagged lab segment.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/tprm_tool.py](scripts/tprm_tool.py) | `sla`, `registry`, `questionnaire` subcommands |
| [scripts/probe.sh](scripts/probe.sh) | Independent probe writing outage intervals |
| [scripts/vendor-service.sh](scripts/vendor-service.sh) | Simulated vendor health endpoint |
| [data/vendor-report-2026-11.csv](data/vendor-report-2026-11.csv) | Vendor's November incident/maintenance report |
| [data/outages-ours-2026-11.csv](data/outages-ours-2026-11.csv) | Our probe's outages for November |
| [data/vendor-registry.csv](data/vendor-registry.csv) | Registry with six vendors |
| [data/questionnaire-paygrid.csv](data/questionnaire-paygrid.csv) | PayGrid's assessment answers |
| [solution/vendor-review-pack.md](solution/vendor-review-pack.md) | Answer key |

## 8. Implementation Steps

**Task 1 — Build your own measurement (5.3.c)**

1. On VENDOR01: `bash vendor-service.sh` (starts HTTPS on 8443).
2. On ANALYST01: `./scripts/probe.sh https://10.0.105.60:8443/health outages-live.csv 10`.
3. Stop the service for about two minutes, restart it, stop the probe. `outages-live.csv` now has one outage.
   Discuss: why must the probe run from *your* network and log UTC times? (Independence, and the contract
   measures in UTC.)

**Task 2 — November SLA (5.3.b, 5.3.c)**

```bash
python3 scripts/tprm_tool.py sla --month 2026-11 \
    --ours data/outages-ours-2026-11.csv --vendor data/vendor-report-2026-11.csv
```

Explain each difference between the vendor's 99.930% and your 99.791%: the 18 November "emergency maintenance"
was announced 17 hours ahead on a Wednesday, so it counts as downtime; the 21 November TLS failures are absent from
the vendor report. Draft the credit claim (10% of the fee). Then explain the SLO: 99.95% leaves 22 minutes of
error budget; 90 minutes used = 418% — a service-review topic even if no credit applied.

**Task 3 — Registry review (5.3.c, 5.3.d)**

```bash
python3 scripts/tprm_tool.py registry data/vendor-registry.csv
```

For each issue decide owner, action and due date. Note how tiering is itself a response to *staffing
limitations*: tier 1 gets yearly assessment and pentest evidence, tier 3 almost nothing.

**Task 4 — Vendor assessment (5.3.c)**

```bash
python3 scripts/tprm_tool.py questionnaire data/questionnaire-paygrid.csv
```

Which critical gaps would trigger the right-to-audit clause? Which is also a contract problem (24-hour breach
notice in the MSA vs answer "no")?

**Task 5 — Decide and document (5.3.a, 5.3.d, 5.3.e)**

1. PayGrid's contract ends 2027-02-28 and it has no exit plan: start a fallback RFP (lab 05-03 process) with due
   diligence knock-outs, while exercising the right to audit.
2. Write the right-to-audit notice and the rules of engagement for any technical testing (PayGrid's written
   permission, test tenant only, stop word, other customers out of scope).
3. List the limitations/constraints that shape your recommendation.

## 9. Verification

| Check | Expected |
|---|---|
| Live probe | `outages-live.csv` has one row with start and end in UTC |
| SLA | `Our monitoring ... 99.791%`, `SLA 99.9% -> BREACHED`, credit 1,000 |
| Registry | `Result: 10 issue(s)`; ShredSafe, CleanCo and Alder `ok` |
| Questionnaire | `OVERALL 62%` and four `CRITICAL GAP` lines |
| Pack | Claim letter, registry action table, audit notice and RoE, constraints list |

## 10. Expected Output

Real output (run here, registry with `--today 2026-12-29`):

```text
$ python3 scripts/tprm_tool.py sla --month 2026-11 --ours data/outages-ours-2026-11.csv --vendor data/vendor-report-2026-11.csv
Vendor-classified maintenance:
  2026-11-08T01:30:00Z -> 2026-11-08T03:00:00Z: valid maintenance
  2026-11-18T09:00:00Z -> 2026-11-18T09:45:00Z: not announced 5 days ahead
Month 2026-11: 43200 minutes, valid maintenance 90 min
Vendor report : downtime     30 min, availability 99.930%
Our monitoring: downtime     90 min, availability 99.791%
SLA 99.9% -> BREACHED; SLO 99.95% error budget 22 min, used 90 min (418%)
Service credit: 10% of fee = 1,000

$ python3 scripts/tprm_tool.py registry data/vendor-registry.csv
V-0042 Alder MDR              T1  ok
V-0017 PayGrid Payroll SaaS   T1  vendor assessment overdue for tier 1; no current compliance attestation; no penetration-test summary in the last 12 months; tier 1 without exit plan (lock-in); contract ends 2027-02-28: renew, re-tender or exit decision due
V-0023 RouteCloud             T1  no business owner; tier 1 without right-to-audit clause
V-0031 PrintPro Managed Print T2  vendor assessment overdue for tier 2; no current compliance attestation; contract expired 2026-12-15 — service running without a contract
V-0055 ShredSafe              T2  ok
V-0060 CleanCo                T3  ok
Result: 10 issue(s)

$ python3 scripts/tprm_tool.py questionnaire data/questionnaire-paygrid.csv
  Access control           70%
  Assurance                30%
  Data protection          80%
  Governance              100%
  Incident response        40%
  Resilience               75%
  OVERALL                  62%
  CRITICAL GAP: Q03 MFA enforced for all administrative access -> partial
  CRITICAL GAP: Q07 Customers notified of personal data breaches within 24 hours -> no
  CRITICAL GAP: Q11 Independent penetration test of the platform in the last 12 months -> no
  CRITICAL GAP: Q12 Current SOC 2 Type II or ISO/IEC 27001 certificate -> partial
```

Probe run locally against the simulated service when it was stopped (real):

```text
2026-12-30T02:26:26Z DOWN (HTTP 000)
```

## 11. Troubleshooting Scenarios

**Fault A — local time in the probe log.** *Break:* edit `probe.sh` to use `date +%FT%T` (no `-u`, no `Z`).
*Symptom:* `tprm_tool.py` fails or outages shift by your UTC offset and overlap the wrong maintenance window.
*Fix:* always log UTC with an explicit `Z`.

**Fault B — probe on the vendor's side.** If the probe runs on VENDOR01 itself (`https://127.0.0.1:8443`), network
and certificate problems never show up — like the 21 November TLS failures the vendor missed. *Fix:* measure from
the consumer side.

**Fault C — maintenance accepted at face value.** *Break:* run `sla` with the 18 November row's
`announced_on` changed to `2026-11-10T09:00:00Z`. *Symptom:* still counted, now because it is outside the Sunday
window. *Root cause analysis:* both conditions of the contract must hold. *Fix:* none — the contract decides.

**Fault D — tier 1 vendor without owner.** RouteCloud has no business owner, so nobody chased the missing
right-to-audit clause. *Fix:* the registry must not accept a tier 1 entry without an owner.

## 12. Final Solution

See [solution/vendor-review-pack.md](solution/vendor-review-pack.md): SLA breach with a USD 1,000 credit claim and
evidence table, registry action plan, PayGrid audit notice and rules of engagement, and the constraints shaping the
decision to audit now and prepare a fallback RFP.

## 13. Lessons Learned

- Trust, but verify: vendor reports are the vendor's view; your own measurement and the contract's definitions
  decide SLA compliance.
- SLA breaches cost the vendor money; SLO burn is an early warning for you.
- A registry is only useful if owners, tiers and dates are complete and reviewed.
- Attestations, pentest summaries and right-to-audit are assurance mechanisms; missing ones are findings.
- Testing a vendor's platform requires the vendor's written permission and agreed rules of engagement.

## 14. Cleanup and Reset

1. Stop `probe.sh` and `vendor-service.sh` (Ctrl+C); the service's temporary directory and certificate can be
   deleted (`/tmp/tmp.*`).
2. Delete `outages-live.csv`; revert VENDOR01 to its snapshot if you changed it.
