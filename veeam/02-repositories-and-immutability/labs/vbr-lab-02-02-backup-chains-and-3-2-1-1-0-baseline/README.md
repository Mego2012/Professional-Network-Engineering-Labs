# Lab 02-02 — Backup Chains, Fast Clone and a Measured 3-2-1-1-0 Baseline

**Scope:** Exam — VMCE+ (VBR v13). Also valid for v12 (legacy VMCE v12).

| Item | Value |
|---|---|
| Lab ID | `vbr-lab-02-02-backup-chains-and-3-2-1-1-0-baseline` |
| Track / Module | Veeam — [02 Repositories and Immutability](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) — repositories, backup chains and retention from a clean start, plus the strategy baseline |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | Hyper-V (nested), VMware Workstation, GNS3 (via tools/gns3_lab.py) |
| Requirements | VBR v13 Community Edition (free); Windows Server 2022/2025 evaluation (180-day, free); two 100 GB virtual disks on VBR01 — details in section 3 |
| Exam mapping | VMCE+ 1.1 Veeam's data protection strategy; 1.4 Configure a backup job |
| Validation status | Static review — scripts written against the Veeam PowerShell reference, not executed |

## 1. Objective

- Create two Windows backup repositories: **ReFS 64 KB** (fast clone) and **NTFS** (no fast clone).
- Configure the same forward-incremental backup job with a weekly **synthetic full** against each repository.
- Read a backup chain on disk (`.vbk`, `.vib`, `.vbm`) and relate each file to a restore point.
- **Measure** the effect of fast clone: logical file size versus real volume consumption, and synthetic-full duration.
- Observe short-term retention deleting an old chain.
- Score Corp's current protection against **3-2-1-1-0** and write the gap list that the next labs close.

## 2. Scenario

Corp's CFO asks two questions: "Why do we need more backup storage than the size of our servers?" and "Are we
following the 3-2-1-1-0 rule the insurer mentioned?" You answer with measurements from the lab, not with vendor
slides, and you deliver a scorecard that shows exactly which digit of the rule is missing.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM / Disk | Qty |
|---|---|---|---|---|
| VBR01 | Backup server (lab 01-01) with two new data disks | Windows Server 2025 evaluation + VBR v13 Community Edition | 4 / 8 GB / 80 GB + E: 100 GB + F: 100 GB | 1 |
| HV01 | Hyper-V host; nested **APP01** (Windows Server evaluation, 40 GB VHDX) | Windows Server 2025 Datacenter evaluation | 4 / 12 GB / 200 GB | 1 |
| DC01 | AD DS / DNS | Windows Server 2025 evaluation | 2 / 4 GB / 60 GB | 1 |
| LAB-SW | Server segment | Hyper-V private switch | — | 1 |

All software is free: VBR Community Edition (registration on veeam.com; check the current instance limit), Windows
Server evaluation (180 days). Use dynamically expanding VHDX files to save host space.

## 4. Topology

