# Lab 05-11 — Internal Audit of Identity and Access Controls

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-05-11-internal-audit-iam-controls` |
| Track / Module | Security — CompTIA Security+ — [05 Security Program Management and Oversight](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 240 minutes |
| Platforms | Hyper-V, VirtualBox, VMware Workstation |
| Requirements | Windows Server 2022/2025 evaluation (free 180 days) with AD DS; Python 3.10+ (free); not CML-Free relevant |
| Exam mapping | CompTIA Security+ SY0-801 V8 — 5.5.a–5.5.f |
| Validation status | Static review — `iam_audit.py` was run here on the supplied synthetic exports; `export-iam.ps1` and DC01 steps were not executed (no Windows host here) |

## 1. Objective

- Scope an internal audit from the **audit charter** with a justified **frequency**.
- Collect evidence that can be trusted: exports with collector, time and hash manifest; interviews; management
  **assertions** to test.
- Test 100% of the population against the HR system of record and rate the findings.
- Use **benchmarking** (last year's results) and **frameworks** (international ISO/IEC 27001, NIST CSF 2.0) as
  criteria.
- Use **reference sources** — MITRE ATT&CK, Cyber Kill Chain, Diamond Model — to explain why findings matter.
- **Functionally test** a control and compare **known** and **unknown** environment assessment views.

## 2. Scenario

The audit committee of *Example Logistics Ltd* (fictional) put "identity and access" on the yearly audit plan after
last year's 15 exceptions. The Head of IT asserts: "Leavers are disabled the same day, and only approved staff are
Domain Admins." You are the internal auditor. The domain is `corp.example.com`; HR exports its employee list.

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty | Free option |
|---|---|---|---|---|---|
| DC01 | Domain controller | Windows Server 2022 evaluation, AD DS, domain `corp.example.com` | 2 / 4 GB | 1 | Evaluation (180 days) |
| ANALYST01 | Auditor workstation | Ubuntu 24.04 LTS Desktop or Windows 11 with Python 3 | 2 / 4 GB | 1 | Yes |
| SRV-NET | Server segment | Hyper-V private switch / VirtualBox internal network | — | 1 | Yes |

## 4. Topology

```mermaid
flowchart LR
    D["DC01 corp.example.com<br/>10.0.105.11/24<br/>AD DS, export-iam.ps1"] --- N(("SRV-NET<br/>10.0.105.0/24"))
    A["ANALYST01<br/>10.0.105.10/24<br/>iam_audit.py"] --- N
    HR["HR export hr.csv<br/>(system of record)"] -.-> A
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| DC01 | Ethernet0 | 10.0.105.11/24 | DNS for corp.example.com |
| ANALYST01 | ens3 | 10.0.105.10/24 | DNS 10.0.105.11 |

## 6. VLAN Table

Not applicable — single untagged server segment.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/export-iam.ps1](scripts/export-iam.ps1) | Read-only AD export (accounts, privileged groups) with SHA-256 manifest |
| [scripts/iam_audit.py](scripts/iam_audit.py) | Six audit tests over the whole population, with benchmarking |
| [data/hr.csv](data/hr.csv), [data/accounts.csv](data/accounts.csv), [data/privileged.csv](data/privileged.csv) | Synthetic evidence (use these if you do not build DC01) |
| [data/approved-admins.csv](data/approved-admins.csv), [data/reviews.csv](data/reviews.csv) | Approval records and review sign-offs |
| [data/previous-year.csv](data/previous-year.csv) | Last year's exception counts |
| [solution/audit-report.md](solution/audit-report.md) | Answer key |

## 8. Implementation Steps

**Task 1 — Scope (5.5.b, 5.5.c, 5.5.e)**

Write the engagement memo: objective, scope (AD accounts and privileged groups, calendar year), criteria
(POL-003; ISO/IEC 27001:2022 Annex A 5.16, 5.18, 8.2; NIST CSF 2.0 PR.AA), approach, frequency (yearly — high risk),
reporting line (audit committee). Note whether this is internal or external, and which external engagement could
later rely on it (an independent third-party certification audit).

**Task 2 — Collect evidence (5.5.a)**

On DC01 (or with RSAT) run `.\export-iam.ps1`. Create a few users that mirror the data (two leavers left enabled,
one unapproved Domain Admin) if you want a live result. Record collector, time and the manifest hashes in your
working papers. If you do not build DC01, use the files in `data/`. Interview the service desk lead and write down
the two assertions from the scenario.

**Task 3 — Test the population (5.5.a)**

```bash
python3 scripts/iam_audit.py data --as-of 2026-12-29 --previous data/previous-year.csv
```

