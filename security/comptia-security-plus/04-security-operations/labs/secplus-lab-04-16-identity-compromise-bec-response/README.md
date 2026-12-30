# Lab 04-16 — Identity Compromise and Business Email Compromise Response

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-04-16-identity-compromise-bec-response` |
| Track / Module | Security — CompTIA Security+ — [04 Security Operations](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 330 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation (responder VM) plus a lab cloud tenant — the analysis runs on any PC with Python |
| Requirements | Python 3.10+; optional free developer/trial tenant (never production) with Microsoft Graph PowerShell and ExchangeOnlineManagement, or Keycloak from labs 04-04/04-11 |
| Exam mapping | CompTIA Security+ SY0-801 — 4.1.k, 4.1.p, 4.5.a–k, 4.7.b, 4.7.d, 4.7.f, 4.7.g |
| Validation status | The four analysis scripts were **executed** on the synthetic logs while writing the lab; that output is real. `Invoke-BecContainment.ps1` and `ca-policies.json` were **not** applied to any tenant (static review); verify cmdlet and property names against current vendor documentation before use |

> **Ethics note.** All logs, mail and domains are synthetic (`corp-examp1e.example` uses the reserved `.example` TLD).
> Never run phishing or MFA-fatigue tests against real users without an approved awareness programme.

## 1. Objective

- Detect identity compromise in sign-in logs: **MFA fatigue**, unknown device/location, **impossible travel**, **token
  replay**, **legacy authentication** (4.5.e, 4.5.g, 4.7.g).
- Find **BEC persistence** in the mailbox: hiding rules, external forwarding, OAuth consent (4.5.b, 4.5.i).
- Analyse a lookalike-domain message that **passes SPF, DKIM and DMARC** and explain why (4.1.p, 4.1.k).
- Contain correctly: preserve evidence, revoke sessions, reset credentials, remove persistence, re-register MFA (4.5.a, 4.5.j).
- Close **15 tenant control gaps**: conditional access, phishing-resistant MFA for admins, PIM/JIT, consent policy,
  forwarding, DMARC, break-glass monitoring, password policy, payment process (4.5.c–k).
- Run the **root-cause** review, a **tabletop** for finance, and targeted **training** (4.7.b, 4.7.d, 4.7.f).

## 2. Scenario

Tuesday 15:30. A supplier calls: "We received your new bank details — just confirming." Finance never sent any.
Carmen (payroll) also received an "urgent" request from "Alex Smith (Finance)". Alex says they declined "a few weird MFA
prompts" at lunch and then approved one "to make them stop". You lead the response for the identity and mail services.

## 3. Required Devices

| Device | Role | Image | Free option |
|---|---|---|---|
| ANALYST01 | Responder workstation: Python, PowerShell 7 | Windows 11 Enterprise evaluation or any OS | Yes |
| IDP (optional) | Lab identity tenant | Developer/trial tenant or Keycloak | Trial / yes |
| MAIL (optional) | Lab mail service | Developer/trial tenant or Postfix from lab 04-08 | Trial / yes |

## 4. Topology

```mermaid
flowchart LR
    ATT1["203.0.113.140<br/>MFA fatigue, IMAP"] -->|"sign-in"| IDP["IdP (lab tenant)<br/>sign-in + audit logs"]
    ATT2["198.51.100.23<br/>replayed session"] -->|"token"| MAIL["Mail service<br/>rules · forwarding · OAuth"]
    IDP --> MAIL
    LOOK["corp-examp1e.example<br/>lookalike sender"] -->|"SPF/DKIM/DMARC pass"| MAIL
    ANALYST01["ANALYST01<br/>Python analysis · Graph PowerShell"] -->|"HTTPS admin API"| IDP
    ANALYST01 -->|"HTTPS admin API"| MAIL
