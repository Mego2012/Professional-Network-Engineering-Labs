# Lab 04-05-02 — Highly Available Hyper-V VMs on CSV with Storage QoS

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-05-02-cluster-hyperv-csv` |
| Track / Module | Windows Server — [04-05 Failover Clustering](../../README.md) |
| Level | Intermediate (lab.yaml `level: intermediate`) — integrate clustering with Hyper-V, CSV and Storage QoS |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V (outer host), VMware Workstation with "Virtualize Intel VT-x/EPT" |
| Requirements | Windows Server 2022/2025 Datacenter evaluation (free); final state of [Lab 04-05](../win-lab-04-05-failover-cluster-fs/README.md); physical host with 40+ GB RAM; **nested virtualization** on both cluster nodes; not CML-Free compatible (Windows images, 6 nodes) |
| Exam mapping | Modern: AZ-802 3.1.i HA for Hyper-V VMs, 3.1.c nested virtualization, 5.3.g Storage QoS, 5.3.h NTFS/ReFS — confirm on learn.microsoft.com; Legacy: MCSA 70-740 "Implement failover clustering" |
| Scope | Modern — Windows Server 2022/2025 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Turn two existing cluster nodes into nested Hyper-V hosts with identically named virtual switches.
- Present a new iSCSI LUN, add it to the cluster and convert it to a Cluster Shared Volume (CSV); justify NTFS vs ReFS for CSV on SAN storage.
- Dedicate a cluster network to live migration and exclude the others.
- Create a highly available VM, live- and quick-migrate it, drain a node, and observe automatic failover.
- Control placement with preferred owners, priority and anti-affinity.
- Create dedicated and aggregated Storage QoS policies, assign them to virtual disks and monitor flows.

## 2. Scenario

The file-server cluster from [Lab 04-05](../win-lab-04-05-failover-cluster-fs/README.md) proved itself, and the
application team now wants its VMs to survive host failures and patching too. Corp Example reuses CLU01 as a
Hyper-V cluster. Storage is shared between many VMs, so one batch job must not starve the others: the platform team
introduces Storage QoS tiers (Gold, Bronze). Two application VMs of the same tier must not run on the same node when
both nodes are up.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | NICs | Qty |
|---|---|---|---|---|---|
| DC01 | DC, DNS | Windows Server 2022/2025 | 2 / 2 GB | 1 | 1 |
| SRV-ISCSI01 | iSCSI target (+ LUN CSV1 60 GB) | Windows Server 2022/2025 | 2 / 2 GB | 3 | 1 |
| SRV-CLN01, SRV-CLN02 | Cluster nodes + nested Hyper-V hosts | Windows Server 2022/2025 **Datacenter** | 4 / 8 GB static each | 4 (Mgmt, iSCSI-A, iSCSI-B, Converged) | 2 |
| VM-APP01 | Highly available guest | Windows Server 2022/2025 gen 2 (sysprepped VHDX recommended) | 1 / 1 GB | 1 | 1 |
| LAB-TRUNK | Private switch on the lab host | Hyper-V private virtual switch | — | — | 1 |

Six nodes (plus the physical lab host). **Nested virtualization requirements:** VT-x/EPT or AMD-V/RVI on the lab host,
`ExposeVirtualizationExtensions` and static memory on both node VMs, MAC address spoofing on their `Converged` adapter.
A second guest (`VM-APP02`, optional) is needed only to demonstrate anti-affinity and the Bronze policy.

## 4. Topology

```mermaid
flowchart TB
    subgraph CLU["CLU01 (10.0.100.70)"]
        subgraph N1["SRV-CLN01 — Hyper-V"]
            S1["VM-EXT (on Converged trunk 10,120)<br/>vEthernet LM VLAN 120 10.0.120.71"]
            APP["VM-APP01 (HA role)<br/>VLAN 10 10.0.10.81"]
        end
        subgraph N2["SRV-CLN02 — Hyper-V"]
            S2["VM-EXT (on Converged trunk 10,120)<br/>vEthernet LM VLAN 120 10.0.120.72"]
        end
        CSV[("CSV C:\ClusterStorage\Volume1<br/>Cluster Disk 3 = LUN CSV1<br/>Storage QoS: Gold / Bronze")]
    end
    APP --- S1
    S1 == "Live migration — cluster network LiveMigration (VLAN 120)" === S2
    N1 -- "Mgmt VLAN 100 heartbeat + clients" --- N2
    N1 == "MPIO 110/111" ==> T["SRV-ISCSI01<br/>Data1, Witness, CSV1"]
    N2 == "MPIO 110/111" ==> T
    CSV -.- T
