# 04-02 — DFS Namespaces and DFS Replication

**Scope:** Modern — Windows Server 2022/2025; AZ-802 skill area "Manage storage and file services (DFS, Azure File Sync)"; Legacy MCSA mapping: 70-740 / 70-741 (Implement DFS; file and storage solutions).

> DFS Namespaces (DFSN) and DFS Replication (DFSR) are current in-box roles. Legacy notes:
> FRS (File Replication Service) for SYSVOL was removed in Windows Server 2019 — domains must
> run DFSR SYSVOL. For branch/hybrid file sync, Microsoft now positions **Azure File Sync**
> alongside DFSR; DFSR is still supported but receives few new features.

## Learning Objectives

- Explain how a DFS namespace maps a virtual path to folder targets and how clients obtain and cache referrals.
- Create domain-based namespaces (Windows Server 2008 mode), folders and multiple folder targets, and control referral ordering, failback and ABE.
- Design DFSR replication groups (full mesh vs hub-and-spoke), set primary members, schedules and bandwidth throttling.
- Size the staging area and conflict/deleted folder correctly.
- Monitor DFSR with health reports, backlog and propagation tests (`Get-DfsrBacklog`, `dfsrdiag`).
- Troubleshoot common DFSN/DFSR failures (stale referrals, staging high watermark, dirty shutdown, initial sync).

## Exam Mapping

| Track | Area | Notes |
|---|---|---|
| Legacy — MCSA 70-740 / 70-741 (retired 2021-01-31) | Implement Distributed File System (namespaces, replication, staging, health reports, SYSVOL migration to DFSR) | Historical mapping |
| Modern — AZ-802 *Windows Server Administrator Associate* | Manage storage and file services: DFS Namespaces and Replication, Azure File Sync for hybrid file services | Confirm current objective wording on learn.microsoft.com |

## Key Concepts

### DFS Namespaces

| Term | Meaning |
|---|---|
| Namespace root | Entry point, e.g. `\\corp.example.com\Files` (domain-based) or `\\SRV-FS01\Files` (stand-alone) |
| Namespace server | Hosts the root (a share + reparse folder); domain-based roots can have several for redundancy |
| Folder | Virtual folder in the namespace, e.g. `\Projects` |
| Folder target | UNC path that holds the data, e.g. `\\SRV-FS01\Projects` |
| Referral | Ordered list of targets returned to a client; cached (root referral TTL 300 s, folder TTL 1800 s by default) |

| Namespace type | Metadata stored | Scale | Notes |
|---|---|---|---|
| Domain-based — Windows 2000 Server mode | AD (single BLOB) | ≤ 5 000 folders | Legacy; migrate |
| Domain-based — **Windows Server 2008 mode** | AD (per-folder objects) | ≤ 50 000 folders | Requires 2008+ DFL; supports ABE and site-costed referrals |
| Stand-alone | Registry of the server (or cluster) | ≤ 50 000 folders | Use a failover cluster for HA |

**Referral ordering:** targets in the client's AD site first, then (default *Lowest cost*) by site link cost, or random/excluded outside the site. Override per target with *priority class* (`GlobalHigh`, `SiteCostHigh`, `SiteCostNormal`, `SiteCostLow`, `GlobalLow`). **Client failback** lets clients return to a preferred in-site target when it comes back. Subnets must be mapped to AD sites or every target looks "out of site".

```mermaid
sequenceDiagram
    participant C as CL01
    participant DC as DC01 (DC + namespace server)
    participant F1 as SRV-FS01
    C->>DC: Domain referral request (corp.example.com)
    DC-->>C: List of DCs
    C->>DC: Root referral \\corp.example.com\Files
    DC-->>C: Namespace servers: DC01 (in site)
    C->>DC: Folder referral \Files\Projects
    DC-->>C: Targets: SRV-FS01 (GlobalHigh), SRV-FS02
    C->>F1: SMB open \\SRV-FS01\Projects\plan.docx
```

### DFS Replication

- **Multi-master, state-based** replication using **Remote Differential Compression (RDC)**: only changed blocks of files ≥ 64 KB are sent.
- **USN journal** monitoring on each NTFS (or ReFS on 2019+) volume detects changes; the DFSR database lives in `System Volume Information\DFSR`.
- **Replication group** (members + connections + schedule) contains one or more **replicated folders** (content path per member).
- Topologies: **full mesh** (≤ 10 members), **hub and spoke** (branches to hubs), or custom.
- **Initial replication:** the member marked **primary** is authoritative for the first sync; on other members existing files that differ are moved to `PreExisting`. After initial sync, all members are equal.
- **Conflicts:** last writer wins (by timestamp); loser goes to `ConflictAndDeleted` (default quota 4 GB). DFSR does *not* replicate locks — it is not suitable for files edited concurrently in two sites (use one active target, or a collaboration platform).
- **Read-only replicated folders** (2008 R2+) for distribution points.
- Excluded by default: `~*`, `*.bak`, `*.tmp`; files with temporary attribute; EFS-encrypted files.

