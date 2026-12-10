# Lab 04-01 — NTFS/Share Permissions, ABE, FSRM and Resilient Storage

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-01-ntfs-fsrm-abe` |
| Track / Module | Windows Server — [04-01 File Storage and Permissions](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) — share/NTFS model, ABE, FSRM quotas and screens, Storage Spaces, ReFS, dedup |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2022/2025 evaluation (180-day, free) x2; Windows 11 Enterprise evaluation (90-day, free); any hypervisor — 3 VMs + 1 switch, details in section 3 |
| Exam mapping | Modern: AZ-802 manage storage and file services — confirm on learn.microsoft.com; Legacy: MCSA 70-740 "Implement storage solutions" |
| Scope | Modern — Windows Server 2022/2025 |
| Validation status | Static review — scripts not executed |

## 1. Objective

- Pool three virtual data disks into a two-way mirrored, thin-provisioned Storage Space formatted with ReFS, and enable deduplication.
- Implement AGDLP groups and NTFS permissions for three department folders.
- Publish one share with Access-Based Enumeration, SMB encryption and no offline caching.
- Apply FSRM quota templates (hard per department, auto-apply for home folders) and an active file screen with an IT exception.
- Use the Effective Access tab and FSRM events to troubleshoot access and storage faults.

## 2. Scenario

Corp Example is consolidating departmental data onto SRV-FS01. Requirements:
each department sees only its own folder; IT may store installers but nobody else
may store executables or media; each department is limited to 500 MB in the lab
(500 GB in production); home folders get 200 MB each automatically; data must
survive a single disk failure and be encrypted on the wire.

## 3. Required Devices

| Device | Role | Image | Disks | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS | Windows Server 2022/2025 | OS | 1 |
| SRV-FS01 | File server, FSRM, dedup | Windows Server 2022/2025 | OS + 3 × 50 GB dynamic VHDX (data) | 1 |
| CL01 | Test client (log on as different users) | Windows 11 | OS | 1 |

Test users (create in `OU=Lab Users`): `fin.user1` (Finance), `hr.user1` (HR), `it.user1` (IT), `contractor1` (Finance + Contractors).

**Requirements (lab.yaml `requirements`):**

- Windows Server 2022 or 2025 evaluation (180-day, free from the Microsoft Evaluation Center) or licensed media, 2 VMs
- SRV-FS01 needs 3 extra 50 GB dynamic VHDX data disks (Storage Spaces)
- Windows 11 Enterprise evaluation (90-day, free) or Windows 11 Pro/Enterprise licence
- Hypervisor: Hyper-V, VMware Workstation, VirtualBox (free) or GNS3 with self-built Windows QEMU images

## 4. Topology

```mermaid
flowchart LR
    subgraph LAB["vSwitch LAB-PRIVATE — VLAN 100, 10.0.100.0/24"]
        DC01["DC01<br/>10.0.100.10"]
        FS["SRV-FS01<br/>10.0.100.40<br/>E: ReFS mirror (Pool1)<br/>\\\\SRV-FS01\\Departments (ABE, encrypted)<br/>\\\\SRV-FS01\\Home$"]
        CL01["CL01<br/>10.0.100.50"]
    end
    CL01 -- "SMB 3.1.1 TCP 445<br/>AES-128-GCM" --> FS
    FS -- "Kerberos, group lookup" --> DC01
    subgraph DISKS["SRV-FS01 data disks"]
        D1["Disk1 50 GB"]
        D2["Disk2 50 GB"]
        D3["Disk3 50 GB"]
    end
    DISKS --> FS
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| SRV-FS01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.1 | 10.0.100.10 |

## 6. VLAN Table

| Hyper-V vSwitch | VLAN | Subnet | VMs |
|---|---|---|---|
| LAB-PRIVATE (Private) | 100 (access) | 10.0.100.0/24 | DC01, SRV-FS01, CL01 |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/New-LabStorageVolume.ps1](scripts/New-LabStorageVolume.ps1) | SRV-FS01 | Storage pool, mirrored thin virtual disk, ReFS volume E:, deduplication |
| [scripts/New-LabDepartmentShare.ps1](scripts/New-LabDepartmentShare.ps1) | SRV-FS01 | AGDLP groups, folders and NTFS ACLs, SMB shares, SMB hardening, FSRM templates/quotas/screens |

Host-side disk creation:

```powershell
1..3 | ForEach-Object {
    New-VHD -Path "D:\VMs\SRV-FS01\Data$_.vhdx" -SizeBytes 50GB -Dynamic
    Add-VMHardDiskDrive -VMName SRV-FS01 -ControllerType SCSI -Path "D:\VMs\SRV-FS01\Data$_.vhdx"
}
```

## 8. Implementation Steps

**Task 1 — Storage.** `.\New-LabStorageVolume.ps1 -DriveLetter E -SizeGB 80 -WhatIf`, then without `-WhatIf`. The script refuses to continue if fewer than two poolable disks exist.

**Task 2 — Groups, folders, permissions, shares, FSRM.**