```

## 5. IP Addressing Table

| Object | Network | IPv4 | Notes |
|---|---|---|---|
| DC01 | Mgmt (VLAN 100) | 10.0.100.10/24 | DNS |
| SRV-ISCSI01 | Mgmt / iSCSI-A / iSCSI-B | 10.0.100.50, 10.0.110.50, 10.0.111.50 | Target |
| SRV-CLN01 | Mgmt / iSCSI-A / iSCSI-B / LM | 10.0.100.71, 10.0.110.71, 10.0.111.71, 10.0.120.71 | LM on vEthernet (LM), no gateway |
| SRV-CLN02 | Mgmt / iSCSI-A / iSCSI-B / LM | 10.0.100.72, 10.0.110.72, 10.0.111.72, 10.0.120.72 | |
| CLU01 | Mgmt | 10.0.100.70/24 | Cluster name (from Lab 04-05) |
| VM-APP01 | VLAN 10 | 10.0.10.81/24 | Gateway 10.0.10.1 not present in the lab |
| VM-APP02 (optional) | VLAN 10 | 10.0.10.82/24 | Anti-affinity test |

## 6. VLAN Table

| Hyper-V vSwitch | VLAN | Subnet | Cluster network (role) |
|---|---|---|---|
| LAB-TRUNK | 100 | 10.0.100.0/24 | Mgmt (3 — cluster and client) |
| LAB-TRUNK | 110 | 10.0.110.0/24 | iSCSI-A (0 — none) |
| LAB-TRUNK | 111 | 10.0.111.0/24 | iSCSI-B (0 — none) |
| LAB-TRUNK trunk → VM-EXT | 120 | 10.0.120.0/24 | LiveMigration (1 — cluster only; the only network allowed for live migration) |
| LAB-TRUNK trunk → VM-EXT | 10 | 10.0.10.0/24 | Not a cluster network (VM traffic only, no host vNIC) |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Enable-LabClusterNodeNesting.ps1](scripts/Enable-LabClusterNodeNesting.ps1) | Lab host (nodes off) | Exposed virtualization extensions, static memory, `Converged` trunk NIC with MAC spoofing, checkpoint |
| [scripts/New-LabClusteredVM.ps1](scripts/New-LabClusteredVM.ps1) | SRV-CLN01 | VM-EXT + LM vNIC on both nodes, CSV, live-migration network, HA VM, owners/priority/anti-affinity |
| [scripts/Set-LabStorageQosPolicy.ps1](scripts/Set-LabStorageQosPolicy.ps1) | Any node | Gold (dedicated) and Bronze (aggregated) policies, assignment, flow report |
| [scripts/Remove-LabClusteredVM.ps1](scripts/Remove-LabClusteredVM.ps1) | SRV-CLN01 | Cleanup (section 14) |

## 8. Implementation Steps

**Task 1 — Checkpoint and nesting.** Shut down the nodes cleanly (`Stop-Cluster -Cluster CLU01` from a node, then shut down), take a checkpoint
`Cluster-Built` of all VMs, then on the lab host:

```powershell
.\Enable-LabClusterNodeNesting.ps1 -WhatIf
.\Enable-LabClusterNodeNesting.ps1
Start-VM DC01, SRV-ISCSI01; Start-VM SRV-CLN01, SRV-CLN02
```

**Task 2 — Hyper-V on the nodes (one at a time, keeps the file server online).**

```powershell
Suspend-ClusterNode -Name SRV-CLN02 -Drain -Wait
Install-WindowsFeature -ComputerName SRV-CLN02 -Name Hyper-V -IncludeManagementTools -Restart
Resume-ClusterNode -Name SRV-CLN02 -Failback Immediate
# repeat for SRV-CLN01
```

Rename the new adapter in each node to `Converged` (`Get-NetAdapterAdvancedProperty -DisplayName 'Hyper-V Network Adapter Name'`).

**Task 3 — New LUN for CSV (SRV-ISCSI01).**

```powershell
New-IscsiVirtualDisk -Path E:\iSCSI\CSV1.vhdx -SizeBytes 60GB
Add-IscsiVirtualDiskTargetMapping -TargetName cluster-target -Path E:\iSCSI\CSV1.vhdx
```

On SRV-CLN01: `Update-HostStorageCache`, then initialize the new disk as GPT and format it **NTFS** (label CSV1, no drive letter):
`Get-Disk | Where-Object { $_.BusType -eq 'iSCSI' -and $_.PartitionStyle -eq 'RAW' } | Initialize-Disk -PartitionStyle GPT -PassThru | New-Partition -UseMaximumSize | Format-Volume -FileSystem NTFS -NewFileSystemLabel CSV1`.
Why NTFS: on SAN-backed CSV, ReFS volumes run in *file system redirected mode* (all I/O through the coordinator node); ReFS is the recommended
file system for Storage Spaces Direct CSVs, NTFS for CSVs on traditional SAN/iSCSI LUNs.

**Task 4 — Cluster integration and HA VM (SRV-CLN01).** Copy a sysprepped VHDX to `C:\Templates\WS2022.vhdx` first (optional), then:

```powershell
.\New-LabClusteredVM.ps1 -CsvDiskName 'Cluster Disk 3' -VMName VM-APP01 -VhdTemplate C:\Templates\WS2022.vhdx -WhatIf
.\New-LabClusteredVM.ps1 -CsvDiskName 'Cluster Disk 3' -VMName VM-APP01 -VhdTemplate C:\Templates\WS2022.vhdx
Start-ClusterGroup -Name VM-APP01
```

Use `Get-ClusterResource` to confirm the new disk's name before running the script. Complete OOBE in VM-APP01 and set 10.0.10.81/24.

**Task 5 — Migrations.** Start `ping -t 10.0.10.81` from a VLAN 10 test host (or watch the VM console uptime):

```powershell
Move-ClusterVirtualMachineRole -Name VM-APP01 -Node SRV-CLN02 -MigrationType Live     # no downtime
Move-ClusterVirtualMachineRole -Name VM-APP01 -Node SRV-CLN01 -MigrationType Quick    # saves state, brief outage
Suspend-ClusterNode -Name SRV-CLN01 -Drain -Wait                                       # VM live-migrates away
Resume-ClusterNode -Name SRV-CLN01 -Failback Immediate
```

**Task 6 — Unplanned failover.** On the lab host `Stop-VM -Name <owner node> -TurnOff`. VM-APP01 restarts on the other node (crash-consistent cold start). Note
the time in the FailoverClustering events (1069, 1135, 1205/1201).

**Task 7 — Placement.** Create `VM-APP02` the same way (optional), give it the same anti-affinity class, and start both while both nodes are up — the cluster places them on different nodes. Check `(Get-ClusterGroup VM-APP01).Priority` = 3000 (High): High-priority VMs start first and can preempt Low ones when resources are short.

**Task 8 — Storage QoS.**

```powershell
.\Set-LabStorageQosPolicy.ps1 -GoldVM VM-APP01 -BronzeVM VM-APP02 -WhatIf
.\Set-LabStorageQosPolicy.ps1 -GoldVM VM-APP01 -BronzeVM VM-APP02
```

Run a disk load inside VM-APP01 (for example `diskspd`, downloaded from Microsoft's GitHub, or a large file copy) and watch
`Get-StorageQosFlow | Sort-Object StorageNodeIOPs -Descending | ft InitiatorName, StorageNodeIOPs, Status, PolicyId`. The flow is capped at 1000 normalized IOPS.

## 9. Verification

| Check | Command (any node) | Expected |
|---|---|---|
| Nested | `Get-VMProcessor -VMName SRV-CLN01 \| fl ExposeVirtualizationExtensions` (lab host) | True |
| Switch parity | `Invoke-Command SRV-CLN01,SRV-CLN02 { Get-VMSwitch \| select Name, SwitchType }` | VM-EXT External on both |
| CSV | `Get-ClusterSharedVolume \| ft Name, State, OwnerNode`; `Get-ClusterSharedVolumeState` | Online, StateInfo Direct on both nodes |
| Networks | `Get-ClusterNetwork \| ft Name, Address, Role` | Mgmt 3, iSCSI 0, LiveMigration 1 |
| LM network | `Get-ClusterResourceType 'Virtual Machine' \| Get-ClusterParameter MigrationExcludeNetworks` | IDs of every network except LiveMigration |
| HA role | `Get-ClusterGroup VM-APP01 \| fl OwnerNode, State, Priority, AntiAffinityClassNames` | Online, 3000, AppTier |
| QoS | `Get-StorageQosPolicy`; `Get-StorageQosFlow` | Gold/Bronze Ok; VM-APP01 flow with Gold PolicyId |

## 10. Expected Output

Representative output.

```text
PS C:\> Get-ClusterSharedVolumeState | Format-Table Name, Node, StateInfo, FileSystemRedirectedIOReason

