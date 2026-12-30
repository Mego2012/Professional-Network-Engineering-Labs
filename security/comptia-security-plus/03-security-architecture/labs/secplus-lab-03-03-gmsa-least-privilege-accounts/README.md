# Lab 03-03 — Identity Management Basics: Group Managed Service Accounts, Least-Privilege Admin Accounts and Privilege Creep

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-03-03-gmsa-least-privilege-accounts` |
| Track / Module | Security — CompTIA Security+ — [03 Security Architecture](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 120 minutes |
| Platforms | Hyper-V, VirtualBox or VMware Workstation |
| Requirements | Windows Server 2022/2025 evaluation (180-day, free) for DC01 and SRV-APP01; RSAT Active Directory PowerShell module |
| Exam mapping | CompTIA Security+ SY0-801 — 3.2 (3.2.d) |
| Validation status | Static review — the PowerShell scripts were written against documented cmdlets and not executed while writing the lab; outputs are representative |

## 1. Objective

- Replace a service running under a user account with a static password by a **group Managed Service Account
  (gMSA)**, and explain who can retrieve its password (3.2.d).
- Create **least privilege access accounts**: a separate admin identity, delegated rights on one OU instead of
  Domain Admins, and protections for sensitive accounts (3.2.d).
- Detect **privilege creep**: memberships that a user's current role no longer justifies, and service accounts
  that should become gMSAs (3.2.d).

## 2. Scenario

Corp Example's reporting service runs on two servers as `svc-report`, a normal user in Domain Admins whose
password (set in 2019, never expires) is in a spreadsheet. A help-desk technician who moved to finance still
resets passwords. You fix both with Windows-native identity controls. The Windows Server track has a deeper lab on
service account hygiene:
[win-lab-02-02-04](../../../../../windows-server/02-active-directory/02-ous-users-and-groups/labs/win-lab-02-02-04-service-accounts-and-group-hygiene/README.md).

## 3. Required Devices

| Device | Platform | Role | Free option |
|---|---|---|---|
| DC01 | Windows Server 2022/2025 evaluation, 2 vCPU / 4 GB | Domain controller corp.example.com | 180-day evaluation |
| SRV-APP01 | Windows Server 2022/2025 evaluation | Runs ReportSvc (any test service, e.g. a scheduled task or a sample Windows service) | 180-day evaluation |
| SRV-APP02 (optional) | Windows Server evaluation | Second host allowed to use the gMSA | 180-day evaluation |

## 4. Topology

```mermaid
flowchart LR
    DC["DC01 10.0.100.11<br/>KDS root key, gmsa-report$<br/>GG-gMSA-Report-Hosts"] -- "password retrieval (Kerberos, LDAP)" --> A1["SRV-APP01 10.0.100.61<br/>ReportSvc as CORP\\gmsa-report$"]
    DC --> A2["SRV-APP02 10.0.100.62"]
    ADM["Admin workstation 10.0.99.20<br/>amira (daily) / adm-amira (admin)"] --> DC
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| DC01 | Ethernet | 10.0.100.11/24 | DNS for the domain |
| SRV-APP01 | Ethernet | 10.0.100.61/24 | Report server |
| SRV-APP02 | Ethernet | 10.0.100.62/24 | Optional second host |
| Admin workstation | Ethernet | 10.0.99.20/24 | Management network |

## 6. VLAN Table

Not applicable — one internal Hyper-V/VirtualBox switch is enough.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/New-LabGmsa.ps1](scripts/New-LabGmsa.ps1) | KDS root key, host group, gMSA |
| [scripts/Install-LabGmsaService.ps1](scripts/Install-LabGmsaService.ps1) | Install the gMSA on the server and run the service under it with minimal NTFS rights |
| [scripts/New-LabTieredAdmins.ps1](scripts/New-LabTieredAdmins.ps1) | Separate admin account, OU delegation, Protected Users |
| [scripts/Get-LabPrivilegeCreep.ps1](scripts/Get-LabPrivilegeCreep.ps1), [scripts/role-baseline.csv](scripts/role-baseline.csv) | Privilege creep and gMSA-candidate report |

## 8. Implementation Steps

**Task 1 — Prepare the as-found state on DC01.**

```powershell
$pw = Read-Host -AsSecureString 'svc-report password'
New-ADUser svc-report -AccountPassword $pw -Enabled $true -PasswordNeverExpires $true
Add-ADGroupMember 'Domain Admins' svc-report
Set-ADUser svc-report -ServicePrincipalNames @{Add = 'HTTP/report.corp.example.com'}
New-ADUser tomas -Title Accountant -Enabled $false; Add-ADGroupMember 'DL-Workstations-PwdReset' tomas   # old helpdesk right
```

Write down why this is dangerous: a Domain Admin password that never changes, known to people, and an SPN that
makes it a Kerberoasting target (anyone can request a ticket encrypted with that password and crack it offline).

**Task 2 — Create the gMSA.** Read and run `scripts/New-LabGmsa.ps1` on DC01. Check
`Get-ADServiceAccount gmsa-report -Properties *`. The password is 240 characters, rotated by AD every 30 days,
retrievable only by members of `GG-gMSA-Report-Hosts`.

