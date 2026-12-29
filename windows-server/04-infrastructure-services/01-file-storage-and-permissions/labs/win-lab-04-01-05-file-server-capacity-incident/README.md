# Lab 04-01-05 — File Server Capacity Incident: Failed Pool Disk, Dedup Chunk Store, FSRM Hard Quota, Wrong File System, Lost Mount Point and a Blocked Extension

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-01-05-file-server-capacity-incident` |
| Track / Module | Windows Server — [04-01 File Storage and Permissions](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — six injected faults, answer key, measurable criteria |
| Difficulty | Expert |
| Estimated time | 200 minutes |
| Platforms | Hyper-V, VMware Workstation or VirtualBox (2 VMs) |
| Requirements | Windows Server 2025 evaluation x2; six VHDX — section 3 |
| Exam mapping | AZ-802 5.2.b, 5.3.a, 5.3.b, 5.3.e, 5.3.h (confirm on learn.microsoft.com) |
| Scope | Modern — Windows Server 2025 |
| Validation status | Static review — not executed on a hypervisor; outputs are representative |

## 1. Objective

- Work a capacity incident across layers: physical disks → pool/space → partition/volume → file system → dedup → FSRM → application path.
- Repair a degraded mirror space and prove resiliency is back.
- Reclaim space held by the dedup chunk store after deletions.
- Decide FSRM quota changes with evidence instead of raising limits blindly.
- Choose and migrate to the right file system and allocation unit for a VM library.
- Restore a lost mount point, and extend a volume that is blocked by a following partition.

### Success criteria (measurable)

| # | Criterion | Evidence |
|---|---|---|
| S1 | `Data` space Healthy, 3 disks, no `Retired` or lost disks | `Get-VirtualDisk Data`, `Get-StoragePool DataPool \| Get-PhysicalDisk` |
| S2 | D: free space back within 5 % of the pre-fault baseline after GC | `Get-Volume D` before/after |
| S3 | Nightly export (2.5 GB) completes; quota decision documented (size, soft/hard, threshold notification) | `Get-FsrmQuota D:\Exports`, export log |
| S4 | V: is ReFS with 64 KB clusters and holds the VM library again | `Get-Volume V \| Select FileSystemType, AllocationUnitSize` |
| S5 | `D:\Mounts\Logs` is a mount point again; C: free space back to baseline; no `C:\Mounts` | `Get-Partition \| Select AccessPaths`, `Get-Volume C` |
| S6 | V: extended to the full 20 GB disk minus nothing else (Tools data moved) | `Get-Partition -DriveLetter V` |

## 2. Scenario

Friday 18:00 — monitoring fires three alerts on SRV-FS03: "C: below 5 %", "Storage pool degraded", "D: below 10 %".
The nightly export already failed once, and the virtualization team complains that checkpoint merges on the VM
library "take forever since the rebuild". The change log says only "disk housekeeping".

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| SRV-FS03 | File server | Windows Server 2025 evaluation + VHDX: 3 x 10 GB (pool) + 1 x 10 GB spare + 20 GB (V:) + 8 GB (logs) | 2 / 4 GB | 1 |

**Requirements (lab.yaml `requirements`):**

- Windows Server 2025 evaluation (180-day, free) x2.
- The six VHDX listed above on the SCSI controller.
- Hypervisor: Hyper-V, VMware Workstation or VirtualBox.

## 4. Topology

```mermaid
flowchart TB
    DC["DC01 10.0.100.10"] --- SW["LAB-SW 10.0.100.0/24"] --- FS["SRV-FS03 10.0.100.42"]
    FS --> POOL["DataPool (3 x 10 GB) → Data mirror → D: NTFS<br/>dedup · FSRM quota D:\\Exports"]
    FS --> LIB["Disk 20 GB → V: VM library (ReFS 64 KB expected)"]
    FS --> LOG["Disk 8 GB → mounted at D:\\Mounts\\Logs"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS |
|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 127.0.0.1 |
| SRV-FS03 | Ethernet | 10.0.100.42/24 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — one untagged segment.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Invoke-LabCapacityFault.ps1](scripts/Invoke-LabCapacityFault.ps1) | SRV-FS03 | `-Baseline` builds the healthy state; `-Fault F2..F6` injects (F1 is a host step) — **answer key**; `-WhatIf` |

