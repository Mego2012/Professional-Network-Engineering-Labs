# 04-05 — Failover Clustering

**Scope:** Modern — Windows Server 2022/2025; AZ-802 skill area "Implement and manage high availability (failover clustering)"; Legacy MCSA mapping: 70-740 (Implement high availability — failover clustering).

> Failover Clustering is current. Windows Server 2025 adds workgroup clusters with live migration
> and improved cluster-aware updating; Azure Local (formerly Azure Stack HCI) is the hybrid hyperconverged
> evolution. Legacy notes: *Network Load Balancing* (NLB) is deprecated (use a load balancer), and
> the "Node Majority" naming of quorum modes from 2008 R2 was replaced by dynamic quorum in 2012 R2.

## Learning Objectives

- Validate hardware/software with `Test-Cluster` and interpret warnings vs failures.
- Create a cluster, configure cluster networks (cluster-only, client, none for storage) and the Cluster Name Object (CNO).
- Explain quorum: votes, witness types (disk, file share, cloud, USB on 2019+), dynamic quorum and dynamic witness, and recover from quorum loss.
- Use Cluster Shared Volumes (CSV) and choose between *File Server for general use* and *Scale-Out File Server* (SOFS).
- Perform maintenance with drain/resume and Cluster-Aware Updating (CAU).
- Troubleshoot with the cluster log, event IDs 1069/1135/1177 and validation reports.
- Deploy **Storage Spaces Direct** (S2D): eligibility, pool, cache, resiliency choices, volumes, repair jobs and health faults (AZ-802 5.3.c).
- Replicate volumes with **Storage Replica**: topologies, synchronous vs asynchronous, log sizing, `Test-SRTopology`, failover and reversal (5.3.d).
- Explain **SMB Direct** (RDMA: iWARP, RoCE, InfiniBand), SMB Multichannel and the DCB/PFC configuration RoCE needs (5.3.f).
- Apply **Storage QoS** policies (dedicated vs aggregated, minimum/maximum IOPS and bandwidth) and read flows (5.3.g).

## Exam Mapping

| Track | Area | Notes |
|---|---|---|
| Legacy — MCSA 70-740 (retired 2021-01-31) | Implement failover clustering: quorum, CSV, roles, CAU, site-aware clusters, Storage Spaces Direct, VM resiliency | Historical mapping |
| Modern — AZ-802 *Windows Server Administrator Associate* | Implement and manage Windows Server high availability: failover clusters, witness (including cloud witness), CSV, CAU, S2D | Confirm current objective wording on learn.microsoft.com |
| Modern — AZ-802 5.3.c, 5.3.d, 5.3.f, 5.3.g | Storage Spaces Direct, Storage Replica, SMB Direct, Storage QoS | Sections *Storage Spaces Direct* to *Storage QoS* below and labs 04-05-04 to 04-05-07 |

## Key Concepts

### Building blocks

| Object | Meaning |
|---|---|
| Node | Server running the Failover Clustering feature (up to 64 nodes) |
| CNO | Cluster Name Object — AD computer account + DNS name + IP of the cluster (`CLU01`) |
| VCO | Virtual Computer Object — client access point of a role (`FS-CLU01`), created by the CNO |
| Role (group) | Set of resources that fail over together (IP, name, disk, file server) |
| Resource | Individual item with dependencies (disk → file server → share) |
| Cluster network | Subnet discovered on nodes; role: *Cluster and client* (3), *Cluster only* (1), *None* (0, e.g. iSCSI) |

The CNO needs *Create Computer objects* on its OU to create VCOs, or VCOs must be pre-staged with Full Control for the CNO.

### Quorum

Each node has a vote (`NodeWeight`); a witness adds one. The cluster runs while **more than half** of the votes are online.

| Witness | Where | Use |
|---|---|---|
| Disk witness | Small (≥ 512 MB) shared clustered disk | Clusters with shared storage, single site |
| File share witness | SMB share on a server outside the cluster | Multi-site, no shared storage |
| Cloud witness | Azure Storage blob (HTTPS 443) | Multi-site / hybrid, no third site |
| USB witness (2019+) | USB drive on a router/NAS | Edge two-node clusters |