Name           Node      StateInfo FileSystemRedirectedIOReason
----           ----      --------- ----------------------------
Cluster Disk 3 SRV-CLN01    Direct NotFileSystemRedirected
Cluster Disk 3 SRV-CLN02    Direct NotFileSystemRedirected
```

```text
PS C:\> Get-StorageQosPolicy | Format-Table Name, PolicyType, MinimumIops, MaximumIops, Status

Name   PolicyType MinimumIops MaximumIops Status
----   ---------- ----------- ----------- ------
Gold   Dedicated          200        1000 Ok
Bronze Aggregated           0         300 Ok
```

```text
PS C:\> Move-ClusterVirtualMachineRole -Name VM-APP01 -Node SRV-CLN02 -MigrationType Live

Name     OwnerNode State
----     --------- -----
VM-APP01 SRV-CLN02 Online
```

## 11. Troubleshooting Scenarios

**Fault A — Live migration fails: switch name mismatch**

- *Break it:* on SRV-CLN02 `Rename-VMSwitch -Name VM-EXT -NewName VM-External`.
- *Symptoms:* `Move-ClusterVirtualMachineRole -MigrationType Live` fails; the role stays on SRV-CLN01; Hyper-V-VMMS-Admin on SRV-CLN02 reports that the virtual switch the VM is connected to does not exist (21502-class error); unplanned failover starts the VM with a disconnected NIC.
- *Diagnose:* compare `Get-VMSwitch` on both nodes; `Test-Cluster -Include 'Hyper-V Configuration'` warns about switch mismatches.
- *Fix:* rename back to `VM-EXT`. Switch names are the contract between hosts.

**Fault B — CSV in redirected mode**

- *Break it:* on SRV-CLN02 disconnect both iSCSI vNICs on the lab host (`Disconnect-VMNetworkAdapter -VMName SRV-CLN02 -Name iSCSI-A, iSCSI-B`).
- *Symptoms:* VM-APP01 keeps running on SRV-CLN02 but disk I/O is slow; event 5121 (*CSV is no longer directly accessible from this node*).
- *Diagnose:* `Get-ClusterSharedVolumeState` shows `BlockRedirectedIOReason NoDiskConnectivity` for SRV-CLN02 — I/O travels over SMB to the coordinator.
- *Fix:* reconnect the storage paths; for a long outage, live-migrate VMs to a node with direct access.

**Fault C — VM not highly available (created outside the cluster)**

- *Break it:* create `VM-TEST` on SRV-CLN01 local disk `C:\VMs` and do not add it to the cluster.
- *Symptoms:* the VM disappears when SRV-CLN01 fails; it is not listed in `Get-ClusterGroup`; adding it later with `Add-ClusterVirtualMachineRole` fails validation because its storage is not on shared storage.
- *Fix:* move storage to the CSV (`Move-VMStorage -VMName VM-TEST -DestinationStoragePath C:\ClusterStorage\Volume1\VM-TEST`) and then `Add-ClusterVirtualMachineRole -VMName VM-TEST`.

**Fault D — Storage QoS policy shows Status *Insufficient Throughput***

- *Break it:* set Gold minimum higher than the storage can deliver (`Set-StorageQosPolicy -Name Gold -MinimumIops 50000`).
- *Symptoms:* `Get-StorageQosFlow` shows Status *InsufficientThroughput*; reserves cannot be met.
- *Fix:* size minimums to what the storage really delivers; minimums are reservations, maximums are caps.

## 12. Final Solution

- Nodes: nested Hyper-V, `VM-EXT` on `Converged` (trunk 10,120), host vNIC `LM` VLAN 120 (10.0.120.71/72) — [Enable-LabClusterNodeNesting.ps1](scripts/Enable-LabClusterNodeNesting.ps1), [New-LabClusteredVM.ps1](scripts/New-LabClusteredVM.ps1).
- Cluster: `Cluster Disk 3` (LUN CSV1, NTFS) as CSV `C:\ClusterStorage\Volume1`; networks Mgmt (3), iSCSI-A/B (0), LiveMigration (1, only LM network).
- Role `VM-APP01` on the CSV, preferred owners SRV-CLN01, SRV-CLN02, priority High, anti-affinity class `AppTier`.
- Storage QoS: Gold (dedicated 200–1000 IOPS) on VM-APP01, Bronze (aggregated max 300) on VM-APP02 — [Set-LabStorageQosPolicy.ps1](scripts/Set-LabStorageQosPolicy.ps1).

## 13. Lessons Learned

- HA for VMs = VM files on shared storage (CSV) + the VM configured as a cluster role; a VM on local disk is not protected.
- Identical switch names, processor compatibility and a dedicated LM network are the preconditions for live migration.
- Live migration moves a running VM without downtime; quick migration saves state; an unplanned failure means a cold restart.
- On SAN/iSCSI CSVs use NTFS; ReFS forces redirected I/O there (ReFS is for S2D).
- Storage QoS: dedicated policies are per disk, aggregated policies are shared; monitor flows before setting minimums.
- Placement controls (preferred owners, priority, anti-affinity) turn "it fails over" into "it fails over to the right place".

## 14. Cleanup and Reset

1. **Fastest:** shut down all VMs and revert to `Cluster-Built` on the lab host:
   `Restore-VMCheckpoint -VMName DC01, SRV-ISCSI01, SRV-CLN01, SRV-CLN02 -Name Cluster-Built -Confirm:$false`
   (this also removes nesting and the `Converged` NIC; delete the `Before-HyperV` checkpoints afterwards).
2. **Script removal:** on SRV-CLN01 `.\Remove-LabClusteredVM.ps1 -RemoveCsv -RemoveSwitch -WhatIf`, then without `-WhatIf`
   (repeat with `-VMName VM-APP02` if you created it). Then on SRV-ISCSI01
   `Remove-IscsiVirtualDiskTargetMapping -TargetName cluster-target -Path E:\iSCSI\CSV1.vhdx; Remove-IscsiVirtualDisk -Path E:\iSCSI\CSV1.vhdx` and delete the file.
3. Optional: uninstall Hyper-V node by node (drain, `Uninstall-WindowsFeature Hyper-V -Restart`, resume) and on the lab host
   remove the `Converged` adapter and set `-ExposeVirtualizationExtensions $false` with the VMs off.
