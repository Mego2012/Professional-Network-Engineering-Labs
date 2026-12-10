# Lab 05-05-02 — AD Snapshots and Attribute Restore, GPO Backup, DSRM Password Sync and BitLocker-Protected Backups

| Item | Value |
|---|---|
| Lab ID | `win-lab-05-05-02-ad-snapshots-gpo-and-bitlocker-recovery` |
| Track / Module | Windows Server — [05-05 Backup and Disaster Recovery](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 evaluation; extra 40 GB VHDX (E:) on DC02; not CML-Free compatible |
| Exam mapping | AZ-802 — 1.4.a Group Policy (backup/restore), 5.3.j BitLocker, 5.3.k manage and recover encrypted volumes, 7.3.b DSRM |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Take scheduled **AD snapshots**, mount one with `dsamain`, and restore **overwritten attributes and group memberships** that the Recycle Bin cannot bring back.
- **Back up and restore GPOs** with the GroupPolicy module and recover a GPO that was edited badly.
- Keep the **DSRM password** of every DC synchronised with a protected domain account.
- Protect the backup volume with **BitLocker**, escrow the recovery password to AD DS, and recover the volume when it is locked.

## 2. Scenario

The AD recovery runbook of Lab 05-05 covers deleted objects and whole DCs, but the last three tickets at
`corp.example.com` were different: a bulk-update script overwrote titles, managers and group memberships of the Finance
team; a junior admin "simplified" the password GPO; and an auditor flagged that the DC02 backup disk (holding system
state with all password hashes) is unencrypted and that nobody knows the DSRM password of DC02. Close all four gaps.

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | AD DS, DNS, all FSMO roles, snapshots | Windows Server 2025/2022 Datacenter | 2 / 4 GB | 1 |
| DC02 | AD DS, DNS, Windows Server Backup target E: (BitLocker) | Windows Server 2025/2022 Datacenter + 40 GB VHDX | 2 / 4 GB | 1 |
| SRV02 | Management host (RSAT, GPMC, BitLocker Recovery Password Viewer) | Windows Server 2025/2022 Standard | 2 / 4 GB | 1 |
| LAB-SW | Isolated virtual switch | Hyper-V private virtual switch | — | 1 |

Prerequisite: Lab 05-05 (DC02 with backup disk E:, users in `OU=Staff`). The BitLocker feature is included in Windows
Server; a vTPM is **not** needed for a data volume protected by a recovery password. Windows Server evaluation
(180 days). Not CML-Free compatible (no Windows images in CML).

## 4. Topology

```mermaid
flowchart LR
    DC01["DC01<br/>10.0.100.10/24<br/>AD snapshots, dsamain :51389"] -- "Ethernet / port1" --- SW(("LAB-SW<br/>VLAN 100<br/>10.0.100.0/24"))
    DC02["DC02<br/>10.0.100.11/24<br/>WSB target E: (BitLocker)"] -- "Ethernet / port2" --- SW
    SRV02["SRV02<br/>10.0.100.21/24<br/>RSAT, GPO backups"] -- "Ethernet / port3" --- SW
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 (reserved) | 10.0.100.11, 127.0.0.1 | DC, snapshot host |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.1 | 10.0.100.10, 127.0.0.1 | DC, backup target |
| SRV02 | Ethernet | 10.0.100.21/24 | 10.0.100.1 | 10.0.100.10, 10.0.100.11 | Management |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Members |
|---|---|---|---|---|
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 (reserved, no router) | DC01, DC02, SRV02 (untagged) |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/New-LabAdSnapshot.ps1](scripts/New-LabAdSnapshot.ps1) | DC01 | Create / list / mount (dsamain) / unmount AD snapshots |
| [scripts/Restore-LabAttributeFromSnapshot.ps1](scripts/Restore-LabAttributeFromSnapshot.ps1) | DC01 or SRV02 | Compare a user with the snapshot; `-Restore` writes back attributes and missing memberships |
| [scripts/Enable-LabBackupVolumeEncryption.ps1](scripts/Enable-LabBackupVolumeEncryption.ps1) | DC02 | BitLocker on E:, AD DS escrow, status, recovery from AD without showing the password |

## 8. Implementation Steps

**Task 1 — Snapshot schedule (DC01, elevated)**

```powershell
.\New-LabAdSnapshot.ps1 -Action Create -WhatIf
.\New-LabAdSnapshot.ps1 -Action Create
.\New-LabAdSnapshot.ps1 -Action List
$action = New-ScheduledTaskAction -Execute 'ntdsutil.exe' -Argument '"activate instance ntds" snapshot create quit quit'
Register-ScheduledTask -TaskName 'AD-Daily-Snapshot' -TaskPath '\Lab\' -Action $action `
    -Trigger (New-ScheduledTaskTrigger -Daily -At 02:00) -User 'SYSTEM' -RunLevel Highest
```

**Task 2 — Break and restore attributes (SRV02 + DC01)**

If they do not exist yet, create `OU=Finance,OU=Staff`, the global group `GG-Finance` and users `bob` and `carol`
(bob: title *Analyst*, department *Finance*, manager carol, member of GG-Finance) **before** the snapshot of Task 1.

```powershell
# the "bad bulk update" (SRV02)
Set-ADUser -Identity bob -Title 'TEMP' -Department 'TEMP' -Manager $null -Description 'updated by script'
Remove-ADGroupMember -Identity GG-Finance -Members bob -Confirm:$false
# DC01 - expose the snapshot taken before the change
.\New-LabAdSnapshot.ps1 -Action Mount -LdapPort 51389
Get-ADUser -Identity bob -Server DC01:51389 -Properties Title, Department, Manager
.\Restore-LabAttributeFromSnapshot.ps1 -Identity bob -SnapshotServer DC01:51389
.\Restore-LabAttributeFromSnapshot.ps1 -Identity bob -SnapshotServer DC01:51389 -Restore -WhatIf
.\Restore-LabAttributeFromSnapshot.ps1 -Identity bob -SnapshotServer DC01:51389 -Restore
.\New-LabAdSnapshot.ps1 -Action Unmount -SnapshotGuid <guid from -Action List>
```

The snapshot is read-only; the restore is an ordinary *modify* that replicates to DC02 with new version numbers. If
`ntdsutil` refuses the set GUID when mounting, use the index or the volume snapshot GUID shown by `-Action List`.

**Task 3 — GPO backup and restore (SRV02, GPMC module)**

```powershell
Backup-GPO -All -Path \\DC02\GPOBackup$ -Comment ('Weekly {0:yyyy-MM-dd}' -f (Get-Date))
Get-GPOReport -Name 'Default Domain Policy' -ReportType Html -Path C:\Temp\DDP-before.html
# junior admin edits the Default Domain Policy password settings in GPMC (e.g. minimum length 4)
Restore-GPO -Name 'Default Domain Policy' -Path \\DC02\GPOBackup$ -WhatIf
Restore-GPO -Name 'Default Domain Policy' -Path \\DC02\GPOBackup$
```

Create the folder and hidden share first on DC02 (`New-Item E:\GPOBackup -ItemType Directory`; `New-SmbShare -Name 'GPOBackup$' -Path E:\GPOBackup -FullAccess 'CORP\Domain Admins'`).
`Restore-GPO` restores settings, security filtering and WMI filter link, **not** the GPO links (record them with
`Get-GPInheritance` or the HTML report). A deleted GPO is recreated with `Import-GPO -BackupId <id> -TargetName <name> -CreateIfNeeded -Path ...`.

**Task 4 — DSRM password sync (DC01)**

```powershell
New-ADUser -Name dsrm-sync -Path 'OU=Tier0,DC=corp,DC=example,DC=com' -Enabled $false `
    -AccountPassword (Read-Host -AsSecureString -Prompt 'DSRM password (stored in the password vault)')
ntdsutil "set dsrm password" "sync from domain account dsrm-sync" quit quit
Invoke-Command -ComputerName DC02 -ScriptBlock { ntdsutil "set dsrm password" "sync from domain account dsrm-sync" quit quit }
```

The account stays **disabled**; only its password hash is copied to each DC's local DSRM account. Run the sync after
every rotation (a scheduled task on each DC is common).

**Task 5 — BitLocker for the backup volume (GPO + DC02)**

1. In a GPO linked to *Domain Controllers* (`SEC-BitLocker-DataDrives`): *Computer Configuration > Administrative
   Templates > Windows Components > BitLocker Drive Encryption > Fixed Data Drives > Choose how BitLocker-protected fixed
   drives can be recovered* = **Enabled**, *Save BitLocker recovery information to AD DS* ✓, *Do not enable BitLocker until
   recovery information is stored to AD DS* ✓. `gpupdate /force` on DC02.
2. On DC02:

```powershell
Install-WindowsFeature BitLocker -IncludeAllSubFeature -IncludeManagementTools -Restart
.\Enable-LabBackupVolumeEncryption.ps1 -Mode Enable -WhatIf
.\Enable-LabBackupVolumeEncryption.ps1 -Mode Enable
.\Enable-LabBackupVolumeEncryption.ps1 -Mode Status
wbadmin start systemstatebackup -backupTarget:E: -quiet     # backups keep working on the encrypted volume
```

3. On SRV02 install `RSAT-Feature-Tools-BitLocker-BdeAducExt` and check the *BitLocker Recovery* tab on the DC02
   computer object in *Active Directory Users and Computers*.

**Task 6 — Recover the encrypted volume (DC02)**

```powershell
Lock-BitLocker -MountPoint E: -ForceDismount
Get-BitLockerVolume -MountPoint E: | Select-Object LockStatus
.\Enable-LabBackupVolumeEncryption.ps1 -Mode Recover
manage-bde -status E:
```

After using a recovery password, rotate it (`manage-bde -protectors -delete E: -type RecoveryPassword`, add a new one,
and escrow it again with `-Mode Enable`'s escrow step or `Backup-BitLockerKeyProtector`).

## 9. Verification

| Command | Run on | What it proves |
|---|---|---|
| `Get-ADUser bob -Properties Title,Department,Manager,MemberOf` | SRV02 | Values and GG-Finance membership restored |
| `repadmin /showobjmeta DC02 "CN=bob,OU=Finance,OU=Staff,DC=corp,DC=example,DC=com"` | DC01 | Restored attributes have new versions on both DCs |
| `Get-ScheduledTask -TaskPath \Lab\ -TaskName AD-Daily-Snapshot` | DC01 | Daily snapshots scheduled |
| `Get-GPOReport -Name 'Default Domain Policy' -ReportType Xml` | SRV02 | Minimum password length back to the approved value |
| `Get-ChildItem \\DC02\GPOBackup$` | SRV02 | One folder per GPO backup ID plus `manifest.xml` |
| `.\Enable-LabBackupVolumeEncryption.ps1 -Mode Status` | DC02 | `FullyEncrypted`, `Protection On`, a recovery object in AD |
| `wbadmin get versions -backupTarget:E:` | DC02 | System state backups readable after recovery |

## 10. Expected Output

Representative output (values will differ):

```text
PS C:\Labs> .\Restore-LabAttributeFromSnapshot.ps1 -Identity bob -SnapshotServer DC01:51389

Kind       Name        Live               Snapshot
----       ----        ----               --------
Attribute  description updated by script  Finance analyst
Attribute  title       TEMP               Analyst
Attribute  department  TEMP               Finance
Attribute  manager                        CN=carol,OU=Finance,OU=Staff,DC=corp,DC=example,DC=com
Membership GG-Finance  absent             member
```

```text
PS C:\Labs> .\Enable-LabBackupVolumeEncryption.ps1 -Mode Status

MountPoint           : E:
VolumeStatus         : FullyEncrypted
ProtectionStatus     : On
LockStatus           : Unlocked
EncryptionMethod     : XtsAes256
EncryptionPercentage : 100
Protectors           : RecoveryPassword

Name                                                        whenCreated
----                                                        -----------
2026-12-10T10:22:31-00:00{6F0A3C2E-...}                      12/10/2026 10:22:33
```

## 11. Troubleshooting Scenarios

**Fault A — Restore-GPO "worked" but clients still get the bad value**

- *Break it:* restore while DC02 is offline, or edit the GPO on DC02 while restoring on DC01.
- *Symptoms:* `gpresult` on SRV02 shows the old value; GPMC reports *AD / SYSVOL version mismatch* (*Status* tab).
- *Diagnose:* `Get-GPO -Name 'Default Domain Policy' -Server DC01` vs `-Server DC02` (`Computer` version numbers); `repadmin /replsummary`; DFSR event log.
- *Fix:* let AD and SYSVOL replication converge (`repadmin /syncall /AdeP`, `dfsrdiag pollad`), then `gpupdate /force`.

**Fault B — BitLocker refuses to start: recovery information not stored**

- *Break it:* enable the GPO option *Do not enable BitLocker until recovery information is stored* while DC02 cannot write to its computer object (remove the *SELF* write ACE, or run while DC01/DC02 directory service is unreachable).
- *Symptoms:* `Enable-BitLocker` fails with an AD-related error (for example *0x8031000E*-type "group policy requires backup to AD" messages); BitLocker-API event log entries.
- *Diagnose:* `Get-WinEvent -LogName 'Microsoft-Windows-BitLocker/BitLocker Management' -MaxEvents 10`; `gpresult /h`; `dsacls` on the computer object.
- *Fix:* restore the default permissions / connectivity, retry; escrow existing protectors with `Backup-BitLockerKeyProtector`.

**Fault C — Volume locked and no recovery object in AD**

- *Break it:* encrypt E: **before** the GPO applies (no escrow), then lock it.
- *Symptoms:* `-Mode Recover` → *No escrowed recovery password in AD DS matches a protector*.
- *Diagnose:* `-Mode Status` lists no AD object; `manage-bde -protectors -get E:` (when unlocked) shows the protector ID.
- *Root cause:* escrow never happened; only the printed/saved password can unlock the volume now — this is the data-loss scenario the GPO prevents.
- *Fix:* in the lab revert the checkpoint; in production use the saved recovery key file or a data recovery agent, then escrow every protector.

**Fault D — Snapshot query returns "server not operational"**

- *Symptoms:* `Get-ADUser -Server DC01:51389` fails.
- *Diagnose:* `Get-Process dsamain`; `Test-NetConnection DC01 -Port 51389`; firewall.
- *Fix:* start dsamain (script `-Action Mount`), allow the port locally only, or run the query on DC01 itself.

## 12. Final Solution

DC01 takes a daily AD snapshot; a mounted snapshot restored bob's overwritten attributes and GG-Finance membership. All
GPOs are backed up weekly to `\\DC02\GPOBackup$`, and the Default Domain Policy was restored from it. Both DCs' DSRM
passwords are synchronised from the disabled `dsrm-sync` account. The DC02 backup volume E: is XTS-AES 256 encrypted with
the recovery password escrowed to AD DS (enforced by `SEC-BitLocker-DataDrives`) and was successfully unlocked from AD.
Scripts: [New-LabAdSnapshot.ps1](scripts/New-LabAdSnapshot.ps1) ·
[Restore-LabAttributeFromSnapshot.ps1](scripts/Restore-LabAttributeFromSnapshot.ps1) ·
[Enable-LabBackupVolumeEncryption.ps1](scripts/Enable-LabBackupVolumeEncryption.ps1).

## 13. Lessons Learned

- Recycle Bin = deleted objects; snapshots = *changed* objects. You need both.
- GPO backups are cheap and fast to restore; links and delegation outside the GPO must be documented separately.
- A DSRM password nobody knows is no password at all — sync it from a vaulted, disabled account.
- Backups of a DC contain every password hash; encrypt the media and escrow keys **before** encrypting.
- Rotate a BitLocker recovery password after it has been used or displayed.

> **ملاحظة:** سلة المحذوفات تستعيد الكائنات المحذوفة فقط؛ أما القيم المعدّلة خطأً فتُستعاد من لقطة (Snapshot) لقاعدة AD.

## 14. Cleanup and Reset

Lab 05-05-03 reuses DC01, DC02 and SRV02 and expects a recent GPO backup and system state backup on DC02.

**Option A — revert checkpoints** (Hyper-V host): shut down all three VMs and restore `pre-05-05-02` together.

**Option B — remove what the lab created.**

```powershell
# DC01
.\New-LabAdSnapshot.ps1 -Action List          # unmount any mounted snapshot, then delete old ones:
ntdsutil snapshot "delete *" quit quit
Unregister-ScheduledTask -TaskName AD-Daily-Snapshot -TaskPath '\Lab\' -Confirm:$false
Remove-ADUser -Identity dsrm-sync -Confirm:$false     # only after storing the DSRM password in the vault
Remove-GPO -Name 'SEC-BitLocker-DataDrives'
# DC02 - decrypt the backup volume (keep it encrypted if you continue)
Disable-BitLocker -MountPoint E:
Remove-SmbShare -Name 'GPOBackup$' -Force
```

**Option C — tear down.** Delete the VMs (including the E: VHDX) or the GNS3 project.