```mermaid
flowchart LR
    subgraph SEG["LAB-SW — 10.0.100.0/24"]
        DC01["DC01 10.0.100.10"]
        HV01["HV01 10.0.100.41<br/>on-host proxy<br/>APP01 10.0.100.51 (nested)"]
        VBR01["VBR01 10.0.100.40<br/>E: ReFS 64K REPO-REFS<br/>F: NTFS REPO-NTFS"]
    end
    HV01 == "BJ-CHAIN-REFS / BJ-CHAIN-NTFS<br/>TCP 2500-3300" ==> VBR01
    VBR01 -- "Ethernet - LAB-SW:port1" --- SEG
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| VBR01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |
| HV01 | Ethernet | 10.0.100.41/24 | 10.0.100.1 | 10.0.100.10 |
| APP01 (nested on HV01) | Ethernet | 10.0.100.51/24 | 10.0.100.1 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — single untagged server segment.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/New-LabChangeData.ps1](scripts/New-LabChangeData.ps1) | APP01 | Writes a known amount of incompressible change data between job runs |
| [scripts/Measure-VbrBackupChain.ps1](scripts/Measure-VbrBackupChain.ps1) | VBR01 | Lists chain files per repository folder and compares their logical size with real volume usage |

## 8. Implementation Steps

**Task 1 — Two repository volumes.** On VBR01 initialise the two new disks:

```powershell
Get-Disk | Where-Object PartitionStyle -eq 'RAW' | Select-Object Number, Size
Initialize-Disk -Number 2 -PartitionStyle GPT
New-Partition -DiskNumber 2 -UseMaximumSize -DriveLetter E | Format-Volume -FileSystem ReFS -AllocationUnitSize 65536 -NewFileSystemLabel REPO-REFS
Initialize-Disk -Number 3 -PartitionStyle GPT
New-Partition -DiskNumber 3 -UseMaximumSize -DriveLetter F | Format-Volume -FileSystem NTFS -AllocationUnitSize 65536 -NewFileSystemLabel REPO-NTFS
```

**Task 2 — Add the repositories.** Console: *Backup Infrastructure → Backup Repositories → Add Repository → Direct
attached storage → Microsoft Windows*: `REPO-REFS` → `E:\Backups`, `REPO-NTFS` → `F:\Backups`, server VBR01. On the
*Repository → Advanced* page of REPO-REFS confirm that fast clone is available (the wizard detects ReFS); leave
*Use per-machine backup files* enabled (the default). Equivalent PowerShell:

```powershell
$srv = Get-VBRServer -Name 'VBR01'
Add-VBRBackupRepository -Name 'REPO-REFS' -Server $srv -Folder 'E:\Backups' -Type WinLocal -EnableReFSFastClone -UsePerVMFile
Add-VBRBackupRepository -Name 'REPO-NTFS' -Server $srv -Folder 'F:\Backups' -Type WinLocal -UsePerVMFile
```

**Task 3 — Two identical jobs.** Create `BJ-CHAIN-REFS` (APP01 → REPO-REFS) and `BJ-CHAIN-NTFS` (APP01 → REPO-NTFS):
*Backup Job → Virtual machine → Microsoft Hyper-V*, **retention 3 restore points**, *Advanced → Backup*: incremental,
**Create synthetic full backups periodically** on **today's weekday**, *Active full* off. Storage: compression
*Optimal*, storage optimisation *Local target*. No schedule — you run them by hand. Do not run both jobs at the
same moment (they read the same VM); run REFS first, then NTFS.

**Task 4 — Build the chain and measure.** Repeat this cycle; after every run write the numbers into the table in
section 9:

| Run | Action before the run | Expected file |
|---|---|---|
| 1 | — | `.vbk` (active full, first run) |
| 2 | On APP01: `.\New-LabChangeData.ps1 -SizeMB 1024` | `.vib` |
| 3 | `.\New-LabChangeData.ps1 -SizeMB 1024` | `.vib` + synthetic `.vbk` (today is the synthetic-full day) |
| 4 | `.\New-LabChangeData.ps1 -SizeMB 512` | `.vib` |

The job runs on the synthetic-full day create the synthetic full during the run in which it is due; if run 2 already
produced it, note that — the rule is per day, not per run. After each run:

```powershell
.\Measure-VbrBackupChain.ps1 -Path 'E:\Backups', 'F:\Backups' | Format-Table -AutoSize
```

Note the *synthetic full* duration in each job session (*History → session → Transform/Synthetic full* line).

**Task 5 — Retention.** Change the synthetic-full day to tomorrow, then run runs 5–7 with 512 MB of change data each.
With 3 restore points, the first chain (old `.vbk` + its `.vib` files) can be removed only when the newer chain alone
holds 3 points. Record after which run the old files disappear and why the repository peak happened before that.

**Task 6 — Restore point check.** Confirm with PowerShell that each job keeps what you expect:

```powershell
foreach ($name in 'BJ-CHAIN-REFS', 'BJ-CHAIN-NTFS') {
    $b = Get-VBRBackup -Name $name
    Get-VBRRestorePoint -Backup $b | Sort-Object CreationTime |
        Select-Object @{n='Job';e={$name}}, Name, CreationTime, Type
}
```

**Task 7 — 3-2-1-1-0 scorecard (1.1).** Fill in the scorecard for Corp **as it is today** (labs 01-01 and this lab
only), then propose the change that closes each gap and name the lab where you implement it:

| Digit | Requirement | Today (evidence) | Met? | Closing action / lab |
|---|---|---|---|---|
| 3 | Three copies (production + 2 backups) | 1 production + 1 backup on VBR01 | No | Backup copy job (lab 03-01) or SOBR capacity tier copy mode (lab 02-03) |
| 2 | Two different media | Both repositories are disks in the same VM | No | Object storage (lab 02-03) |
| 1 | One copy offsite | None | No | Capacity tier in another site / provider (lab 02-03) |
| 1 | One copy immutable/offline | None | No | Hardened repository (lab 02-01), Object Lock (lab 02-03) |
| 0 | Zero errors after verification | No verification | No | SureBackup (labs 04-01/04-02) |

Also note one **anti-pattern** found today: backups and backup server on the same VM (one ransomware event or disk
failure loses both).

## 9. Verification

Fill in during Task 4 and 5 (sizes in GB, rounded to 0.1):

| Run | REFS: sum of files | REFS: volume used | NTFS: sum of files | NTFS: volume used | Synthetic full time REFS / NTFS |
|---|---|---|---|---|---|
| 1 | | | | | — |
| 3 | | | | | |
| 4 | | | | | — |

Pass criteria:

| # | Criterion | Check |
|---|---|---|
| 1 | Both repositories exist and point to E: and F: | `Get-VBRBackupRepository \| Select Name, Path` |
| 2 | After run 3 each folder holds 2 `.vbk` and ≥2 `.vib` | `Measure-VbrBackupChain.ps1` file list |
| 3 | On ReFS, *volume used* is clearly lower than *sum of files* after the synthetic full (block cloning shares blocks); on NTFS they are about equal | Script columns `SumFilesGB` and `VolumeUsedGB` |
| 4 | Synthetic full on REFS is faster than on NTFS | Session details |
| 5 | Old chain removed by retention, and you can explain the run at which it happened | Task 5 notes |
| 6 | Scorecard complete with a closing action for every unmet digit | Peer review |

## 10. Expected Output

Representative values; real sizes depend on APP01 and compression.

```text
PS C:\Lab> .\Measure-VbrBackupChain.ps1 -Path E:\Backups, F:\Backups | Format-Table -AutoSize

