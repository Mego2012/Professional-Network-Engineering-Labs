# Lab 04-05 — Two-Node File Server Cluster with Disk Witness and CAU

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-05-failover-cluster-fs` |
| Track / Module | Windows Server — [04-05 Failover Clustering](../../README.md) |
| Level | Fundamentals (lab.yaml `level: fundamentals`) — build a validated two-node cluster and its first role from a clean start |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2022/2025 evaluation (free), Windows 11 Enterprise evaluation (free); iSCSI LUNs from lab 04-03; not CML-Free compatible |
| Exam mapping | Modern: AZ-802 implement and manage high availability (failover clustering) — confirm on learn.microsoft.com; Legacy: MCSA 70-740 "Implement failover clustering" |
| Scope | Modern — Windows Server 2022/2025 |
| Validation status | Static review — scripts not executed |

## 1. Objective

- Validate two iSCSI-connected nodes and create cluster `CLU01` with a static IP and correct network roles.
- Configure a disk witness and verify vote distribution with dynamic quorum.
- Deploy a *File Server for general use* role `FS-CLU01` with a continuously available, ABE-enabled share.
- Perform planned failover (move, drain/resume) and unplanned failover (power-off) with a client copy in progress.
- Break and recover quorum, and configure Cluster-Aware Updating in self-updating mode.

## 2. Scenario

Department shares on a single file server caused outages during every patch
cycle. Corp Example builds a two-node cluster on the iSCSI storage prepared in
[Lab 04-03](../../../03-iscsi-storage/labs/win-lab-04-03-iscsi-mpio/README.md).
Users must keep working while a node is patched or fails, and patching should be
automated monthly.

## 3. Required Devices

| Device | Role | Image | NICs | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS | Windows Server 2022/2025 | 1 | 1 |
| SRV-ISCSI01 | iSCSI target (Data1 40 GB, Witness 1 GB) | Windows Server 2022/2025 | 3 | 1 |
| SRV-CLN01, SRV-CLN02 | Cluster nodes | Windows Server 2022/2025 | 3 each (Mgmt, iSCSI-A, iSCSI-B) | 2 |
| CL01 | SMB client | Windows 11 | 1 | 1 |

Both nodes must already have MPIO sessions to `cluster-target` (run `Connect-LabIscsiInitiator.ps1` on SRV-CLN02 too). The cluster OU `OU=Clusters,DC=corp,DC=example,DC=com` exists.

## 4. Topology

```mermaid
flowchart TB
    CL01["CL01<br/>10.0.100.50"] -- "SMB 3 CA<br/>\\\\FS-CLU01\\Shared" --> FS
    subgraph CLU["Cluster CLU01 — 10.0.100.70"]
        N1["SRV-CLN01<br/>10.0.100.71"]
        N2["SRV-CLN02<br/>10.0.100.72"]
        FS["Role FS-CLU01<br/>10.0.100.75<br/>Cluster Disk 1 (F:)"]
    end
    N1 -- "heartbeat UDP 3343 (VLAN 100)" --- N2
    N1 == "MPIO VLAN 110/111" ==> T["SRV-ISCSI01<br/>Data1 + Witness LUNs"]
    N2 == "MPIO VLAN 110/111" ==> T
    DC01["DC01 10.0.100.10<br/>CNO / VCO in OU=Clusters"] --- CLU
