# Lab 04-04-07 — Hyper-V Virtual Disk Management and Replica Operations: Chains, Conversion, Resize, VHD Sets and Recovery Points

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-04-07-hyperv-vhd-management-replica` |
| Track / Module | Windows Server — [04-04 Hyper-V](../../README.md) |
| Level | Intermediate (lab.yaml `level: intermediate`) — operations practice plus five injected faults |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | Hyper-V (outer host), GNS3 (via tools/gns3_lab.py, bring-your-own Windows image), VMware Workstation with nested VT-x |
| Requirements | Windows Server 2025 evaluation; two nested hosts from [lab 04-04-04](../win-lab-04-04-04-hyperv-adapter-teaming-replica-basics/README.md); sysprepped parent VHDX; not CML-Free compatible |
| Exam mapping | Modern AZ-802 3.1.j virtual hard disks, 3.1.n Hyper-V Replica — confirm on learn.microsoft.com |
| Scope | Modern — Windows Server 2025 Hyper-V |
| Validation status | Static review — not executed by the authors; outputs are representative |

## 1. Objective

- Inspect and repair **differencing chains**; convert VHD → VHDX; grow and shrink VHDX files and the guest volumes on them; compact dynamic disks; merge a child into its parent.
- Create a **VHD Set** (`.vhds`) and attach it with persistent reservations for a guest cluster.
- Configure **Hyper-V Replica** with frequency, additional recovery points and VSS snapshots; run **test**, **planned** and **reverse** replication.
- Diagnose five faults across the disk and replication layers and meet measurable criteria.

## 2. Scenario

The branch file server VM-FS01 is growing, an archive disk is still in old VHD format, and the DR plan requires that
the file server can be restored on HV02 to any hourly point of the last four hours. A colleague "tidied up" the VHD
folder and added a log disk last week; things have not been right since.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| LABHOST | Outer host | Windows Server 2025 / Windows 11 Pro | 6+ cores / 32 GB | 1 |
| DC01 | AD DS + DNS | Windows Server 2025 | 2 / 2 GB | 1 |
| HV01, HV02 | Nested Hyper-V hosts (SET-LAB, Replica server) | Windows Server 2025 | 4 / 8 GB static | 2 |
| VM-FS01 | File server guest | Windows Server 2025 gen 2 (differencing OS disk) | 2 / 2 GB | 1 |
| VM-TEST01 | Throw-away guest for fault 1 | differencing disk on a second parent | 1 / 1 GB | 1 |

## 4. Topology

```mermaid
flowchart LR
    subgraph HV01["HV01 10.0.100.61"]
        P["WS2025-Parent.vhdx (read-only)"]
        OS["VM-FS01-OS.vhdx (differencing)"]
        D["VM-FS01-Data.vhdx (dynamic 20→40 GB)"]
        A["VM-FS01-Archive.vhd → .vhdx"]
        S["CLU-Shared.vhds (VHD Set)"]
        FS["VM-FS01 10.0.100.85"]
    end
    subgraph HV02["HV02 10.0.100.62 — Replica server"]
        R["VM-FS01 (replica)<br/>recovery points 4 h, VSS 1 h"]
    end
    P --> OS --> FS
    D --> FS
    A --> FS
    FS -- "HTTP 80 Kerberos, 5 min" --> R
```

## 5. IP Addressing Table

| Device | IPv4 | Notes |
|---|---|---|
| DC01 | 10.0.100.10/24 | DNS |
| HV01 | 10.0.100.61/24 | Primary |
| HV02 | 10.0.100.62/24 | Replica server |
| VM-FS01 | 10.0.100.85/24 | Same subnet on both hosts (no re-IP needed on failover) |
| VM-FS01 test failover | — | Connected to no switch or an isolated switch |

## 6. VLAN Table

| VLAN | Subnet | Notes |
|---|---|---|
| untagged | 10.0.100.0/24 | Flat lab segment |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/New-LabVhdSet.ps1](scripts/New-LabVhdSet.ps1) | HV01 | Read-only parent, differencing OS disk, dynamic data disk, legacy VHD, VHD Set, VM-FS01 |
| [scripts/Invoke-LabVhdReplicaFaults.ps1](scripts/Invoke-LabVhdReplicaFaults.ps1) | HV01 | Injects faults 1–5 (do not read before solving) |

## 8. Implementation Steps

**Task 1 — Build and inspect.**

```powershell
.\New-LabVhdSet.ps1 -ParentPath D:\Hyper-V\VHDs\WS2025-Parent.vhdx
Get-VHD D:\Hyper-V\VHDs\VM-FS01-OS.vhdx | Format-List Path, VhdType, ParentPath, FileSize, Size
Test-VHD D:\Hyper-V\VHDs\VM-FS01-OS.vhdx
```

Start VM-FS01, complete OOBE, set 10.0.100.85/24, initialize the data and archive disks as `E:` and `F:`.

**Task 2 — Convert and resize.**

```powershell
Stop-VM VM-FS01
Convert-VHD -Path D:\Hyper-V\VHDs\VM-FS01-Archive.vhd -DestinationPath D:\Hyper-V\VHDs\VM-FS01-Archive.vhdx -VHDType Dynamic
Get-VMHardDiskDrive -VMName VM-FS01 | Where-Object Path -like '*Archive.vhd' | Set-VMHardDiskDrive -Path D:\Hyper-V\VHDs\VM-FS01-Archive.vhdx
Start-VM VM-FS01
Resize-VHD -Path D:\Hyper-V\VHDs\VM-FS01-Data.vhdx -SizeBytes 30GB          # online: VHDX on SCSI
Invoke-Command -VMName VM-FS01 -Credential (Get-Credential) -ScriptBlock {
    Update-HostStorageCache; $max = (Get-PartitionSupportedSize -DriveLetter E).SizeMax; Resize-Partition -DriveLetter E -Size $max }
