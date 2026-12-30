# Answer key — November vendor review pack (condensed)

## 1. SLA dispute (RouteCloud API, MSA schedule 2)

| Item | Vendor report | Our measurement | Contract rule |
|---|---|---|---|
| 04 Nov incident | 22 min | 27 min | Our timestamps from an independent probe |
| 08 Nov maintenance | Excluded | Excluded | Announced 9 days ahead, Sunday 01:30–03:00: valid |
| 18 Nov "maintenance" | Excluded | **Counted** (45 min) | Announced 17 h ahead, Wednesday: not valid maintenance |
| 21 Nov TLS failures | Missing | 8 min | Vendor monitoring gap — ask for root cause |
| 25 Nov incident | 8 min | 10 min | — |
| Availability | 99.930% (MET) | **99.791% (BREACHED)** | SLA 99.9% |
| Credit | — | 10% of monthly fee = USD 1,000 | Credit table < 99.9% |

The SLO error budget (22 min at 99.95%) was used 418%: raise in the monthly service review even beyond the credit.

## 2. Registry actions

| Vendor | Action | Owner | Due |
|---|---|---|---|
| PayGrid (T1) | Overdue assessment → questionnaire scored 62% with four critical gaps; exercise right to audit; demand current attestation and pentest summary; build exit plan; contract ends 2027-02-28 → start RFP now as fallback | HR Director + CISO | 2027-01-31 |
| RouteCloud (T1) | Assign business owner (COO); negotiate right-to-audit clause at renewal; until then rely on ISO certificate and SLA monitoring | COO | 2027-01-15 |
| PrintPro (T2) | Contract expired 2026-12-15: emergency extension or exit; overdue assessment; ISO certificate expired | IT Ops Manager | 2027-01-10 |
| ShredSafe, CleanCo, Alder | No action | — | — |

## 3. Right-to-audit notice and rules of engagement (PayGrid)

- Notice: 30 days, per MSA clause; scope = MFA for administrators, breach-notification process, subprocessors,
  last penetration test; on-site or remote evidence review; independent auditor acceptable.
- Rules of engagement for any technical testing: only with PayGrid's written permission; test tenant only; no
  production data; named contacts and stop word; PayGrid's other customers out of scope; results shared under NDA.
  Without permission, testing a SaaS platform you do not own is unauthorised access.

## 4. Limitations/constraints noted

Staffing (one person runs TPRM part time → tiering focuses effort on tier 1), resource availability (audit budget
for one on-site audit per year), environment (SaaS: no access to infrastructure, rely on attestations), legal and
regulatory (payroll = restricted personal data; breach-notification duty), geography/jurisdiction (PayGrid
subprocessors in a third country under review), financial/ROI (switching cost vs risk), vendor lock-in (no exit
plan, proprietary payroll export), assurance mechanisms (SOC 2/ISO, right to audit, SLA reports, own probes).