```powershell
.\New-LabDepartmentShare.ps1 -Root 'E:\Shares' -Department Finance,HR,IT -WhatIf
.\New-LabDepartmentShare.ps1 -Root 'E:\Shares' -Department Finance,HR,IT
```

Resulting permission model:

| Folder | NTFS (explicit, inheritance broken at `E:\Shares`) | Share |
|---|---|---|
| `E:\Shares` | Administrators FC, SYSTEM FC, Domain Users *List folder contents — this folder only* | `Departments`: Authenticated Users Full Control, ABE, EncryptData, CachingMode None |
| `E:\Shares\Finance` | + `DL-FS-Finance-Modify` Modify, `DL-FS-Finance-Read` Read & Execute | (via Departments) |
| `E:\Shares\HR`, `E:\Shares\IT` | same pattern | (via Departments) |
| `E:\Home` | Administrators FC, SYSTEM FC, CREATOR OWNER FC (subfolders), Domain Users *create folders — this folder only* | `Home$`: Authenticated Users Full Control, ABE |

Then add users to the role groups: `Add-ADGroupMember G-Finance -Members fin.user1,contractor1` and so on. `G-<Dept>` is nested in `DL-FS-<Dept>-Modify`.

**Task 3 — Test as each user** on CL01: map `\\SRV-FS01\Departments`; `fin.user1` sees only *Finance*; `it.user1` can copy `setup.exe` to *IT*; `fin.user1` cannot copy `song.mp3` to *Finance*.

**Task 4 — Quota test.** As `fin.user1`: `fsutil file createnew \\SRV-FS01\Departments\Finance\big1.bin 450000000` succeeds (event 12325 warning at 85 %), a second 100 MB file fails with "There is not enough space".

**Task 5 — Deduplication.** Copy the same ISO-free test data (for example `C:\Windows\Help` twice) to `E:\Shares\IT`, then `Start-DedupJob -Volume E: -Type Optimization -Wait` and `Get-DedupStatus`.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Pool health | `Get-VirtualDisk Data \| fl ResiliencySettingName,NumberOfDataCopies,ProvisioningType,HealthStatus` | Mirror, 2, Thin, Healthy |
| File system | `Get-Volume E` | ReFS |
| Share properties | `Get-SmbShare Departments \| fl FolderEnumerationMode,EncryptData,CachingMode` | AccessBased, True, None |
| Client encryption | `Get-SmbConnection \| fl ServerName,ShareName,Dialect,Encrypted` on CL01 | 3.1.1, True |
| NTFS | `icacls E:\Shares\Finance` | DL groups with `(OI)(CI)(M)` / `(OI)(CI)(RX)` |
| Effective access | Advanced Security → Effective Access → `contractor1` | Modify (before Fault A) |
| Quotas | `Get-FsrmQuota \| ft Path,Size,Usage,SoftLimit` | 500 MB hard on departments, 200 MB per home folder |
| Screen | `Get-FsrmFileScreen \| ft Path,Active,IncludeGroup` | Active on E:\Shares; exception on IT |
| Dedup | `Get-DedupStatus` | SavedSpace > 0 |

## 10. Expected Output

Representative output.

```text
PS C:\> Get-FsrmQuota | Format-Table Path, Size, Usage, SoftLimit, Template -AutoSize

Path               Size      Usage     SoftLimit Template
----               ----      -----     --------- --------
E:\Shares\Finance  524288000 471859200 False     Dept 500 MB Hard
E:\Shares\HR       524288000 0         False     Dept 500 MB Hard
E:\Shares\IT       524288000 18874368  False     Dept 500 MB Hard
E:\Home\fin.user1  209715200 0         False     Home 200 MB Hard
```

```text
C:\> icacls E:\Shares\Finance
E:\Shares\Finance BUILTIN\Administrators:(OI)(CI)(F)
                  NT AUTHORITY\SYSTEM:(OI)(CI)(F)
                  CORP\DL-FS-Finance-Modify:(OI)(CI)(M)
                  CORP\DL-FS-Finance-Read:(OI)(CI)(RX)
Successfully processed 1 files; Failed processing 0 files
```

```text
PS C:\> Get-DedupStatus | Format-List Volume, FreeSpace, SavedSpace, OptimizedFilesCount
Volume              : E:
FreeSpace           : 79.21 GB
SavedSpace          : 412.6 MB
OptimizedFilesCount : 3184
```

## 11. Troubleshooting Scenarios

**Fault A — NTFS Deny overriding share Allow**

- *Break it:* an administrator "temporarily" blocks contractors: `icacls E:\Shares\Finance /deny 'CORP\G-Contractors:(OI)(CI)(W)'` — while share permissions remain Authenticated Users Full Control.
- *Symptoms:* `contractor1` (member of G-Finance and G-Contractors) can open Finance files but every save fails with "Access is denied"; `fin.user1` is unaffected. The helpdesk notes "share says Full Control".
- *Diagnose:* Effective Access for `contractor1` → Write/Modify denied; `icacls` shows `CORP\G-Contractors:(OI)(CI)(DENY)(W)`; `Get-SmbShareAccess Departments` shows Full Control (irrelevant: the most restrictive layer wins and explicit Deny beats Allow within NTFS).
- *Root cause:* explicit NTFS Deny on a group the user belongs to overrides the Allow inherited through `DL-FS-Finance-Modify`.
- *Fix:* `icacls E:\Shares\Finance /remove:d 'CORP\G-Contractors'`; if contractors really must be read-only, remove them from G-Finance and add them to `DL-FS-Finance-Read` instead of using Deny.

