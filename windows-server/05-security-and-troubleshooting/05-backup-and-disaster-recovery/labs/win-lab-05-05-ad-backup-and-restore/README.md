# Lab 05-05 — AD System State Backup, Recycle Bin, Authoritative Restore in DSRM and DR Runbook

| Item | Value |
|---|---|
| Lab ID | `win-lab-05-05-ad-backup-and-restore` |
| Track / Module | Windows Server — [05-05 Backup and Disaster Recovery](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 evaluation (180 days), extra 40 GB VHDX for the backup target; not CML-Free compatible |
| Exam mapping | AZ-802 — back up and recover Windows Server and AD DS (modern); 70-742 / 70-740 (legacy MCSA) |
| Validation status | Static review — scripts and steps not executed in a live lab |

## 1. Objective

- Configure scheduled system state + BMR backups on a DC and take an on-demand system state backup.
- Enable the AD Recycle Bin and restore a deleted OU with all users and group memberships.
- Perform a non-authoritative system state restore followed by an **authoritative restore** of an OU in DSRM.
- Demonstrate why a plain non-authoritative restore does not bring deleted objects back.
- Record timings and write a short DR runbook for "AD object deletion" and "DC loss".

## 2. Scenario

An administrator at `corp.example.com` ran a cleanup script that deleted the `Marketing` and
`Sales` OUs. The organisation has never tested AD restores and has no Recycle Bin. Management asks
you to (1) put a backup and Recycle Bin baseline in place, (2) prove you can recover from both
kinds of deletion, and (3) document the procedure with a measured RTO.

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | AD DS, DNS, all FSMO roles | Windows Server 2022/2025 Datacenter | 2 / 4 GB | 1 |
| DC02 | AD DS, DNS, **second data disk** (Disk 2, 40 GB) for backups | Windows Server 2022/2025 Datacenter | 2 / 4 GB | 1 |
| SRV02 | Management host with RSAT, runs restore scripts | Windows Server 2022/2025 Standard | 2 / 2 GB | 1 |
| LAB-NET | Isolated virtual switch | Hyper-V private switch | — | 1 |

Prerequisites: forest functional level 2016; OUs `Sales` and `Marketing` under `OU=Staff`, each with
three test users that are members of `GG-Sales` / `GG-Marketing`; the DSRM password of DC02 known
(reset it in Task 1 if not). Do **not** use VM checkpoints to "undo" steps on DCs.

## 4. Topology

```mermaid
flowchart LR
    DC01["DC01<br/>10.0.100.10/24<br/>FSMO, replication partner"] -- "AD replication<br/>RPC 135 + dynamic" --- DC02["DC02<br/>10.0.100.11/24<br/>WSB → Disk 2 (E:)<br/>DSRM restore"]
    SRV02["SRV02<br/>10.0.100.21/24<br/>RSAT, Restore-ADObject"] -- "LDAP / ADWS 9389" --> DC01
    subgraph LAB-NET["LAB-NET — VLAN 100 — 10.0.100.0/24"]
        DC01
        DC02
        SRV02
    end
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS | Description |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.11, 127.0.0.1 | PDC emulator, RID, infrastructure, schema, naming master |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.10, 127.0.0.1 | Backup and restore target |
| SRV02 | Ethernet | 10.0.100.21/24 | 10.0.100.10, 10.0.100.11 | Management host |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Members |
|---|---|---|---|---|
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 (reserved) | DC01, DC02, SRV02 |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Start-LabSystemStateBackup.ps1](scripts/Start-LabSystemStateBackup.ps1) | DC02 | Install WSB, on-demand system state backup, daily policy |
| [scripts/Enable-LabAdRecycleBin.ps1](scripts/Enable-LabAdRecycleBin.ps1) | DC01 | FFL check, lifetimes, enable Recycle Bin |
| [scripts/Restore-LabDeletedObject.ps1](scripts/Restore-LabDeletedObject.ps1) | SRV02 | Restore a deleted OU tree or objects by name |

Monitoring of backup age: [Test-AcademyBackupStatus.ps1](../../../../scripts/Test-AcademyBackupStatus.ps1).

## 8. Implementation Steps

**Task 1 — DSRM password and backup baseline (DC02)**

```text
ntdsutil "set dsrm password" "reset password on server null" quit quit
```

```powershell
Initialize-Disk -Number 2 -PartitionStyle GPT
New-Partition -DiskNumber 2 -UseMaximumSize -DriveLetter E | Format-Volume -FileSystem NTFS -NewFileSystemLabel Backup
.\Start-LabSystemStateBackup.ps1 -BackupTarget E: -WhatIf
.\Start-LabSystemStateBackup.ps1 -BackupTarget E: -Verbose
wbadmin get versions -backupTarget:E:
repadmin /showbackup DC02
```

Note the version identifier (for example `12/01/2026-09:15`) and the backup duration. (The `-Schedule`
switch needs a dedicated, unformatted disk; use a third disk if you want to test it.)

**Task 2 — Authoritative restore without Recycle Bin (Marketing OU)**

1. On SRV02 delete the OU (remove protection first):

   ```powershell
   Set-ADOrganizationalUnit -Identity 'OU=Marketing,OU=Staff,DC=corp,DC=example,DC=com' -ProtectedFromAccidentalDeletion $false
   Remove-ADOrganizationalUnit -Identity 'OU=Marketing,OU=Staff,DC=corp,DC=example,DC=com' -Recursive -Confirm:$false
   repadmin /syncall DC01 /AdeP
   ```

2. On DC02 boot into DSRM: `bcdedit /set safeboot dsrepair`, `Restart-Computer`; log on as `.\Administrator` with the DSRM password.
3. Non-authoritative restore of system state:

   ```text
   wbadmin get versions -backupTarget:E:
   wbadmin start systemstaterecovery -version:12/01/2026-09:15 -backupTarget:E: -quiet
   ```

4. **Before rebooting**, mark the OU authoritative:

   ```text
   ntdsutil "activate instance ntds" "authoritative restore" "restore subtree OU=Marketing,OU=Staff,DC=corp,DC=example,DC=com" quit quit
   ```

   ntdsutil reports the number of records updated and writes `ar_*_objects.txt` and `ar_*_links_*.ldf` to the current directory.
5. `bcdedit /deletevalue safeboot`, reboot DC02 normally, wait for replication (`repadmin /syncall DC02 /AdeP`).
6. If any group memberships are missing: `ldifde -i -k -f ar_<timestamp>_links_corp.example.com.ldf`.

**Task 3 — Enable the Recycle Bin (DC01)**

```powershell
.\Enable-LabAdRecycleBin.ps1 -ForestName corp.example.com -WhatIf
.\Enable-LabAdRecycleBin.ps1 -ForestName corp.example.com
```

**Task 4 — Recycle Bin restore (Sales OU, SRV02)**

```powershell
Set-ADOrganizationalUnit -Identity 'OU=Sales,OU=Staff,DC=corp,DC=example,DC=com' -ProtectedFromAccidentalDeletion $false
Remove-ADOrganizationalUnit -Identity 'OU=Sales,OU=Staff,DC=corp,DC=example,DC=com' -Recursive -Confirm:$false
$t = Measure-Command { .\Restore-LabDeletedObject.ps1 -OrganizationalUnitName Sales }
"Restore took {0:N0} seconds" -f $t.TotalSeconds
Get-ADGroupMember GG-Sales
Set-ADOrganizationalUnit -Identity 'OU=Sales,OU=Staff,DC=corp,DC=example,DC=com' -ProtectedFromAccidentalDeletion $true
```

**Task 5 — DR runbook** — create `DR-Runbook-AD.md` in your documentation share with this structure
and the timings you measured:

| Section | Content |
|---|---|
| Scope | AD object deletion; single DC loss; forest loss (reference to Microsoft forest recovery guide) |
| Roles | Incident lead, AD engineer, communications |
| Pre-requisites | Location of backups (E: on DC02, Azure Backup vault), DSRM password source (Windows LAPS), break-glass accounts |
| Decision tree | Recycle Bin available and within lifetime → `Restore-ADObject`; otherwise authoritative restore; DC lost → rebuild + metadata cleanup |
| Procedures | Commands from Tasks 2 and 4 |
| Validation | `dcdiag /q`, `repadmin /replsummary`, user logon test, group membership check |
| Measured RTO | e.g. Recycle Bin: < 5 min; authoritative restore: about 45 min |

## 9. Verification

| Command | Run on | What it proves |
|---|---|---|
| `Get-WBSummary` | DC02 | Last successful backup time, number of versions |
| `repadmin /showbackup` | DC02 | AD knows the NC was backed up (affects tombstone warnings) |
| `repadmin /showobjmeta DC01 "OU=Marketing,OU=Staff,DC=corp,DC=example,DC=com"` | SRV02 | Attribute versions ~100000 higher, originating DC = DC02 |
| `Get-ADUser -SearchBase 'OU=Marketing,OU=Staff,DC=corp,DC=example,DC=com' -Filter *` | SRV02 | Users back on DC01 (replicated outward) |
| `Get-ADOptionalFeature 'Recycle Bin Feature' \| Select-Object EnabledScopes` | DC01 | Recycle Bin on |
| `Get-ADGroupMember GG-Sales` | SRV02 | Memberships preserved by Recycle Bin restore |
| `dcdiag /q` and `repadmin /replsummary` | DC01 | No errors after restores |

## 10. Expected Output

Representative output:

```text
PS C:\Labs> .\Start-LabSystemStateBackup.ps1 -BackupTarget E:
...
The backup operation successfully completed.
Summary of the backup operation:
------------------
The backup of the system state successfully completed [12/1/2026 9:31 AM].

LastSuccessfulBackupTime LastBackupResultHR NextBackupTime NumberOfVersions
------------------------ ------------------ -------------- ----------------
12/1/2026 9:31:12 AM                      0 1/1/0001 12:00:00 AM               1
```

```text
ntdsutil: authoritative restore
authoritative restore: restore subtree OU=Marketing,OU=Staff,DC=corp,DC=example,DC=com

Opening DIT database... Done.
The current time is 12-01-26 10:05.04.
Most recent database update occurred at 12-01-26 09:30.58.
Increasing attribute version numbers by 100000.

Counting records that need updating...
Records found: 0000000004
Done.

Found 4 records to update.
Updating records...
Records remaining: 0000000000
Done.

Successfully updated 4 records.

The following text file with a list of authoritatively restored objects has been created in the current working directory:
        ar_20261201-100504_objects.txt

One or more specified objects have back-links in this domain. The following LDIF files with link restore operations have been created in the current working directory:
        ar_20261201-100504_links_corp.example.com.ldf

Authoritative Restore completed successfully.
```

```text
PS C:\Labs> .\Restore-LabDeletedObject.ps1 -OrganizationalUnitName Sales

Name      Class              Parent
----      -----              ------
Sales     organizationalUnit OU=Staff,DC=corp,DC=example,DC=com
Ana Ruiz  user               OU=Sales,OU=Staff,DC=corp,DC=example,DC=com
Ben Okafor user              OU=Sales,OU=Staff,DC=corp,DC=example,DC=com
Chen Li   user               OU=Sales,OU=Staff,DC=corp,DC=example,DC=com
```

## 11. Troubleshooting Scenarios

**Fault A — Restored OU disappears again (non-authoritative only)**

- *Break it:* repeat Task 2 but skip step 4 (no `ntdsutil authoritative restore`).
- *Symptoms:* after the normal reboot the Marketing OU is visible on DC02 for a moment, then vanishes;
  it never appears on DC01.
- *Diagnose:* `repadmin /showobjmeta DC01 <deleted object DN or GUID>`; Directory Service log on DC02 shows inbound replication of the deletion.
- *Root cause:* DC01 holds the deletion with a higher version, which wins conflict resolution and replicates to DC02.
- *Fix:* repeat the restore and mark the subtree authoritative before rebooting (or use the Recycle Bin).

**Fault B — Restore-ADObject fails: parent is deleted**

- *Break it:* run `Restore-ADObject` for a single Sales user while the Sales OU is still deleted:
  `Get-ADObject -Filter 'msDS-LastKnownRDN -eq "Ana Ruiz"' -IncludeDeletedObjects | Restore-ADObject`.
- *Symptoms:* error *The operation could not be performed because the object's parent is either uninstantiated or deleted*.
- *Diagnose:* `Get-ADObject -Filter 'msDS-LastKnownRDN -eq "Ana Ruiz"' -IncludeDeletedObjects -Properties lastKnownParent` — parent DN contains `\0ADEL:`.
- *Fix:* restore the OU first (`Restore-LabDeletedObject.ps1 -OrganizationalUnitName Sales`) or restore the user with `-TargetPath` to a live OU.

**Fault C — DC keeps booting into DSRM**

- *Break it:* after Task 2 forget `bcdedit /deletevalue safeboot`.
- *Symptoms:* DC02 restarts into DSRM again; domain logons fail on it; `Get-Service NTDS` shows stopped.
- *Diagnose:* `bcdedit /enum {current}` shows `safeboot DsRepair`.
- *Fix:* `bcdedit /deletevalue safeboot` and restart.

**Fault D — Backup fails**

- *Break it:* fill E: with a large file (`fsutil file createnew E:\filler.bin 38000000000`).
- *Symptoms:* `wbadmin` reports insufficient space; `Microsoft-Windows-Backup` event 5 (backup failed).
- *Diagnose:* `Get-WBJob -Previous 1 | Select-Object HResult, ErrorDescription`; `Test-AcademyBackupStatus.ps1` reports *Critical*.
- *Fix:* remove the filler, size the backup volume for at least two system state versions, rerun.

## 12. Final Solution

DC02 holds system state backups on a dedicated volume (scheduled daily with BMR where a dedicated
disk is available) and its DSRM password is known; the AD Recycle Bin is enabled forest-wide.
Deleted OUs are recovered with [Restore-LabDeletedObject.ps1](scripts/Restore-LabDeletedObject.ps1)
in minutes; authoritative restore with `ntdsutil` remains the fallback when objects fall outside the
deleted object lifetime or the Recycle Bin is unavailable. The DR runbook records the decision tree
and measured RTOs. Scripts: [Start-LabSystemStateBackup.ps1](scripts/Start-LabSystemStateBackup.ps1) ·
[Enable-LabAdRecycleBin.ps1](scripts/Enable-LabAdRecycleBin.ps1).

## 13. Lessons Learned

- A restore you have not tested is a hope, not a backup: measure the real RTO.
- Non-authoritative restore + replication brings deletions back; mark restored objects authoritative.
- The Recycle Bin turns a 45-minute DSRM procedure into a one-line command — enable it everywhere.
- Keep `ProtectedFromAccidentalDeletion` on OUs; it would have prevented this scenario.
- Know (and rotate) DSRM passwords; Windows LAPS can back them up to AD.

> **ملاحظة:** الاستعادة غير الرسمية وحدها لا تعيد الكائنات المحذوفة لأن الحذف يتكرر من الـ DCs الأخرى؛ يجب استخدام `ntdsutil authoritative restore` قبل إعادة التشغيل، أو استخدام Recycle Bin.

## 14. Cleanup and Reset

Labs 05-05-02 and 05-05-03 reuse DC01, DC02 and SRV02. Checkpoint them as `05-05-done` if you continue.

**Option A — revert checkpoints** (Hyper-V host). Revert **all** domain controllers to checkpoints taken at the same
time, with every DC shut down first. Reverting a single DC of a running forest is a USN-rollback scenario; Windows
Server 2012 and later detect it through the VM-Generation ID, but the safe lab habit is to revert the whole set.

```powershell
Stop-VM -Name DC01, DC02, SRV02 -Force
foreach ($vm in 'DC01', 'DC02', 'SRV02') { Restore-VMSnapshot -VMName $vm -Name 'pre-05-05' -Confirm:$false }
Start-VM -Name DC01, DC02, SRV02
```

**Option B — remove what the lab created.**

```powershell
# DC02
Remove-WBPolicy -All -Force                     # delete the scheduled backup policy
wbadmin delete systemstatebackup -backupTarget:E: -deleteOldest -quiet   # repeat until none remain
bcdedit /deletevalue {default} safeboot         # only if DC02 is still set to boot into DSRM
# SRV02 / DC01 (Domain Admin) - remove the restored test OUs when you are done
Get-ADOrganizationalUnit -SearchBase 'OU=Staff,DC=corp,DC=example,DC=com' -Filter "Name -eq 'Sales' -or Name -eq 'Marketing'" |
    Set-ADOrganizationalUnit -ProtectedFromAccidentalDeletion $false -PassThru |
    Remove-ADOrganizationalUnit -Recursive -WhatIf
```

The AD Recycle Bin cannot be disabled once enabled; that is expected and desired.

**Option C — tear down.** Delete the VMs (including the E: backup disk) or the GNS3 project.
