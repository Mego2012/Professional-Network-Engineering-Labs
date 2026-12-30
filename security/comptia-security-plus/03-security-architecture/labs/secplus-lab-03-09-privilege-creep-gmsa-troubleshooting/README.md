# Lab 03-09 — Identity Management Review: Privilege Creep, Hidden Admin Paths and gMSA Troubleshooting

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-03-09-privilege-creep-gmsa-troubleshooting` |
| Track / Module | Security — CompTIA Security+ — [03 Security Architecture](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | Part A: any OS with Python 3. Part B: Hyper-V, VirtualBox or VMware Workstation with the lab 03-03 domain |
| Requirements | Python 3.10+; Windows Server 2022/2025 evaluation (180-day, free) for DC01, SRV-APP01, SRV-APP02; RSAT AD PowerShell |
| Exam mapping | CompTIA Security+ SY0-801 — 3.2 (3.2.d) |
| Validation status | Part A: `identity_review.py` was executed (Python 3.13) on the synthetic export — output is real. Part B: PowerShell scripts and Windows outputs are static review and representative |

## 1. Objective

- Detect **privilege creep** from effective (nested) group membership compared with a role baseline (3.2.d).
- Find **hidden paths to Domain Admins** through nested groups and fix them with **least privilege access
  accounts** (3.2.d).
- Identify service accounts that must become **gMSAs**, and stale, shared and unprotected accounts (3.2.d).
- Troubleshoot a broken **gMSA** deployment with four injected faults using event logs, `Test-ADServiceAccount`,
  `klist` and `setspn` (answer key in section 12).

## 2. Scenario

Twelve months after lab 03-03, auditors ask Corp Example for a privileged-access review. You export the directory
(Part A) and analyse it offline. At the same time the report service fails on the new second server SRV-APP02
after "a few quick changes" by a colleague (Part B).

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| Analyst PC | Any OS with Python 3 | Runs `identity_review.py` on the export | Yes |
| DC01 | Windows Server evaluation | Domain controller corp.example.com (from lab 03-03) | 180-day evaluation |
| SRV-APP01, SRV-APP02 | Windows Server evaluation | Report servers using `gmsa-report$` | 180-day evaluation |

## 4. Topology

```mermaid
flowchart LR
    DC["DC01 10.0.100.11<br/>AD, KDS, gmsa-report$"] -- "Export-LabIdentity.ps1 (read-only)" --> J["ad-export.json"]
    J --> R["identity_review.py<br/>analyst PC"]
    DC --- A1["SRV-APP01 10.0.100.61<br/>ReportSvc OK"]
    DC --- A2["SRV-APP02 10.0.100.62<br/>ReportSvc FAILS"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| DC01 | Ethernet | 10.0.100.11/24 | DNS, KDC |
| SRV-APP01 | Ethernet | 10.0.100.61/24 | Working report server |
| SRV-APP02 | Ethernet | 10.0.100.62/24 | Broken report server |

## 6. VLAN Table

Not applicable — one internal virtual switch.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/ad-export.json](data/ad-export.json) | Synthetic directory export with role baseline |
| [scripts/identity_review.py](scripts/identity_review.py) | Resolves nested groups; reports seven finding types |
| [scripts/Export-LabIdentity.ps1](scripts/Export-LabIdentity.ps1) | Produces the export from a real lab domain |
| [scripts/Break-LabGmsa.ps1](scripts/Break-LabGmsa.ps1) | Instructor fault injection for Part B (students: do not read) |

## 8. Implementation Steps

### Part A — Privileged access review

**Task 1 — Run the review.**

```bash
python3 scripts/identity_review.py data/ad-export.json
```

(With your own lab domain: run `Export-LabIdentity.ps1` on DC01 with a `role-baseline.json` and review that file.)

**Task 2 — Explain the admin path.** `tomas` (Accountant) is a Domain Admin without ever being added to Domain
Admins: `GG-Helpdesk-Tier2` was nested into `GG-Server-Admins-Legacy` during a migration, and that group into
Domain Admins. Draw the path. Why do tools that only list *direct* members of Domain Admins miss it?

**Task 3 — Plan remediation.** For each finding write the action, owner and evidence:

- remove the nested `GG-Server-Admins-Legacy` from Domain Admins and delete the legacy group;
- remove tomas from helpdesk groups (role changed); keep `adm-amira` only in `GG-Server-Admins`;
- add privileged accounts to Protected Users;
- migrate `svc-backup` and `svc-report` to gMSAs (or disable `svc-report`, which has been idle for 275 days);
- replace the shared `reception` account with individual accounts (accountability, non-repudiation);
- disable `k.weber` (contractor gone) and remove `jonas` from HR (role is Accountant);
- review `svc-backup` in Backup Operators (can read every file on DCs) — gMSA plus least privilege on the backup
  tool's own role model.

### Part B — gMSA troubleshooting (Windows lab)

**Task 4 — Inject the faults** (instructor or a classmate): run `Break-LabGmsa.ps1 -On DC01` on DC01 and
`Break-LabGmsa.ps1 -On SRV-APP02` on SRV-APP02, then restart SRV-APP02.

**Task 5 — Troubleshoot on SRV-APP02** with these commands; record each symptom before you fix anything:

```powershell
Test-ADServiceAccount gmsa-report
Get-ADServiceAccount gmsa-report -Properties PrincipalsAllowedToRetrieveManagedPassword, KerberosEncryptionType, ServicePrincipalNames
Get-CimInstance Win32_Service -Filter "Name='ReportSvc'" | Select-Object Name, StartName, State
Get-WinEvent -LogName System -MaxEvents 30 | Where-Object Id -in 7000, 7038, 7041 | Format-List TimeCreated, Id, Message
klist -li 0x3e7
setspn -Q HTTP/report.corp.example.com
Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\Kerberos\Parameters' -ErrorAction SilentlyContinue
```

