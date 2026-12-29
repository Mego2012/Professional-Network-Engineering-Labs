# Lab 04-05-04 — Storage Spaces Direct Basics: Two-Node Nested Cluster, File Share Witness, Mirror CSV, SMB Multichannel/SMB Direct Checks and Storage QoS

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-05-04-s2d-smb-direct-and-storage-qos` |
| Track / Module | Windows Server — [04-05 Failover Clustering](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) |
| Difficulty | Intermediate (first S2D build) |
| Estimated time | 150 minutes |
| Platforms | Hyper-V with nested virtualization |
| Requirements | Windows Server 2025 Datacenter evaluation x3; 32 GB host RAM — section 3 |
| Exam mapping | AZ-802 5.3.c, 5.3.f, 5.3.g (confirm on learn.microsoft.com); legacy 70-740 |
| Scope | Modern — Windows Server 2025 Datacenter |
| Validation status | Static review — not executed on a hypervisor; outputs are representative |

## 1. Objective

- Prepare nodes and drives for S2D and read a validation report for S2D-specific warnings.
- Create a two-node cluster with a **file share witness** and correct cluster network roles.
- Enable S2D, inspect the pool, cache decision and physical disks, and create a **two-way mirror** `CSVFS_ReFS` volume.
- Observe east-west traffic: SMB Multichannel across two storage networks and the RDMA capability of each interface (SMB Direct).
- Create a **Storage QoS** policy and see per-VHDX flows on the S2D volume.

## 2. Scenario

A branch wants two small hyperconverged servers instead of a SAN. Before ordering hardware, the infrastructure team
builds the design with nested VMs to learn the S2D workflow, the witness requirement of two-node clusters, and what
"SMB Direct ready" looks like in PowerShell.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS, witness share `\\DC01\Witness` | Windows Server 2025 Datacenter evaluation | 2 / 4 GB | 1 |
| SRV-S2D01 / SRV-S2D02 | S2D nodes, nested Hyper-V | Windows Server 2025 Datacenter, 3 vNICs, 4 x 20 GB VHDX (SCSI) | 4 / 10 GB each | 2 |

**Requirements (lab.yaml `requirements`):**

- Windows Server 2025 **Datacenter** evaluation (180-day, free) x3 — S2D is a Datacenter feature.
- Hyper-V host with nested virtualization, 32+ GB RAM, ~200 GB free.
- Eight 20 GB dynamic VHDX (four per node) on the SCSI controller; switches `MGMT-SW` (internal), `SMB1-SW`, `SMB2-SW` (private).

Host preparation (per node, VM off):

```powershell
Set-VMProcessor -VMName SRV-S2D01 -ExposeVirtualizationExtensions $true
Set-VMMemory -VMName SRV-S2D01 -DynamicMemoryEnabled $false -StartupBytes 10GB
1..4 | ForEach-Object { $p = "D:\Lab\S2D01-d$_.vhdx"; New-VHD $p -SizeBytes 20GB -Dynamic | Out-Null; Add-VMHardDiskDrive -VMName SRV-S2D01 -ControllerType SCSI -Path $p }
Get-VMNetworkAdapter -VMName SRV-S2D01 | Set-VMNetworkAdapter -MacAddressSpoofing On
```

## 4. Topology

```mermaid
flowchart LR
    DC["DC01 10.0.100.10<br/>\\\\DC01\\Witness"] --- M["MGMT-SW 10.0.100.0/24"]
    M --- N1["SRV-S2D01<br/>Mgmt .81"]
    M --- N2["SRV-S2D02<br/>Mgmt .82"]
    N1 -- "SMB1 10.0.130.81 ↔ .82" --- N2
    N1 -- "SMB2 10.0.131.81 ↔ .82" --- N2
    CL["CLU-S2D 10.0.100.80<br/>pool 'S2D on CLU-S2D'<br/>Vol01 two-way mirror CSVFS_ReFS"] -.- N1 & N2
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Cluster network role |
|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | — |
| SRV-S2D01 | Mgmt / SMB1 / SMB2 | 10.0.100.81 / 10.0.130.81 / 10.0.131.81 (/24) | ClusterAndClient / Cluster / Cluster |
| SRV-S2D02 | Mgmt / SMB1 / SMB2 | 10.0.100.82 / 10.0.130.82 / 10.0.131.82 (/24) | ClusterAndClient / Cluster / Cluster |
| CLU-S2D | Cluster IP | 10.0.100.80/24 | — |

Only the Mgmt adapters have a default gateway/DNS registration; storage adapters: no gateway, *Register in DNS* off.

## 6. VLAN Table

| Segment | Subnet | Purpose |
|---|---|---|
| MGMT-SW | 10.0.100.0/24 | Management, client access, cluster heartbeat |
| SMB1-SW | 10.0.130.0/24 | Storage (east-west) path 1 |
| SMB2-SW | 10.0.131.0/24 | Storage (east-west) path 2 |

