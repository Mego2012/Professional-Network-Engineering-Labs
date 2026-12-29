# Lab 04-05-06 — S2D and Storage Replica Operations: Drive Replacement, Node Maintenance, Volume Growth, RDMA/DCB Review, Async Replica and Four Tickets

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-05-06-s2d-and-replica-operations` |
| Track / Module | Windows Server — [04-05 Failover Clustering](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — day-2 operations, then four tickets |
| Difficulty | Advanced |
| Estimated time | 180 minutes (can be split: S2D part / Storage Replica part) |
| Platforms | Hyper-V with nested virtualization |
| Requirements | Results of labs 04-05-04 and 04-05-05; Windows Server 2025 Datacenter x5 — section 3 |
| Exam mapping | AZ-802 5.3.c, 5.3.d, 5.3.f (confirm on learn.microsoft.com) |
| Scope | Modern — Windows Server 2025 Datacenter |
| Validation status | Static review — not executed on a hypervisor; outputs are representative |

## 1. Objective

- Replace a failed S2D capacity drive correctly: retire, remove, add, watch the repair.
- Put a node into maintenance with drain **and** storage maintenance mode, and resume without losing redundancy.
- Grow a mirror volume and its file system online.
- Review an SMB Direct (RoCE) DCB configuration against a desired state and apply it.
- Run Storage Replica asynchronously with a larger log, and test the DR copy with `Mount-SRDestination` without breaking replication.

### Success criteria (measurable)

| # | Criterion | Evidence |
|---|---|---|
| S1 | Pool has 8 healthy disks, no `Retired`, `Get-HealthFault` empty, `Vol01` Healthy | Command output after task 1 |
| S2 | `Vol01` is 35 GB (from 25 GB) and the CSV shows the new size | `Get-VirtualDisk`, `Get-ClusterSharedVolume` |
| S3 | `Set-LabSmbDcbConfiguration.ps1 -Mode Compare` prints "matches" on both nodes | Output |
| S4 | SR in `Asynchronous` mode with log ≥ 16 GB; a file created on SRV-SR01 is visible in the test-failover mount on SRV-SR02 | `Get-SRGroup`, `Get-ChildItem T:\` |
| S5 | Four tickets closed with evidence | Notes |

## 2. Scenario

Three months after go-live the branch S2D cluster and the accounting replica need the usual day-2 work: a drive
failed, a volume is full, the network team asks whether the hosts are "RoCE-ready" for new NICs, and the auditors
want a monthly DR test without interrupting replication.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS, witness | Windows Server 2025 Datacenter | 2 / 4 GB | 1 |
| SRV-S2D01 / 02 | CLU-S2D nodes | Windows Server 2025 Datacenter, nested | 4 / 10 GB | 2 |
| SRV-SR01 / 02 | Replica pair (RG01 → RG02) | Windows Server 2025 Datacenter | 2 / 4 GB | 2 |

**Requirements (lab.yaml `requirements`):**

- Starting state: [04-05-04](../win-lab-04-05-04-s2d-smb-direct-and-storage-qos/README.md) and [04-05-05](../win-lab-04-05-05-storage-replica-server-to-server/README.md) (partnership left in place).
- Windows Server 2025 Datacenter evaluation (180-day, free); Hyper-V host with nested virtualization, 48+ GB RAM (or run the two halves separately).
- Two spare 20 GB VHDX on the host.

## 4. Topology

```mermaid
flowchart LR
    subgraph CLU["CLU-S2D 10.0.100.80"]
      N1["SRV-S2D01"] <-- "SMB1 10.0.130.0/24 · SMB2 10.0.131.0/24" --> N2["SRV-S2D02"]
    end
    subgraph SR["Replica pair"]
      R1["SRV-SR01 RG01"] == "REP 10.0.140.0/24 · async" ==> R2["SRV-SR02 RG02<br/>test mount T:"]
    end
    DC["DC01 10.0.100.10"] --- CLU
    DC --- SR