## 9. Verification

| # | Success criterion | Measure |
|---|---|---|
| 1 | Review output reproduced; 18 findings explained | `identity_review.py` |
| 2 | Remediation plan covers every finding with an action and owner | Notes |
| 3 | After applying the plan to the export (edit a copy of the JSON), the review reports only accepted exceptions | Re-run on the edited copy |
| 4 | Part B: all four faults found with evidence; `Test-ADServiceAccount` returns True on SRV-APP02; ReportSvc running | PowerShell |
| 5 | `setspn -Q` returns exactly one account for the HTTP SPN | `setspn` |

## 10. Expected Output

Part A — real output:

```text
$ python3 scripts/identity_review.py data/ad-export.json
ADMINPATH  adm-amira     Domain Admins via adm-amira -> GG-Helpdesk-Tier2 -> GG-Server-Admins-Legacy -> Domain Admins
ADMINPATH  tomas         Domain Admins via tomas -> GG-Helpdesk-Tier2 -> GG-Server-Admins-Legacy -> Domain Admins
CREEP      adm-amira     DL-Workstations-PwdReset
CREEP      adm-amira     GG-Helpdesk-Tier2
CREEP      adm-amira     GG-Server-Admins-Legacy via adm-amira -> GG-Helpdesk-Tier2 -> GG-Server-Admins-Legacy
CREEP      jonas         GG-HR-Read
CREEP      svc-backup    Backup Operators
CREEP      tomas         DL-Workstations-PwdReset
CREEP      tomas         GG-Helpdesk-Tier2
CREEP      tomas         GG-Server-Admins-Legacy via tomas -> GG-Helpdesk-Tier2 -> GG-Server-Admins-Legacy
GMSA       svc-backup    SPN MSSQLSvc/sql01.corp.example.com:1433, password set 2019-03-02
GMSA       svc-report    SPN HTTP/report.corp.example.com, password set 2019-03-02
GMSAHOST   gmsa-report$  used on SRV-APP02, not in GG-gMSA-Report-Hosts
PROTECT    adm-amira     privileged but not in Protected Users
PROTECT    tomas         privileged but not in Protected Users
SHARED     reception     generic account, password never expires
STALE      k.weber       no logon for 201 days
STALE      svc-report    no logon for 275 days

18 finding(s)
```

Part B — representative symptoms on SRV-APP02:

```text
PS> Test-ADServiceAccount gmsa-report
WARNING: Test failed for Managed Service Account gmsa-report. If standalone Managed Service Account, the account is
linked to another computer object in the Active Directory. If group Managed Service Account, either this computer
does not have permission to use the group MSA or this computer does not support all the Kerberos encryption types
required for the gMSA.
False

PS> Get-WinEvent ... Id 7000, 7038
7038  The ReportSvc service was unable to log on as CORP\gmsa-report with the currently configured password ...

PS> setspn -Q HTTP/report.corp.example.com
CN=svc-report,OU=Service Accounts,OU=Corp,DC=corp,DC=example,DC=com
        HTTP/report.corp.example.com
CN=gmsa-report,CN=Managed Service Accounts,DC=corp,DC=example,DC=com
        HTTP/report.corp.example.com
Existing SPN found!
```

## 11. Troubleshooting Scenarios

| # | Symptom | Where to look | Hint |
|---|---|---|---|
| F1 | `Test-ADServiceAccount` False on SRV-APP02 only | `PrincipalsAllowedToRetrieveManagedPassword`, group members | Who may read the managed password? |
| F2 | Still False after F1 is fixed and the computer ticket is refreshed | `KerberosEncryptionType` vs the host's `SupportedEncryptionTypes` | Do host and account share an encryption type? |
| F3 | Users get Kerberos errors / fall back to NTLM on the report site | `setspn -Q` | An SPN must map to exactly one account |
| F4 | Event 7038 logon failure | `StartName` of the service | How must a gMSA name end? |
| T5 | Fix applied, still False | `klist -li 0x3e7` | The computer's ticket predates the group change |

## 12. Final Solution

Part B answer key:

| Fault | Root cause | Fix |
|---|---|---|
| F1 | SRV-APP02 removed from `GG-gMSA-Report-Hosts` | `Add-ADGroupMember GG-gMSA-Report-Hosts SRV-APP02$`, then `klist purge -li 0x3e7` or reboot |
| F2 | gMSA allows AES256 only; SRV-APP02 restricted to RC4 (`SupportedEncryptionTypes = 4`) | Remove the RC4-only setting (AES128/AES256 = 0x18); never weaken the account to RC4 |
| F3 | `HTTP/report.corp.example.com` registered on both `svc-report` and `gmsa-report` | `setspn -D HTTP/report.corp.example.com svc-report`; then disable `svc-report` |
| F4 | Service account set to `CORP\gmsa-report` (missing `$`) | `sc.exe config ReportSvc obj= CORP\gmsa-report$` with an empty password; restart the service |

Part A: after remediation only `svc-backup` in Backup Operators may remain as a documented exception until the
backup product supports a gMSA with a narrower role.

## 13. Lessons Learned

- Effective rights come from nested groups; review effective, not direct, membership.
- Privilege creep follows every role change unless access reviews remove old rights.
- gMSAs remove static service passwords, but the host group, encryption types, SPNs and the `$` name must be right.
- Shared and stale accounts break accountability and are favourite attacker footholds.

## 14. Cleanup and Reset

Part A creates no files. Part B: revert DC01, SRV-APP01 and SRV-APP02 to their checkpoints, or apply the fixes in
section 12 and remove the registry value
`HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\Kerberos\Parameters\SupportedEncryptionTypes`.