```

## 5. IP Addressing Table

| Entity | Address | Meaning |
|---|---|---|
| ANALYST01 | 10.0.10.70/24 (gateway 10.0.10.1) | Responder workstation |
| asmith normal location | 10.0.20.50 (FINANCE, managed device) | Baseline |
| Attacker 1 | 203.0.113.140 | MFA fatigue, IMAP sign-in for bwong |
| Attacker 2 | 198.51.100.23 | Re-use of session `s-2002`, fraudulent send |
| Lookalike domain | corp-examp1e.example | Attacker-controlled sender domain with valid SPF/DKIM/DMARC |
| External drop box | mailbox.example.net | Forwarding/reply target |

## 6. VLAN Table

| VLAN | Name | Subnet | Relevance |
|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | Analyst workstation |
| 20 | FINANCE | 10.0.20.0/24 | Victim's managed device; finance access should require a compliant device |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/signins.jsonl](data/signins.jsonl), [scripts/signin_analyzer.py](scripts/signin_analyzer.py) | IdP sign-in log and indicator detection |
| [data/mailbox-audit.jsonl](data/mailbox-audit.jsonl), [scripts/mailbox_audit.py](scripts/mailbox_audit.py) | Mailbox audit and persistence detection |
| [data/suspicious.eml](data/suspicious.eml), [scripts/eml_check.py](scripts/eml_check.py) | Lookalike BEC message and header review |
| [data/tenant-config.json](data/tenant-config.json), [configs/final/tenant-baseline.json](configs/final/tenant-baseline.json), [scripts/tenant_posture.py](scripts/tenant_posture.py) | Tenant snapshot vs baseline |
| [scripts/Invoke-BecContainment.ps1](scripts/Invoke-BecContainment.ps1) | Containment runbook (evidence first, `-WhatIf`) |
| [configs/final/ca-policies.json](configs/final/ca-policies.json) | Conditional access policies (report-only first) |

## 8. Implementation Steps

**Task 1 — Triage the identity (4.5.e, 4.7.g)**

1. `python3 scripts/signin_analyzer.py data/signins.jsonl`
2. Explain each indicator. Why is the 12:20 event the most serious? (The attacker no longer needs the password or MFA:
   the session token from 12:06 is replayed from another network.) Why is `bwong` a second victim even without any MFA
   prompt? (Legacy IMAP bypasses MFA.)

**Task 2 — Find persistence and the fraud (4.5.b, 4.5.i)**

1. `python3 scripts/mailbox_audit.py data/mailbox-audit.jsonl --internal-domain corp.example.com --bad-ips 203.0.113.140,198.51.100.23`
2. Map: rule "." hides supplier replies, rule ".." forwards payment mail, the OAuth grant keeps mailbox access after a
   password reset, the 12:30 send is the fraudulent bank-detail change.
3. `python3 scripts/eml_check.py data/suspicious.eml --org-domain corp.example.com --known-names "Alex Smith,Carmen Diaz"`.
   Explain why `dmarc=pass` is correct here and why your own `p=reject` would not have stopped this message
   (it protects `corp.example.com`, not lookalikes) — content filtering, external-sender tags and process do.

**Task 3 — Contain (4.5.a, 4.5.j)**

1. Order matters: preserve evidence (export rules, grants, sign-in and audit logs) → revoke sessions/refresh tokens →
   reset the password → remove rules, forwarding and OAuth grants → block the attacker IPs/session → re-register MFA with
   a phishing-resistant method after verifying the user by call-back.
2. Lab tenant only: `.\Invoke-BecContainment.ps1 -UserPrincipalName asmith@corp.example.com -Ticket IR-2026-044 -WhatIf`,
   then without `-WhatIf`. Repeat for `bwong` and block IMAP for the account.
3. Finance and the supplier: stop the payment, notify the bank, record the loss estimate; legal/reporting decisions.

**Task 4 — Hunt for other victims (4.7.g)**

1. Search all sign-ins for 203.0.113.140 / 198.51.100.23, sessions used from two IPs, and push-denial bursts.
2. Search all mailboxes for rules with forwarding to external domains or names consisting only of punctuation, and for
   OAuth grants to the same unverified application. Search message traces for `corp-examp1e.example`.

**Task 5 — Close the control gaps (4.5.c–k)**

1. `python3 scripts/tenant_posture.py data/tenant-config.json configs/final/tenant-baseline.json` — 15 gaps.
2. Plan the changes: deploy `ca-policies.json` in report-only, review impact, then enforce; number matching and
   phishing-resistant MFA (FIDO2/passkeys) for admins; PIM with JIT activation instead of standing Global Admins;
   admin consent workflow; block external auto-forwarding; DMARC to `reject` in stages; alert on every break-glass
   sign-in; password policy per lab 04-04 (length and banned list, no forced periodic rotation); payment changes only via
   call-back to a number on file plus a second approver.
3. Edit a copy of `tenant-config.json` with your target state and re-run until `0 control gap(s)`.

**Task 6 — Root cause, tabletop and training (4.7.f, 4.7.d, 4.7.b)**

1. Root cause: push MFA without number matching accepted under fatigue + legacy authentication + permissive consent and
   forwarding + an email-only payment-change process. Contributing: no high-risk sign-in policy.
2. Run a 30-minute tabletop with finance: "a supplier asks to change bank details by email" — who verifies, how, and
   what is the escalation path?
3. Targeted training: MFA fatigue ("deny and report unexpected prompts"), lookalike domains, the call-back rule.

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | 7 identity indicators for 2 accounts identified and explained | `signin_analyzer.py` |
| 2 | 4 suspicious mailbox actions, including the OAuth grant, identified | `mailbox_audit.py` |
| 3 | BEC verdict with 4 flags although SPF/DKIM/DMARC pass; explanation of why DMARC did not help | `eml_check.py`, notes |
| 4 | Containment order documented; evidence exported before changes; sessions revoked; persistence removed (lab tenant) | Case folder, `actions.log` |
| 5 | Hunt queries run; list of other affected accounts (or "none") | Query results |
| 6 | Target configuration reaches `0 control gap(s)` | `tenant_posture.py` |
| 7 | Root cause, tabletop notes and training plan with owners and dates | Document |

## 10. Expected Output

Real output while writing the lab:

```text
$ python3 scripts/signin_analyzer.py data/signins.jsonl
12:06  HIGH  asmith@corp.example.com    MFA fatigue: 4 denied pushes then approval from 203.0.113.140
12:06  MED   asmith@corp.example.com    unknown device from new location FAR (203.0.113.140)
12:20  HIGH  asmith@corp.example.com    impossible travel FAR -> FAR2 in 14 min
12:20  HIGH  asmith@corp.example.com    session s-2002 reused from 198.51.100.23 (first 203.0.113.140) - token theft/replay
12:20  MED   asmith@corp.example.com    unknown device from new location FAR2 (198.51.100.23)
13:00  HIGH  bwong@corp.example.com     legacy protocol IMAP sign-in without MFA from 203.0.113.140
13:00  MED   bwong@corp.example.com     unknown device from new location FAR (203.0.113.140)
7 indicator(s) for 2 account(s)