For each test write the procedure in words (e.g. T2: "for every HR record with status terminated, the matching
account must be disabled within one business day of the termination date").

**Task 4 — Functional test (5.5.f)**

On DC01: create `audit.test`, disable it (`Disable-ADAccount audit.test`), try to log on with it from a client.
On DC01 find event 4625 with failure status `0xC0000072` (account disabled). Conclude: the disable control works when
executed; the weakness is the *trigger* (HR → IT).

**Task 5 — Threat mapping (5.5.a reference sources)**

Map findings to MITRE ATT&CK (T1078 Valid Accounts, sub-technique T1078.002 Domain Accounts), describe the tpark27
event on the Cyber Kill Chain and as a Diamond Model (adversary, capability, infrastructure, victim). Decide whether
the auditor must hand tpark27 to the SOC now (yes — possible incident; audit does not investigate).

**Task 6 — Known vs unknown view (5.5.d)**

From ANALYST01 run an unauthenticated scan of DC01 (`nmap -sV 10.0.105.11`, your own VM only) and list which of the
eleven findings it reveals (none). Explain when a known-environment review, an unknown-environment test and a
partially known test are each the right tool.

**Task 7 — Report**

Rate findings, agree owners and dates, include the benchmark and the threat context. Compare with
[solution/audit-report.md](solution/audit-report.md).

## 9. Verification

| Check | Expected |
|---|---|
| Analytics | `Total exceptions: 11`, six test lines with last year's counts |
| Evidence integrity | `manifest-sha256.csv` hashes match `Get-FileHash` later |
| Functional test | Event 4625, status 0xC0000072 for `audit.test` |
| Assertions | Both management assertions disproved with evidence rows |
| Report | Ratings, owners, dates, benchmark, ATT&CK mapping |

## 10. Expected Output

Real output (run here on the synthetic exports):

```text
IAM audit as of 2026-12-29: 42 accounts, 40 HR records, 5 privileged memberships
T1 orphan accounts              2 exception(s) (last year 3)
   - svc_backup: enabled, EmployeeID '' not in HR — no owner
   - temp.contractor: enabled, EmployeeID '' not in HR — no owner
T2 leavers enabled              2 exception(s) (last year 6)
   - kreyes12: Kim Reyes left 2026-09-01, account still enabled
   - tpark27: Theo Park left 2026-09-21, account still enabled
T3 use after termination        1 exception(s) (last year 0)
   - tpark27: last logon 2026-09-30 after termination 2026-09-21
T4 dormant accounts             2 exception(s) (last year 5)
   - ystone8: no logon since 2026-08-11
   - jreyes21: no logon since never
T5 unapproved privilege         2 exception(s) (last year 1)
   - ymoreau6 in Domain Admins without approval record
   - svc_backup in Domain Admins without approval record
T6 access review not signed     2 exception(s) (last year 0)
   - 2026-Q3 Domain Admins: self-review by member jito3
   - 2026-Q4 Domain Admins: not signed (reviewer CISO)
Total exceptions: 11
```

## 11. Troubleshooting Scenarios

| # | Fault | Symptom | Root cause | Fix |
|---|---|---|---|---|
| 1 | Inject: export HR from a report filtered on `status=active` | T2/T3 drop to 0 | Incomplete population — leavers missing | Reconcile HR record count with HR's own total before testing |
| 2 | Inject: run `Get-ADGroupMember` without `-Recursive` | A nested admin disappears from T5 | Membership through nested groups | Use `-Recursive` (as the script does) |
| 3 | LastLogonDate looks stale | T4 flags someone who logged on last week | `lastLogonTimestamp` replicates with up to ~14 days delay | Treat as approximate; query `lastLogon` on every DC for borderline cases |
| 4 | Inject: open `accounts.csv` in a spreadsheet and save | Dates change format; hashes no longer match the manifest | Evidence altered after collection | Work on copies; keep the original with its hash |
| 5 | Self-review accepted | T6 shows `self-review` | Reviewer is a member of the group reviewed | Independent reviewer (segregation of duties) |

## 12. Final Solution

Eleven exceptions, two high-rated findings that disprove the Head of IT's assertions, an improving leaver trend but
a new use-after-termination case referred to the SOC. See [solution/audit-report.md](solution/audit-report.md).

## 13. Lessons Learned

- Evidence quality (completeness, integrity, provenance) decides whether findings stand.
- Full-population analytics beats sampling when data is exportable.
- Benchmarks show direction; a falling total can hide a new, worse exception.
- ATT&CK, Kill Chain and Diamond Model translate control gaps into attacker terms management understands.
- Auditors find and report; incidents go to the SOC.

## 14. Cleanup and Reset

1. On DC01 remove `audit.test` and any mirror users/groups you created, or revert the DC01 checkpoint.
2. Delete `C:\AuditEvidence\IAM-*` and local copies once the report is final (or retain per evidence policy).
