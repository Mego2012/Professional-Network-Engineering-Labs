# Lab 06-05-03 — Identity-Based Azure Files and an ACL-Preserving Migration: AD DS Authentication, Share RBAC, Windows ACLs and Access Tickets

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-05-03-identity-based-azure-files-migration` |
| Track / Module | Windows Server — [06-05 Hybrid Storage and Files](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — build, migrate, then four injected tickets |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | Hyper-V, VirtualBox or VMware Workstation (3 VMs) + your own Azure subscription |
| Requirements | Azure subscription; AzFilesHybrid + Az PowerShell; Windows Server 2025 x2, Windows 11 Enterprise — section 3 |
| Exam mapping | AZ-802 5.1.a, 5.1.b, 5.1.f (confirm on learn.microsoft.com) |
| Scope | Modern — AD DS identity source for Azure Files |
| Validation status | Static review — not executed against a live subscription; outputs are representative |

> **Cost.** One Standard_LRS account (cents per day). Tag `lab=win-lab-06-05-03`. Cleanup deletes the resource group
> **and** the computer object that represents the storage account in AD DS.

## 1. Objective

- Join a storage account to AD DS with AzFilesHybrid (`Join-AzStorageAccount`) and verify it with `Debug-AzStorageAccountAuth`.
- Grant share-level access with the **default share-level permission** (works for any AD identity) and explain when per-group RBAC needs Entra Connect.
- Set Windows ACLs on the Azure share using AGDLP groups, mounted with an identity that can change ACLs.
- Migrate `D:\Finance` with Robocopy keeping owners and ACLs, perform a delta pass and cut users over with a GPO drive map.
- Diagnose four access tickets with the two-layer model (share level → Windows ACL) plus Kerberos.

### Success criteria (measurable)

| # | Criterion | How it is measured |
|---|---|---|
| S1 | `fin.user1` can write in `Budget`; `fin.audit1` can read but not write | `Test-LabAccess` table in task 7 |
| S2 | Nobody outside `G-Payroll` can list `Payroll` | `icacls F:\Payroll` shows protected ACL with only `DL-Payroll-Modify`, SYSTEM, admins |
| S3 | CL01 uses Kerberos, not the key | `klist` shows `cifs/stlabid<suffix>.file.core.windows.net`; `cmdkey /list` has no entry for it |
| S4 | Robocopy delta pass after cutover reports `Copied 0`, `Failed 0` | `/UNILOG` of pass 3 |

## 2. Scenario

Lab 06-05-01 proved the share works with the account key. Security rejects key-based access for users. You now enable
AD DS authentication, migrate the real Finance data with its NTFS permissions, and cut over on Monday morning. The
helpdesk then reports four tickets during the first week.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS, GPO | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| SRV-FS01 | Old file server and migration host (domain-joined) | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| CL01 | Finance user client | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |
| AZURE | `rg-lab-06-05-03`, account `stlabid<suffix>`, share `finance` | Azure | — | 1 |

**Requirements (lab.yaml `requirements`):**

- Azure subscription you own; cost drivers listed above.
- AzFilesHybrid module (download the release ZIP from the Azure-Samples GitHub repository, run `CopyToPSPath.ps1`) and Az PowerShell 12.x+.
- Windows Server 2025 evaluation x2 and Windows 11 Enterprise evaluation (free).
- Optional Entra Connect Sync — only needed to assign share-level roles to individual synced groups.
- Hypervisor: Hyper-V, VirtualBox or VMware Workstation; outbound TCP 445 and HTTPS 443.

## 4. Topology

```mermaid
flowchart LR
    subgraph ONPREM["corp.example.com · 10.0.100.0/24"]
      DC["DC01 .10<br/>KDC · GPO drive map F:"]
      FS["SRV-FS01 .40<br/>D:\\Finance (old)"]
      CL["CL01 .50<br/>fin.user1 / fin.audit1"]
    end
    CL -- "1 TGS for cifs/stlabid&lt;suffix&gt;.file.core.windows.net" --> DC
    CL -- "2 SMB 3.1.1 + Kerberos, TCP 445" --> SA
    FS -- "Robocopy /COPY:DATSO" --> SA
    SA["stlabid&lt;suffix&gt; · identity source AD DS<br/>share finance · default share permission Contributor"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| SRV-FS01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.1 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — one untagged segment with NAT to Azure.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Invoke-LabAzFilesTicket.ps1](scripts/Invoke-LabAzFilesTicket.ps1) | SRV-FS01 (instructor/partner) | Injects tickets 1–4 one at a time; **answer key material**, supports `-WhatIf` |