**Dynamic quorum** (2012+) removes the vote of a node that leaves gracefully or fails, so the cluster can survive down to the "last man standing" in sequential failures. **Dynamic witness** gives the witness a vote only when the number of node votes is even. Recommendation: always configure a witness.

```mermaid
flowchart LR
    subgraph Votes["Two-node cluster CLU01 — 3 votes"]
        N1["SRV-CLN01<br/>vote 1"]
        N2["SRV-CLN02<br/>vote 1"]
        W["Disk witness<br/>(Witness LUN)<br/>vote 1"]
    end
    N1 --- W
    N2 --- W
    N1 -- "heartbeat UDP 3343" --- N2
    Q{"Votes online ≥ 2?"}
    Votes --> Q
    Q -- yes --> RUN["Cluster runs"]
    Q -- no --> STOP["Cluster service stops<br/>(quorum lost, event 1177)"]
```

Forced quorum (`Start-ClusterNode -FixQuorum`) starts a partition without majority — use only in disaster recovery and when you are sure the other partition is down (risk of split brain); other nodes must then be started with `-PreventQuorum`.

### Storage

| Option | Detail |
|---|---|
| Shared SAS / iSCSI / FC disk | Owned by one node at a time (classic clustered disk) |
| CSV | NTFS/ReFS volume accessible by **all** nodes at `C:\ClusterStorage\VolumeN`; metadata via coordinator node; used for Hyper-V VMs and SOFS |
| Storage Spaces Direct | Local disks pooled across nodes (Datacenter), consumed as CSV |
| Storage Replica | Block replication for stretch clusters / DR |

### Storage Spaces Direct (S2D) — AZ-802 5.3.c

S2D pools the **local** drives of 2–16 cluster nodes (Datacenter edition) into one software-defined pool and exposes
volumes as CSV (`CSVFS_ReFS` recommended). Nodes talk to each other's drives over the **Software Storage Bus** (SMB 3
with SMB Direct where RDMA exists).

```mermaid
flowchart TB
    subgraph N1["Node 1"]
      D1["NVMe/SSD cache"]
      H1["SSD/HDD capacity"]
    end
    subgraph N2["Node 2"]
      D2["NVMe/SSD cache"]
      H2["SSD/HDD capacity"]
    end
    N1 <-- "Software Storage Bus · SMB 3 / SMB Direct (east-west)" --> N2
    D1 & H1 & D2 & H2 --> POOL["Storage pool S2D on CLU"]
    POOL --> VD["Virtual disks (mirror / parity / mirror-accelerated parity)"]
    VD --> CSV["CSVFS_ReFS volumes C:\\ClusterStorage\\VolN"]
```

