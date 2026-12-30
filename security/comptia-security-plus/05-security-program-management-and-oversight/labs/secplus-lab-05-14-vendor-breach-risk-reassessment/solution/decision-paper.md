# Answer key — PayGrid breach: risk reassessment and decision paper (condensed)

## Faults found

| # | Fault | Evidence | Consequence |
|---|---|---|---|
| 1 | Notification 5 days 7.5 h after awareness vs 24 h (MSA 12.3) | Timeline 2026-10-09 08:30 → 10-14 16:05 | Material breach → termination-for-cause right (15.2); breach of clause 12 raises the liability cap to ~USD 255k |
| 2 | Our own internal hand-off took another day (HR → CISO) | 10-15 09:00 | Our 72 h insurer notice and any legal notification clock started at *our* awareness on 10-14 — escalation path must go straight to the CISO/privacy officer |
| 3 | Register R04 still likelihood 2, "transferred" | register-extract.csv | An incident happened; likelihood ≥ 3; "transfer" was wrong — insurance does not transfer accountability |
| 4 | Data-flow inventory understated data shared (bank accounts, national IDs, addresses) | DF-07 | Impact underestimated; data minimisation failure; notification scope larger |
| 5 | Insurance limit assumed USD 1M; sublimit for provider events is USD 250k | insurance-extract | Transfer alone is outside appetite (P90 1.04M) |
| 6 | Complementary user entity control not operated: our HR admins in PayGrid had no MFA | MSA Schedule 3 / SOC 2 CUEC | Insurance condition 4.2 may reduce cover; shared-responsibility gap on our side |
| 7 | Exit: 30 days, proprietary export | MSA 16.1 | Lock-in; avoid option costs more (annual equivalent 95k, not 60k) |

## Quantitative comparison (corrected inputs, 20,000 simulated years)

| Option | Mean | P90 | Within appetite (P90 ≤ 600k) |
|---|---|---|---|
| Accept | 295,789 | 1,240,311 | No |
| Mitigate | 157,360 | 494,722 | Yes |
| Transfer | 278,583 | 1,035,311 | No |
| Avoid (exit) | 137,154 | 95,000 | Yes (P99 847k: new-provider risk) |
| Mitigate + transfer | 168,685 | 289,918 | Yes |

Note the single-point ALE (frequency × most likely loss) understates the mean in every option because losses are
right-skewed: management should see ranges, not one number.

## Recommendation

1. **Now (mitigate):** enable MFA for our PayGrid admins (CUEC), exercise the for-cause audit right on 10 business
   days' notice under agreed rules of engagement, demand PayGrid's root-cause report and MFA on its support portal.
2. **Keep insurance (transfer)** with the sublimit understood; notify the insurer (72 h condition).
3. **Prepare to avoid:** start an RFP (EOI → RFP with due-diligence knock-outs: 24 h notification accepted, MFA
   everywhere, open export format, 90-day exit assistance); decide at the audit outcome whether to terminate for
   cause.
4. **Register:** R04 likelihood 3, impact 5 (restricted data), residual after option 1+2 = 2 × 4 = 8 (at appetite);
   owner HR Director with CISO as advisor; monthly review until closed.
5. **Constraints:** payroll cut-over only possible at quarter end (resource availability), limited HR staff for
   migration (staffing), employment-law retention of payroll data (legal), new provider must keep data in allowed
   jurisdictions (geography), switching cost vs risk (ROI), proprietary export (lock-in), and assurance mechanisms
   (SOC 2 + right to audit + our own monitoring).