## 8. Implementation Steps

### Task 1 — Groups and data (DC01, SRV-FS01)

```powershell
# DC01 - users get their passwords interactively
New-ADOrganizationalUnit -Name AzureFiles -Path 'DC=corp,DC=example,DC=com'
foreach ($u in 'fin.user1','fin.audit1','pay.user1') {
  New-ADUser $u -Enabled $true -AccountPassword (Read-Host "Password for $u" -AsSecureString) -Path 'OU=AzureFiles,DC=corp,DC=example,DC=com'
}
'G-Finance-Modify','G-Finance-Read','G-Payroll','DL-Finance-Modify','DL-Finance-Read','DL-Payroll-Modify' | ForEach-Object {
  $scope = if ($_ -like 'DL-*') { 'DomainLocal' } else { 'Global' }
  New-ADGroup $_ -GroupScope $scope -Path 'OU=AzureFiles,DC=corp,DC=example,DC=com' }
Add-ADGroupMember G-Finance-Modify fin.user1; Add-ADGroupMember G-Finance-Read fin.audit1; Add-ADGroupMember G-Payroll pay.user1
Add-ADGroupMember DL-Finance-Modify G-Finance-Modify; Add-ADGroupMember DL-Finance-Read G-Finance-Read; Add-ADGroupMember DL-Payroll-Modify G-Payroll
```

On SRV-FS01 build `D:\Finance\Budget` and `D:\Finance\Payroll`; grant `DL-Finance-Modify` Modify and `DL-Finance-Read`
Read on `D:\Finance`, and break inheritance on `Payroll` so only `DL-Payroll-Modify`, SYSTEM and Administrators remain.

### Task 2 — Storage account and AD DS join (SRV-FS01, as Domain Admin)

```powershell
Connect-AzAccount
$rg='rg-lab-06-05-03'; $sa='stlabid4821'
New-AzResourceGroup $rg -Location westeurope -Tag @{lab='win-lab-06-05-03'}
New-AzStorageAccount -ResourceGroupName $rg -Name $sa -Location westeurope -Kind StorageV2 -SkuName Standard_LRS -MinimumTlsVersion TLS1_2 -Tag @{lab='win-lab-06-05-03'}
New-AzRmStorageShare -ResourceGroupName $rg -StorageAccountName $sa -Name finance -QuotaGiB 50 -AccessTier TransactionOptimized
Import-Module AzFilesHybrid
Join-AzStorageAccount -ResourceGroupName $rg -StorageAccountName $sa -DomainAccountType ComputerAccount `
   -OrganizationalUnitDistinguishedName 'OU=AzureFiles,DC=corp,DC=example,DC=com'
