# Lab 05-05-05 — Recycle Bin and SYSVOL Restore Tickets: Deleted OU Tree, Deleted Group Memberships, Deleted GPO and Lost Logon Scripts

| Item | Value |
|---|---|
| Lab ID | `win-lab-05-05-05-recycle-bin-and-gpo-restore-tickets` |
| Track / Module | Windows Server — [05-05 Backup and Disaster Recovery](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — seed, then four tickets |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | Hyper-V, VMware Workstation or VirtualBox (3 VMs) |
| Requirements | Windows Server 2025 evaluation x2 (Recycle Bin enabled), backup disk on DC01 — section 3 |
| Exam mapping | AZ-802 7.3.a, 7.3.c (confirm on learn.microsoft.com); legacy 70-742 |
| Scope | Modern — Windows Server 2025 AD DS |
| Validation status | Static review — not executed on a hypervisor; outputs are representative |

## 1. Objective

- Restore a deleted OU tree from the AD Recycle Bin in the correct order and verify that linked attributes (group membership) return.
- Restore a deleted group and its memberships.
- Restore a deleted GPO from backup with its original GUID and re-create its links.
- Recover SYSVOL files deleted on all DCs by restoring them on one DC and letting DFSR replicate them.

### Success criteria (measurable)

| # | Criterion | Evidence |
|---|---|---|
| S1 | `OU=Finance` and `OU=Users` back with 20 users, same `objectSid` as before the ticket | Compare with `C:\Lab\before.csv` |
| S2 | `GG-Finance-Approvers` has 10 members; `fin.u01` shows it in `memberOf` | `Get-ADGroupMember` |
| S3 | GPO *Finance - Drive Maps* exists with its **original GUID** and is linked to `OU=Finance` | `Get-GPO`, `Get-GPInheritance` |
| S4 | `finance.cmd` exists in `\\DC02\NETLOGON` and runs at logon of `fin.u01` on CL01 | File check + `F:` mapped (or attempted) |

## 2. Scenario

A cleanup script written by a contractor ran against the wrong OU and several follow-up "fixes" made it worse. The
Finance department cannot log on with their usual drive mappings and approvals are blocked. Restore everything
without a DC restore from backup.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| DC01 | DC, PDC emulator, Windows Server Backup, E: (20 GB backup disk) | Windows Server 2025 evaluation | 1 |
| DC02 | DC | Windows Server 2025 evaluation (Server Core) | 1 |
| CL01 | Domain member | Windows 11 Enterprise evaluation | 1 |

**Requirements (lab.yaml `requirements`):**

- Windows Server 2025 evaluation (180-day, free) x2; AD Recycle Bin enabled (`Enable-ADOptionalFeature 'Recycle Bin Feature' ...`).
- Windows Server Backup (`Install-WindowsFeature Windows-Server-Backup`) on DC01; Windows 11 Enterprise evaluation (free) as CL01.
- Hypervisor: Hyper-V, VMware Workstation or VirtualBox.

## 4. Topology

```mermaid
flowchart LR
    DC1["DC01 10.0.100.10<br/>WSB → E:"] <-- "AD + DFSR SYSVOL" --> DC2["DC02 10.0.100.11"]
    CL["CL01 10.0.100.50"] --- DC1
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS |
|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.11, 127.0.0.1 |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.10, 127.0.0.1 |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.10, 10.0.100.11 |

## 6. VLAN Table

Not applicable — one untagged segment.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Invoke-LabRestoreTicket.ps1](scripts/Invoke-LabRestoreTicket.ps1) | DC01 | `-Seed` test data and backups; `-Ticket T1..T4` injections — **answer key**; `-WhatIf` |
| [../win-lab-05-05-04-sysvol-and-secure-channel-recovery/scripts/Invoke-LabSysvolResync.ps1](../win-lab-05-05-04-sysvol-and-secure-channel-recovery/scripts/Invoke-LabSysvolResync.ps1) | DC01 | Only if you decide an authoritative SYSVOL restore is needed (it is not, see answer key) |

## 8. Implementation Steps

### Task 1 — Seed and record

```powershell
.\Invoke-LabRestoreTicket.ps1 -Seed
New-Item C:\Lab -ItemType Directory -Force | Out-Null
Get-ADUser -SearchBase 'OU=Finance,DC=corp,DC=example,DC=com' -Filter * -Properties memberOf |
  Select-Object SamAccountName, SID, DistinguishedName, @{n='Groups';e={$_.memberOf -join ';'}} | Export-Csv C:\Lab\before.csv -NoTypeInformation
(Get-GPO 'Finance - Drive Maps').Id | Set-Content C:\Lab\gpo-guid.txt
```

### Task 2 — Injection (partner)

`.\Invoke-LabRestoreTicket.ps1 -Ticket T1,T2,T3,T4`.

### Task 3 — Tickets

1. *"The whole Finance OU is gone."*
2. *"Nobody can approve invoices — the approvers group is missing."*
3. *"Finance drive mappings policy disappeared from GPMC."*
4. *"Finance users get 'logon script not found'."*

Useful commands:

```powershell
Get-ADObject -Filter 'isDeleted -eq $true' -IncludeDeletedObjects -Properties lastKnownParent, msDS-LastKnownRDN, whenChanged |
  Sort-Object whenChanged | Format-Table msDS-LastKnownRDN, lastKnownParent, whenChanged
Get-ADObject -Filter 'msDS-LastKnownRDN -eq "Finance"' -IncludeDeletedObjects | Restore-ADObject
Get-ADObject -Filter 'lastKnownParent -eq "OU=Finance,DC=corp,DC=example,DC=com"' -IncludeDeletedObjects | Restore-ADObject
Get-GPOReport -All -ReportType Xml -Path C:\Lab\gpos.xml      # what still exists
Restore-GPO -Path E:\GPOBackup -Name 'Finance - Drive Maps'    # works for a deleted GPO from its backup
wbadmin get versions
wbadmin start recovery -version:<id> -itemType:File -items:C:\Windows\SYSVOL\domain\scripts -recoveryTarget:C:\Restore -quiet
```

Restore order for the OU tree: the parent OU first, then objects whose `lastKnownParent` is the restored OU, level by
level. Restoring children first fails because their parent does not exist yet.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| S1 | Compare `Get-ADUser ... SID` with `before.csv` | 20 matches |
| S2 | `Get-ADGroupMember GG-Finance-Approvers` | 10 members |
| S3 | `(Get-GPO 'Finance - Drive Maps').Id` vs `gpo-guid.txt`; `Get-GPInheritance 'OU=Finance,...'` | Same GUID; link present |
| S4 | `Test-Path \\DC02\NETLOGON\finance.cmd`; logon on CL01 as `fin.u01` | True; script runs |

## 10. Expected Output

```text
PS> Get-ADObject -Filter 'isDeleted -eq $true' -IncludeDeletedObjects -Properties lastKnownParent, msDS-LastKnownRDN | Select -First 4 msDS-LastKnownRDN, lastKnownParent
msDS-LastKnownRDN    lastKnownParent
-----------------    ---------------
Finance              DC=corp,DC=example,DC=com
Users                OU=Finance\0ADEL:6b1e...,CN=Deleted Objects,DC=corp,DC=example,DC=com
fin.u01              OU=Users\0ADEL:91c2...,CN=Deleted Objects,DC=corp,DC=example,DC=com
GG-Finance-Approvers CN=Users,DC=corp,DC=example,DC=com
```

(Children of a deleted container point to the container's **deleted** name; after the parent is restored the value
is the live DN again.)

## 11. Troubleshooting Scenarios

<details><summary>Answer key</summary>

| Ticket | What happened | Fix | Pitfall |
|---|---|---|---|
| T1 | OU tree deleted recursively | Restore `Finance`, then `Users`, then the 20 users (filter on `lastKnownParent`) | Restoring users first fails; restoring with `-TargetPath` elsewhere breaks GPO scope |
| T2 | Group deleted | `Restore-ADObject` on the group — with the Recycle Bin, its `member` links come back (and reappear in users' `memberOf`) | Re-creating the group by hand creates a new SID: ACLs that used the old SID stay broken |
| T3 | GPO deleted (AD container and SYSVOL folder) | `Restore-GPO -Path E:\GPOBackup -Name ...` recreates it with the backed-up GUID; re-link to `OU=Finance` | `Import-GPO` into a new GPO gives a new GUID — fine for settings, but WMI filters/links and references by GUID differ |
| T4 | Files deleted on DC01 replicated as deletions to DC02 | Restore from WSB to `C:\Restore`, copy into `C:\Windows\SYSVOL\domain\scripts` on DC01 — DFSR replicates them as new changes | An authoritative SYSVOL restore is **not** needed: DFSR is healthy, only content was deleted |

</details>

## 12. Final Solution

Finance OU tree, users (original SIDs), the approvers group with members, the GPO with its original GUID and link, and
the logon script are back on both DCs. No DC was restored from backup. S1–S4 met.

## 13. Lessons Learned

- Recycle Bin restores keep SIDs and linked attributes — always prefer it to re-creating objects.
- Restore trees top-down.
- GPO backups are the only way back for a deleted GPO's settings; links must be documented separately.
- SYSVOL content loss with healthy DFSR is a file restore on one DC, not an authoritative restore.

## 14. Cleanup and Reset

```powershell
Get-ADOrganizationalUnit -SearchBase 'OU=Finance,DC=corp,DC=example,DC=com' -Filter * | Set-ADObject -ProtectedFromAccidentalDeletion $false
Remove-ADOrganizationalUnit 'OU=Finance,DC=corp,DC=example,DC=com' -Recursive -Confirm:$false
Remove-ADGroup GG-Finance-Approvers -Confirm:$false; Remove-GPO 'Finance - Drive Maps'
Remove-Item C:\Windows\SYSVOL\domain\scripts\finance.cmd, C:\Restore, E:\GPOBackup -Recurse -Force -ErrorAction SilentlyContinue
```

Or revert all VMs to their pre-lab checkpoints.
