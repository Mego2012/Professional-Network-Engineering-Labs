# Lab 04-11 — Identity Lifecycle, Federation and Provisioning Automation

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-04-11-identity-lifecycle-federation-automation` |
| Track / Module | Security — CompTIA Security+ — [04 Security Operations](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 240 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation |
| Requirements | Keycloak 26, a SAML test SP (SimpleSAMLphp or a wiki), Vaultwarden or KeePassXC (free); Windows Server 2022 evaluation with RSAT; Python 3 |
| Exam mapping | CompTIA Security+ SY0-801 — 4.5.a, 4.5.c, 4.5.d, 4.5.e, 4.5.g, 4.5.j, 4.5.k, 4.6.a, 4.6.c, 4.6.d, 4.6.f |
| Validation status | Static review of the Keycloak, AD and SP procedure. `jml_sync.py` and `saml_inspect.py` were executed on the lab data while writing the lab; that output is real. `Invoke-Leaver.ps1` was not executed (no AD here); Keycloak and SP output is representative |

## 1. Objective

- Reconcile **joiners, movers and leavers** from HR (the source of truth) with a **role model**, removing access a mover
  no longer needs and finding orphaned, stale and service accounts (4.5.a, 4.5.k).
- Detect **separation-of-duties** conflicts and stop a dangerous run with **guardrails** (4.6.c).
- Federate a SAML **service provider** with Keycloak, compare SAML with OIDC, and troubleshoot assertions
  (4.5.d, 4.5.e, 4.5.g).
- Automate the leaver process in Active Directory with an auditable, `-WhatIf`-capable runbook and orchestrate it with
  IdP session revocation (4.6.a, 4.6.d).
- Apply **identity proofing** for joiners and password resets, and use a **password manager** for shared secrets (4.5.c, 4.5.j).
- Weigh the considerations of automation (4.6.f) and fix five injected faults.

## 2. Scenario

An internal audit found a salesperson who still approves invoices from a previous finance job, a contractor account
active four months after the contract ended, and a terminated employee who could still open the wiki through SSO for
a day. HR exports a nightly CSV. You must make identity changes flow from HR automatically — safely.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Free option |
|---|---|---|---|---|
| IDP01 | Keycloak (SAML/OIDC), LDAP/AD federation | Ubuntu Server 24.04 + Keycloak 26 | 2 / 4 GB | Yes |
| DC01 | AD DS | Windows Server 2022 evaluation | 2 / 4 GB | Evaluation |
| WIKI01 | SAML SP | Ubuntu Server 24.04 + SimpleSAMLphp or wiki | 1 / 2 GB | Yes |
| HR01 | HR export over SFTP | Ubuntu Server 24.04 | 1 / 1 GB | Yes |
| ADMIN01 | Admin workstation with SAML-tracer | Windows 11 Enterprise evaluation | 2 / 4 GB | Evaluation |

## 4. Topology

```mermaid
flowchart LR
    HR01["HR01 10.0.110.50<br/>hr-feed.csv (SFTP)"] -->|"nightly"| ORCH["jml_sync.py on ADMIN01<br/>dry run → approve → apply"]
    ORCH -->|"Invoke-Leaver.ps1 / AD cmdlets"| DC01["DC01 10.0.110.10<br/>AD DS"]
    ORCH -->|"kcadm logout user"| IDP01["IDP01 10.0.110.30<br/>Keycloak realm corp"]
    IDP01 -->|"LDAP federation"| DC01
    ADMIN01["ADMIN01 10.0.110.60<br/>browser + SAML-tracer"] -->|"SSO"| WIKI01["WIKI01 10.0.110.45<br/>SAML SP"]
    WIKI01 <-. "SAML redirect / POST" .-> IDP01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway |
