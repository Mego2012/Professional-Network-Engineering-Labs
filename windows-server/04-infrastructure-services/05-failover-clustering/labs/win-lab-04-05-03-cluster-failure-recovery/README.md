# Lab 04-05-03 — Cluster Failure Scenarios: Partition, Quorum Loss, Eviction and Witness Recovery

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-05-03-cluster-failure-recovery` |
| Track / Module | Windows Server — [04-05 Failover Clustering](../../README.md) |
| Level | Advanced (lab.yaml `level: advanced`) — failure handling and recovery with evidence |
| Difficulty | Expert |
| Estimated time | 180 minutes |
| Platforms | Hyper-V lab host (the failure script uses Hyper-V cmdlets); GNS3 (via tools/gns3_lab.py), VMware Workstation or VirtualBox with the equivalent manual "disconnect NIC / power off" actions |
| Requirements | Windows Server 2022/2025 evaluation (free); Windows 11 Enterprise evaluation (free); final state of [Lab 04-05](../win-lab-04-05-failover-cluster-fs/README.md); no nested virtualization; not CML-Free compatible (Windows images, 6 nodes) |
| Exam mapping | Modern: AZ-802 7.1.e manage event logs, 7.2.a troubleshoot connectivity, 7.2.h troubleshoot storage — confirm on learn.microsoft.com; Legacy: MCSA 70-740 "Implement failover clustering" |
| Scope | Modern — Windows Server 2022/2025 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Add a redundant cluster-only network and prove that losing one network does not cost membership.
- Trigger a full network partition and explain, from the cluster log, which side survived and why.
- Lose the disk witness and a node, recognise quorum loss (events 1135/1177), and recover with forced quorum without creating split brain.
- Recover from an accidental node eviction (`Remove-ClusterNode`) and restore possible owners.
- Replace the disk witness with a file share witness and verify dynamic quorum weights.
- Use `Get-ClusterLog`, the FailoverClustering event channels and `Test-Cluster` as the primary evidence sources.

## 2. Scenario

The two-node file-server cluster from [Lab 04-05](../win-lab-04-05-failover-cluster-fs/README.md) survived routine
failovers, but the operations team has never practised real incidents. During a DR rehearsal you will play
"chaos engineer" and "incident responder" in turn: break the cluster in realistic ways from the hypervisor, collect
evidence before touching anything, restore service, and write a recovery runbook. A management decision at the end of
the exercise: move to a file share witness so the quorum tiebreaker no longer depends on the same iSCSI target as the
data.

## 3. Required Devices

| Device | Role | Image | NICs | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS, host of the file share witness | Windows Server 2022/2025 | 1 | 1 |
| SRV-ISCSI01 | iSCSI target (Data1, Witness) | Windows Server 2022/2025 | 3 | 1 |
| SRV-CLN01, SRV-CLN02 | Cluster nodes (CLU01, role FS-CLU01) | Windows Server 2022/2025 | 4 each (Mgmt, Heartbeat, iSCSI-A, iSCSI-B) | 2 |
| CL01 | SMB client | Windows 11 Enterprise evaluation | 1 | 1 |
| LAB-TRUNK | Private switch | Hyper-V private virtual switch | — | 1 |

Six nodes; no nested virtualization. CL01 uses **10.0.100.101** in this lab (Lab 04-05 used .50, which collides with SRV-ISCSI01's management address).
The lab host must be able to run [Invoke-LabClusterFailure.ps1](scripts/Invoke-LabClusterFailure.ps1); on non-Hyper-V platforms perform the same actions by disconnecting NICs / powering off in the GUI.

## 4. Topology

```mermaid
flowchart TB
    CL01["CL01 10.0.100.101<br/>\\\\FS-CLU01\\Shared"] --> FS
    subgraph CLU["CLU01 10.0.100.70 — votes: node1, node2, witness"]
        N1["SRV-CLN01<br/>Mgmt 10.0.100.71<br/>Heartbeat 10.0.130.71"]
        N2["SRV-CLN02<br/>Mgmt 10.0.100.72<br/>Heartbeat 10.0.130.72"]
        FS["FS-CLU01 10.0.100.75<br/>Cluster Disk 1"]
    end
    N1 -- "Mgmt VLAN 100 (role 3)" --- N2
    N1 -- "Heartbeat VLAN 130 (role 1)" --- N2
    N1 == "iSCSI 110/111" ==> T["SRV-ISCSI01<br/>Data1 + disk witness"]
    N2 == "iSCSI 110/111" ==> T
    DC01["DC01 10.0.100.10<br/>\\\\DC01\\CLU01-FSW (final witness)"] -.-> CLU