## 8. Implementation Steps

### Task 1 — Baseline and evidence

```powershell
.\Invoke-LabCapacityFault.ps1 -Baseline
# copy a few GB of test data to D:\Shares and a VHDX into V:\VMs, then record:
Get-Volume | Select-Object DriveLetter, FileSystemType, AllocationUnitSize, Size, SizeRemaining
Get-Partition | Select-Object DiskNumber, PartitionNumber, DriveLetter, AccessPaths, Size
Get-VirtualDisk; Get-DedupStatus; Get-FsrmQuota
```

Checkpoint SRV-FS03 as `baseline`.

### Task 2 — Injection (partner)

Host: remove one DataPool disk from the VM (F1). On SRV-FS03: `.\Invoke-LabCapacityFault.ps1 -Fault F2,F3,F4,F5,F6`.
The partner also copies the library VHDX back onto the new V: so it "works".

### Task 3 — Hunt

Recommended order: protect redundancy first (F1), then stop the bleeding on C: (F5), then reclaim (F2), then the
business fixes (F3, F4, F6). Evidence sources:

| Area | Commands |
|---|---|
| Pool/space | `Get-PhysicalDisk \| Select FriendlyName, OperationalStatus, HealthStatus, Usage`; `Get-VirtualDisk Data`; `Get-StorageJob` |
| Volumes/partitions | `Get-Volume`; `Get-Partition`; `Get-PartitionSupportedSize -DriveLetter V`; `Get-Disk \| Select Number, Size, AllocatedSize` |
| C: growth | `Get-ChildItem C:\ -Directory \| ForEach-Object { [pscustomobject]@{Path=$_.FullName; GB=[math]::Round((Get-ChildItem $_.FullName -Recurse -File -ErrorAction SilentlyContinue \| Measure-Object Length -Sum).Sum/1GB,2)} } \| Sort GB -Desc`; `Get-ScheduledTask LogWriter \| Select -Expand Actions` |
| Dedup | `Get-DedupStatus D:`; `Get-DedupSchedule`; `Get-WinEvent -LogName Microsoft-Windows-Deduplication/Operational -MaxEvents 20` |
| FSRM | `Get-FsrmQuota D:\Exports`; Application log, source *SRMSVC*; `Get-FsrmQuotaTemplate` |
| File system | `Get-Volume V \| Select FileSystemType, AllocationUnitSize`; `fsutil fsinfo refsinfo V:` |

### Task 4 — Fix, prove S1–S6, write the incident report

Useful repair commands: `Set-PhysicalDisk -Usage Retired`, `Remove-PhysicalDisk`, `Add-PhysicalDisk`, `Repair-VirtualDisk`;
`Start-DedupJob D: -Type GarbageCollection -Full -Wait`; `Set-FsrmQuota`; `Add-PartitionAccessPath`;
`Robocopy` to move data; `Format-Volume -FileSystem ReFS -AllocationUnitSize 65536`; `Remove-Partition`; `Resize-Partition`.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| S1 | `Get-VirtualDisk Data` | Healthy / OK |
| S2 | `Get-Volume D` | Free space ≈ baseline |
| S3 | `Get-FsrmQuota D:\Exports` | Documented new limit (for example 4 GB hard with 85 % notification) |
| S4 | `Get-Volume V` | ReFS, 65536 |
| S5 | `Get-Partition \| Where AccessPaths -like '*Mounts*'` | `D:\Mounts\Logs\` |
| S6 | `Get-Partition -DriveLetter V \| Select Size` | ≈ 20 GB |

## 10. Expected Output

```text
PS> Get-DedupStatus D: | Select FreeSpace, SavedSpace, OptimizedFilesCount      # during F2
FreeSpace SavedSpace OptimizedFilesCount
--------- ---------- -------------------
   1.2 GB     0.1 GB                  41