```

## 5. IP Addressing Table

| Object | Network | IPv4 | Notes |
|---|---|---|---|
| DC01 | Mgmt | 10.0.100.10/24 | DNS |
| SRV-ISCSI01 | Mgmt / iSCSI-A / iSCSI-B | 10.0.100.50, 10.0.110.50, 10.0.111.50 | Target |
| SRV-CLN01 | Mgmt / iSCSI-A / iSCSI-B | 10.0.100.71, 10.0.110.71, 10.0.111.71 | Node 1 |
| SRV-CLN02 | Mgmt / iSCSI-A / iSCSI-B | 10.0.100.72, 10.0.110.72, 10.0.111.72 | Node 2 |
| CLU01 (CNO) | Mgmt | 10.0.100.70/24 | Cluster name |
| FS-CLU01 (VCO) | Mgmt | 10.0.100.75/24 | File server role |
| CL01 | Mgmt | 10.0.100.50/24 | Client |

## 6. VLAN Table

| Hyper-V vSwitch | VLAN | Subnet | Cluster network role |
|---|---|---|---|
| LAB-TRUNK | 100 | 10.0.100.0/24 | 3 — Cluster and client |
| LAB-TRUNK | 110 | 10.0.110.0/24 | 0 — None (iSCSI path A) |
| LAB-TRUNK | 111 | 10.0.111.0/24 | 0 — None (iSCSI path B) |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/New-LabFileCluster.ps1](scripts/New-LabFileCluster.ps1) | SRV-CLN01 | Feature install on both nodes, CNO OU permission, validation, cluster, disks, network roles, witness, file server role, CA share |
| [scripts/Set-LabClusterUpdating.ps1](scripts/Set-LabClusterUpdating.ps1) | SRV-CLN01 or management host | CAU self-updating role, scan, last-report summary |
| [scripts/Get-LabClusterHealth.ps1](scripts/Get-LabClusterHealth.ps1) | Any node | Nodes, votes, quorum, networks, groups, recent cluster events, optional cluster log |

## 8. Implementation Steps

**Task 1 — Prepare storage.** On SRV-CLN01 only, make sure Data1 is formatted NTFS (label Data1) with drive letter **F:** (`Set-Partition -DriveLetter E -NewDriveLetter F` if needed) and Witness is initialized GPT with an NTFS partition and no drive letter. On SRV-CLN02 leave both disks offline.

**Task 2 — Build the cluster.**

```powershell
.\New-LabFileCluster.ps1 -Node SRV-CLN01,SRV-CLN02 -ClusterName CLU01 -ClusterIP 10.0.100.70 `
    -RoleName FS-CLU01 -RoleIP 10.0.100.75 -ClusterOU 'OU=Clusters,DC=corp,DC=example,DC=com' -WhatIf
.\New-LabFileCluster.ps1 -Node SRV-CLN01,SRV-CLN02 -ClusterName CLU01 -ClusterIP 10.0.100.70 `
    -RoleName FS-CLU01 -RoleIP 10.0.100.75 -ClusterOU 'OU=Clusters,DC=corp,DC=example,DC=com'
```

The script stops if validation reports *Failed*; read `C:\Reports\Validate-CLU01.htm`. It assigns the smallest clustered disk as disk witness and the largest to the file server role.

**Task 3 — Client test.** On CL01 map `\\FS-CLU01\Shared`, start copying a 2 GB file, and from SRV-CLN02 run `Move-ClusterGroup -Name FS-CLU01 -Node SRV-CLN02`. The copy pauses briefly and continues (SMB transparent failover).

**Task 4 — Drain.** `Suspend-ClusterNode -Name SRV-CLN02 -Drain -Wait`, observe the role on SRV-CLN01, then `Resume-ClusterNode -Name SRV-CLN02 -Failback Immediate`.

**Task 5 — Unplanned failover.** Turn off the VM that owns FS-CLU01 (`Stop-VM -TurnOff` on the host). Within ~10–20 s the role is online on the other node; event 1135 is logged.

**Task 6 — CAU.** `.\Set-LabClusterUpdating.ps1 -ClusterName CLU01 -WhatIf`, then without `-WhatIf`. Use WSUS from [Lab 04-06](../../../06-backup-and-wsus/labs/win-lab-04-06-wsus-and-backup/README.md) as the update source if available.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Nodes / votes | `Get-ClusterNode \| ft Name,State,NodeWeight,DynamicWeight` | Both Up, weight 1 |
| Quorum | `Get-ClusterQuorum \| fl QuorumResource` | Cluster Disk 2 (witness) |
| Networks | `Get-ClusterNetwork \| ft Name,Address,Role` | 10.0.100.0 role ClusterAndClient; 10.0.110/111 None |
| Role | `Get-ClusterGroup FS-CLU01` | Online |
| Share | `Get-SmbShare -ScopeName FS-CLU01 \| ft Name,Path,ContinuouslyAvailable,FolderEnumerationMode` | Shared, True, AccessBased |
| Client | `Get-SmbConnection -ServerName FS-CLU01 \| fl Dialect,ContinuouslyAvailable` | 3.1.1, True |
| CAU | `Get-CauClusterRole -ClusterName CLU01` | Schedule present |

## 10. Expected Output

Representative output.

```text
PS C:\> Get-ClusterNode | Format-Table Name, State, NodeWeight, DynamicWeight