```

## 5. IP Addressing Table

| Object | Mgmt (VLAN 100) | Heartbeat (VLAN 130) | iSCSI-A / iSCSI-B |
|---|---|---|---|
| DC01 | 10.0.100.10/24 | — | — |
| SRV-ISCSI01 | 10.0.100.50/24 | — | 10.0.110.50 / 10.0.111.50 |
| SRV-CLN01 | 10.0.100.71/24 | 10.0.130.71/24 (no gateway, no DNS registration) | 10.0.110.71 / 10.0.111.71 |
| SRV-CLN02 | 10.0.100.72/24 | 10.0.130.72/24 (no gateway, no DNS registration) | 10.0.110.72 / 10.0.111.72 |
| CLU01 (CNO) | 10.0.100.70/24 | — | — |
| FS-CLU01 (VCO) | 10.0.100.75/24 | — | — |
| CL01 | 10.0.100.101/24 | — | — |

## 6. VLAN Table

| Hyper-V vSwitch | VLAN | Subnet | Cluster network name | Role |
|---|---|---|---|---|
| LAB-TRUNK | 100 | 10.0.100.0/24 | Mgmt | 3 — cluster and client |
| LAB-TRUNK | 130 | 10.0.130.0/24 | Heartbeat | 1 — cluster only |
| LAB-TRUNK | 110 | 10.0.110.0/24 | iSCSI-A | 0 — none |
| LAB-TRUNK | 111 | 10.0.111.0/24 | iSCSI-B | 0 — none |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Invoke-LabClusterFailure.ps1](scripts/Invoke-LabClusterFailure.ps1) | Lab host | MgmtLoss, Partition, WitnessLoss, QuorumLoss, Restore (Hyper-V cmdlets) |
| [scripts/Export-LabClusterEvidence.ps1](scripts/Export-LabClusterEvidence.ps1) | Any node (also with the Cluster service down) | Cluster log, cluster events, quorum/vote/network state, zip |
| [Get-LabClusterHealth.ps1](../win-lab-04-05-failover-cluster-fs/scripts/Get-LabClusterHealth.ps1) | Any node | Health summary from Lab 04-05 (reused) |

## 8. Implementation Steps

**Task 1 — Prepare (lab host).** Name the host-side adapters so the failure script can address them, and add the heartbeat network:

```powershell
foreach ($n in 'SRV-CLN01','SRV-CLN02') {
    Rename-VMNetworkAdapter -VMName $n -Name 'Network Adapter' -NewName Mgmt      # skip if already named
    Add-VMNetworkAdapter -VMName $n -SwitchName LAB-TRUNK -Name Heartbeat -DeviceNaming On
    Set-VMNetworkAdapterVlan -VMName $n -VMNetworkAdapterName Heartbeat -Access -VlanId 130
}
```

In each node rename the new NIC to `Heartbeat`, set 10.0.130.71/72 without gateway and `Set-DnsClient -RegisterThisConnectionsAddress $false`.
On SRV-CLN01: `(Get-ClusterNetwork | Where-Object Address -eq '10.0.130.0').Name = 'Heartbeat'` and `.Role = 1`; name the 10.0.100.0 network `Mgmt`.
Verify with `Get-ClusterNetwork`, then shut down all VMs and take checkpoint **`Cluster-Healthy`**. Start them again and map `\\FS-CLU01\Shared` on CL01.

**Task 2 — Evidence habit.** Before *and* after each scenario run on a surviving node
`.\Export-LabClusterEvidence.ps1 -Minutes 15` and look first at `cluster-state.txt`, then search the cluster log
(`C:\Reports\ClusterEvidence-*\*_cluster.log`) for `[QUORUM]`, `[NODE]`, `[RHS]`, `[RCM]` and `ERR` lines around the event time.

**Task 3 — Scenario 1: loss of one network.** On the lab host: `.\Invoke-LabClusterFailure.ps1 -Scenario MgmtLoss -Node SRV-CLN02 -Confirm:$false`.
Expect: SRV-CLN02 stays *Up* (heartbeats over VLAN 130); the Mgmt interface of SRV-CLN02 is *Failed/Unreachable* (events 1126/1127);
if SRV-CLN02 owned FS-CLU01, the IP resource fails and the role moves to SRV-CLN01 (1069 then 1201/1641-class "online" events).
Restore: `-Scenario Restore`.

**Task 4 — Scenario 2: full partition.** `-Scenario Partition -Node SRV-CLN02`. Both nodes see the other as down; each tries to arbitrate the
disk witness. The node that wins keeps quorum (2 of 3 votes); the other logs **1177** and its Cluster service stops/retries. From the cluster
log of the losing node find the arbitration and "quorum lost" lines. Restore and confirm SRV-CLN02 rejoins automatically (`Get-ClusterNode`).

**Task 5 — Scenario 3: quorum loss and forced quorum.** `-Scenario QuorumLoss -Node SRV-CLN01`. SRV-CLN02 now has 1 of 3 votes
(dynamic quorum may already have adjusted weights — record `Get-ClusterNode | ft Name, NodeWeight, DynamicWeight` from the "before" evidence).
If the cluster on SRV-CLN02 stops: collect evidence, then, **as a deliberate DR decision**:

```powershell
# on SRV-CLN02 only
Start-ClusterNode -Name SRV-CLN02 -FixQuorum
Get-ClusterNode; Get-ClusterGroup          # FS-CLU01 online only if its disk is reachable - restore storage first
```

Reconnect storage (`-Scenario Restore` also starts SRV-CLN01). If you are unsure whether SRV-CLN01 might form its own cluster, start its
Cluster service with prevent-quorum: `Start-ClusterNode -Name SRV-CLN01 -PreventQuorum` (equivalent of `net start clussvc /pq`). It joins the forced partition.

**Task 6 — Scenario 4: accidental eviction.** A junior admin runs on SRV-CLN01:

```powershell
Remove-ClusterNode -Name SRV-CLN02 -Cluster CLU01 -Force
```

Observe: SRV-CLN02 is cleaned up (Cluster service disabled, `Get-ClusterNode -Cluster CLU01` lists one node), quorum now 1 node + witness.
Recover:

```powershell
Clear-ClusterNode -Name SRV-CLN02 -Force               # only if the evicted node still holds cluster configuration
Add-ClusterNode -Cluster CLU01 -Name SRV-CLN02 -NoStorage
Get-ClusterResource | Get-ClusterOwnerNode             # every resource must list both nodes as possible owners
Get-ClusterResource | Set-ClusterOwnerNode -Owners SRV-CLN01, SRV-CLN02   # only where SRV-CLN02 is missing
Test-Cluster -Cluster CLU01 -Include 'Network', 'System Configuration', 'Inventory' -ReportName C:\Reports\Validate-AfterEvict
```

(`-Include` without the *Storage* tests keeps the clustered disks online during validation.)

**Task 7 — Scenario 5: witness redesign.** With the cluster healthy, `-Scenario WitnessLoss`: the cluster keeps running with two node votes (dynamic witness weight drops to 0), but
the data LUN is gone too — FS-CLU01 fails. Restore, then remove the shared dependency by moving to a file share witness on DC01:

```powershell
# DC01
New-Item -Path C:\Witness\CLU01 -ItemType Directory
New-SmbShare -Name 'CLU01-FSW' -Path C:\Witness\CLU01 -FullAccess 'CORP\CLU01$', 'CORP\Domain Admins'
$acl = Get-Acl C:\Witness\CLU01
$acl.AddAccessRule([System.Security.AccessControl.FileSystemAccessRule]::new('CORP\CLU01$', 'FullControl', 'ContainerInherit,ObjectInherit', 'None', 'Allow'))
Set-Acl C:\Witness\CLU01 $acl
# SRV-CLN01
Set-ClusterQuorum -Cluster CLU01 -FileShareWitness '\\dc01.corp.example.com\CLU01-FSW'
```

In production put the witness on a server or site independent of both nodes (or use a cloud witness in Azure); a DC works but is not the preferred location.

**Task 8 — Runbook.** For each scenario write: detection (event IDs, cluster log keywords), decision, commands, verification, and a prevention item.

## 9. Verification

| Check | Command | Expected (final state) |
|---|---|---|
| Members | `Get-ClusterNode \| ft Name, State, NodeWeight, DynamicWeight` | Both Up, weight 1, dynamic 1 |
| Networks | `Get-ClusterNetwork \| ft Name, Address, Role, State` | Mgmt 3 Up, Heartbeat 1 Up, iSCSI 0 Up |
| Quorum | `Get-ClusterQuorum \| fl QuorumResource, QuorumType` | File Share Witness, NodeAndFileShareMajority |
| Witness vote | `(Get-Cluster).WitnessDynamicWeight` | 1 (two nodes up → odd total 3) |
| Role | `Get-ClusterGroup FS-CLU01` | Online |
| Possible owners | `Get-ClusterResource \| Get-ClusterOwnerNode` | Both nodes for every resource |
| Events | `Get-WinEvent -FilterHashtable @{LogName='System'; Id=1135,1177; StartTime=(Get-Date).AddHours(-1)}` | Only during the exercises |
| Validation | `C:\Reports\Validate-AfterEvict.htm` | No failures in network/system configuration |

## 10. Expected Output

Representative output.

```text
PS C:\> Get-ClusterNode | Format-Table Name, State, NodeWeight, DynamicWeight     # during Scenario 1

