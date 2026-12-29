# Lab 04-01-04 — Storage Spaces, Deduplication and Share Access in Operation: Tiered Mirror, Thin Parity, Pool Growth, Dedup Tuning and Four Tickets

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-01-04-storage-spaces-dedup-and-share-access` |
| Track / Module | Windows Server — [04-01 File Storage and Permissions](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — build and operate, then four tickets |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | Hyper-V, VMware Workstation or VirtualBox (3 VMs) |
| Requirements | Windows Server 2025 evaluation x2, Windows 11 Enterprise evaluation, six 10 GB VHDX — section 3 |
| Exam mapping | AZ-802 5.2.a, 5.3.a, 5.3.b, 5.3.e (confirm on learn.microsoft.com); legacy 70-740 |
| Scope | Modern — Windows Server 2025 standalone Storage Spaces |
| Validation status | Static review — not executed on a hypervisor; outputs are representative |

## 1. Objective

- Build a pool with explicit media types, a **fixed tiered mirror** space and a **thin parity** space, and explain footprint vs logical size.
- Grow a pool and rebalance it; monitor thin-provisioning consumption before it becomes an outage.
- Tune deduplication per volume: usage type, minimum file age, exclusions, schedules, and read the savings correctly.
- Publish shares with the right access model: share vs NTFS permissions, ABE, offline caching mode, hidden shares.

### Success criteria (measurable)

| # | Criterion | Evidence |
|---|---|---|
| S1 | `Archive` dedup savings ≥ 40 % on the sample data set | `Get-DedupStatus A:` *SavingsRate* |
| S2 | Pool `Pool1` has ≥ 25 % unallocated capacity after growth; no virtual disk in a warning state | `Get-StoragePool`, `Get-VirtualDisk` |
| S3 | `fin.audit1` sees only folders it can read in `\\SRV-FS02\Projects`; `fin.user1` writes in `Budget` | Test from CL01 |
| S4 | `Projects` share caching mode `None`; `Archive$` hidden and read-only for Domain Users | `Get-SmbShare` |

## 2. Scenario

SRV-FS02 replaces two old NAS boxes: one for active projects (fast, resilient) and one for an archive of exported
reports (cheap, compressible). The pilot runs for a week and produces four helpdesk tickets that you must close.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| SRV-FS02 | File server, Storage Spaces | Windows Server 2025 evaluation + 6 x 10 GB VHDX | 2 / 4 GB | 1 |
| CL01 | Client (`fin.user1`, `fin.audit1`) | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |

**Requirements (lab.yaml `requirements`):**

- Windows Server 2025 evaluation (180-day, free) x2 and Windows 11 Enterprise evaluation (free).
- Six 10 GB VHDX on SRV-FS02's SCSI controller: five for the pool, one kept for the growth task.
- Hypervisor: Hyper-V, VMware Workstation or VirtualBox. Users/groups from lab 06-05-03 task 1 (`G-Finance-*`, `DL-Finance-*`) or equivalents.

## 4. Topology

```mermaid
flowchart TB
    CL["CL01 10.0.100.50"] --- SW["LAB-SW 10.0.100.0/24"] --- FS["SRV-FS02 10.0.100.41"]
    SW --- DC["DC01 10.0.100.10"]
    FS --> POOL["Pool1: 2 x SSD + 3 x HDD (+1 spare)"]
    POOL --> P["Projects P: fixed tiered mirror<br/>SSD 6 GB + HDD 10 GB · NTFS"]
    POOL --> A["Archive A: thin parity 40 GB logical<br/>NTFS 64 KB · dedup Default"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS |
|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 127.0.0.1 |
| SRV-FS02 | Ethernet | 10.0.100.41/24 | 10.0.100.10 |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — one untagged segment.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/New-LabTieredSpaces.ps1](scripts/New-LabTieredSpaces.ps1) | SRV-FS02 | Pool with media types, tiered mirror `Projects` (P:), thin parity `Archive` (A:); `-WhatIf` |

## 8. Implementation Steps

