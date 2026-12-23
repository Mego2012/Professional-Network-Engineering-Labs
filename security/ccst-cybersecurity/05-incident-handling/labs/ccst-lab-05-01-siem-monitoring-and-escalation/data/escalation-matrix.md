# Escalation matrix (lab SOC, fictional organisation)

| Severity | Criteria (any) | Owner | Escalate to | Response target | Notify |
|---|---|---|---|---|---|
| S4 Low | Blocked activity, single host, no success, no sensitive data | Tier 1 | — (document) | Next business day | — |
| S3 Medium | Malware detected and auto-remediated; repeated failures against one account; policy violation by a user | Tier 1 → Tier 2 | Tier 2 analyst | 4 hours | System owner |
| S2 High | Success after brute force; new admin account not in a change ticket; malware not remediated; internal host scanning | Tier 2 | IR lead, IT manager | 1 hour | System owner, IT manager |
| S1 Critical | Multiple hosts compromised; ransomware; confirmed or likely exposure of regulated data (PHI, card data, student records, EU personal data); domain admin compromise | IR lead | Management, legal/privacy officer, external IR retainer | Immediately (24x7) | Legal decides regulator/customer notification; record discovery time |

Always escalate when unsure, when regulated data might be involved, or when containment needs a
business decision. Record the time of every escalation.