```

Shrink practice: shrink `F:` in the guest first (`Resize-Partition`), then `Resize-VHD -ToMinimumSize`.

**Task 3 — Compact and merge.** Copy 2 GB of files to `E:` and delete them; then with the disk detached or the VM off:
`Mount-VHD -Path …Data.vhdx -ReadOnly; Optimize-VHD -Path …Data.vhdx -Mode Full; Dismount-VHD …` and compare `FileSize`.
On a *copy* of the OS chain practise `Merge-VHD -Path <child copy> -DestinationPath <parent copy>`.

**Task 4 — VHD Set.** Attach `CLU-Shared.vhds` to VM-FS01 with `Add-VMHardDiskDrive -ControllerType SCSI -SupportPersistentReservations`
(in production a VHD Set lives on a CSV or SMB share and is attached to two guest-cluster nodes). Detach it again.

**Task 5 — Replica.**

```powershell
Enable-VMReplication -VMName VM-FS01 -ReplicaServerName HV02.corp.example.com -ReplicaServerPort 80 -AuthenticationType Kerberos `
    -ReplicationFrequencySec 300 -RecoveryHistory 4 -VSSSnapshotFrequencyHour 1 -CompressionEnabled $true
Start-VMInitialReplication -VMName VM-FS01
Measure-VMReplication -VMName VM-FS01
Get-VMSnapshot -VMName VM-FS01 -ComputerName HV02 -SnapshotType Replica        # recovery points after a few hours
```

Planned failover: `Stop-VM VM-FS01; Start-VMFailover -VMName VM-FS01 -Prepare` (HV01), `Start-VMFailover -VMName VM-FS01 -ComputerName HV02`,
`Set-VMReplication -Reverse -VMName VM-FS01 -ComputerName HV02`, `Start-VM VM-FS01 -ComputerName HV02`. Fail back the same way.

**Task 6 — Faults.** Checkpoint HV01/HV02 on LABHOST, run `.\Invoke-LabVhdReplicaFaults.ps1 -Fault All`, then work the tickets:
T1 "VM-TEST01 won't start", T2 "E: is still 30 GB although we bought 40", T3 "replication to HV02 is in error",
T4 "auditors want yesterday's 09:00 state — only one point is listed", T5 "logs disk missing after test failover".

## 9. Verification

| # | Criterion | Measure |
|---|---|---|
| 1 | All chains valid; no VM has a missing parent | `Get-VM \| Get-VMHardDiskDrive \| % { Test-VHD $_.Path }` |
| 2 | Archive disk is VHDX; `E:` uses the whole data VHDX | `Get-VHD`; `Get-Volume E` in the guest |
| 3 | Replication health Normal, last replication < 10 min ago | `Measure-VMReplication` |
| 4 | Recovery history 4, VSS every hour; ≥ 2 replica recovery points listed after 2 h | `Get-VMReplication \| fl`, `Get-VMSnapshot -SnapshotType Replica` |
| 5 | All data disks of VM-FS01 are in `ReplicatedDisks`; a test failover shows `E:`, `F:` and the logs disk | `(Get-VMReplication VM-FS01).ReplicatedDisks` |

## 10. Expected Output

Representative output.