### Task 1 — Disks and pool

```powershell
Get-PhysicalDisk -CanPool $true | Select-Object DeviceId, Size, MediaType, BusType
.\New-LabTieredSpaces.ps1 -WhatIf
.\New-LabTieredSpaces.ps1
Get-StorageTier | Select-Object FriendlyName, MediaType, ResiliencySettingName, Size
```

Explain in one line each: why `Projects` must be **fixed** (tiered spaces are fixed-provisioned), and why `Archive`
shows 40 GB in Explorer while the pool has far less free HDD capacity (thin provisioning).

### Task 2 — Deduplication tuned for the archive

```powershell
Install-WindowsFeature FS-Data-Deduplication
Enable-DedupVolume A: -UsageType Default
Set-DedupVolume A: -MinimumFileAgeDays 0 -ExcludeFolder 'A:\Scratch' -ExcludeFileType 'tmp'
# sample data: 300 report copies that differ only slightly
1..300 | ForEach-Object { $t = Get-Content C:\Windows\System32\license.rtf -Raw; Set-Content "A:\Reports\report-$_.rtf" ($t + $_) }
Start-DedupJob A: -Type Optimization -Wait
Get-DedupStatus A: | Select-Object Volume, SavedSpace, SavingsRate, OptimizedFilesCount, InPolicyFilesCount
Get-DedupSchedule
New-DedupSchedule -Name ArchiveNightly -Type Optimization -Days Mon,Tue,Wed,Thu,Fri -Start 23:00 -DurationHours 5
```

(Create `A:\Reports` first.) Do **not** enable dedup on `P:` — active project files change constantly.

### Task 3 — Shares

```powershell
New-SmbShare -Name Projects -Path P:\ -FolderEnumerationMode AccessBased -CachingMode None `
  -ChangeAccess 'CORP\Domain Users' -FullAccess 'CORP\Domain Admins'
New-SmbShare -Name 'Archive$' -Path A:\Reports -ReadAccess 'CORP\Domain Users' -FullAccess 'CORP\Domain Admins'
icacls P:\ /grant 'CORP\DL-Finance-Modify:(OI)(CI)M' 'CORP\DL-Finance-Read:(OI)(CI)RX'
New-Item P:\Budget, P:\Board -ItemType Directory
icacls P:\Board /inheritance:r /grant 'CORP\Domain Admins:(OI)(CI)F' 'SYSTEM:(OI)(CI)F'
```

Test from CL01 as both users (S3). `Archive$` does not appear when browsing `\\SRV-FS02`, but the UNC path works.

### Task 4 — Grow the pool

```powershell
$spare = Get-PhysicalDisk -CanPool $true | Select-Object -First 1
Add-PhysicalDisk -StoragePoolFriendlyName Pool1 -PhysicalDisks $spare
$spare | Set-PhysicalDisk -MediaType HDD
Optimize-StoragePool -FriendlyName Pool1            # rebalance existing slabs across the new disk
Get-StorageJob
```

### Task 5 — Tickets (partner injects; answer key in section 11)

1. *"Dedup on the archive shows 0 % savings since we reloaded last week's reports."*
2. *"Writing to the archive fails with 'The device is not ready' / the volume went offline."*
3. *"fin.audit1 can see the Board folder name in Projects and gets access denied when opening it."*
4. *"Security found Projects files in the offline-files cache of a stolen laptop."*

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Spaces | `Get-VirtualDisk` | Projects Mirror/Fixed, Archive Parity/Thin, both Healthy |
| Tiers | `Get-VirtualDisk Projects \| Get-StorageTier` | SSDTier 6 GB, HDDTier 10 GB |
| Pool (S2) | `Get-StoragePool Pool1 \| Select Size, AllocatedSize` | ≥ 25 % unallocated after task 4 |
| Dedup (S1) | `Get-DedupStatus A:` | SavingsRate ≥ 40 % |
| Shares (S4) | `Get-SmbShare Projects, 'Archive$' \| Select Name, FolderEnumerationMode, CachingMode` | AccessBased/None; hidden share present |
| ABE (S3) | `Get-ChildItem \\SRV-FS02\Projects` as `fin.audit1` | `Budget` only |

## 10. Expected Output

```text
PS> Get-VirtualDisk | Select FriendlyName, ResiliencySettingName, ProvisioningType, Size, FootprintOnPool, HealthStatus
FriendlyName ResiliencySettingName ProvisioningType        Size FootprintOnPool HealthStatus
------------ --------------------- ----------------        ---- --------------- ------------
Projects                           Fixed            17179869184     34359738368 Healthy
Archive      Parity                Thin             42949672960      3489660928 Healthy