Name      State NodeWeight DynamicWeight
----      ----- ---------- -------------
SRV-CLN01 Up             1             1
SRV-CLN02 Up             1             1

PS C:\> Get-ClusterQuorum
Cluster QuorumResource
------- --------------
CLU01   Cluster Disk 2

PS C:\> Get-ClusterGroup

Name              OwnerNode State
----              --------- -----
Available Storage SRV-CLN01 Offline
Cluster Group     SRV-CLN01 Online
FS-CLU01          SRV-CLN02 Online
```

```text
Log Name: System   Source: Microsoft-Windows-FailoverClustering   Event ID: 1135
Cluster node 'SRV-CLN01' was removed from the active failover cluster membership. The Cluster service on this
node may have stopped. This could also be due to the node having lost communication with other active nodes ...
```

## 11. Troubleshooting Scenarios

**Fault A — Cluster quorum loss**

- *Break it:* make the witness unavailable by disconnecting both iSCSI vNICs of SRV-ISCSI01 on the host (`Disconnect-VMNetworkAdapter -VMName SRV-ISCSI01 -Name iSCSI-A,iSCSI-B`), then turn off SRV-CLN01 abruptly (`Stop-VM SRV-CLN01 -TurnOff`).
- *Symptoms:* with dynamic quorum the cluster may survive the first failure only if SRV-CLN02 held the dynamic vote; otherwise the Cluster service on SRV-CLN02 stops, FS-CLU01 goes offline, event **1177** ("quorum was lost") and **1135** are logged; Failover Cluster Manager cannot connect to CLU01.
- *Diagnose:* `Get-ClusterNode -Cluster SRV-CLN02` fails; `Get-WinEvent -FilterHashtable @{LogName='System';Id=1177,1135}`; `Get-ClusterLog -Node SRV-CLN02 -TimeSpan 15` shows "quorum lost" and vote calculations.
- *Root cause:* only 1 of 3 votes remained online (node 2) — less than a majority.
- *Fix (preferred):* restore the witness storage path and start SRV-CLN01. *Disaster-recovery only:* `Start-ClusterNode -Name SRV-CLN02 -FixQuorum`, then when SRV-CLN01 returns start it normally (it joins the forced partition); never force quorum on two partitions.

**Fault B — CNO cannot create the client access point**

- *Break it:* before Task 2, remove *Create Computer objects* for the CNO on `OU=Clusters` (or create the cluster in an OU where only Domain Admins can create objects, then add the role as a non-admin).
- *Symptoms:* `Add-ClusterFileServerRole` fails; resource *Name: FS-CLU01* fails with event **1194** ("Cluster network name resource failed to create its associated computer object in domain…").
- *Diagnose:* event text includes the AD error (access denied); `Get-ADComputer FS-CLU01` returns nothing.
- *Fix:* grant the CNO `CLU01$` *Create Computer objects* on the OU (the script does this) or pre-stage `FS-CLU01` disabled with Full Control for `CLU01$`; bring the resource online.

**Fault C — iSCSI networks used for cluster communication**

- *Break it:* `(Get-ClusterNetwork 'Cluster Network 2').Role = 3`.
- *Symptoms:* the role's IP could be offered on a storage subnet in the wizard; heavy copy traffic causes heartbeat delays and spurious 1135 events.
- *Fix:* set storage networks to `Role = 0`.

**Fault D — Failover threshold exceeded**

- *Symptoms:* after several quick failures FS-CLU01 stays offline (event 1254).
- *Fix:* fix the underlying resource, then `Start-ClusterGroup FS-CLU01`; review `FailoverThreshold`/`FailoverPeriod`.

## 12. Final Solution

- Cluster `CLU01` (10.0.100.70) with SRV-CLN01/02, storage networks role 0, disk witness `Cluster Disk 2`, role `FS-CLU01` (10.0.100.75) on `Cluster Disk 1` with share `Shared` (continuously available, ABE) — [New-LabFileCluster.ps1](scripts/New-LabFileCluster.ps1).
- CAU self-updating role scheduled monthly with `RequireAllNodesOnline` — [Set-LabClusterUpdating.ps1](scripts/Set-LabClusterUpdating.ps1).
- Health checks with [Get-LabClusterHealth.ps1](scripts/Get-LabClusterHealth.ps1).

## 13. Lessons Learned

- Validation is mandatory for a supported cluster; fix storage (MPIO, presentation) before creating it.
- Always configure a witness; dynamic quorum improves survivability but does not replace a tiebreaker.
- Give the CNO the AD permissions it needs up front, or pre-stage VCOs.
- Mark storage networks as role 0 so heartbeats and client traffic stay on the management network.
- Continuous availability makes failovers transparent to SMB 3 clients; test with a copy in progress.
- CAU turns patching into a routine operation; schedule it after WSUS approvals.

> **ملاحظة:** الأمر `Start-ClusterNode -FixQuorum` للطوارئ فقط؛ استخدامه على جزأين من العنقود في نفس الوقت يسبب split brain.

## 14. Cleanup and Reset

The intermediate and advanced labs of this module ([04-05-02](../win-lab-04-05-02-cluster-hyperv-csv/README.md), [04-05-03](../win-lab-04-05-03-cluster-failure-recovery/README.md)) start from this lab's final state; take a checkpoint `Cluster-Built` of all VMs before resetting.

1. **Fastest — revert checkpoints** on the lab host (VMs off): `Restore-VMCheckpoint -VMName DC01, SRV-ISCSI01, SRV-CLN01, SRV-CLN02, CL01 -Name Baseline -Confirm:$false`. Because the cluster's computer objects live in AD, revert DC01 too or remove them manually (step 4).
2. **Remove CAU:** `Remove-CauClusterRole -ClusterName CLU01 -Force`.
3. **Destroy the cluster** (from a node, after copying any data you need off F:):

   ```powershell
   Remove-ClusterGroup -Name FS-CLU01 -RemoveResources -Force
   Remove-Cluster -Cluster CLU01 -CleanupAD -Force          # removes the cluster and disables/deletes the CNO
   Get-ClusterNode -ErrorAction SilentlyContinue             # should fail on both nodes
   Clear-ClusterNode -Name SRV-CLN02 -Force                  # only if a node still reports cluster membership
   ```

4. **AD and DNS:** on DC01 delete the computer objects `CLU01` and `FS-CLU01` from `OU=Clusters` if they remain, and their A records (`Remove-DnsServerResourceRecord -ZoneName corp.example.com -Name FS-CLU01 -RRType A -Force`). Remove the CNO's *Create Computer objects* ACE from the OU.
5. **Storage:** the iSCSI disks keep the cluster data. To reuse them, bring them online on one node and run `Clear-Disk -Number <n> -RemoveData -Confirm:$false`, or reset the target as described in [Lab 04-03 section 14](../../../03-iscsi-storage/labs/win-lab-04-03-iscsi-mpio/README.md#14-cleanup-and-reset).
6. Optional: `Uninstall-WindowsFeature Failover-Clustering, FS-FileServer -IncludeManagementTools` on both nodes and restart.
