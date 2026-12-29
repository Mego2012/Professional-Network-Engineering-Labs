# Lab 04-05-07 — HCI Storage Fault Hunt: S2D Maintenance and Reserve Capacity, SMB Network Selection, Storage QoS Starvation and Storage Replica Faults

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-05-07-hci-storage-fault-hunt` |
| Track / Module | Windows Server — [04-05 Failover Clustering](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — six injected faults, answer key, measurable criteria |
| Difficulty | Expert |
| Estimated time | 210 minutes |
| Platforms | Hyper-V with nested virtualization |
| Requirements | End state of lab 04-05-06; Windows Server 2025 Datacenter x5; two guest VMs with diskspd — section 3 |
| Exam mapping | AZ-802 5.3.c, 5.3.d, 5.3.f, 5.3.g (confirm on learn.microsoft.com) |
| Scope | Modern — Windows Server 2025 Datacenter |
| Validation status | Static review — not executed on a hypervisor; outputs are representative |

## 1. Objective

- Triage an HCI storage incident top-down: cluster → pool/health → volumes → network → QoS → replication.
- Read the Health Service (`Get-HealthFault`), storage jobs, scale-unit state and pool capacity together.
- Prove which network carries east-west SMB traffic and fix cluster network roles.
- Interpret Storage QoS flow status and redesign policies so the critical VM gets its minimum.
- Restore a broken Storage Replica partnership caused by network constraint and volume-size faults.

### Success criteria (measurable)

| # | Criterion | Evidence |
|---|---|---|
| S1 | `Get-HealthFault` returns nothing; all virtual disks Healthy | Output |
| S2 | Pool free space ≥ one capacity drive per node (≥ 40 GB raw in this lab) | `Get-StoragePool` Size − AllocatedSize |
| S3 | `Get-SmbMultichannelConnection` between the nodes shows only 10.0.130.x / 10.0.131.x | Output |
| S4 | VM-APP01 flow `Status Ok` and ≥ 500 IOPS under diskspd while VM-APP02 is capped at 500 | `Get-StorageQosFlow` |
| S5 | RG02 `ContinuouslyReplicating`, `NumOfBytesRemaining 0`, data volumes equal size, `AllowVolumeResize False` | `Get-SRGroup`, `Get-Partition` |
| S6 | Root-cause table for six faults | Notes |

## 2. Scenario

Monday 07:00, the branch reports "everything storage is slow" and the DR dashboard is red. Over the weekend an
external contractor patched a node, created a scratch volume for a migration, "tidied up" the cluster networks,
introduced storage policies and resized the accounting volume. You have the morning.

## 3. Required Devices

Same as [lab 04-05-06](../win-lab-04-05-06-s2d-and-replica-operations/README.md) plus two guest VMs on `Vol01`:

| Device | Role | Image | Qty |
|---|---|---|---|
| DC01, SRV-S2D01/02, SRV-SR01/02 | As in 04-05-06 | Windows Server 2025 Datacenter | 5 |
| VM-APP01 (critical), VM-APP02 | Guests on CLU-S2D `Vol01`, diskspd inside | Windows Server 2025 Core, 1 vCPU / 1 GB | 2 |

**Requirements (lab.yaml `requirements`):**

- Healthy end state of lab 04-05-06 (both halves).
- Windows Server 2025 Datacenter evaluation (180-day, free) x5; nested Hyper-V host with 48+ GB RAM.
- diskspd (free, Microsoft GitHub) inside the two guests.

## 4. Topology

```mermaid
flowchart TB
    subgraph CLU["CLU-S2D"]
      N1["SRV-S2D01<br/>VM-APP01 (critical)"] <-- "SMB1 / SMB2 (expected) · Mgmt (fault)" --> N2["SRV-S2D02<br/>VM-APP02"]
      POOL["Pool: Vol01 + Scratch (fault)"]
    end
    R1["SRV-SR01 RG01 D:"] == "REP 10.0.140.0/24" ==> R2["SRV-SR02 RG02 D:"]
