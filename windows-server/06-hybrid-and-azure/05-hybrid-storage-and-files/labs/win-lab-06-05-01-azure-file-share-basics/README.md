# Lab 06-05-01 — Azure File Share Basics: Storage Account, Share, Snapshots, Soft Delete, Key-Based Mount and a First Robocopy Migration

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-05-01-azure-file-share-basics` |
| Track / Module | Windows Server — [06-05 Hybrid Storage and Files](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) |
| Difficulty | Beginner |
| Estimated time | 90 minutes |
| Platforms | Hyper-V, VirtualBox or VMware Workstation (one VM) + your own Azure subscription |
| Requirements | Azure subscription; Az PowerShell 12.x+; Azure CLI 2.60+ (optional, for snapshots); Windows Server 2025 evaluation — details in section 3 |
| Exam mapping | AZ-802 5.1.a, 5.1.b, 5.1.f (confirm on learn.microsoft.com) |
| Scope | Modern — Windows Server 2025 + Azure Files (SMB, pay-as-you-go HDD) |
| Validation status | Static review — not executed against a live subscription; outputs are representative |

> **Cost.** One Standard_LRS StorageV2 account with a few hundred MiB of data costs cents per day. Transactions are
> billed too, so do not leave a Robocopy loop running. Everything is tagged `lab=win-lab-06-05-01` and section 14
> deletes the resource group.

## 1. Objective

- Choose and justify the storage account kind, redundancy, billing model and access tier for a departmental share.
- Create a share with a quota, enable share soft delete, take a share snapshot and restore a file from it.
- Mount the share over SMB 3.x with the storage account key held in Credential Manager, and explain why the key is a superuser credential.
- Prepare share-level RBAC (role assignment at the share scope) for the identity-based access you will finish in lab 06-05-03.
- Migrate a local folder with Robocopy, keeping timestamps and ACLs, and read the Robocopy summary correctly.

## 2. Scenario

Finance keeps 300 MB of spreadsheets on `D:\Finance` of an ageing server, SRV-FS01. The CFO wants the data "in
Azure" before the server's warranty ends, with recovery of accidentally overwritten files and protection against a
deleted share. Identity-based access will follow next week; today you create the share, prove recovery works and
perform a first copy.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| SRV-FS01 | Source file server and admin host (workgroup is fine for this lab) | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| LAB-SW | External virtual switch with Internet access (NAT) | Hyper-V / VirtualBox / VMware | — | 1 |
| AZURE | Your subscription: storage account `stlabfiles<suffix>`, share `finance` | Azure | — | 1 |

**Requirements (lab.yaml `requirements`):**

- Azure subscription you own (free account or pay-as-you-go). Cost drivers: one Standard_LRS StorageV2 account and a few GiB of data.
- Az PowerShell module 12.x or later (`Install-Module Az -Scope CurrentUser`), PowerShell 7.4 recommended; Azure CLI optional.
- Windows Server 2025 evaluation (180-day, free) with outbound TCP 445 and HTTPS 443. Many ISPs block TCP 445: test it in task 4 before you blame Azure.
- Hypervisor: Hyper-V, VirtualBox or VMware Workstation.

## 4. Topology

```mermaid
flowchart LR
    FS["SRV-FS01<br/>10.0.100.40<br/>D:\\Finance"] -- "LAB-SW 10.0.100.0/24<br/>NAT" --> NET(("Internet"))
    NET -- "HTTPS 443: ARM API<br/>SMB 3.x TCP 445" --> SA["stlabfiles&lt;suffix&gt;<br/>StorageV2 · Standard_LRS<br/>share finance 100 GiB"]
    SA --> SNAP["Share snapshots<br/>(Previous Versions)"]
    SA --> SD["Soft delete 7 days"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| SRV-FS01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 (NAT) | 10.0.100.1 or a public resolver |
| stlabfiles&lt;suffix&gt; | Public endpoint | Resolved from `stlabfiles<suffix>.file.core.windows.net` | — | Azure public DNS |

## 6. VLAN Table

Not applicable — one untagged lab segment with NAT; the storage account is reached over its public endpoint (private endpoints follow in lab 06-05-05).

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/New-LabAzureFileShare.ps1](scripts/New-LabAzureFileShare.ps1) | SRV-FS01 (after `Connect-AzAccount`) | Idempotent creation of the tagged resource group, storage account (TLS 1.2, HTTPS only, no blob public access), soft delete and the `finance` share; supports `-WhatIf` |

## 8. Implementation Steps

### Task 1 — Decide before you click

Fill this table in your notes; the answers are in section 12.

| Decision | Your choice | Why |
|---|---|---|
| Account kind (StorageV2 or FileStorage) | | |
| Redundancy (LRS, ZRS, GRS) | | |
| Access tier during the migration | | |
| Access tier after the migration | | |

### Task 2 — Sample data on SRV-FS01