|---|---|---|---|
| DC01 | Ethernet0 | 10.0.110.10/24 | 10.0.110.1 |
| IDP01 | ens3 | 10.0.110.30/24 (idp01.corp.example.com) | 10.0.110.1 |
| WIKI01 | ens3 | 10.0.110.45/24 (wiki.corp.example.com) | 10.0.110.1 |
| HR01 | ens3 | 10.0.110.50/24 | 10.0.110.1 |
| ADMIN01 | Ethernet0 | 10.0.110.60/24 | 10.0.110.1 |

## 6. VLAN Table

| VLAN | Name | Subnet | Hosts |
|---|---|---|---|
| 110 | SERVERS | 10.0.110.0/24 | All lab nodes (single segment; in production ADMIN01 would sit in a PAW/admin VLAN) |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/hr-feed.csv](data/hr-feed.csv), [data/directory.csv](data/directory.csv) | HR source of truth and current directory export |
| [configs/final/role-model.json](configs/final/role-model.json) | Birthright/department/title groups, SoD conflicts, service-account owners, guardrails |
| [scripts/jml_sync.py](scripts/jml_sync.py) | Joiner/mover/leaver reconciliation (dry run) |
| [scripts/Invoke-Leaver.ps1](scripts/Invoke-Leaver.ps1) | AD leaver runbook with `-WhatIf` and audit CSV |
| [configs/final/keycloak-saml-client.json](configs/final/keycloak-saml-client.json) | Keycloak SAML client for WIKI01 (signed assertions, 5-minute lifetime, group/department mappers) |
| [data/saml-response-sample.xml](data/saml-response-sample.xml), [scripts/saml_inspect.py](scripts/saml_inspect.py) | Synthetic SAML response and SP-side checks |

## 8. Implementation Steps

**Task 1 — Reconcile identities from HR (4.5.a, 4.5.k)**

1. Export the directory on DC01:
   `Get-ADUser -Filter * -Properties Department,Enabled,MemberOf,LastLogonDate | ...` into the format of `data/directory.csv`
   (or use the provided file).
2. `python3 scripts/jml_sync.py data/hr-feed.csv data/directory.csv configs/final/role-model.json --today 2026-12-30`.
3. Explain each line: the **mover** bwong keeps `ap-create` from finance (privilege creep), cdiaz has a **SoD** conflict,
   pmartin is a **leaver**, tmp-contractor7 is an **orphan** and **stale**, svc-backup is a **service account** that
   needs an owner and no interactive logon (*Deny log on locally* and *Deny log on through RDS*, or a gMSA).

**Task 2 — Guardrails (4.6.c)**

1. Simulate a truncated HR file: `head -3 data/hr-feed.csv > /tmp/trunc.csv` and re-run with it.
2. The run stops with `GUARDRAIL` and exit code 2. Discuss other guardrails: dry run first, approval for privileged
   changes, the runbook refusing `adm-`/`svc-` accounts, rate limits, audit trail.

**Task 3 — Leaver runbook and orchestration (4.6.a, 4.6.d)**

1. On DC01 create the OU `Disabled Users` and test `.\Invoke-Leaver.ps1 -SamAccountName pmartin -Ticket HR-5521 -WhatIf`.
2. Run it for real; check `Get-ADUser pmartin -Properties Enabled,MemberOf,Description`.
3. Orchestrate: the same job must log the user out of Keycloak (`kcadm.sh` → `users/<id>/logout`), because an existing
   SSO session or token outlives the AD disable. Without that step the SP stays usable until the session expires.
4. Write the order of the playbook: HR event → dry run → approval for exceptions → AD disable → IdP logout → SaaS
   de-provisioning (SCIM) → mailbox/data handover → audit record.

**Task 4 — Federation with SAML (4.5.d, 4.5.e, 4.5.g)**

1. In Keycloak create realm `corp`, connect **User federation → LDAP** to DC01 (LDAPS, read-only bind account).
2. Import `configs/final/keycloak-saml-client.json`; give WIKI01 the IdP metadata
   (`https://idp01.corp.example.com/realms/corp/protocol/saml/descriptor`).
