# Lab 02-02-02 — Joiner/Mover/Leaver Automation from an HR Feed with AGDLP and Stale-Account Hygiene

**Scope:** Modern — Windows Server 2022/2025; maps to AZ-802. Legacy MCSA mapping: 70-742.

| Item | Value |
|---|---|
| Lab ID | `win-lab-02-02-02-identity-lifecycle-automation` |
| Track / Module | Windows Server — [02-02 OUs, Users and Groups](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 evaluation (180 days), OU tree and groups from Lab 02-02; not CML-Free compatible |
| Exam mapping | AZ-802 — create and manage users and groups; security options for user accounts; legacy 70-742 |
| Validation status | Static review — not executed on an emulator or hypervisor |

## 1. Objective

- Treat the **HR system as the source of truth** and reconcile it with AD instead of editing accounts by hand.
- Implement **joiners** (OU placement, manager, employeeID, role group, forced password change, contractor **expiry date**), **movers** (OU move and role-group swap, attributes) and **leavers** (disable, scramble password, record and strip groups, quarantine OU).
- Keep resource access in **AGDLP**: the script manages only role groups (`GG-<Dept>-Users`); domain-local resource groups never change.
- Report **stale, never-used, expired and non-expiring** accounts and remediate them safely.
- Make automation **auditable**: dry run, change log, "review" findings instead of risky automatic actions.

## 2. Scenario

After the clean-up in [Lab 02-02](../win-lab-02-02-ou-delegation-gmsa/README.md), Corp's HR department exports a
nightly CSV. Last quarter a salesperson who left still had VPN access for six weeks and a mover from Sales to
Finance kept Sales share rights for months ("privilege creep"). The CISO asks IT to automate the lifecycle from the
HR feed, keep a change log for auditors, and show a monthly hygiene report.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01, DC02 | DCs/DNS/GC | Windows Server 2025 (from Lab 02-01) | 2 / 2–4 GB | 2 |
| MGMT01 | Automation host with RSAT AD | Windows Server 2025 Desktop Experience | 2 / 4 GB | 1 |
| LAB-SW | Virtual switch | Hyper-V internal switch `LAB-SW` | — | 1 |

Evaluation media (180 days) is sufficient; four nodes. **Not CML-Free compatible** (no Windows images in CML).

## 4. Topology

```mermaid
flowchart LR
    HR[("hr-feed.csv<br/>(HR export)")] --> MGMT01
    subgraph LAB["LAB-SW — 10.0.100.0/24"]
    end
    DC01["DC01<br/>Ethernet 10.0.100.10"] -- "Ethernet — port1" --- LAB
    DC02["DC02<br/>Ethernet 10.0.100.11"] -- "Ethernet — port2" --- LAB
    MGMT01["MGMT01 automation<br/>Ethernet 10.0.100.40"] -- "Ethernet — port3" --- LAB
    MGMT01 -. "AD Web Services TCP 9389" .-> DC01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 10.0.100.11, 127.0.0.1 | DC |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.1 | 10.0.100.10, 127.0.0.1 | DC |
| MGMT01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10, 10.0.100.11 | Automation host |

## 6. VLAN Table

Not applicable — single untagged segment on the Hyper-V internal switch `LAB-SW`.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/hr-feed.csv](scripts/hr-feed.csv) | MGMT01 | Sample HR export (2 joiners, 2 movers, 1 leaver) |
| [scripts/Invoke-LabIdentityLifecycle.ps1](scripts/Invoke-LabIdentityLifecycle.ps1) | MGMT01 | Joiner/mover/leaver reconciliation with `-WhatIf` and CSV change log |
| [scripts/Get-LabStaleAccount.ps1](scripts/Get-LabStaleAccount.ps1) | MGMT01 | Hygiene report; `-DisableInactive` remediation |

## 8. Implementation Steps

**Task 1 — Read the feed against AD**

```powershell
Import-Csv .\hr-feed.csv | Format-Table EmployeeId, SamAccountName, Department, Title, ManagerSam, Status, ContractEnd
Get-ADUser -SearchBase 'OU=Users,OU=Corp,DC=corp,DC=example,DC=com' -Filter * -Properties Department, Title |
    Format-Table SamAccountName, Department, Title, Enabled
```

Predict the outcome before running anything: ggreen and hhill are joiners (hhill is a contractor ending 2027-03-31);
cclark moves Sales → Finance; aadams changes title; ddavis is a leaver.

**Task 2 — Dry run and review**

```powershell
.\Invoke-LabIdentityLifecycle.ps1 -WhatIf
Import-Csv (Get-ChildItem .\Lifecycle-*.csv | Sort-Object LastWriteTime | Select-Object -Last 1)
```

The log is written even in a dry run (column `WhatIf True`), which makes it suitable as a change-ticket attachment.

**Task 3 — Apply**

```powershell
.\Invoke-LabIdentityLifecycle.ps1        # prompts once for the joiners' initial password
```

**Task 4 — Check the AGDLP effect of the mover**

```powershell
Get-ADPrincipalGroupMembership cclark | Select-Object Name
# Effective resource groups through nesting (token view):
Get-ADUser cclark | Get-ADAccountAuthorizationGroup | Where-Object Name -Like 'DL-*' | Select-Object Name
```

cclark is now in `GG-Finance-Users` and therefore (by nesting) in `DL-FS01-Finance-RW`; the Sales resource rights
disappeared without touching any domain-local group or ACL. The user must log off/on to get a new token.

**Task 5 — Hygiene report**

```powershell
# Create test conditions
Set-ADUser eevans -PasswordNeverExpires $true
New-ADUser -Name 'Temp Test' -SamAccountName ttest -Path 'OU=IT,OU=Users,OU=Corp,DC=corp,DC=example,DC=com' -Enabled $false
.\Get-LabStaleAccount.ps1 -Days 0 | Sort-Object Finding | Format-Table SamAccountName, Finding, LastLogonApprox
.\Get-LabStaleAccount.ps1 -Days 90 -DisableInactive -WhatIf
```

`-Days 0` makes every account that has never logged on visible in a fresh lab. In production run with 90 days
and review before using `-DisableInactive`.

**Task 6 — Re-run for idempotency**

Run `.\Invoke-LabIdentityLifecycle.ps1` again: the log must contain only `Orphan`/`Review` lines (no joiner,
mover or leaver actions). An automation that changes something on every run is broken.

## 9. Verification

| Command | What it proves |
|---|---|
| `Get-ADUser hhill -Properties AccountExpirationDate, Manager, EmployeeID` | Joiner created with expiry 2027-04-01 00:00 (end of 31 March), manager ffischer |
| `Get-ADUser ggreen -Properties pwdLastSet` → `pwdLastSet 0` | Must change password at next logon |
| `Get-ADUser cclark \| Select DistinguishedName; Get-ADPrincipalGroupMembership cclark` | Moved to OU=Finance and only `GG-Finance-Users` role group |
| `Get-ADUser ddavis -Properties info, Description, Enabled, MemberOf` | Disabled, in OU=Disabled, groups recorded in `info`, only Domain Users |
| Second run log | Idempotent — no changes |
| `.\Get-LabStaleAccount.ps1 -Days 0` | eevans flagged `PasswordNeverExpires`; ttest flagged `Disabled-in-active-OU` |

## 10. Expected Output

Representative output of Task 3:

```text
Time                SamAccountName Action Detail                                                       WhatIf
----                -------------- ------ ------                                                       ------
2026-12-10T10:02:11 aadams         Mover  Title 'Accountant'->'Senior Accountant'; Manager              False
2026-12-10T10:02:12 cclark         Mover  Department Sales->Finance; Title 'Sales Representative'->'Accountant'; Manager False
2026-12-10T10:02:12 ddavis         Leaver groups removed: 2                                             False
2026-12-10T10:02:13 ggreen         Joiner OU=Sales,OU=Users,OU=Corp,DC=corp,DC=example,DC=com; GG-Sales-Users; expires= False
2026-12-10T10:02:14 hhill          Joiner OU=IT,OU=Users,OU=Corp,DC=corp,DC=example,DC=com; GG-IT-Users; expires=2027-03-31 False
Change log: C:\Lab\Lifecycle-20261210-1002.csv
```

```text
PS C:\Lab> Get-ADUser ddavis -Properties info, Description | Select-Object Enabled, Description, info

Enabled Description               info
------- -----------               ----
  False Leaver 2026-12-10 (HR 1004) Groups at leave: GG-Sales-Users;DL-FS01-Finance-RO
```

(The second group in `info` appears only if someone had added ddavis directly to a resource group — exactly the
kind of AGDLP violation the record helps to find.)

## 11. Troubleshooting Scenarios

**Fault A — Joiner fails: OU not found**

- *Break it:* add a row with `Department` = `Marketing`.
- *Symptoms:* `New-ADUser : Directory object not found` for that row; the script stops (`ErrorActionPreference Stop`).
- *Diagnose:* `Get-ADOrganizationalUnit -Filter "Name -eq 'Marketing'"` returns nothing; `Get-ADGroup GG-Marketing-Users` fails.
- *Root cause:* the feed introduced a department that has no OU and no role group — an organisational change, not a data error.
- *Fix:* create `OU=Marketing,OU=Users,OU=Corp`, `GG-Marketing-Users` and its domain-local nesting first; better, add a pre-flight check that validates every department before any change.

**Fault B — Leaver can still access the file share**

- *Break it:* add ddavis directly to `DL-FS01-Sales-RW` *and* to a local group on a file server before running the leaver step.
- *Symptoms:* the account is disabled but an existing SMB session keeps working until it is closed; local-group membership on the server is untouched.
- *Diagnose:* `Get-SmbSession -ClientUserName CORP\ddavis` on the file server; `Get-LocalGroupMember` on the server.
- *Root cause:* disabling stops **new** authentications only; existing sessions/tickets live on (TGT up to 10 h). Local groups are outside AD automation.
- *Fix:* `Close-SmbSession`, never grant users rights through local groups (AGDLP), and add session termination to the urgent-leaver runbook.

**Fault C — Report shows active users as "Inactive"**

- *Break it:* run `.\Get-LabStaleAccount.ps1 -Days 7` right after users logged on.
- *Symptoms:* users who logged on today appear inactive.
- *Diagnose:* compare `lastLogonTimestamp` with `lastLogon` on each DC: `Get-ADUser aadams -Properties lastLogon -Server DC01` / `-Server DC02`.
- *Root cause:* `lastLogonTimestamp` is only updated when older than `ms-DS-Logon-Time-Sync-Interval` (default ~9–14 days); `lastLogon` is exact but per-DC and not replicated.
- *Fix:* use thresholds well above 14 days (90 is common) or query `lastLogon` on every DC for exact values.

## 12. Final Solution

`Invoke-LabIdentityLifecycle.ps1` reconciles `hr-feed.csv` with AD idempotently: joiners get correct OU, manager,
role group, forced password change and contract expiry; movers change OU and role group only; leavers are disabled,
scrambled, stripped (with a record in `info`) and quarantined in `OU=Disabled,OU=Corp`; orphans and rehires are
reported for human review. `Get-LabStaleAccount.ps1` provides the monthly hygiene report. Files:
[hr-feed.csv](scripts/hr-feed.csv) · [Invoke-LabIdentityLifecycle.ps1](scripts/Invoke-LabIdentityLifecycle.ps1) ·
[Get-LabStaleAccount.ps1](scripts/Get-LabStaleAccount.ps1).

## 13. Lessons Learned

- Automate from an authoritative source and log every change; dry runs belong in the change ticket.
- AGDLP makes movers cheap: swap one role group and every resource right follows.
- Leaver processing must disable, scramble, strip groups **and** keep a record; deletion comes later after retention.
- Never let automation take irreversible action on ambiguous data (orphans, rehires) — report them.
- `lastLogonTimestamp` is approximate by design.

> **ملاحظة:** نموذج AGDLP يجعل نقل الموظف بين الأقسام مجرد تغيير مجموعة دور واحدة.

### References

- New-ADUser: <https://learn.microsoft.com/powershell/module/activedirectory/new-aduser>
- Search-ADAccount: <https://learn.microsoft.com/powershell/module/activedirectory/search-adaccount>
- Active Directory security groups: <https://learn.microsoft.com/windows-server/identity/ad-ds/manage/understand-security-groups>

## 14. Cleanup and Reset

```powershell
# DC01 or MGMT01
'ggreen', 'hhill', 'ttest' | ForEach-Object { Remove-ADUser $_ -Confirm:$false }
Set-ADUser eevans -PasswordNeverExpires $false
# Restore ddavis and cclark to their Lab 02-02 state
Move-ADObject (Get-ADUser ddavis).DistinguishedName -TargetPath 'OU=Sales,OU=Users,OU=Corp,DC=corp,DC=example,DC=com'
Enable-ADAccount ddavis; Set-ADUser ddavis -Clear info, description; Add-ADGroupMember GG-Sales-Users -Members ddavis
Move-ADObject (Get-ADUser cclark).DistinguishedName -TargetPath 'OU=Sales,OU=Users,OU=Corp,DC=corp,DC=example,DC=com'
Remove-ADGroupMember GG-Finance-Users -Members cclark -Confirm:$false; Add-ADGroupMember GG-Sales-Users -Members cclark
Get-ADOrganizationalUnit 'OU=Disabled,OU=Corp,DC=corp,DC=example,DC=com' | Set-ADObject -ProtectedFromAccidentalDeletion $false -PassThru | Remove-ADOrganizationalUnit -Confirm:$false
Remove-Item .\Lifecycle-*.csv
```

ddavis needs a new password before it can be used again (`Set-ADAccountPassword -Reset`, value via
`Read-Host -AsSecureString`). Alternatively revert all DCs together to the checkpoint taken before Task 3.