```

## 5. IP Addressing Table

As in lab 04-05-06: Mgmt 10.0.100.0/24 (.10, .81, .82, .91, .92), SMB1 10.0.130.0/24, SMB2 10.0.131.0/24, REP
10.0.140.0/24. VM-APP01/02 use the nodes' management switch (DHCP or 10.0.100.201/.202).

## 6. VLAN Table

| Segment | Subnet | Expected cluster role |
|---|---|---|
| MGMT-SW | 10.0.100.0/24 | ClusterAndClient |
| SMB1-SW, SMB2-SW | 10.0.130.0/24, 10.0.131.0/24 | Cluster |
| REP-SW | 10.0.140.0/24 | (not clustered) SR network constraint |

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Invoke-LabHciFault.ps1](scripts/Invoke-LabHciFault.ps1) | SRV-S2D01 (F1–F4), SRV-SR01 (F5–F6) | **Answer key** — injects the six faults; `-WhatIf` |

## 8. Implementation Steps

### Task 1 — Baseline (before injection)

Start diskspd in both guests (`diskspd -c2G -d600 -r -w30 -t2 -o8 -b8K -L C:\io.dat`), then record:
`Get-HealthFault`, `Get-StoragePool S2D* | Select Size, AllocatedSize`, `Get-ClusterNetwork`,
`Get-SmbMultichannelConnection`, `Get-StorageQosFlow | Sort InitiatorIOPS -Descending`, `(Get-SRGroup -ComputerName SRV-SR02).Replicas`.

### Task 2 — Injection (partner)

`.\Invoke-LabHciFault.ps1 -Fault F1,F2,F3,F4` on SRV-S2D01 and `-Fault F5,F6` on SRV-SR01.

### Task 3 — Hunt

Reported symptoms: (a) VM-APP01 latency tripled; (b) cluster dashboard "storage degraded" since the weekend;
(c) the migration team asks why their new volume cannot be extended and the pool shows a warning; (d) DR dashboard red.

Suggested order and evidence:

| Step | Commands |
|---|---|
| Health | `Get-HealthFault`; `Get-StorageScaleUnit \| Select FriendlyName, OperationalStatus`; `Get-VirtualDisk \| Select FriendlyName, HealthStatus, OperationalStatus` |
| Capacity | `Get-StoragePool S2D*`; `Get-VirtualDisk \| Select FriendlyName, ProvisioningType, FootprintOnPool` |
| Network | `Get-ClusterNetwork \| Select Name, Role`; `Get-SmbMultichannelConnection`; perfmon *SMB Client Shares* per interface |
| QoS | `Get-StorageQosPolicy`; `Get-StorageQosFlow \| Select InitiatorName, PolicyId, MinimumIops, MaximumIops, InitiatorIOPS, Status` |
| Replica | `Get-SRGroup`; `(Get-SRGroup -ComputerName SRV-SR02).Replicas`; `Get-SRNetworkConstraint`; `Get-NetAdapter -CimSession SRV-SR02`; `Get-Partition -DriveLetter D` on both; `Get-WinEvent -LogName Microsoft-Windows-StorageReplica/Admin` |

### Task 4 — Fix, prove S1–S5, write S6

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| S1 | `Get-HealthFault`; `Get-VirtualDisk` | Empty; all Healthy/OK |
| S2 | `Get-StoragePool S2D*` | Free ≥ 40 GB raw |
| S3 | `Get-SmbMultichannelConnection` | Storage subnets only |
| S4 | `Get-StorageQosFlow` | VM-APP01 Ok, ≥ 500 IOPS; VM-APP02 ≤ 500 |
| S5 | `Get-SRGroup` and partitions | Replicating, equal sizes, resize disallowed |

## 10. Expected Output

```text
PS> Get-HealthFault | Select FaultType, Reason
FaultType                               Reason
---------                               ------
Microsoft.Health.FaultType.StoragePool.InsufficientReserveCapacity  The storage pool does not have the minimum recommended reserve capacity ...
Microsoft.Health.FaultType.VirtualDisk.Degraded                     Virtual disk has reduced resiliency ...