```powershell
New-Item D:\Finance\Budget, D:\Finance\Payroll -ItemType Directory -Force | Out-Null
1..50 | ForEach-Object { Set-Content "D:\Finance\Budget\budget-$_.csv" "cost-centre,amount`n4100,$($_ * 1000)" }
'Q4 payroll draft' | Set-Content D:\Finance\Payroll\q4-draft.txt
icacls D:\Finance\Payroll /inheritance:d /remove:g Users      # a non-default ACL to check later
```

### Task 3 — Create the account and share

```powershell
Install-Module Az -Scope CurrentUser          # once
Connect-AzAccount                              # interactive sign-in, no secret in the script
.\New-LabAzureFileShare.ps1 -Suffix 4821 -WhatIf
.\New-LabAzureFileShare.ps1 -Suffix 4821
```

Storage account names are global and 3–24 lowercase letters/digits: pick your own suffix. Inspect the result:

```powershell
$rg = 'rg-lab-06-05-01'; $sa = 'stlabfiles4821'
Get-AzStorageAccount -ResourceGroupName $rg -Name $sa | Select-Object StorageAccountName, Kind, @{n='Sku';e={$_.Sku.Name}}, EnableHttpsTrafficOnly, MinimumTlsVersion
Get-AzRmStorageShare -ResourceGroupName $rg -StorageAccountName $sa | Select-Object Name, QuotaGiB, AccessTier
Get-AzStorageFileServiceProperty -ResourceGroupName $rg -StorageAccountName $sa | Select-Object -ExpandProperty ShareDeleteRetentionPolicy
```

### Task 4 — Test the network path, then mount with the key

```powershell
Test-NetConnection "$sa.file.core.windows.net" -Port 445     # TcpTestSucceeded must be True
$key = (Get-AzStorageAccountKey -ResourceGroupName $rg -Name $sa)[0].Value
cmdkey /add:"$sa.file.core.windows.net" /user:"localhost\$sa" /pass:$key | Out-Null
Remove-Variable key
New-PSDrive -Name Z -PSProvider FileSystem -Root "\\$sa.file.core.windows.net\finance" -Persist
Get-SmbConnection -ServerName "$sa.file.core.windows.net" | Select-Object ServerName, ShareName, Dialect, Encrypted
```

The key goes from Azure straight into Credential Manager; it never appears in a file. Note `Dialect 3.1.1` and
`Encrypted True`: *secure transfer required* forces SMB 3.x with encryption.

### Task 5 — Migrate with Robocopy

```powershell
robocopy D:\Finance Z:\ /MIR /COPY:DATSO /DCOPY:DAT /MT:16 /R:2 /W:1 /NP /UNILOG:C:\Temp\finance-pass1.log
robocopy D:\Finance Z:\ /MIR /COPY:DATSO /DCOPY:DAT /MT:16 /R:2 /W:1 /NP /UNILOG:C:\Temp\finance-pass2.log
```

The second pass should copy nothing (`Copied 0`). With the key mount you are a superuser, so `/COPY:...SO` keeps
owners and ACLs; local-account SIDs are meaningless in Azure until an identity source is configured (lab 06-05-03),
which is why production migrations use domain groups.

### Task 6 — Snapshot, overwrite, restore

```powershell
az login                                   # or use Cloud Shell
az storage share snapshot --name finance --account-name $sa --auth-mode key   # CLI fetches the key for you
'OVERWRITTEN BY MISTAKE' | Set-Content Z:\Budget\budget-7.csv
```

Restore: Explorer → `Z:\Budget\budget-7.csv` → *Properties* → *Previous Versions* → pick the snapshot → *Restore*.
Or list it from PowerShell: `Get-ChildItem "\\$sa.file.core.windows.net\finance\@GMT-<yyyy.MM.dd-HH.mm.ss>\Budget"`
(the token appears in `az storage share list --include-snapshots`).

### Task 7 — Share-level RBAC preview and key hygiene

```powershell
$scope = "$((Get-AzStorageAccount -ResourceGroupName $rg -Name $sa).Id)/fileServices/default/fileshares/finance"
Get-AzRoleDefinition | Where-Object Name -like 'Storage File Data SMB*' | Select-Object Name
New-AzRoleAssignment -SignInName (Get-AzContext).Account.Id -RoleDefinitionName 'Storage File Data SMB Share Reader' -Scope $scope
Get-AzRoleAssignment -Scope $scope | Select-Object DisplayName, RoleDefinitionName
New-AzStorageAccountKey -ResourceGroupName $rg -Name $sa -KeyName key1 | Out-Null   # rotate the key you used
```

The role assignment is stored but has **no effect yet**: SMB honours share-level roles only once the account has an
identity source (AD DS, Entra Kerberos or Entra Domain Services). After the key rotation the existing mapping fails —
that is the point: a disclosed key is invalidated by regeneration.

### Task 8 — Remove the key-based mapping

```powershell
Remove-PSDrive Z; cmdkey /delete:"$sa.file.core.windows.net"
```

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Account settings | `Get-AzStorageAccount ... \| Select Kind, Sku, EnableHttpsTrafficOnly, MinimumTlsVersion` | StorageV2, Standard_LRS, True, TLS1_2 |
| Share | `Get-AzRmStorageShare ... \| Select Name, QuotaGiB, AccessTier` | finance, 100, TransactionOptimized |
| Soft delete | `(Get-AzStorageFileServiceProperty ...).ShareDeleteRetentionPolicy` | Enabled True, Days 7 |
| SMB session | `Get-SmbConnection -ServerName <account>.file.core.windows.net` | Dialect 3.1.1, Encrypted True |
| Copy complete | second Robocopy pass | `Copied 0`, `Failed 0` |
| ACL kept | `icacls Z:\Payroll` (before task 8) | Same explicit ACEs as `D:\Finance\Payroll` |
| Snapshot | `az storage share list --account-name <account> --include-snapshots -o table` | finance listed with a snapshot timestamp |
| RBAC stored | `Get-AzRoleAssignment -Scope $scope` | Storage File Data SMB Share Reader |

## 10. Expected Output

Representative output (values differ in your subscription):

```text
PS> Test-NetConnection stlabfiles4821.file.core.windows.net -Port 445
ComputerName     : stlabfiles4821.file.core.windows.net
RemoteAddress    : 20.x.x.x
RemotePort       : 445
TcpTestSucceeded : True

