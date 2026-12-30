# Answer key — Internal audit report: identity and access management (condensed)

**Engagement:** internal audit (reports to the audit committee), charter section "IT general controls";
frequency yearly (high risk). **Scope:** AD accounts and privileged groups of corp.example.com, 2026-01-01 to
2026-12-29. **Criteria:** POL-003 Access Control Policy (leavers within one business day, quarterly privileged
review), ISO/IEC 27001:2022 Annex A 5.16 identity management, 5.18 access rights, 8.2 privileged access rights;
NIST CSF 2.0 PR.AA. **Approach:** evidence export with hash manifest, 100% analytics (iam_audit.py), interview
with the service desk lead, functional test of a disabled account, authenticated (known-environment) review.

| # | Finding | Evidence | Rating | Owner | Recommendation |
|---|---|---|---|---|---|
| 1 | Leaver accounts enabled; one used 9 days after termination | kreyes12, tpark27 (logon 2026-09-30) | High | HR Director + IT Ops | Automate disable from HR feed; investigate tpark27 activity as a potential incident |
| 2 | Unapproved Domain Admins | ymoreau6; svc_backup (service account with DA) | High | CISO | Remove; service account only in Backup Operators; managed service account |
| 3 | Privileged access review ineffective | Q3 self-review by jito3; Q4 not signed | Medium | CISO | Independent reviewer; review evidence retained |
| 4 | Orphan accounts | svc_backup, temp.contractor without owner | Medium | IT Ops | Owner attribute mandatory; contractor expiry dates |
| 5 | Dormant accounts | ystone8 (140 days), jreyes21 (never logged on) | Low | IT Ops | Disable after 90 days of inactivity |

**Benchmarking:** total exceptions 11 vs 15 last year; leavers improved (6 → 2) but use-after-termination
appeared (0 → 1) and review quality fell — the trend matters more than the total.

**Threat context (reference sources):** MITRE ATT&CK T1078 Valid Accounts (T1078.002 Domain Accounts) is the
technique enabled by finding 1 and 2. In the Cyber Kill Chain, abuse of a leaver account skips delivery and
exploitation and starts at installation/actions on objectives. Diamond Model for the tpark27 event: adversary =
possibly the former employee; capability = valid credentials; infrastructure = VPN from an external address;
victim = file server data. Pass to the SOC for investigation (lab 04 module).

**Functional test:** disabled test account `audit.test` → logon attempt returns "account disabled" (event 4625
with status 0xC0000072 on the DC); control works when executed — the failure is in the trigger (HR feed), not in AD.

**Assessment types:** the export-based review is a known environment (auditor has documentation and read
access); an unauthenticated scan of DC01 would be an unknown-environment view and would not reveal any of these
findings — choose the method by the question you need answered.