### Staging area

Files are staged (compressed, RDC signatures) before sending and after receiving. Default quota **4 GB** per replicated folder. When usage reaches the **90 % high watermark**, DFSR purges to 60 % (low watermark) — repeated cleanup (events **4202** then **4204**) slows replication dramatically, and files larger than the staging quota can stall.

Sizing rule: staging quota ≥ the size of the **32 largest files** in a read-write replicated folder (16 for read-only) — larger for busy hubs.

```powershell
(Get-ChildItem -Path 'E:\Projects' -Recurse -File | Sort-Object Length -Descending |
    Select-Object -First 32 | Measure-Object -Property Length -Sum).Sum / 1GB
```

### DFSR health signals

| Event (DFS Replication log) | Meaning |
|---|---|
| 4102 | Initial replication started for a replicated folder (member waiting for primary) |
| 4104 | Initial replication finished |
| 4202 / 4204 | Staging space above high watermark / cleanup done — staging quota too small |
| 2212 | Dirty database shutdown detected (2008 R2+: auto-recovery disabled by default — needs `ResumeReplication` WMI call) |
| 2213 | Replication paused after dirty shutdown |
| 4012 | Member disconnected longer than MaxOfflineTimeInDays (60) — content considered stale, replication stopped |
| 5002 / 5008 | Communication error with partner (RPC, firewall, DNS) |

## Configuration Reference

```powershell
# Roles (namespace server and file servers)
Install-WindowsFeature -Name FS-DFS-Namespace, FS-DFS-Replication, RSAT-DFS-Mgmt-Con -IncludeManagementTools

# Domain-based namespace (2008 mode) with ABE, second namespace server
New-Item -Path 'C:\DFSRoots\Files' -ItemType Directory
New-SmbShare -Name 'Files' -Path 'C:\DFSRoots\Files' -ReadAccess 'NT AUTHORITY\Authenticated Users'
New-DfsnRoot -Path '\\corp.example.com\Files' -TargetPath '\\DC01\Files' -Type DomainV2 -EnableAccessBasedEnumeration $true
New-DfsnRootTarget -Path '\\corp.example.com\Files' -TargetPath '\\SRV-FS02\Files'

# Folder with two targets, failback, preferred target
New-DfsnFolder -Path '\\corp.example.com\Files\Projects' -TargetPath '\\SRV-FS01\Projects' -EnableTargetFailback $true
New-DfsnFolderTarget -Path '\\corp.example.com\Files\Projects' -TargetPath '\\SRV-FS02\Projects'
Set-DfsnFolderTarget -Path '\\corp.example.com\Files\Projects' -TargetPath '\\SRV-FS01\Projects' -ReferralPriorityClass GlobalHigh

# Replication group, full mesh between two members
New-DfsReplicationGroup -GroupName 'RG-Projects'
New-DfsReplicatedFolder -GroupName 'RG-Projects' -FolderName 'Projects'
Add-DfsrMember -GroupName 'RG-Projects' -ComputerName 'SRV-FS01','SRV-FS02'
Add-DfsrConnection -GroupName 'RG-Projects' -SourceComputerName 'SRV-FS01' -DestinationComputerName 'SRV-FS02'
Set-DfsrMembership -GroupName 'RG-Projects' -FolderName 'Projects' -ComputerName 'SRV-FS01' `
    -ContentPath 'E:\Projects' -PrimaryMember $true -StagingPathQuotaInMB 8192 -Force
Set-DfsrMembership -GroupName 'RG-Projects' -FolderName 'Projects' -ComputerName 'SRV-FS02' `
    -ContentPath 'E:\Projects' -StagingPathQuotaInMB 8192 -Force
Update-DfsrConfigurationFromAD -ComputerName 'SRV-FS01','SRV-FS02'

# Bandwidth schedule: 16 Mbps 08:00–18:00 weekdays (applied to the group schedule)
Set-DfsrGroupSchedule -GroupName 'RG-Projects' -Day Monday,Tuesday,Wednesday,Thursday,Friday `
    -BandwidthDetail ('FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF' + ('A' * 40) + 'FFFFFFFFFFFFFFFFFFFFFFFF')