Name      State NodeWeight DynamicWeight
----      ----- ---------- -------------
SRV-CLN01 Up             1             1
SRV-CLN02 Up             1             1

PS C:\> Get-ClusterNetworkInterface | Format-Table Node, Network, State
Node      Network   State
----      -------   -----
SRV-CLN01 Mgmt      Up
SRV-CLN02 Mgmt      Failed
SRV-CLN01 Heartbeat Up
SRV-CLN02 Heartbeat Up
```

```text
# System log on the losing node of the partition (Scenario 2/3)
Event ID 1135  Cluster node 'SRV-CLN01' was removed from the active failover cluster membership. ...
Event ID 1177  The Cluster service is shutting down because quorum was lost. This could be due to the loss of
               network connectivity between some or all nodes in the cluster, or a failover of the witness disk.
```

```text
PS C:\> Get-ClusterQuorum | Format-List

Cluster        : CLU01
QuorumResource : File Share Witness
QuorumType     : NodeAndFileShareMajority
```

## 11. Troubleshooting Scenarios

**Fault A — Split brain risk: forcing quorum on both sides**

- *Break it (discussion only — do not execute both commands):* during Scenario 2 an operator runs `Start-ClusterNode -FixQuorum` on SRV-CLN02 while SRV-CLN01 still holds quorum.
- *Symptoms:* two independent clusters claim the same name and IP; SMB clients see access errors; the cluster log shows epoch/paxos tag mismatches when the network returns.
- *Diagnose:* `Get-ClusterNode` from each side shows the other *Down*; DNS/ARP flaps for 10.0.100.70/.75.
- *Root cause:* forced quorum overrides the majority rule — it is a manual DR decision for one partition only.
- *Fix:* stop the Cluster service on the partition that should *not* be authoritative and start it with `-PreventQuorum`; it then joins the authoritative partition and takes its configuration.

**Fault B — Evicted node cannot be added back**

- *Break it:* evict SRV-CLN02 while it is powered off, start it, then run `Add-ClusterNode`.
- *Symptoms:* *"The computer 'SRV-CLN02' is joined to a cluster"* / add fails; SRV-CLN02's Cluster service tries to start and logs errors.
- *Diagnose:* on SRV-CLN02 `Get-Service ClusSvc` (Running/Starting) and `Get-ItemProperty HKLM:\Cluster` still present.
- *Fix:* `Clear-ClusterNode -Name SRV-CLN02 -Force` (cleans the stale configuration), then `Add-ClusterNode`.

**Fault C — File share witness fails to arbitrate (event 1564)**

- *Break it:* remove `CORP\CLU01$` from the share or NTFS permissions on DC01.
- *Symptoms:* `Get-ClusterResource 'File Share Witness'` Failed; event 1564/1069; the cluster keeps running while both nodes are up but loses tolerance to one more failure.
- *Diagnose:* event text names the path and *Access is denied*; `Get-SmbShareAccess CLU01-FSW`.
- *Fix:* grant Full Control to the CNO (`CLU01$`) on share and folder; `Start-ClusterResource 'File Share Witness'`.

**Fault D — Heartbeat network not used**

- *Break it:* set the Heartbeat network role to 0.
- *Symptoms:* Scenario 1 (MgmtLoss) now removes SRV-CLN02 from membership (1135) — there is no second communication path.
- *Fix:* role 1 (cluster only) or 3; validate with `Test-Cluster -Include Network`.

## 12. Final Solution

- CLU01 with two cluster communication networks (Mgmt role 3, Heartbeat VLAN 130 role 1) and storage networks role 0.
- Quorum: Node and File Share Majority, witness `\\dc01.corp.example.com\CLU01-FSW` with Full Control for `CLU01$`; dynamic quorum and dynamic witness enabled (defaults).
- Both nodes members with all possible owners restored; FS-CLU01 online; evidence archives and a runbook per scenario in `C:\Reports`.
- Tools: [Invoke-LabClusterFailure.ps1](scripts/Invoke-LabClusterFailure.ps1), [Export-LabClusterEvidence.ps1](scripts/Export-LabClusterEvidence.ps1).

## 13. Lessons Learned

- Collect evidence first (`Get-ClusterLog -UseLocalTime -TimeSpan`, events 1135/1177/1069/1564) — restarting services destroys the timeline.
- Two independent cluster networks turn a NIC failure into a warning instead of a failover.
- In a partition the side that arbitrates the witness wins; forced quorum is a DR decision for exactly one side, and `-PreventQuorum` protects the other.
- Eviction is not deletion of the server: clean the node (`Clear-ClusterNode`), re-add it, and check possible owners.
- A witness that shares fate with the data (same iSCSI target) adds little; place it independently (file share or cloud witness).
- Validate after every structural change; run non-storage tests on a live cluster.

## 14. Cleanup and Reset

1. **Fastest:** shut down all VMs and revert to `Cluster-Healthy` on the lab host:
   `Restore-VMCheckpoint -VMName DC01, SRV-ISCSI01, SRV-CLN01, SRV-CLN02, CL01 -Name Cluster-Healthy -Confirm:$false`.
2. **Manual reset:** run `.\Invoke-LabClusterFailure.ps1 -Scenario Restore`; return to a disk witness with
   `Set-ClusterQuorum -Cluster CLU01 -DiskWitness 'Cluster Disk 2'`; on DC01 `Remove-SmbShare -Name CLU01-FSW -Force` and delete `C:\Witness\CLU01`.
3. Remove the heartbeat network if you go back to Lab 04-05 or 04-05-02: on the lab host `Remove-VMNetworkAdapter -VMName SRV-CLN01, SRV-CLN02 -Name Heartbeat`.
4. Delete `C:\Reports\ClusterEvidence-*` and `Validate-AfterEvict*` on the nodes.