PS> Get-StorageQosFlow | Select InitiatorName, MinimumIops, MaximumIops, InitiatorIOPS, Status
InitiatorName MinimumIops MaximumIops InitiatorIOPS Status
------------- ----------- ----------- ------------- ------
VM-APP01             2000           0           180 InsufficientThroughput
VM-APP02                0         200            20 Ok
```

(Fault-type strings are representative; read the `Reason` and `RecommendedActions` columns on your system.)

## 11. Troubleshooting Scenarios

<details><summary>Answer key</summary>

| Fault | Evidence | Root cause | Fix | Prevention |
|---|---|---|---|---|
| F1 | Scale unit SRV-S2D02 *In Maintenance Mode*; virtual disks degraded; no repair job | Maintenance mode never disabled after patching | `Get-StorageScaleUnit -FriendlyName SRV-S2D02 \| Disable-StorageMaintenanceMode`; wait for `Get-StorageJob` | Patch runbook / CAU with S2D-aware steps |
| F2 | Health fault *insufficient reserve capacity*; `Scratch` is **Fixed** and consumes most free space | Reserve consumed — a further drive failure could not be repaired in place | Move the data, `Remove-VirtualDisk Scratch` (or recreate it thin and smaller) | Capacity alerting; fixed provisioning only with a plan |
| F3 | SMB1/SMB2 role `None`; multichannel connections between nodes on 10.0.100.x | East-west storage traffic squeezed onto Mgmt | Set roles back to `Cluster` | Change control; network ATC on Azure Local-style deployments |
| F4 | Aggregated policy caps all other VHDX together at 200 IOPS; VM-APP01 minimum 2000 cannot be met (*InsufficientThroughput*) | Policy design | Remove both; create `Critical` (Dedicated, min 500) for VM-APP01 and `Standard` (Dedicated, max 500) for others | Size minimums from measured capacity; never sum minimums above what the pool delivers |
| F5 | `Get-SRNetworkConstraint` lists the REP interface; that adapter is disabled on SRV-SR02; status not replicating | Constraint allows only a dead path | Enable the adapter (or update the constraint with `Set-SRNetworkConstraint` to a working interface) | Monitor SR status; redundant replication NICs in the constraint |
| F6 | Source `D:` 1 GB larger; `AllowVolumeResize True`; SR events about size mismatch | One-sided resize | Grow the destination `D:` by the same amount (resize is allowed while the flag is set), then `Set-SRGroup -AllowVolumeResize $false` on both | Resize procedure: both sides, then reset the flag |

</details>

## 12. Final Solution

Scale units out of maintenance, `Scratch` removed so reserve capacity is restored, SMB1/SMB2 back to *Cluster*, QoS
redesigned (`Critical` and `Standard` dedicated policies), the SR constraint uses a working REP interface and both data
volumes have equal size with resizing disallowed. S1–S6 are met.

## 13. Lessons Learned

- Health Service faults point to most S2D problems — read them first, with the recommended actions.
- Reserve capacity is not "free space to use"; it is the repair budget.
- Cluster network roles decide which network carries storage traffic between nodes.
- Aggregated policies share limits; minimums are promises the pool must be able to keep.
- Storage Replica is strict about paths and sizes; every change needs both sides.

## 14. Cleanup and Reset

```powershell
Get-StorageQosPolicy | Where-Object Name -in 'Shared','GoldMin','Critical','Standard' | Remove-StorageQosPolicy -Confirm:$false
Remove-VirtualDisk -FriendlyName Scratch -Confirm:$false -ErrorAction SilentlyContinue
Stop-VM VM-APP01, VM-APP02 -Force; Remove-VM VM-APP01, VM-APP02 -Force
Enable-NetAdapter -CimSession SRV-SR02 -Name REP -Confirm:$false
```

Then use the cleanup steps of labs 04-05-04 and 04-05-05, or revert all VMs to their pre-lab checkpoints.