| Topic | Rule / guidance |
|---|---|
| Eligibility | Each node: ≥ 2 eligible capacity drives that are empty, not the boot drive, not on a RAID controller (HBA pass-through only); validate with `Test-Cluster -Include "Storage Spaces Direct",Inventory,Network,"System Configuration"` |
| Cache | Fastest media type becomes cache automatically (NVMe > SSD > HDD); all-flash with one type has no cache |
| Resiliency | 2 nodes: **two-way mirror** (50 % efficiency) or nested resiliency (2022+); 3 nodes: three-way mirror; 4+ nodes: dual parity or **mirror-accelerated parity** |
| Fault domains | Default per node (*StorageScaleUnit*); can be chassis/rack with `New-ClusterFaultDomain` *before* enabling S2D |
| Reserve capacity | Leave one capacity drive per node (up to 4) unallocated so repairs can rebuild in place |
| Quorum | 2-node S2D needs a witness (file share or cloud); disk witness is impossible (no shared disk) |
| Maintenance | `Suspend-ClusterNode -Drain`, wait for `Get-StorageJob` to finish after resume; `Enable-StorageMaintenanceMode` for a node's drives |
| Health | Health Service: `Get-HealthFault`, `Get-StorageSubSystem Cluster* \| Get-StorageHealthReport`; `Get-PhysicalDisk` *OperationalStatus*/*HealthStatus*; `Get-VirtualDisk` *Degraded* |

### Storage Replica — AZ-802 5.3.d

Block-level, volume-to-volume replication over SMB 3 (TCP 445, plus WS-MAN 5985 for management).

| Item | Detail |
|---|---|
| Topologies | Server-to-server, cluster-to-cluster, stretch cluster (one cluster across two sites, incl. S2D stretch from Windows Server 2022) |
| Modes | **Synchronous** (write acknowledged after both logs commit — zero data loss, needs ≤ 5 ms RTT as a guideline) · **Asynchronous** (acknowledged locally, RPO > 0, tolerates latency) |
| Volumes | Data volume + **log volume** on each side; same size data volumes, GPT, same sector size; log on fast media, ≥ 8 GB by default (`-LogSizeInBytes`) |
| Destination | Dismounted (not accessible) while it is a destination — not a read replica (test failover in 2019+ mounts a snapshot) |
| Edition | Datacenter: unlimited; Standard: one partnership, one replication group, volume up to 2 TB |
| Planning | `Test-SRTopology` measures IOPS, log needs and latency and writes an HTML report |
| Operations | `New-SRPartnership`, `Get-SRGroup` / `(Get-SRGroup).Replicas` (*ReplicationStatus*, *NumOfBytesRemaining*), `Set-SRPartnership -NewSourceComputerName` to reverse direction, `Remove-SRPartnership` + `Remove-SRGroup` to tear down; events in `Microsoft-Windows-StorageReplica/Admin` |

### SMB Direct, SMB Multichannel and RDMA — AZ-802 5.3.f

| Concept | Explanation |
|---|---|
| SMB Multichannel | Uses several NICs/paths per SMB session automatically (RSS-capable, same subnet or several subnets); on by default |
| SMB Direct | SMB 3 over **RDMA** NICs: data placed directly in memory, very low CPU and latency; enabled automatically when both ends report `RdmaCapable` |
| RDMA types | **iWARP** (TCP-based, routable, no switch config), **RoCE v2** (UDP-based, needs lossless Ethernet: DCB with **PFC** and ETS on hosts *and* switches), **InfiniBand** |
| Host config for RoCE | `Install-WindowsFeature Data-Center-Bridging`; `New-NetQosPolicy SMB -NetDirectPortMatchCondition 445 -PriorityValue8021Action 3`; `Enable-NetQosFlowControl -Priority 3`; `New-NetQosTrafficClass SMB -Priority 3 -BandwidthPercentage 50 -Algorithm ETS`; `Enable-NetAdapterQos`; `Set-NetQosDcbxSetting -Willing $false` |
| Virtual switches | SET (`New-VMSwitch -EnableEmbeddedTeaming $true`) with host vNICs; `Enable-NetAdapterRdma "vEthernet (SMB1)"`; map vNIC to pNIC with `Set-VMNetworkAdapterTeamMapping` |
| Lab note | Nested VMs do not expose RDMA: `RdmaCapable False` is expected there; SMB Multichannel still works and is what you observe |

Verification: `Get-NetAdapterRdma`, `Get-SmbClientNetworkInterface`, `Get-SmbServerNetworkInterface`,
`Get-SmbMultichannelConnection` (column *Client RDMA Capable*), perfmon *RDMA Activity* and *SMB Direct Connection*.

### Storage QoS — AZ-802 5.3.g

Storage QoS (Hyper-V on CSV or SOFS) controls IOPS per virtual disk with cluster-wide **policies** managed by the
Policy Manager cluster resource.

| Policy type | Behaviour |
|---|---|
| `Dedicated` | Each virtual disk using the policy gets the full minimum/maximum (per VHDX) |
| `Aggregated` (formerly *SingleInstance*) | All disks with the policy **share** the minimum/maximum together |
| Values | `-MinimumIops`, `-MaximumIops`, `-MaximumIOBandwidth`; IOPS are *normalised* to 8 KB |

`New-StorageQosPolicy`, `Set-VMHardDiskDrive -QoSPolicyID`, `Get-StorageQosFlow | Sort InitiatorIOPS` (status
*Ok*, *InsufficientThroughput* when a minimum cannot be met), `Get-StorageQosVolume`.

### File server roles

| Role | Characteristics | Use for |
|---|---|---|
| File Server for general use | Active-passive; shares on a clustered disk owned by one node; supports SMB Continuous Availability, FSRM, dedup, DFSN, ABE | User home folders, department shares |
| Scale-Out File Server | Active-active on CSV across all nodes, continuously available SMB 3, no FSRM/DFSR/BranchCache | Application data: Hyper-V VHDX over SMB, SQL Server databases |

### Maintenance and CAU

- **Drain** (`Suspend-ClusterNode -Drain`) live-migrates/moves roles off a node and pauses it; **Resume** with failback.
- **Cluster-Aware Updating** orchestrates updates node by node (drain → patch → reboot → resume). **Self-updating mode** adds a clustered CAU role that runs on a schedule; **remote-updating mode** runs from a management PC (`Invoke-CauRun`). It uses Windows Update/WSUS through the WindowsUpdate plug-in or a hotfix plug-in.

### Health signals

| Event (System log, FailoverClustering) | Meaning |
|---|---|
| 1069 | Cluster resource failed |
| 1135 | Node removed from active membership (heartbeat loss) |
| 1177 | Cluster service shutting down — quorum lost |
| 1205 / 1254 | Role failed to come online / exceeded failover threshold |
| 1194 / 1196 | CNO/VCO AD or DNS problem |

`Get-ClusterLog -Destination C:\Temp -TimeSpan 30` writes per-node detailed logs (`-UseLocalTime` for readability).

## Configuration Reference

```powershell
# On every node
Install-WindowsFeature -Name Failover-Clustering, FS-FileServer -IncludeManagementTools

# Validate (storage tests take disks offline — run before production use)
Test-Cluster -Node SRV-CLN01, SRV-CLN02 -Include 'Inventory','Network','System Configuration','Storage' -ReportName C:\Reports\Validate

# Create cluster, ignore storage networks, no automatic disks
New-Cluster -Name CLU01 -Node SRV-CLN01, SRV-CLN02 -StaticAddress 10.0.100.70 -NoStorage `
    -IgnoreNetwork 10.0.110.0/24, 10.0.111.0/24
Get-ClusterAvailableDisk | Add-ClusterDisk
(Get-ClusterNetwork | Where-Object Address -eq '10.0.100.0').Role = 3    # cluster and client
(Get-ClusterNetwork | Where-Object Address -like '10.0.11*') | ForEach-Object { $_.Role = 0 }

# Quorum
Set-ClusterQuorum -DiskWitness 'Cluster Disk 2'
Set-ClusterQuorum -FileShareWitness '\\DC01\CLU01-Witness'      # alternative
Get-ClusterQuorum; Get-ClusterNode | Format-Table Name, State, NodeWeight, DynamicWeight

# File Server for general use + continuously available share
Add-ClusterFileServerRole -Name FS-CLU01 -Storage 'Cluster Disk 1' -StaticAddress 10.0.100.75
New-SmbShare -Name Shared -Path 'F:\Shared' -ScopeName FS-CLU01 -ContinuouslyAvailable $true `
    -FullAccess 'NT AUTHORITY\Authenticated Users' -FolderEnumerationMode AccessBased

# CSV and SOFS (alternative design)
Add-ClusterSharedVolume -Name 'Cluster Disk 3'
Add-ClusterScaleOutFileServerRole -Name SOFS01

# Maintenance
Move-ClusterGroup -Name FS-CLU01 -Node SRV-CLN02
Suspend-ClusterNode -Name SRV-CLN01 -Drain -Wait
Resume-ClusterNode -Name SRV-CLN01 -Failback Immediate

# CAU self-updating: third Sunday of every month, from 03:00
Add-CauClusterRole -ClusterName CLU01 -DaysOfWeek Sunday -WeeksOfMonth 3 -StartDate (Get-Date '2027-01-01 03:00') `
    -MaxFailedNodes 0 -RequireAllNodesOnline -EnableFirewallRules -Force
Invoke-CauScan -ClusterName CLU01 -CauPluginName Microsoft.WindowsUpdatePlugin
```

## Verification Commands

| Command | Look for |
|---|---|
| `Get-Cluster \| fl Name, Domain, DynamicQuorum, WitnessDynamicWeight` | DynamicQuorum 1 |
| `Get-ClusterNode` | All nodes Up |
| `Get-ClusterQuorum` | QuorumResource = witness disk/share |
| `Get-ClusterNetwork \| ft Name, Address, Role, State` | Mgmt role 3, iSCSI role 0 |
| `Get-ClusterGroup` / `Get-ClusterResource` | Roles Online, owner node |
| `Get-ClusterSharedVolume` | Online, owner, `C:\ClusterStorage\...` |
| `Get-SmbShare -ScopeName FS-CLU01 \| fl ContinuouslyAvailable` | True |
| Client: `Get-SmbConnection \| fl ServerName, ContinuouslyAvailable` (or `Get-SmbMultichannelConnection`) | Transparent failover capable |
| `Get-CauClusterRole -ClusterName CLU01`, `Get-CauReport -ClusterName CLU01 -Last` | CAU schedule and last run |
| `Get-WinEvent -LogName Microsoft-Windows-FailoverClustering/Operational -MaxEvents 30` | Failovers, resource failures |

## Troubleshooting

| Symptom | Likely cause | Diagnostic |
|---|---|---|
| Validation storage tests fail ("disk has duplicate ID", "not visible to all nodes") | MPIO not configured, LUN not presented to all nodes, persistent reservation unsupported | Validation report; `mpclaim -s -d` |
| Cluster stops when one node and witness are offline | Quorum lost (event 1177) | `Get-ClusterQuorum`, `Get-ClusterNode` |
| Client access point fails (event 1194) | CNO lacks permission to create VCO in the OU, or DNS update denied | Pre-stage VCO, grant CNO *Create Computer objects* |
| Node removed from membership (1135) | Heartbeat loss: network issue, high latency, firewall UDP 3343 | Cluster log, `Test-NetConnection -Port 3343` (TCP) |
| Role fails over repeatedly then stays offline | Failover threshold exceeded (1254) | `(Get-ClusterGroup X).FailoverThreshold`, fix resource |
| iSCSI traffic used for heartbeat / client access | Cluster network role wrong | Set Role 0 for storage networks |

## Knowledge Check

**Q1.** A two-node cluster without a witness loses one node unexpectedly. What happens with dynamic quorum, and why is a witness still recommended?

<details><summary>Answer</summary>

Dynamic quorum removes one node's vote in a two-node cluster in advance (one node has weight 0), so if the node *without* the vote fails, the cluster survives; if the node *with* the vote fails, the cluster goes down (50 % chance). A witness gives a tiebreaker vote so either node can fail.

</details>

**Q2.** Which witness type suits a two-site stretched cluster without a third site?

<details><summary>Answer</summary>

Cloud witness (Azure Storage blob over HTTPS) — it is reachable from both sites and does not require a third datacenter.

</details>

**Q3.** When should you use SOFS instead of File Server for general use?

<details><summary>Answer</summary>

For application data with few, large, always-open files (Hyper-V VHDX over SMB, SQL Server databases) needing active-active access through CSV. User file shares should use the general-use role (supports FSRM, DFSR, ABE, dedup).

</details>

**Q4.** What permissions does the CNO need to create the client access point `FS-CLU01`?

<details><summary>Answer</summary>

*Create Computer objects* (and read all properties) on the OU containing the CNO, or a pre-staged disabled computer object `FS-CLU01` on which the CNO has Full Control.

</details>

**Q5.** What does `Suspend-ClusterNode -Drain` do?

<details><summary>Answer</summary>

It moves all roles off the node (live migration for VMs, quick move for others), then pauses the node so it does not accept roles — the standard first step for maintenance.

</details>

**Q6.** Which event ID indicates loss of quorum?

<details><summary>Answer</summary>

1177 (the Cluster service is shutting down because quorum was lost). 1135 often precedes it (node removed from active membership).

</details>

**Q7.** How does CAU self-updating mode differ from remote-updating mode?

<details><summary>Answer</summary>

Self-updating adds a clustered CAU role that runs scheduled updating runs from within the cluster. Remote-updating is started on demand from a management computer with `Invoke-CauRun` and needs that computer to stay connected.

</details>

**Q8.** Why should iSCSI networks be set to cluster network role 0?

<details><summary>Answer</summary>

Role 0 (*None*) excludes the network from cluster heartbeats and client access, keeping storage paths dedicated to MPIO/iSCSI traffic and preventing false failovers caused by storage congestion.

</details>

**Q9.** A two-node S2D cluster has one 1 TB capacity drive failing per node in turn. Why should each node keep one drive's worth of unallocated pool capacity?

<details><summary>Answer</summary>

Reserve capacity lets S2D repair (rebuild the lost copies) immediately into free space on the surviving drives instead of waiting for a replacement drive, restoring resiliency quickly.

</details>

**Q10.** What is the visible difference between a Storage Replica destination volume and a DFS-R member?

<details><summary>Answer</summary>

The SR destination is dismounted and cannot be read (block replication of a volume), while a DFS-R member is a normal readable/writable folder replicated file by file.

</details>

**Q11.** RoCE NICs are installed, `Get-NetAdapterRdma` shows Enabled, but performance collapses under load with many retransmissions. What is missing?

<details><summary>Answer</summary>

Lossless Ethernet: Priority Flow Control for the SMB priority (and ETS) consistently on hosts and switches. RoCE needs DCB/PFC; iWARP does not.

</details>

**Q12.** Ten VMs share a policy with `-MaximumIops 1000`. When does the total reach 10,000 IOPS?

<details><summary>Answer</summary>

Only with a *Dedicated* policy (1000 each). With an *Aggregated* policy all ten VHDX share 1000 IOPS in total.

</details>

## Labs

| Lab | Level | Purpose |
|---|---|---|
| [win-lab-04-05-failover-cluster-fs](labs/win-lab-04-05-failover-cluster-fs/README.md) | Fundamentals | Build a validated two-node iSCSI cluster with disk witness, a continuously available file server role, planned/unplanned failover and CAU |
| [win-lab-04-05-02-cluster-hyperv-csv](labs/win-lab-04-05-02-cluster-hyperv-csv/README.md) | Intermediate | Nested Hyper-V on the nodes, CSV, dedicated live-migration network, highly available VM with placement rules and Storage QoS policies |
| [win-lab-04-05-03-cluster-failure-recovery](labs/win-lab-04-05-03-cluster-failure-recovery/README.md) | Advanced | Network loss, partition, quorum loss with forced quorum, accidental eviction and witness redesign, diagnosed with Get-ClusterLog and events |
| [win-lab-04-05-04-s2d-smb-direct-and-storage-qos](labs/win-lab-04-05-04-s2d-smb-direct-and-storage-qos/README.md) | Fundamentals | Two-node nested S2D cluster with file share witness, mirror CSV volume, SMB Multichannel/SMB Direct checks and a first Storage QoS policy |
| [win-lab-04-05-05-storage-replica-server-to-server](labs/win-lab-04-05-05-storage-replica-server-to-server/README.md) | Fundamentals | Test-SRTopology, synchronous server-to-server partnership, planned direction reversal and teardown |
| [win-lab-04-05-06-s2d-and-replica-operations](labs/win-lab-04-05-06-s2d-and-replica-operations/README.md) | Intermediate | Drive failure and repair, node maintenance, volume expansion, async replica with log sizing, RDMA/DCB configuration review, four tickets |
| [win-lab-04-05-07-hci-storage-fault-hunt](labs/win-lab-04-05-07-hci-storage-fault-hunt/README.md) | Advanced | Six-fault hunt across S2D health, reserve capacity, SMB network selection, Storage QoS starvation and Storage Replica log/latency faults |

Prerequisite: [iSCSI storage lab](../03-iscsi-storage/labs/win-lab-04-03-iscsi-mpio/README.md). Related: [Hyper-V](../04-hyper-v/README.md), [Backup and WSUS](../06-backup-and-wsus/README.md).

### References

- Microsoft Learn — Failover clustering overview: <https://learn.microsoft.com/windows-server/failover-clustering/failover-clustering-overview>
- Microsoft Learn — Configure and manage quorum: <https://learn.microsoft.com/windows-server/failover-clustering/manage-cluster-quorum>
- Microsoft Learn — Cluster-Aware Updating: <https://learn.microsoft.com/windows-server/failover-clustering/cluster-aware-updating>
- Microsoft Learn — FailoverClusters PowerShell module: <https://learn.microsoft.com/powershell/module/failoverclusters/>

- Microsoft Learn — Storage Spaces Direct overview: <https://learn.microsoft.com/windows-server/storage/storage-spaces/storage-spaces-direct-overview>
- Microsoft Learn — Storage Replica overview: <https://learn.microsoft.com/windows-server/storage/storage-replica/storage-replica-overview>
- Microsoft Learn — SMB Direct: <https://learn.microsoft.com/windows-server/storage/file-server/smb-direct>
- Microsoft Learn — Storage QoS: <https://learn.microsoft.com/windows-server/storage/storage-qos/storage-qos-overview>

## ملخص بالعربية

**Failover Clustering** يجمع عدة خوادم (nodes) لتشغيل الأدوار (roles) بتوافر عالٍ؛ إذا فشلت عقدة تنتقل الأدوار إلى عقدة أخرى. قبل الإنشاء يجب تشغيل `Test-Cluster` للتحقق من التخزين والشبكة والإعدادات. للعنقود اسم CNO في AD، ولكل دور اسم VCO ينشئه الـ CNO.

**Quorum** يعتمد على الأصوات: كل عقدة صوت، والـ **witness** (قرص أو مشاركة ملفات أو cloud witness) صوت إضافي، ويستمر العنقود إذا كانت أكثر من نصف الأصوات متاحة. dynamic quorum يعدّل الأصوات تلقائياً، لكن يجب دائماً إعداد witness. عند فقدان الـ quorum يظهر الحدث 1177.

**CSV** يسمح لجميع العقد بالوصول إلى نفس الحجم، ويُستخدم مع Hyper-V وScale-Out File Server. لملفات المستخدمين استخدم **File Server for general use** مع مشاركات continuously available. للصيانة استخدم drain/resume، و**Cluster-Aware Updating** لتحديث العقد واحدة تلو الأخرى دون توقف الخدمة.

**Storage Spaces Direct (S2D)** يجمع الأقراص المحلية لعقد العنقود (إصدار Datacenter) في مجمّع واحد، ويُستخدم أسرع نوع
أقراص كذاكرة مؤقتة، ونختار المرونة حسب عدد العقد (two-way mirror لعقدتين، three-way mirror لثلاث، ومزيج mirror/parity
لأربع فأكثر)، مع ترك سعة احتياطية لإعادة البناء ومراقبة الصحة عبر `Get-HealthFault` و`Get-StorageJob`.
**Storage Replica** ينسخ الحجوم على مستوى الكتل بين خادمين أو عنقودين أو داخل stretch cluster، بشكل متزامن (بلا فقد بيانات
ويحتاج زمن استجابة منخفض) أو غير متزامن، ويحتاج حجم سجل (log) سريعاً، ويبقى حجم الوجهة غير قابل للقراءة. **SMB Direct**
يستخدم بطاقات RDMA (iWARP أو RoCE أو InfiniBand) لنقل SMB بأقل استهلاك للمعالج، وRoCE يتطلب DCB/PFC على الخوادم
والمبدّلات. أما **Storage QoS** فيضع سياسات IOPS دنيا وقصوى للأقراص الافتراضية، Dedicated لكل قرص أو Aggregated مشتركة.