```

## 5. IP Addressing Table

| Device | Interfaces |
|---|---|
| DC01 | 10.0.100.10/24 |
| SRV-S2D01 | Mgmt 10.0.100.81, SMB1 10.0.130.81, SMB2 10.0.131.81 |
| SRV-S2D02 | Mgmt 10.0.100.82, SMB1 10.0.130.82, SMB2 10.0.131.82 |
| SRV-SR01 | LAN 10.0.100.91, REP 10.0.140.91 |
| SRV-SR02 | LAN 10.0.100.92, REP 10.0.140.92 |

## 6. VLAN Table

| Segment | Subnet | 802.1p plan (task 4) |
|---|---|---|
| MGMT-SW | 10.0.100.0/24 | default (0) |
| SMB1-SW / SMB2-SW | 10.0.130.0/24, 10.0.131.0/24 | SMB priority 3 (PFC), cluster heartbeat priority 7 |
| REP-SW | 10.0.140.0/24 | default |

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Set-LabSmbDcbConfiguration.ps1](scripts/Set-LabSmbDcbConfiguration.ps1) | Each S2D node | `-Mode Compare` reports differences from the RoCE desired state; `-Mode Apply` configures it; `-WhatIf` |

## 8. Implementation Steps

### Task 1 — Replace a failed drive

```powershell
# Hyper-V host: "fail" a drive
Remove-VMHardDiskDrive -VMName SRV-S2D02 -ControllerType SCSI -ControllerNumber 0 -ControllerLocation 3
# SRV-S2D01
Get-PhysicalDisk | Where-Object OperationalStatus -ne 'OK' | Select-Object SerialNumber, OperationalStatus, HealthStatus
Get-HealthFault
Get-VirtualDisk Vol01 | Select-Object HealthStatus, OperationalStatus
$bad = Get-PhysicalDisk | Where-Object OperationalStatus -eq 'Lost Communication'
$bad | Set-PhysicalDisk -Usage Retired
Remove-PhysicalDisk -PhysicalDisks $bad -StoragePoolFriendlyName 'S2D*' -Confirm:$false
# Hyper-V host: insert the new drive
Add-VMHardDiskDrive -VMName SRV-S2D02 -ControllerType SCSI -Path D:\Lab\S2D02-spare1.vhdx
Get-StorageJob; Get-PhysicalDisk | Measure-Object       # the new disk joins the pool automatically, repair runs
```

### Task 2 — Node maintenance

```powershell
Suspend-ClusterNode SRV-S2D01 -Drain -Wait
Get-StorageScaleUnit -FriendlyName SRV-S2D01 | Enable-StorageMaintenanceMode
# ... patch / reboot SRV-S2D01 ...
Get-StorageScaleUnit -FriendlyName SRV-S2D01 | Disable-StorageMaintenanceMode
Resume-ClusterNode SRV-S2D01 -Failback Immediate
Get-StorageJob                    # wait for completion before touching SRV-S2D02
```

### Task 3 — Grow the volume

```powershell
Resize-VirtualDisk -FriendlyName Vol01 -Size 35GB
$p = Get-VirtualDisk Vol01 | Get-Disk | Get-Partition | Where-Object PartitionNumber -eq 2
$p | Resize-Partition -Size ($p | Get-PartitionSupportedSize).SizeMax
Get-ClusterSharedVolume | Select-Object Name, @{n='SizeGB';e={[math]::Round($_.SharedVolumeInfo.Partition.Size/1GB)}}
```

Run the partition step on the node that owns the CSV (`Get-ClusterSharedVolume | Select OwnerNode`).

### Task 4 — RDMA/DCB review

```powershell
.\Set-LabSmbDcbConfiguration.ps1 -Mode Compare        # on both nodes - expect differences
.\Set-LabSmbDcbConfiguration.ps1 -Mode Apply -WhatIf
.\Set-LabSmbDcbConfiguration.ps1 -Mode Apply
.\Set-LabSmbDcbConfiguration.ps1 -Mode Compare
```

Write two sentences for the network team: what the switches must match (same priority 3 with PFC, ETS share, no DCBX
willing conflict) and what changes if they buy **iWARP** NICs instead (no PFC/DCB requirement).

### Task 5 — Async replica, bigger log, DR test

```powershell
Set-SRPartnership -SourceComputerName SRV-SR01 -SourceRGName RG01 -DestinationComputerName SRV-SR02 -DestinationRGName RG02 -ReplicationMode Asynchronous
Set-SRGroup -ComputerName SRV-SR01 -Name RG01 -LogSizeInBytes 16GB
Set-SRGroup -ComputerName SRV-SR02 -Name RG02 -LogSizeInBytes 16GB
'DR test marker' | Set-Content \\SRV-SR01\D$\dr-marker.txt
# SRV-SR02: a 10 GB T: volume must exist for the snapshot differences
Mount-SRDestination -ComputerName SRV-SR02 -Name RG02 -TemporaryPath T:\
Get-ChildItem D:\dr-marker.txt                           # readable point-in-time copy while replication continues
Dismount-SRDestination -ComputerName SRV-SR02 -Name RG02
```

### Task 6 — Tickets

A partner injects each fault with the commands in the answer key; you receive only the ticket text:

1. *"Replaced drive is in the server but Vol01 still says Degraded after two hours."*
2. *"Network team: our switch shows PFC pause frames on priority 4 from the hosts."*
3. *"After last night's 3-hour WAN maintenance, replication started copying the whole volume again."*
4. *"Auditor opened the DR server and D: is inaccessible — is the DR copy broken?"*

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| S1 | `Get-PhysicalDisk \| Group-Object HealthStatus`; `Get-HealthFault`; `Get-VirtualDisk` | 8 Healthy; empty; Healthy |
| S2 | `Get-VirtualDisk Vol01 \| Select Size` | 35 GB |
| S3 | `Set-LabSmbDcbConfiguration.ps1 -Mode Compare` | "Configuration matches the desired state." |
| S4 | `(Get-SRGroup -ComputerName SRV-SR02).Replicas`, `Get-SRGroup \| Select LogSizeInBytes` | Asynchronous, 16 GB |

## 10. Expected Output

```text
PS> Get-StorageJob
Name   IsBackgroundTask ElapsedTime JobState  PercentComplete BytesProcessed BytesTotal
----   ---------------- ----------- --------  --------------- -------------- ----------
Repair True             00:03:12    Running   41              4.1 GB         10 GB