On physical hardware the two storage networks would be VLANs on RDMA NICs or on a SET switch; here they are two private switches.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/New-LabS2DCluster.ps1](scripts/New-LabS2DCluster.ps1) | SRV-S2D01 | Validation, cluster with file share witness, network roles, `Enable-ClusterS2D`, mirror volume; `-WhatIf` |

## 8. Implementation Steps

### Task 1 — Node preparation (both nodes)

```powershell
Install-WindowsFeature Failover-Clustering, Hyper-V, FS-FileServer, Data-Center-Bridging -IncludeManagementTools -Restart
Rename-NetAdapter -Name 'Ethernet' -NewName Mgmt; Rename-NetAdapter 'Ethernet 2' SMB1; Rename-NetAdapter 'Ethernet 3' SMB2
New-NetIPAddress -InterfaceAlias SMB1 -IPAddress 10.0.130.81 -PrefixLength 24; Set-DnsClient -InterfaceAlias SMB1 -RegisterThisConnectionsAddress $false
New-NetIPAddress -InterfaceAlias SMB2 -IPAddress 10.0.131.81 -PrefixLength 24; Set-DnsClient -InterfaceAlias SMB2 -RegisterThisConnectionsAddress $false
Get-PhysicalDisk -CanPool $true | Select-Object FriendlyName, MediaType, Size, BusType
```

The four data disks must show `CanPool True`. If a disk was used before, clear it (lab disks only:
`Get-Disk | Where-Object { $_.Number -ne 0 -and -not $_.IsBoot } | Clear-Disk -RemoveData -RemoveOEM -Confirm:$false`).

### Task 2 — Witness share (DC01)

```powershell
New-Item C:\Witness -ItemType Directory
New-SmbShare -Name Witness -Path C:\Witness -FullAccess 'CORP\CLU-S2D$', 'CORP\Domain Admins'   # create after the CNO exists, or grant later
```

Grant NTFS Full Control on `C:\Witness` to the CNO `CLU-S2D$` once the cluster exists.

### Task 3 — Cluster and S2D

```powershell
.\New-LabS2DCluster.ps1 -WhatIf
.\New-LabS2DCluster.ps1
```

Look at what S2D decided:

```powershell
Get-StoragePool -FriendlyName 'S2D*' | Select-Object FriendlyName, Size, AllocatedSize, HealthStatus
Get-PhysicalDisk | Sort-Object DeviceId | Select-Object DeviceId, FriendlyName, MediaType, Usage, HealthStatus
Get-ClusterStorageSpacesDirect | Select-Object State, CacheState, CacheModeSSD, CacheModeHDD
Get-StorageFaultDomain -Type StorageScaleUnit
```

All drives have the same media type in a nested lab, so there is **no cache** — all drives are capacity.

### Task 4 — Volume health and a repair job

```powershell
Get-VirtualDisk Vol01 | Select-Object FriendlyName, ResiliencySettingName, NumberOfDataCopies, FootprintOnPool, Size
Get-ClusterSharedVolume | Select-Object Name, State, @{n='Path';e={$_.SharedVolumeInfo.FriendlyVolumeName}}
Suspend-ClusterNode SRV-S2D02 -Drain -Wait; Restart-Computer SRV-S2D02 -Wait -For PowerShell -Force
Get-VirtualDisk Vol01 | Select-Object HealthStatus, OperationalStatus     # Degraded while the node is down
Resume-ClusterNode SRV-S2D02 -Failback Immediate
Get-StorageJob                                                            # Repair runs until the copy is in sync
```

Never take the second node down before `Get-StorageJob` is empty — a two-way mirror tolerates one failure only.

### Task 5 — SMB Multichannel and SMB Direct readiness

```powershell
Get-NetAdapterRdma
Get-SmbClientNetworkInterface | Select-Object FriendlyName, RdmaCapable, RssCapable, Speed
Get-SmbMultichannelConnection | Select-Object ServerName, ClientIpAddress, ServerIpAddress, ClientRdmaCapable
Get-NetQosPolicy; Get-NetQosFlowControl
```

In nested VMs `RdmaCapable` is `False`, so S2D uses SMB Multichannel over both SMB networks without RDMA. Write down
the DCB lines you would add for **RoCE** hardware (module README, *SMB Direct* section) and why **iWARP** would not need
them — they are configured for real in lab 04-05-06 as a review exercise.

### Task 6 — Storage QoS on the S2D volume