Debug-AzStorageAccountAuth -StorageAccountName $sa -ResourceGroupName $rg -Verbose
```

`Join-AzStorageAccount` creates a computer object named like the account, registers the SPN
`cifs/<account>.file.core.windows.net` and stores the domain information on the account. The computer object's password
is a Kerberos key of the storage account: **rotate it** (`Update-AzStorageAccountADObjectPassword`) on your own schedule,
and do not let a stale-computer clean-up script delete it.

### Task 3 — Share-level permission

```powershell
Set-AzStorageAccount -ResourceGroupName $rg -Name $sa -DefaultSharePermission StorageFileDataSmbShareContributor
# One admin identity that may change ACLs (needs a synced identity; otherwise use a one-time key mount in task 4)
# New-AzRoleAssignment -SignInName admin@corp.example.com -RoleDefinitionName 'Storage File Data SMB Share Elevated Contributor' -Scope "<account id>/fileServices/default/fileshares/finance"
```

The default permission applies to every authenticated AD identity, synced or not. Windows ACLs decide the rest.

### Task 4 — Migrate with ACLs

```powershell
net use Z: "\\$sa.file.core.windows.net\finance"           # identity-based, as Domain Admin with Elevated Contributor
# or, without Entra Connect, ONE time with the key (rotate it afterwards):
# $k=(Get-AzStorageAccountKey -ResourceGroupName $rg -Name $sa)[0].Value; net use Z: "\\$sa.file.core.windows.net\finance" /user:"localhost\$sa" $k; Remove-Variable k
robocopy D:\Finance Z:\ /MIR /COPY:DATSO /DCOPY:DAT /B /MT:16 /R:2 /W:1 /NP /UNILOG:C:\Temp\fin-pass1.log
robocopy D:\Finance Z:\ /MIR /COPY:DATSO /DCOPY:DAT /B /MT:16 /R:2 /W:1 /NP /UNILOG:C:\Temp\fin-pass2.log
icacls Z:\Payroll
```

`/B` (backup mode) reads files even where the admin has no ACE. Compare `icacls D:\Finance\Payroll` with `Z:\Payroll`.

### Task 5 — Cutover

1. Freeze: `Grant-SmbShareAccess -Name Finance -AccountName Everyone -AccessRight Read -Force` on SRV-FS01 (or remove write).
2. Final pass 3 with the same Robocopy line and `/UNILOG:C:\Temp\fin-pass3.log`.
3. GPO *User Configuration > Preferences > Windows Settings > Drive Maps*: `F:` → `\\stlabid4821.file.core.windows.net\finance`, *Replace*, linked to the users OU.
4. Remove the old share after sign-off; rotate key1 if you used it (`New-AzStorageAccountKey ... -KeyName key1`).

### Task 6 — Tickets (partner runs `Invoke-LabAzFilesTicket.ps1 -Ticket <n>`)

Solve each ticket before the next is injected. Ticket texts:

1. *"Since this morning nobody can open F: at all — error 'Access is denied' before any folder shows."*
2. *"Auditor fin.audit1 reports being able to open Payroll, which they should not even see."*
3. *"fin.user1 can read Budget but saving gives 'You need permission'."*
4. *"New laptop: mapping F: fails with 'The user name or password is incorrect'. Old laptops work."* (use CL01 after `klist purge`)

### Task 7 — Prove the success criteria

```powershell
# CL01, as each user
klist purge; net use F: "\\stlabid4821.file.core.windows.net\finance"
Get-ChildItem F:\ ; 'test' | Set-Content F:\Budget\write-test.txt ; Get-ChildItem F:\Payroll
klist | Select-String 'cifs/'
```

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Identity source | `(Get-AzStorageAccount -ResourceGroupName $rg -Name $sa).AzureFilesIdentityBasedAuth.DirectoryServiceOptions` | `AD` |
| Domain join health | `Debug-AzStorageAccountAuth ...` | All checks *Passed* |
| Default permission | `(Get-AzStorageAccount ...).AzureFilesIdentityBasedAuth.DefaultSharePermission` | `StorageFileDataSmbShareContributor` |
| SPN | `Get-ADComputer stlabid4821 -Properties ServicePrincipalNames` | `cifs/stlabid4821.file.core.windows.net` |
| ACL kept | `icacls Z:\Payroll` | Protected, `CORP\DL-Payroll-Modify` only (plus SYSTEM, admins) |
| Kerberos | `klist` on CL01 | Ticket for `cifs/stlabid4821.file.core.windows.net` |
| S1–S4 | Task 7 | All met |

## 10. Expected Output

```text
PS> klist | Select-String 'cifs/'
        Server: cifs/stlabid4821.file.core.windows.net @ CORP.EXAMPLE.COM

PS> icacls Z:\Payroll
Z:\Payroll CORP\DL-Payroll-Modify:(OI)(CI)(M)
           NT AUTHORITY\SYSTEM:(OI)(CI)(F)
           BUILTIN\Administrators:(OI)(CI)(F)