PS> Get-DedupStatus A: | Select SavedSpace, SavingsRate, OptimizedFilesCount
SavedSpace SavingsRate OptimizedFilesCount
---------- ----------- -------------------
  41.2 MB          93 %                 300
```

(A tiered disk reports its resiliency per tier, so `ResiliencySettingName` is blank for `Projects`.)

## 11. Troubleshooting Scenarios

<details><summary>Answer key</summary>

| Ticket | Inject | Evidence | Root cause | Fix |
|---|---|---|---|---|
| 1 | `Set-DedupVolume A: -MinimumFileAgeDays 30`; reload reports | `InPolicyFilesCount` ≈ 0; `Get-DedupVolume A: \| Select MinimumFileAgeDays` | New files are younger than the policy age | Lower `MinimumFileAgeDays` (business decision), run Optimization |
| 2 | Before task 4: write random (incompressible) 512 MB files into `A:\Scratch` (excluded from dedup) until writes fail: `$b = New-Object byte[] 512MB; [Security.Cryptography.RandomNumberGenerator]::Fill($b); [IO.File]::WriteAllBytes("A:\Scratch\r$n.bin", $b)` in a loop | `Get-StoragePool Pool1` AllocatedSize ≈ Size; `Get-VirtualDisk Archive` *OperationalStatus* not OK; System log Storage Spaces events | Thin space over-committed, pool out of physical capacity | Add a disk to the pool (task 4), delete scratch data, `Connect-VirtualDisk`/online the disk if detached; set up capacity monitoring |
| 3 | `Set-SmbShare Projects -FolderEnumerationMode Unrestricted -Force` | `Get-SmbShare Projects \| Select FolderEnumerationMode` | ABE switched off | `-FolderEnumerationMode AccessBased` |
| 4 | `Set-SmbShare Projects -CachingMode Manual -Force` | `CachingMode Manual`; client Offline Files enabled | Offline caching allowed on a sensitive share | `-CachingMode None`; BitLocker on laptops as second line |

</details>

## 12. Final Solution

`Pool1` (6 disks after growth) holds `Projects` (fixed tiered mirror, NTFS, P:) and `Archive` (thin parity, NTFS 64 KB,
A:, dedup Default with file age 0 and exclusions, nightly schedule). Shares: `Projects` with ABE and no caching, hidden
read-only `Archive$`. S1–S4 met and four tickets documented.

## 13. Lessons Learned

- Thin provisioning moves the risk from "disk full" to "pool full" — alert on pool allocation, not only on volume free space.
- Tiered spaces are fixed; resiliency is defined per tier.
- Dedup policy (age, exclusions) explains most "no savings" tickets.
- ABE and caching mode are share properties; they change exposure without touching NTFS.

## 14. Cleanup and Reset

```powershell
Remove-SmbShare -Name Projects, 'Archive$' -Force
Remove-DedupSchedule -Name ArchiveNightly
Get-VirtualDisk -FriendlyName Projects, Archive | Remove-VirtualDisk -Confirm:$false
Remove-StorageTier -FriendlyName SSDTier, HDDTier -Confirm:$false
Remove-StoragePool -FriendlyName Pool1 -Confirm:$false
Get-PhysicalDisk -CanPool $true | Reset-PhysicalDisk
```

Or revert SRV-FS02 to its pre-lab checkpoint and delete the six VHDX files.