PS> Get-SmbConnection -ServerName stlabfiles4821.file.core.windows.net | Select ServerName, ShareName, Dialect, Encrypted
ServerName                              ShareName Dialect Encrypted
----------                              --------- ------- ---------
stlabfiles4821.file.core.windows.net    finance   3.1.1        True

------------------------------------------------------------------------------
               Total    Copied   Skipped  Mismatch    FAILED    Extras
    Dirs :         3         0         3         0         0         0
   Files :        51         0        51         0         0         0
```

## 11. Troubleshooting Scenarios

| # | How to break it | Symptom | Diagnose | Root cause | Fix |
|---|---|---|---|---|---|
| 1 | Block outbound TCP 445 on the lab NAT/host firewall (`New-NetFirewallRule -Direction Outbound -RemotePort 445 -Protocol TCP -Action Block -DisplayName LabBlock445`) | `New-PSDrive` error 53 *network path not found*; ARM cmdlets still work | `Test-NetConnection ... -Port 445` → `TcpTestSucceeded False` | SMB uses only TCP 445; management uses 443 | Remove the rule; in real life use VPN/private endpoint or Azure File Sync (HTTPS) |
| 2 | Regenerate key1 while the drive is mapped (task 7 does this) | `Z:` returns *Access is denied* / *The user name or password is incorrect* | `cmdkey /list` shows the old credential | Credential Manager still holds the old key | Delete and re-add the credential with the new key, or (better) move to identity-based access |
| 3 | Delete the share: `Remove-AzRmStorageShare -ResourceGroupName $rg -StorageAccountName $sa -Name finance -Force` | Share disappears | `Get-AzRmStorageShare -IncludeDeleted` shows `Deleted True` with a version | Accidental deletion | `Restore-AzRmStorageShare -ResourceGroupName $rg -StorageAccountName $sa -Name finance -DeletedShareVersion <version>` within 7 days |

## 12. Final Solution

Answers to task 1: **StorageV2 / Standard_LRS** (departmental HDD data, no latency requirement, cheapest redundancy for a
lab; GRS/GZRS in production if a regional outage must be survivable), **Transaction optimized** during the bulk copy
(many write transactions) and **Hot** or **Cool** afterwards depending on how often finance opens the files. The share
`finance` (100 GiB) holds the migrated data with ACLs, soft delete is 7 days, a snapshot exists, the key used for the
migration has been rotated and no key-based mapping remains on SRV-FS01.

## 13. Lessons Learned

- Test TCP 445 first; most "Azure Files does not work" tickets are a blocked port.
- The storage account key bypasses identity and ACLs. Use it once, for setup, then rotate it.
- Snapshots restore files; soft delete restores whole shares. You need both (and Azure Backup for scheduled retention).
- Share-level roles are inert until an identity source is configured.
- Start migrations in Transaction optimized and change the tier afterwards — tier changes are online.

## 14. Cleanup and Reset

```powershell
Remove-PSDrive Z -ErrorAction SilentlyContinue; cmdkey /delete:"$sa.file.core.windows.net"
Remove-AzResourceGroup -Name rg-lab-06-05-01 -Force          # deletes account, share, snapshots, role assignment scope
Get-AzResourceGroup -Tag @{ lab = 'win-lab-06-05-01' }          # must return nothing
Remove-Item D:\Finance -Recurse -Force                           # optional, or revert the VM checkpoint
```

Soft-deleted shares are removed together with the storage account. Revert SRV-FS01 to its pre-lab checkpoint if you
want a completely clean VM.