**Fault B — Share permission more restrictive than NTFS**

- *Break it:* `Revoke-SmbShareAccess -Name Departments -AccountName 'NT AUTHORITY\Authenticated Users' -Force; Grant-SmbShareAccess -Name Departments -AccountName 'NT AUTHORITY\Authenticated Users' -AccessRight Read -Force`.
- *Symptoms:* all users read-only over the network, yet an administrator testing via RDP on SRV-FS01 can write to `E:\Shares\Finance` as `fin.user1` (runas) — "it works locally".
- *Diagnose:* `Get-SmbShareAccess Departments`; Effective Access (it includes the share).
- *Fix:* restore Full Control on the share.

**Fault C — ABE disabled**

- *Break it:* `Set-SmbShare -Name Departments -FolderEnumerationMode Unrestricted -Force`.
- *Symptoms:* every user sees Finance, HR and IT; opening a foreign folder gives "access denied" — a privacy complaint, not a permission breach.
- *Fix:* `Set-SmbShare -Name Departments -FolderEnumerationMode AccessBased -Force`.

**Fault D — Hard quota reached**

- *Symptoms:* Finance users get "There is not enough space on the disk" although `E:` has 70 GB free.
- *Diagnose:* `Get-FsrmQuota -Path E:\Shares\Finance` (Usage = Size); Application log event 12325 (threshold) and 12317-class quota-exceeded events (source SRMSVC).
- *Fix:* clean up (storage report *Large Files*) or apply a larger template: `Set-FsrmQuota -Path E:\Shares\Finance -Template 'Dept 1 GB Hard'`.

## 12. Final Solution

- Storage: `Pool1` (3 disks) → `Data` two-way mirror thin 80 GB → `E:` ReFS, dedup usage type Default ([New-LabStorageVolume.ps1](scripts/New-LabStorageVolume.ps1)).
- Permissions and shares: AGDLP groups `G-<Dept>` → `DL-FS-<Dept>-Modify/Read`; `Departments` share with ABE + encryption + no caching; `Home$` with ABE; SMB1 removed and signing required ([New-LabDepartmentShare.ps1](scripts/New-LabDepartmentShare.ps1)).
- FSRM: templates `Dept 500 MB Hard`, `Home 200 MB Hard` (auto-apply on `E:\Home`), file group `Lab Blocked Media`, active screen on `E:\Shares` with an *Executable Files* exception on `E:\Shares\IT`.

## 13. Lessons Learned

- Keep share permissions simple and put the real model in NTFS; troubleshoot with Effective Access, which considers both layers.
- Avoid Deny ACEs as a design tool; prefer removing the user from the Allow group. Deny is for narrow exceptions and is the first thing to check when "permissions look right".
- Group changes need a new logon token; test with a fresh session.
- FSRM quotas are folder-based and use the space on disk — the error message a user sees is a disk-full error, so teach the helpdesk the event IDs.
- Mirrored Storage Spaces + ReFS give self-healing for corrupted blocks; dedup gains depend on data type and file age.

> **ملاحظة:** الصلاحية الفعلية عبر الشبكة هي الأكثر تقييداً بين Share وNTFS، وداخل NTFS يتغلب Deny الصريح على أي Allow.

## 14. Cleanup and Reset

1. **Undo deliberate faults** from section 11 (`icacls ... /remove:d`, restore share Full Control, ABE back to AccessBased, quota template).
2. **Checkpoints (fastest).** `Restore-VMCheckpoint -VMName <vm> -Name 'pre-lab-04-01' -Confirm:$false` for SRV-FS01 and CL01.
3. **Without checkpoints (SRV-FS01).** `Remove-SmbShare -Name Departments -Force`, `Remove-SmbShare -Name 'Home$' -Force`;
   `Get-FsrmFileScreen | Remove-FsrmFileScreen -Confirm:$false`, `Get-FsrmQuota | Remove-FsrmQuota -Confirm:$false`, `Get-FsrmAutoQuota | Remove-FsrmAutoQuota -Confirm:$false`;
   `Disable-DedupVolume -Volume E:`; then `Remove-VirtualDisk -FriendlyName Data -Confirm:$false` and `Remove-StoragePool -FriendlyName Pool1 -Confirm:$false` (destroys the lab data).
4. **AD (DC01).** Remove the lab users from `OU=Lab Users` and the `G-<Dept>` / `DL-FS-<Dept>-*` groups if no later lab uses them.
5. **Host.** Detach and delete `Data1..3.vhdx` (`Remove-VMHardDiskDrive`, then delete the files).