$ python3 scripts/mailbox_audit.py data/mailbox-audit.jsonl --internal-domain corp.example.com --bad-ips 203.0.113.140,198.51.100.23
12:09  asmith@corp.example.com    New-InboxRule          hides mail (move to 'RSS Feeds' + mark read); meaningless rule name '.'; from suspicious IP 203.0.113.140
12:11  asmith@corp.example.com    New-InboxRule          forwards to external asmith.backup@mailbox.example.net; meaningless rule name '..'; from suspicious IP 203.0.113.140
12:14  asmith@corp.example.com    Consent to application OAuth consent to unverified app 'PDF Viewer Pro' with Mail.ReadWrite offline_access (survives password reset); from suspicious IP 203.0.113.140
12:30  asmith@corp.example.com    Send                   from suspicious IP 198.51.100.23
4 suspicious mailbox action(s)

$ python3 scripts/eml_check.py data/suspicious.eml --org-domain corp.example.com --known-names "Alex Smith,Carmen Diaz"
auth results : spf=pass, dkim=pass, dmarc=pass
FLAG         : lookalike sender domain corp-examp1e.example (org is corp.example.com) - DMARC passes for the attacker's own domain
FLAG         : display name 'Alex Smith (Finance)' impersonates an internal person from an external domain
FLAG         : Reply-To asmith.backup@mailbox.example.net differs from From domain
FLAG         : urgency + payment change in subject (BEC pattern)
verdict      : BEC - report, do not act; verify by call-back