PS> .\Set-LabSmbDcbConfiguration.ps1 -Mode Compare      # before task 4
DIFF: SMB policy missing or not priority 3
DIFF: Traffic class SMB missing
DIFF: QoS not enabled on SMB1
DIFF: QoS not enabled on SMB2
```

## 11. Troubleshooting Scenarios

<details><summary>Answer key (inject → evidence → fix)</summary>

| Ticket | Inject | Evidence | Root cause | Fix |
|---|---|---|---|---|
| 1 | Before task 1: `Get-StorageSubSystem Cluster* \| Set-StorageHealthSetting -Name 'System.Storage.PhysicalDisk.AutoPool.Enabled' -Value False` | New disk `CanPool True` but not in the pool; no repair job | Automatic pooling disabled | `Add-PhysicalDisk -PhysicalDisks (Get-PhysicalDisk -CanPool $true) -StoragePoolFriendlyName S2D*` and re-enable the setting (`Remove-StorageHealthSetting`) |
| 2 | `Disable-NetQosFlowControl -Priority 3; Enable-NetQosFlowControl -Priority 4` on one node | `-Mode Compare` → "PFC state wrong on priority 3,4" | Host PFC on the wrong priority, mismatch with switches | `-Mode Apply` (or fix the two cmdlets); review change control for host QoS |
| 3 | Set the log back to 1 GB on both groups: `Set-SRGroup ... -LogSizeInBytes 1GB` (error if below the minimum: then use the minimum the cmdlet reports) and disconnect REP-SW long enough to fill it | Replica status returns to `InitialBlockCopy` after the link is back | Log wrapped during the outage; SR cannot replay, needs a full block copy | Size the log for the longest expected outage × change rate (`Test-SRTopology` data); 16 GB in this lab |
| 4 | None (understanding ticket) | `Get-SRGroup` shows SRV-SR02 as destination | Destination volumes are always dismounted | Explain; demonstrate `Mount-SRDestination` test failover |

</details>

## 12. Final Solution

CLU-S2D has eight healthy pool disks, no retired disks or health faults, `Vol01` grown to 35 GB, both nodes carry the
desired DCB state; the replica runs asynchronously with 16 GB logs, a monthly DR test uses `Mount-SRDestination`, and
all four tickets are documented.

## 13. Lessons Learned

- Retire → remove → add is the clean drive replacement; check that the new disk really joined the pool.
- Storage maintenance mode plus drain avoids unnecessary repairs and alerts during patching.
- RDMA readiness is a host **and** switch contract; compare configuration instead of trusting "it is enabled".
- The SR log decides how long an outage can be absorbed without a full resync.
- A DR test should not stop protection: mount a snapshot of the destination.

## 14. Cleanup and Reset

```powershell
Dismount-SRDestination -ComputerName SRV-SR02 -Name RG02 -ErrorAction SilentlyContinue
Set-SRPartnership -SourceComputerName SRV-SR01 -SourceRGName RG01 -DestinationComputerName SRV-SR02 -DestinationRGName RG02 -ReplicationMode Synchronous
Remove-NetQosTrafficClass -Name SMB, Cluster -Confirm:$false; Remove-NetQosPolicy -Name SMB, Cluster -Confirm:$false   # each node
Disable-NetQosFlowControl -Priority 0,1,2,3,4,5,6,7
Get-StorageSubSystem Cluster* | Remove-StorageHealthSetting -Name 'System.Storage.PhysicalDisk.AutoPool.Enabled' -ErrorAction SilentlyContinue
```

Keep the environment if you continue with lab 04-05-07; otherwise use the cleanup of labs 04-05-04 and 04-05-05 or
revert to checkpoints.