3. Log in to the wiki from ADMIN01 with SAML-tracer open; save the decoded response.
4. Check it: `python3 scripts/saml_inspect.py <file> --sp-entity https://wiki.corp.example.com/saml/metadata --acs https://wiki.corp.example.com/saml/acs --idp https://idp01.corp.example.com/realms/corp`.
   Run it on `data/saml-response-sample.xml` too — it is unsigned on purpose and must be rejected.
5. Compare with the OIDC flow from lab 04-04 (JSON/JWT, redirect + back-channel token endpoint, mobile/API friendly)
   versus SAML (XML assertions via the browser, mostly web SSO for enterprise apps). Interoperability: both work
   against the same Keycloak user store; the SP chooses the protocol it supports.

**Task 5 — Identity proofing and password management (4.5.c, 4.5.j)**

1. Write the joiner proofing procedure: HR verifies documents at hiring; IT issues a temporary credential only to the
   identity HR confirmed, delivered out of band; the user enrols MFA/passkey on first login.
2. Help-desk password reset: verify the caller with a call-back to the HR phone number or an MFA push, never with
   public facts (birthday, manager name).
3. Install Vaultwarden (or KeePassXC) and move the shared break-glass credential into an organisation vault with
   access logging; remove it from the spreadsheet.

**Task 6 — Automation considerations (4.6.f)**

List for your design: complexity, cost, single point of failure (the sync job), technical debt (hand-written
scripts), ongoing supportability (owner, documentation, tests), and the benefit (consistent, fast leavers).

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | Dry run lists 1 joiner, 1 mover, 1 leaver, 1 orphan, 1 stale, 1 SoD conflict, 1 service account | `jml_sync.py` output |
| 2 | Truncated feed stops the run with exit code 2 | Shell `echo $?` |
| 3 | pmartin disabled, no groups, in Disabled Users, audit CSV row; IdP session revoked | `Get-ADUser`, Keycloak *Sessions* |
| 4 | SSO to the wiki works; captured response passes all checks including signature presence | `saml_inspect.py` |
| 5 | Sample unsigned response, wrong audience and expired assertion are all rejected | Script output |
| 6 | Shared credential in the vault, removed from the spreadsheet | Vault audit log |
| 7 | Five faults in section 11 fixed | Answer key |

## 10. Expected Output

Real output while writing the lab:

```text
$ python3 scripts/jml_sync.py data/hr-feed.csv data/directory.csv configs/final/role-model.json --today 2026-12-30
ROLE    jdoe: add it
MOVER   bwong: Finance -> Sales
ROLE    bwong: add vpn
ROLE    bwong: remove ap-create,finance (not in role - privilege creep)
ROLE    cdiaz: remove ap-approve (not in role - privilege creep)
LEAVER  disable pmartin, revoke sessions/tokens, remove groups, transfer data to tnguyen
ROLE    lnovak: add it
JOINER  create okim (Marketing/Designer) groups=marketing,staff - temporary password delivered out of band, MFA enrolment required
SERVICE svc-backup: owner jdoe (nightly backup job) - review interactive logon rights
ORPHAN  tmp-contractor7: no HR record and no owner - disable and investigate
STALE   tmp-contractor7: last logon 2026-08-14
SOD     cdiaz holds both payroll and ap-approve - conflicting duties
summary: 12 actions, 2 disables, 3 group removals (dry run)

$ python3 scripts/jml_sync.py /tmp/trunc.csv data/directory.csv configs/final/role-model.json --today 2026-12-30; echo "exit $?"
GUARDRAIL: 5 disables / 0 removals exceed limits {'max_disable_per_run': 3, 'max_group_removals_per_run': 10} - nothing applied, page the IAM owner
exit 2

$ python3 scripts/saml_inspect.py data/saml-response-sample.xml --sp-entity https://wiki.corp.example.com/saml/metadata \
    --acs https://wiki.corp.example.com/saml/acs --idp https://idp01.corp.example.com/realms/corp --now 2026-12-30T09:01:00Z
PASS  status       Success
PASS  issuer       https://idp01.corp.example.com/realms/corp
PASS  audience     https://wiki.corp.example.com/saml/metadata
PASS  recipient    https://wiki.corp.example.com/saml/acs
PASS  time window  08:59:30-09:05:00 now 09:01:00
FAIL  signature    MISSING - SP must reject unsigned assertions
      subject      jdoe@corp.example.com
      attribute    groups = ['staff', 'it']
      attribute    department = ['IT']
result: REJECT
```