PS> Start-DedupJob D: -Type GarbageCollection -Full -Wait; Get-Volume D | Select SizeRemaining
SizeRemaining
-------------
   3.3 GB

PS> Get-PartitionSupportedSize -DriveLetter V                                     # during F6
SizeMin     SizeMax
-------     -------
1.1 GB      15 GB      <- cannot grow: the Tools partition follows V:
```

## 11. Troubleshooting Scenarios

<details><summary>Answer key</summary>

| Fault | Root cause | Fix | Prevention |
|---|---|---|---|
| F1 | One mirror member lost; `Data` Degraded, no redundancy | Add the spare: `Add-PhysicalDisk`; retire and remove the lost disk; `Repair-VirtualDisk Data`; wait for `Get-StorageJob` | Hot spare capacity in the pool; health alerts on pool/space |
| F2 | Deleted files' chunks stay in the chunk store until GarbageCollection; GC schedule disabled | `Start-DedupJob D: -Type GarbageCollection -Full`; re-enable the schedule (`Set-DedupSchedule -Enabled $true`) | Monitor dedup schedules and job history |
| F3 | Hard quota lowered to 1 GB; export 2.5 GB fails with disk-full style errors; SRMSVC events | Evidence-based limit (e.g. 4 GB hard + 85 % e-mail/event notification) or soft quota for monitoring only | Quota templates + change control |
| F4 | VM library on NTFS 4 KB — no block cloning, so checkpoint merges/fixed VHDX creation are slow | Move data off, `Format-Volume -FileSystem ReFS -AllocationUnitSize 65536`, move back | Volume standards per workload (5.3.h) |
| F5 | Mount point removed; task now writes to `C:\Mounts\Logs` and fills the system volume | Re-add the access path `D:\Mounts\Logs`, fix the task action, move the C: data, delete `C:\Mounts` | Applications should fail when the path is missing, not silently create it |
| F6 | `Tools` partition after V: — extension needs contiguous free space | Copy Tools data elsewhere, `Remove-Partition -DriveLetter T`, `Resize-Partition -DriveLetter V -Size (Get-PartitionSupportedSize -DriveLetter V).SizeMax` | One volume per data disk |

</details>

## 12. Final Solution

SRV-FS03 returns to the baseline design: three healthy disks in `DataPool` with a Healthy `Data` mirror, dedup GC
running on schedule, an evidence-based FSRM quota with notifications on `D:\Exports`, V: as ReFS 64 KB occupying the
whole 20 GB disk, and the log disk mounted at `D:\Mounts\Logs` with C: cleaned. S1–S6 met; incident report written.

## 13. Lessons Learned

- Restore redundancy first; everything else is recoverable later, a second disk failure is not.
- Deleting deduplicated data frees space only after garbage collection.
- Quotas are business rules — change them with evidence and notifications, not by reflex.
- File system and cluster size are workload decisions made at format time.
- Mount points and partition layout affect operations long after the build.

## 14. Cleanup and Reset

Revert SRV-FS03 to its pre-lab checkpoint (not `baseline`) and delete the six VHDX files, or:

```powershell
Unregister-ScheduledTask LogWriter -Confirm:$false
Remove-FsrmQuota -Path D:\Exports -Confirm:$false
Disable-DedupVolume D:
Get-VirtualDisk Data | Remove-VirtualDisk -Confirm:$false; Remove-StoragePool DataPool -Confirm:$false
Get-Disk | Where-Object { -not $_.IsBoot -and -not $_.IsSystem } | Clear-Disk -RemoveData -Confirm:$false   # lab disks only
```
