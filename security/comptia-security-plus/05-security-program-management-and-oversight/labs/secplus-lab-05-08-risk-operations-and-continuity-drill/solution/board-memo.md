# Q4 2026 risk report to the Executive Committee (answer key, condensed)

**Headline:** four risks are above appetite after the quarterly review. Each needs a decision today: fund
additional treatment, or accept formally for a limited time.

| Risk | Residual / appetite | Why it rose | Options | Recommendation |
|---|---|---|---|---|
| R01 Portal SQL injection | 12 / 9 | KRI-01: four critical internet-facing vulnerabilities open > 30 days | (a) 6-week remediation sprint, USD 40k contractor cost; (b) accept until Q1 | (a); interim WAF blocking mode |
| R04 Payroll provider breach | 9 / 8 | Provider incident on 2026-10-14; attestation expired (KRI-05) | (a) exercise right to audit; (b) re-tender (lab 05-03 process); (c) accept | (a) now, (b) if the audit is adverse |
| R09 Domain admin compromise | 12 / 9 | Vishing near-miss at help desk | (a) phishing-resistant MFA for admins + call-back verification for resets, USD 25k | (a) |
| R10 BEC refund diversion | 9 / 8 | KRI-04 click rate rose to 15% | (a) targeted BEC training + mandatory call-back control; (b) accept | (a) |

**Housekeeping corrected during the review:** R05 closed with evidence (scanners replaced); R07 reinstated (it had
been deleted without a decision); R08 owner restored; new risks R11 (SOC staffing) and R12 (customs data
residency, from the regulatory event).

**Continuity:** the DR drill met the order-database RTO but missed the RPO when backups ran every 12 units
against a target of 10. Backup frequency for the order database moves to every 5 units (log shipping), and the
BIA and DR plan (PLN-002) are updated. Next drill: Q1 2027, including the manual approval steps that caused the
slow restore in the third run.

**Review rhythm:** high and critical risks monthly by owners; full register quarterly with KRIs; annual appetite
review by the Executive Committee; ad-hoc review after any major incident, regulatory change or major change.