```text
PS HV01> Get-VHD D:\Hyper-V\VHDs\VM-TEST01-OS.vhdx | fl Path, VhdType, ParentPath
Path       : D:\Hyper-V\VHDs\VM-TEST01-OS.vhdx
VhdType    : Differencing
ParentPath : D:\Hyper-V\VHDs\Parents\WS2025-Test-Parent.vhdx

PS HV01> Test-VHD D:\Hyper-V\VHDs\VM-TEST01-OS.vhdx
Test-VHD: The chain of virtual hard disks is broken. The system cannot locate the parent virtual hard disk for the differencing disk.

PS HV01> Measure-VMReplication -VMName VM-FS01
Name    State       Health   LReplTime           PReplSize(M) AvgLatency AvgReplSize(M) Relationship
----    -----       ------   ---------           ------------ ---------- -------------- ------------
VM-FS01 WaitingForStartResynchronize Critical 29/12/2026 09:55:01 12.40 00:00:02 3.1 Simple
```

## 11. Troubleshooting Scenarios

<details><summary>Fault 1 — broken differencing chain (T1)</summary>

`Get-VHD` shows a ParentPath under `Parents\` but the file was moved to `Archive\`. Either move it back or `Set-VHD -Path VM-TEST01-OS.vhdx -ParentPath D:\Hyper-V\VHDs\Archive\WS2025-Test-Parent.vhdx`; `Test-VHD` must pass. Avoid `-IgnoreIdMismatch` unless you know the parent is unchanged. Mark parents read-only and keep them out of "clean-ups".

</details>

<details><summary>Fault 2 — volume not extended (T2)</summary>

`Get-VHD` shows 40 GB, the guest's `E:` still 30 GB with 10 GB unallocated. Resizing a VHDX does not touch the partition: `Update-HostStorageCache` and `Resize-Partition -DriveLetter E -Size (Get-PartitionSupportedSize -DriveLetter E).SizeMax` in the guest.

</details>

<details><summary>Fault 3 — Replica listener blocked (T3)</summary>

`Measure-VMReplication` health Critical/Warning, events in *Microsoft-Windows-Hyper-V-VMMS-Admin* report the connection failing; `Test-NetConnection HV02 -Port 80` fails. The firewall rule *Hyper-V Replica HTTP Listener (TCP-In)* is disabled on HV02. Enable it, then `Resume-VMReplication -VMName VM-FS01` (add `-Resynchronize` if the state requires it).

</details>

<details><summary>Fault 4 — recovery history lost (T4)</summary>

`Get-VMReplication VM-FS01 | fl RecoveryHistory, VSSSnapshotFrequencyHour` shows 0/0 — only the latest point is kept and existing points were discarded. Set `-RecoveryHistory 4 -VSSSnapshotFrequencyHour 1`; the 09:00 state of yesterday is not recoverable from Replica — it needs backup. Replica is not a backup.

</details>

<details><summary>Fault 5 — new disk not replicated (T5)</summary>

`(Get-VMReplication VM-FS01).ReplicatedDisks` does not include `VM-FS01-Logs.vhdx`: disks added after replication was enabled are not automatically part of replication. Add it with `Set-VMReplication -VMName VM-FS01 -ReplicatedDisks (Get-VMHardDiskDrive -VMName VM-FS01)` (or Hyper-V Manager → Replication → Replication VHDs), let the initial copy for that disk finish and test-fail over again.

</details>

## 12. Final Solution

VM-FS01: differencing OS disk on a read-only parent, data VHDX 40 GB fully used by `E:`, archive disk in VHDX format,
logs disk included in replication. Replica to HV02 over HTTP/Kerberos every 5 minutes, 4 recovery points, VSS every hour,
listener firewall rule enabled on both hosts (for reverse replication). VM-TEST01 chain repaired.

## 13. Lessons Learned

- Disk size, partition size and file size are three different numbers — check all three after every resize.
- Differencing chains break silently on move or rename; read-only parents and `Test-VHD` in change checks prevent outages.
- Replica health depends on the listener, authentication and the network as much as on the VM.
- Recovery points and VSS frequency are what turn Replica into a point-in-time recovery option; it still does not replace backup.
- Review `ReplicatedDisks` whenever a disk is added to a replicated VM.

## 14. Cleanup and Reset

1. `Remove-VMReplication -VMName VM-FS01` on HV01 and HV02; delete the replica VM and files on HV02.
2. `Remove-VM VM-FS01, VM-TEST01 -Force`; delete `D:\Hyper-V\VHDs\VM-FS01-*`, `VM-TEST01-OS.vhdx`, `CLU-Shared.vhds`, `Archive\`.
3. Clear the read-only flag on the parent if other labs need to update it.
4. Or revert HV01/HV02 to their checkpoints on LABHOST.