With `--sp-entity https://wiki.corp.example.com/saml` and `--now 2026-12-30T09:20:00Z` the audience and time-window
checks also fail (real output). Representative `Invoke-Leaver.ps1 -WhatIf`:

```text
What if: Performing the operation "Disable, reset password, remove groups, move to Disabled OU" on target "pmartin".
```

## 11. Troubleshooting Scenarios

| # | Fault to inject | Symptom |
|---|---|---|
| T1 | SP configured with entity ID `https://wiki.corp.example.com/saml` | Keycloak error "Invalid requester" or SP rejects: audience mismatch |
| T2 | IDP01 clock 10 minutes fast | Intermittent "assertion not yet valid / expired" at the SP |
| T3 | Keycloak client with `saml.assertion.signature` and `saml.server.signature` set to `false`, SP not requiring signatures | Login works — and so would a forged assertion |
| T4 | Leaver job disables in AD but skips the IdP logout | Terminated user still reaches the wiki for the rest of the SSO session |
| T5 | `max_disable_per_run` raised to 1000 "because the job kept stopping" | A truncated HR file would disable the company |

<details><summary>Answer key</summary>

| # | Diagnosis | Root cause | Fix / lesson |
|---|---|---|---|
| T1 | `saml_inspect.py` audience FAIL; Keycloak log | Entity ID must match exactly | Exchange metadata instead of typing values |
| T2 | `timedatectl` on IDP01 and WIKI01 | No NTP | NTP on IdP and SP; small, explicit skew allowance |
| T3 | `saml_inspect.py` signature FAIL; client settings | Trust not enforced | Sign assertions, SP must require and verify signatures with the pinned IdP certificate |
| T4 | Keycloak *Sessions* for the user | Orchestration incomplete | De-provisioning includes sessions, tokens, SaaS (SCIM) — not only the directory |
| T5 | Review of `role-model.json` change history | Guardrail disabled to fix a symptom | Find why the job stopped (bad feed); guardrail changes need approval |

</details>

## 12. Final Solution

HR is the only source of identity changes. `jml_sync.py` produces a dry run, guardrails stop abnormal runs, and
approved actions are applied by runbooks: joiners get birthright and role groups and enrol MFA after out-of-band
proofing; movers lose old access; leavers are disabled, stripped, moved and logged out of the IdP; orphaned accounts
are disabled; service accounts have owners and no interactive logon; SoD conflicts are removed. Keycloak federates the
wiki with signed, five-minute SAML assertions carrying group and department attributes. Shared secrets live in a password
manager with audit. Files: [configs/final](configs/final), [scripts](scripts), [data](data).

## 13. Lessons Learned

- De-provisioning is the control that fails most often; automate it from HR and include sessions and SaaS.
- Movers create privilege creep unless the role model removes, not only adds.
- Guardrails protect against bad input as much as against attackers.
- Federation shifts trust to assertions: issuer, audience, time and signature must all be checked.
- Every account has an owner — especially service accounts.

## 14. Cleanup and Reset

1. DC01: re-enable and restore `pmartin` from the audit CSV if you want to repeat the lab, or revert the checkpoint;
   delete `leaver-audit.csv`.
2. IDP01: delete the `corp` realm or the wiki client; remove the LDAP federation bind account.
3. WIKI01: remove the IdP metadata and SAML configuration.
4. Remove the test vault from Vaultwarden/KeePassXC.
5. Delete `/tmp/trunc.csv` and any exported SAML responses (they contain user data).