```powershell
$csv = (Get-ClusterSharedVolume).SharedVolumeInfo.FriendlyVolumeName
New-VHD "$csv\qos-test.vhdx" -SizeBytes 10GB -Dynamic | Out-Null
New-VM -Name VM-QOS01 -Generation 2 -MemoryStartupBytes 1GB -VHDPath "$csv\qos-test.vhdx" -Path $csv | Out-Null
$silver = New-StorageQosPolicy -Name Silver -PolicyType Dedicated -MinimumIops 100 -MaximumIops 500
Get-VM VM-QOS01 | Get-VMHardDiskDrive | Set-VMHardDiskDrive -QoSPolicyID $silver.PolicyId
Start-VM VM-QOS01
Get-StorageQosFlow | Select-Object InitiatorName, FilePath, InitiatorIOPS, StorageNodeIOPS, Status
```

The VM has no operating system — its boot attempts are enough to create a flow. Add a guest OS if you want to drive
load with `diskspd`.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Quorum | `Get-ClusterQuorum` | File share witness `\\DC01\Witness` |
| Networks | `Get-ClusterNetwork \| Select Name, Role, Address` | Mgmt ClusterAndClient; SMB1/SMB2 Cluster |
| S2D state | `Get-ClusterStorageSpacesDirect` | State Enabled |
| Pool | `Get-StoragePool S2D*` | Healthy, 8 disks |
| Volume | `Get-VirtualDisk Vol01` | Mirror, 2 data copies, Healthy/OK |
| Health | `Get-HealthFault` | Empty |
| Multichannel | `Get-SmbMultichannelConnection` | Connections on 10.0.130.x and 10.0.131.x |
| QoS | `Get-StorageQosFlow` | Flow for `qos-test.vhdx` with policy Silver, Status Ok |

## 10. Expected Output

```text
PS> Get-VirtualDisk Vol01 | Select FriendlyName, ResiliencySettingName, NumberOfDataCopies, HealthStatus, OperationalStatus
FriendlyName ResiliencySettingName NumberOfDataCopies HealthStatus OperationalStatus
------------ --------------------- ------------------ ------------ -----------------
Vol01        Mirror                                 2 Healthy      OK

PS> Get-SmbClientNetworkInterface | Select FriendlyName, RdmaCapable, RssCapable
FriendlyName RdmaCapable RssCapable
------------ ----------- ----------
Mgmt               False       True
SMB1               False       True
SMB2               False       True
```

## 11. Troubleshooting Scenarios

| # | How to break it | Symptom | Diagnose | Root cause | Fix |
|---|---|---|---|---|---|
| 1 | Leave one VHDX initialised with a partition | `Enable-ClusterS2D` claims fewer disks; validation warns *disk not eligible* | `Get-PhysicalDisk -CanPool $false \| Select FriendlyName, CannotPoolReason` | Disk not empty | Clear the lab disk, rerun |
| 2 | Remove NTFS rights for `CLU-S2D$` on `C:\Witness` | Witness resource failed (event 1069); quorum has only 2 votes | `Get-ClusterResource 'File Share Witness'` | CNO cannot write to the witness | Restore rights, bring the resource online |
| 3 | Set SMB2 network role to `None` | Multichannel shows only SMB1 paths | `Get-ClusterNetwork`, `Get-SmbMultichannelConnection` | Network excluded from cluster use | Role `Cluster` |

## 12. Final Solution

CLU-S2D (10.0.100.80) with file share witness, Mgmt as client network and SMB1/SMB2 as cluster-only storage networks;
S2D enabled with an eight-disk pool, `Vol01` two-way mirror `CSVFS_ReFS` healthy; SMB Multichannel uses both storage
networks (no RDMA in nested VMs, documented); policy `Silver` (Dedicated, 100–500 IOPS) applied to `qos-test.vhdx`.

## 13. Lessons Learned

- Two-node S2D always needs a file share or cloud witness — there is no shared disk.
- Media types decide the cache; identical virtual disks mean an all-capacity pool.
- Repairs run after every node reboot: wait for `Get-StorageJob` before the next maintenance step.
- "SMB Direct ready" is a property of NIC, driver and (for RoCE) switch configuration — verify it, do not assume it.
- Storage QoS policies are cluster objects; flows show whether minimums are met.

## 14. Cleanup and Reset

```powershell
Stop-VM VM-QOS01 -Force; Remove-VM VM-QOS01 -Force; Remove-StorageQosPolicy -Name Silver
Remove-VirtualDisk Vol01 -Confirm:$false            # after removing it from CSV (Remove-ClusterSharedVolume)
Disable-ClusterStorageSpacesDirect -Confirm:$false
Remove-Cluster CLU-S2D -Force -CleanupAD
```

Then clear the data VHDX on each node (`Clear-Disk`) or simply delete the node VMs and their VHDX files on the host,
and remove `\\DC01\Witness`. Reverting to pre-lab checkpoints is the quickest reset.