Folder      Volume FileSystem Fulls Incrementals SumFilesGB VolumeUsedGB SavedGB
------      ------ ---------- ----- ------------ ---------- ------------ -------
E:\Backups  E      ReFS           2            2       29.4         16.8    12.6
F:\Backups  F      NTFS           2            2       29.3         29.4     0.0
```

The ReFS saving is roughly the size of the synthetic full: its blocks are references to blocks already on disk.

## 11. Troubleshooting Scenarios

### Fault A — "Fast clone is not used" on the ReFS repository

- **Break it:** format a third disk as ReFS with **4 KB** clusters (`-AllocationUnitSize 4096`) and point REPO-REFS to it, or switch the job's storage to a *Decompress before storing* repository setting.
- **Symptoms:** the synthetic full takes as long as on NTFS; *volume used* equals *sum of files*; session log has no fast-clone line.
- **Diagnose:** `Get-Volume E | Select FileSystem, AllocationUnitSize`; repository *Advanced* settings; session log.
- **Root cause:** Veeam recommends 64 KB ReFS clusters, and fast clone requires that backup files are block-aligned on the repository (data that is decompressed or encrypted differently is rewritten).
- **Fix:** reformat with 64 KB, keep default alignment settings, run an active full so the new chain is aligned.

### Fault B — Repository fills up "although retention is 3 points"

- **Break it:** shrink F: (or fill it with a 70 GB dummy file: `fsutil file createnew F:\filler.bin 75161927680`) and run three more NTFS cycles.
- **Symptoms:** `BJ-CHAIN-NTFS` fails with a not-enough-space error during the synthetic full.
- **Diagnose:** `Measure-VbrBackupChain.ps1`: two full chains exist at the peak; free space < size of one full.
- **Root cause:** forward incremental retention removes the old chain only after the new chain has enough points — so two fulls plus increments are on disk at the peak; on NTFS each full is a real copy.
- **Fix:** delete the filler, size repositories for the peak (see the module's space example) or use fast-clone storage.

## 12. Final Solution

- VBR01: `REPO-REFS` (E: ReFS 64 KB) and `REPO-NTFS` (F: NTFS); jobs `BJ-CHAIN-REFS` and `BJ-CHAIN-NTFS` (APP01, forward incremental, weekly synthetic full, 3 restore points).
- Measurements recorded with [Measure-VbrBackupChain.ps1](scripts/Measure-VbrBackupChain.ps1); change data from [New-LabChangeData.ps1](scripts/New-LabChangeData.ps1).
- 3-2-1-1-0 scorecard with closing actions mapped to labs 02-01, 02-03, 03-01 and 04-02.

## 13. Lessons Learned

- The *sum of backup files* is not the storage you pay for on fast-clone file systems — measure volume usage.
- Forward incremental with a synthetic full on ReFS/XFS gives independent-looking fulls at incremental cost; it is also the method that works with immutability.
- Retention is per chain: plan capacity for the peak (old chain + new chain), not for the average.
- 3-2-1-1-0 is a scorecard, not a slogan: each digit needs evidence, and "zero errors" needs automated verification.

## 14. Cleanup and Reset

1. Delete jobs and backups: console *Backups → Disk → BJ-CHAIN-NTFS / BJ-CHAIN-REFS → Delete from disk*, then delete the jobs.
2. Remove repositories `REPO-REFS` and `REPO-NTFS` (*Backup Repositories → Remove*), then delete `E:\Backups`, `F:\Backups` and `F:\filler.bin`.
3. On APP01 delete the change data: `Remove-Item C:\LabChange -Recurse -Force`.
4. Keep the E:/F: disks if you continue with lab 02-03 (REPO-REFS becomes a SOBR extent); otherwise detach and delete them, or revert VBR01 to `post-lab-01-01`.