```

The `-BandwidthDetail` string has 96 hex characters (one per 15 minutes); `0` = no replication, `1`–`E` = 16 Kbps, 64 Kbps, 128 Kbps, 256 Kbps, 512 Kbps, 1, 2, 4, 8, 16 (`A`), 32, 64, 128, 256 Mbps, `F` = full bandwidth.

## Verification Commands

| Command | Look for |
|---|---|
| `Get-DfsnRoot -Path \\corp.example.com\Files \| fl *` | Type DomainV2, State Online, Flags `AccessBased Enumeration` |
| `Get-DfsnRootTarget -Path \\corp.example.com\Files` | Two namespace servers Online |
| `Get-DfsnFolderTarget -Path \\corp.example.com\Files\Projects` | Targets, State, ReferralPriorityClass |
| `dfsdiag /testdcs /domain:corp.example.com`, `dfsdiag /testreferral /dfspath:\\corp.example.com\Files\Projects` | Consistent namespace metadata, referral ordering |
| Client: `dfsutil /pktinfo` (or Explorer → Properties → DFS tab) | Active target, referral cache |
| Client: `dfsutil cache referral flush` | Force new referral |
| `Get-DfsrMembership -GroupName RG-Projects` | ContentPath, PrimaryMember, StagingPathQuotaInMB |
| `Get-DfsrBacklog -GroupName RG-Projects -FolderName Projects -SourceComputerName SRV-FS01 -DestinationComputerName SRV-FS02` | Files waiting (0 when converged) |
| `dfsrdiag backlog /rgname:RG-Projects /rfname:Projects /smem:SRV-FS01 /rmem:SRV-FS02` | Same, classic tool |
| `dfsrdiag replicationstate /member:SRV-FS02` | Active inbound/outbound transfers |
| `Start-DfsrPropagationTest` / `Write-DfsrPropagationReport` | End-to-end propagation time |
| `Write-DfsrHealthReport -GroupName RG-Projects -ReferenceComputerName SRV-FS01 -Path C:\Reports` | HTML health report with errors/warnings |
| `Get-WinEvent -LogName 'DFS Replication' -MaxEvents 30` | 4104, 4202/4204, 2212 etc. |

## Troubleshooting

| Symptom | Likely cause | Diagnostic / fix |
|---|---|---|
| Branch users open files across the WAN | Subnet not mapped to AD site, priority class forcing remote target | `nltest /dsgetsite` on client; `Get-ADReplicationSubnet` |
| Clients keep using a decommissioned server | Referral cache TTL; target not removed/disabled | Disable target (`-State Offline`), wait TTL, `dfsutil cache referral flush` |
| Namespace unreachable when one server down | Only one namespace server | Add `New-DfsnRootTarget` |
| Replication very slow, events 4202/4204 every few minutes | Staging quota too small | Increase `StagingPathQuotaInMB` |
| New member never replicates (event 4102 but no 4104) | Primary member not set / AD config not polled / primary offline | `Get-DfsrMembership`, `dfsrdiag pollad` |
| Replication stopped after power loss | Dirty shutdown (2212/2213) | Follow event text: `wmic /namespace:\\root\microsoftdfs path dfsrVolumeConfig where volumeGuid="<GUID>" call ResumeReplication` |
| Edits disappear | Same file edited on two members → conflict | `ConflictAndDeleted` manifest; design single active target |
| Partner unreachable (5002/5008) | RPC/firewall/DNS | `Test-NetConnection SRV-FS02 -Port 135`, dynamic RPC range |

## Knowledge Check

**Q1.** Why choose a domain-based namespace in Windows Server 2008 mode?

<details><summary>Answer</summary>

The namespace path is independent of any server (`\\corp.example.com\...`), metadata is stored in AD per folder (scales to 50 000 folders), multiple namespace servers give redundancy, and ABE and site-costed referrals are supported.

</details>

**Q2.** A client in the branch site is referred to the HQ target first. List two possible reasons.

<details><summary>Answer</summary>

The client's subnet is not associated with the branch AD site (so it is "out of site"), or the HQ target has a priority class such as GlobalHigh. Out-of-site ordering by cost can also prefer HQ if no branch target exists.

</details>

**Q3.** What does the primary member do in DFSR?

<details><summary>Answer</summary>

During initial replication only, its content is authoritative: differing files on other members are moved to the PreExisting folder and replaced. After initial replication completes, the flag has no effect.

</details>

**Q4.** How should you size the staging quota for a read-write replicated folder?

<details><summary>Answer</summary>

At least the combined size of the 32 largest files in the replicated folder (16 for read-only), with extra headroom on busy hubs. Repeated events 4202/4204 indicate the quota is too small.

</details>

**Q5.** Why is DFSR a poor choice for a shared Excel workbook edited in two sites at the same time?

<details><summary>Answer</summary>

DFSR does not replicate file locks. Both copies can be edited; on replication the last writer wins and the other version goes to ConflictAndDeleted — data loss from the user's perspective.

</details>

**Q6.** What tool shows how many files are waiting to replicate from SRV-FS01 to SRV-FS02?

<details><summary>Answer</summary>

`Get-DfsrBacklog -GroupName ... -FolderName ... -SourceComputerName SRV-FS01 -DestinationComputerName SRV-FS02`, or `dfsrdiag backlog /rgname: /rfname: /smem:SRV-FS01 /rmem:SRV-FS02`.

</details>

**Q7.** What is RDC and when is it used?

<details><summary>Answer</summary>

Remote Differential Compression compares signatures of file chunks so only changed blocks are sent. DFSR uses it for files of 64 KB or larger.

</details>

**Q8.** How do you take a folder target out of service without users noticing?

<details><summary>Answer</summary>

Set the target state to Offline (`Set-DfsnFolderTarget -State Offline`); new referrals exclude it and clients move after their cache TTL expires or on failover. Remove it later.

</details>

## Labs

| Lab | Level | Purpose |
|---|---|---|
| [win-lab-04-02-dfs-namespace-replication](labs/win-lab-04-02-dfs-namespace-replication/README.md) | Fundamentals | Domain-based namespace with two namespace servers, two folder targets, two-member DFSR, staging sizing, health report and backlog |
| [win-lab-04-02-02-multisite-dfs-hub-spoke-readonly](labs/win-lab-04-02-02-multisite-dfs-hub-spoke-readonly/README.md) | Intermediate | Three AD sites over IOSv, site-costed namespace with a branch namespace server, hub-and-spoke DFSR, bandwidth schedule, filters, read-only replica |
| [win-lab-04-02-03-dfsr-backlog-recovery](labs/win-lab-04-02-03-dfsr-backlog-recovery/README.md) | Advanced | Six-fault DFSR hunt: dirty shutdown resume, one-way connection, Temporary attribute, filter, read-only drift, conflict recovery and non-authoritative resync |

Related: [File storage and permissions](../01-file-storage-and-permissions/README.md), [FSMO and replication (SYSVOL DFSR)](../../02-active-directory/04-fsmo-and-replication/README.md).

### References

- Microsoft Learn — DFS Namespaces overview: <https://learn.microsoft.com/windows-server/storage/dfs-namespaces/dfs-overview>
- Microsoft Learn — DFS Replication overview: <https://learn.microsoft.com/windows-server/storage/dfs-replication/dfsr-overview>
- Microsoft Learn — DFSN and DFSR PowerShell modules: <https://learn.microsoft.com/powershell/module/dfsn/>, <https://learn.microsoft.com/powershell/module/dfsr/>
- Microsoft Learn — Azure File Sync planning: <https://learn.microsoft.com/azure/storage/file-sync/file-sync-planning>

## ملخص بالعربية

**DFS Namespaces** يقدّم مساراً موحداً مثل `\\corp.example.com\Files` يخفي أسماء الخوادم الفعلية؛ كل مجلد افتراضي يشير إلى folder target واحد أو أكثر، ويحصل العميل على قائمة referral مرتبة حسب موقع AD (site) ويحفظها مؤقتاً. النوع المفضل هو domain-based بوضع Windows Server 2008 مع أكثر من namespace server للتوافر العالي، ويمكن تفعيل ABE وتحديد أولوية الأهداف.

**DFS Replication** نسخ متعدد الرئيسيات يستخدم RDC لإرسال الأجزاء المتغيرة فقط. في النسخ الأولي يكون الـ primary member هو المرجع. منطقة **staging** يجب ألا تقل عن حجم أكبر 32 ملفاً، وإلا تظهر الأحداث 4202 و4204 ويصبح النسخ بطيئاً جداً. DFSR لا ينسخ أقفال الملفات، لذلك التعديل المتزامن في موقعين يسبب تعارضات (آخر كاتب يفوز).

للمراقبة استخدم `Get-DfsrBacklog` و`dfsrdiag backlog` و`Write-DfsrHealthReport`، وللعملاء `dfsutil /pktinfo` و`dfsutil cache referral flush`.