$ python3 scripts/tenant_posture.py data/tenant-config.json configs/final/tenant-baseline.json | tail -4
GAP  password_policy.expire_days                   current=90                           target=0
GAP  password_policy.banned_password_list          current=False                        target=True
GAP  payment_change_process                        current=email approval               target=call-back to number on file + second approver
15 control gap(s)
```

## 11. Troubleshooting Scenarios

| # | Mistake during response | Consequence |
|---|---|---|
| T1 | Password reset only | Attacker keeps the replayed session and the OAuth grant; fraud continues |
| T2 | Inbox rules deleted before export | Evidence of what was hidden/forwarded is lost; scope cannot be proven |
| T3 | Conditional access enforced immediately for "All users" without excluding the break-glass account | Administrators lock themselves out |
| T4 | Legacy authentication blocked for the victim only | `bwong`'s IMAP compromise (and the next one) continues |
| T5 | DMARC set to `reject` and the case closed | Lookalike-domain BEC continues; the payment process is still email-only |

<details><summary>Answer key</summary>

| # | Correct action | Lesson |
|---|---|---|
| T1 | Revoke sessions/refresh tokens, remove OAuth grants, then reset | Tokens and grants outlive passwords |
| T2 | Export rules, grants and audit logs first, then remediate | Preserve, then contain (order of operations) |
| T3 | Report-only first, exclude a monitored break-glass account, then enforce | Change control applies to security policies too |
| T4 | Tenant-wide legacy-auth block via conditional access | Fix the class of problem, not the instance |
| T5 | Process control (call-back + second approver), external-sender tagging, lookalike monitoring | Technical controls cannot replace payment verification |

</details>

## 12. Final Solution

Both accounts were contained (sessions revoked, credentials reset, rules, forwarding and OAuth grants removed, MFA
re-registered with FIDO2 after call-back verification) with evidence preserved first. The hunt confirmed or excluded
other victims. The tenant now blocks legacy authentication and high-risk sign-ins, requires number matching and
phishing-resistant MFA for admins, uses PIM instead of standing Global Admins, routes app consent to admins, blocks
external auto-forwarding, publishes DMARC `p=reject`, alerts on break-glass sign-ins, uses a long-password and banned-list
policy, and finance verifies bank-detail changes by call-back with a second approver. Files: [scripts](scripts),
[configs/final](configs/final), [data](data).

## 13. Lessons Learned

- Push MFA without number matching can be defeated by fatigue; phishing-resistant methods cannot.
- After compromise, sessions, tokens and app consents are the persistence — not the password.
- SPF, DKIM and DMARC authenticate domains, not intent; lookalikes pass.
- Legacy protocols silently bypass MFA.
- BEC is a business-process failure as much as a technical one; train and test the process.

## 14. Cleanup and Reset

1. Lab tenant: delete test accounts, rules and test application registrations; set lab CA policies back to report-only or delete them.
2. Delete the exported case folder (`IR-2026-044`) — it contains (synthetic) personal data.
3. Restore `data/tenant-config.json` from Git if you edited it in place: `git checkout -- data/tenant-config.json`.