```

Representative DC01 Security event while ticket 4 is active (audit *Kerberos Service Ticket Operations* failure):

```text
Event 4769 - A Kerberos service ticket was requested.
Account Information:   Account Name: fin.user1@CORP.EXAMPLE.COM
Service Information:   Service Name: cifs/stlabid4821.file.core.windows.net
Additional Information: Failure Code: 0x7      (KDC_ERR_S_PRINCIPAL_UNKNOWN)
```

## 11. Troubleshooting Scenarios

Try each ticket first. Answers:

<details><summary>Ticket 1 — nobody can open F:</summary>

**Evidence:** every user fails at the share root, Windows ACLs unchanged, `(Get-AzStorageAccount ...).AzureFilesIdentityBasedAuth.DefaultSharePermission` is `None` and no per-user role exists.
**Root cause:** share-level layer removed (the first gate). **Fix:** `Set-AzStorageAccount ... -DefaultSharePermission StorageFileDataSmbShareContributor`; allow a few minutes for propagation, then `klist purge` and remount.

</details>

<details><summary>Ticket 2 — auditor sees Payroll</summary>

**Evidence:** `icacls Z:\Payroll` shows inherited `(I)` ACEs from `DL-Finance-Read`; not protected.
**Root cause:** an ACL "reset" re-enabled inheritance. **Fix:** `icacls Z:\Payroll /inheritance:r /grant:r "CORP\DL-Payroll-Modify:(OI)(CI)M" "SYSTEM:(OI)(CI)F" "Administrators:(OI)(CI)F" /T` from an identity with Elevated Contributor (or a one-time key mount). Re-check S2.

</details>

<details><summary>Ticket 3 — read but no write</summary>

**Evidence:** `Get-ADGroupMember G-Finance-Modify` lacks `fin.user1`; `whoami /groups` on CL01 shows only Domain Users.
**Root cause:** AGDLP chain broken in AD, not in Azure. **Fix:** re-add the member; user logs off/on (new TGT and service ticket).

</details>

<details><summary>Ticket 4 — Kerberos failure on new clients</summary>

**Evidence:** `klist get cifs/<account>.file.core.windows.net` fails; DC event 4769 failure `0x7`; `Debug-AzStorageAccountAuth` reports the SPN check failed. Old laptops still hold a cached service ticket until it expires.
**Root cause:** the SPN was removed from the storage account's computer object. Azure Files AD DS authentication has no NTLM fallback. **Fix:** `Set-ADComputer stlabid4821 -ServicePrincipalNames @{Add='cifs/stlabid4821.file.core.windows.net'}`, then `klist purge` on clients.

</details>

## 12. Final Solution

The storage account `stlabid<suffix>` uses AD DS as its identity source, the default share-level permission is
*Storage File Data SMB Share Contributor*, and Windows ACLs follow AGDLP (`DL-Finance-*` on the root, protected
`Payroll` with `DL-Payroll-Modify`). Data was migrated in three Robocopy passes with `/COPY:DATSO`, users map `F:` by
GPO with Kerberos, the old share is read-only/removed and any key used during setup has been rotated. All four
tickets are closed and S1–S4 are met.

## 13. Lessons Learned

- Two gates, always in the same order: share level (RBAC/default permission) and then Windows ACLs.
- The default share-level permission avoids synchronising every group just to open the door; fine-grained control stays in ACLs.
- The storage account is a Kerberos service principal in your AD: protect its computer object and its SPN.
- Robocopy with `/COPY:DATSO /B` and several delta passes makes the cutover window short and keeps permissions.
- "Works on old laptops, fails on new ones" often means cached Kerberos tickets hide a server-side change.

## 14. Cleanup and Reset

```powershell
net use F: /delete; net use Z: /delete
Remove-AzResourceGroup -Name rg-lab-06-05-03 -Force
Remove-ADComputer -Identity stlabid4821 -Confirm:$false        # the account's AD object
Remove-ADOrganizationalUnit 'OU=AzureFiles,DC=corp,DC=example,DC=com' -Recursive -Confirm:$false  # clear accidental-deletion protection first
Remove-GPO -Name '<your drive-map GPO>'
```

Re-share `D:\Finance` on SRV-FS01 if you want to repeat the migration, or revert all three VMs to the pre-lab checkpoint.