**Task 3 — Use it on SRV-APP01.** Restart SRV-APP01 (new group membership), then run
`scripts/Install-LabGmsaService.ps1`. `Test-ADServiceAccount gmsa-report` must return `True`. Remove `svc-report`
from Domain Admins, then disable it after one week of monitoring.

**Task 4 — Least-privilege admin accounts.** Run `scripts/New-LabTieredAdmins.ps1`. `amira` keeps her daily
account (mail, web); `adm-amira` can only reset passwords and unlock accounts in the Workstations OU, is in
Protected Users and cannot be delegated. Test: `adm-amira` resets a workstation user's password (works) and tries
to add herself to Domain Admins (denied).

**Task 5 — Privilege creep.** Run `scripts/Get-LabPrivilegeCreep.ps1 -BaselineCsv .\scripts\role-baseline.csv`.
tomas (now Accountant) still has `DL-Workstations-PwdReset`; `svc-report` shows up as a user with an SPN and a
never-expiring password. Remove the creep and record the review (who approved, date) — access reviews are the
operational control that keeps least privilege true over time.

## 9. Verification

| # | Success criterion | Command |
|---|---|---|
| 1 | gMSA exists; only the host group may retrieve the password | `Get-ADServiceAccount gmsa-report -Properties PrincipalsAllowedToRetrieveManagedPassword` |
| 2 | ReportSvc runs as `CORP\gmsa-report$` and is running | `Get-CimInstance Win32_Service -Filter "Name='ReportSvc'"` |
| 3 | `Test-ADServiceAccount gmsa-report` is False on a host outside the group | Run on DC01 or another server |
| 4 | `adm-amira` can reset a workstation user's password but cannot change group memberships of admins | Test as adm-amira |
| 5 | Privilege-creep report is empty after remediation (except accepted exceptions) | `Get-LabPrivilegeCreep.ps1` |

## 10. Expected Output

Representative output:

```text
PS> Get-ADServiceAccount gmsa-report -Properties PrincipalsAllowedToRetrieveManagedPassword,msDS-ManagedPasswordInterval
Name                                       : gmsa-report
DNSHostName                                : report.corp.example.com
PrincipalsAllowedToRetrieveManagedPassword : {CN=GG-gMSA-Report-Hosts,OU=Groups,OU=Corp,DC=corp,DC=example,DC=com}
msDS-ManagedPasswordInterval               : 30

PS> Test-ADServiceAccount gmsa-report          # on SRV-APP01
True

PS> Get-CimInstance Win32_Service -Filter "Name='ReportSvc'" | Select Name,StartName,State
Name      StartName           State
----      ---------           -----
ReportSvc CORP\gmsa-report$   Running

PS> .\Get-LabPrivilegeCreep.ps1 -BaselineCsv .\role-baseline.csv
User  Role       Creep
----  ----       -----
tomas Accountant DL-Workstations-PwdReset

SamAccountName PasswordNeverExpires PasswordLastSet      SPNs
-------------- -------------------- ---------------      ----
svc-report                     True 03/02/2019 09:12:44  HTTP/report.corp.example.com
```

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Diagnose | Root cause and fix |
|---|---|---|---|---|
| T1 | Run `Install-ADServiceAccount` before rebooting SRV-APP01 | *Cannot install service account* / `Test-ADServiceAccount` False | `klist -li 0x3e7` lacks the group | Computer ticket predates the group change: reboot or `klist purge -li 0x3e7` |
| T2 | Create the KDS root key without backdating in the lab, then create the gMSA immediately | *Key does not exist* | `Get-KdsRootKey` effective time | Keys become usable after 10 h (replication safety); wait in production |
| T3 | Type the gMSA as `CORP\gmsa-report` (no `$`) in the service | Service fails to start, logon failure | Event log 7038/7000 | Account name must end with `$`; leave the password empty |
| T4 | Add the gMSA to local Administrators "to make it work" | Works — and violates least privilege | `net localgroup administrators` | Grant only the needed rights (folder ACL, log on as a service) |

## 12. Final Solution

ReportSvc runs as `CORP\gmsa-report$` on hosts in `GG-gMSA-Report-Hosts`, with Modify rights only on its data
folder; `svc-report` is out of Domain Admins and disabled after monitoring. Administrators use separate `adm-`
accounts with OU delegation and Protected Users. The privilege-creep report is clean and the review is recorded.

## 13. Lessons Learned

- A gMSA removes the human-known, never-changing service password and the Kerberoasting payoff.
- Least privilege applies to admins too: separate identities and delegation beat Domain Admins membership.
- Privilege creep is inevitable when people change roles; periodic reviews against a role baseline catch it.

## 14. Cleanup and Reset

```powershell
Uninstall-ADServiceAccount gmsa-report                           # on SRV-APP01
Remove-ADServiceAccount gmsa-report -Confirm:$false               # on DC01
Remove-ADGroup GG-gMSA-Report-Hosts, DL-Workstations-PwdReset -Confirm:$false
Remove-ADUser adm-amira, svc-report, tomas -Confirm:$false
```

Or revert DC01 and SRV-APP01 to their pre-lab checkpoints.
