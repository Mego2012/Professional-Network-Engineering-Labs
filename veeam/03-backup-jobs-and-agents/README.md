# Module 03 — Backup Jobs, Application-Aware Processing and Veeam Agents

**Scope:** Exam — VMCE+ (Veeam Backup & Replication v13). Legacy mapping: VMCE v12 (exam retired 2026-03-31).

A backup job tells VBR **what** to protect, **where** to store it, **how**
(processing options) and **when**. This module covers image-level VM backup on
Hyper-V and vSphere, application-aware processing and guest indexing, Veeam
Agents for Windows and Linux with protection groups, backup copy jobs, job
scheduling and chaining, backup encryption, **unstructured data** (file share / NAS)
backup, and **Veeam Plug-ins for enterprise applications** (Oracle RMAN, SAP HANA,
SAP on Oracle, Microsoft SQL Server, IBM Db2, SAP MaxDB).

## Learning Objectives

- Create image-level backup jobs for Hyper-V and vSphere VMs and explain how changed block tracking (Hyper-V RCT, VMware CBT) and checkpoints/snapshots are used.
- Choose a Hyper-V backup mode (on-host vs off-host proxy) and a VMware transport mode (Direct SAN, Virtual appliance/hot-add, Network).
- Configure application-aware processing (VSS, transaction log handling for SQL Server, guest credentials) and guest file system indexing.
- Protect physical and cloud machines with Veeam Agent for Microsoft Windows and Linux using protection groups, agent backup jobs and agent backup policies.
- Configure backup copy jobs (immediate vs periodic copy) to implement 3-2-1.
- Schedule jobs sensibly (backup windows, retries, chaining vs scheduling) and enable encryption without ever writing a password into a script.
- Configure unstructured data (file share) backup: unstructured data sources, general-purpose backup proxies, cache repository, short-term and archive retention, secondary copies, and choose a restore method (files, entire share, rollback, instant file share recovery).
- Name the enterprise applications Veeam provides plug-ins for, distinguish standalone from managed plug-ins, and configure Veeam Plug-in for Oracle RMAN and an application backup policy.

## Exam Mapping

| Track | Objective area | Notes |
|---|---|---|
| **VMCE+** (VBR v13) | 1.4 backup and backup copy jobs; 1.5 Veeam agents; 1.6 unstructured data (NAS/SMB) backup jobs; 1.13 enterprise application plug-ins; application-aware processing; encryption | Confirm the current exam guide on veeam.com. |
| **Legacy — VMCE v12** (retired 2026-03-31) | Same topics | v12 added direct-to-object backup and per-machine metadata; v13 adds a web UI for many job tasks. |

## Key Concepts

### 1. How an image-level VM backup works

```mermaid
sequenceDiagram
    participant VBR as Backup server
    participant G as Guest OS (APP01)
    participant HV as Hyper-V host / vSphere
    participant PX as Proxy
    participant R as Repository
    VBR->>G: application-aware processing (VSS freeze via runtime process)
    G-->>VBR: applications quiesced
    VBR->>HV: create checkpoint (Hyper-V) / snapshot (vSphere)
    VBR->>G: VSS thaw (seconds later)
    HV->>PX: read changed blocks (RCT / CBT)
    PX->>R: compress, deduplicate, encrypt, write .vib/.vbk
    VBR->>HV: remove checkpoint / snapshot
    VBR->>G: truncate SQL/Exchange logs (if configured)
```

| Concept | Hyper-V | VMware vSphere |
|---|---|---|
| Point-in-time | **Production checkpoint** (VSS-based, Hyper-V 2016+) | VM snapshot |
| Changed block tracking | **RCT** (Resilient Change Tracking, Hyper-V 2016+) | **CBT** |
| Proxy / transport | **On-host** (host is the proxy; simple) or **off-host** (separate server reading a hardware VSS snapshot of the CSV/SMB3 storage; offloads hosts) | **Direct SAN/NFS**, **Virtual appliance (hot-add)**, **Network (NBD/NBDSSL)** — automatic selection falls back in that order |
| Source | Standalone host, failover cluster, SCVMM | vCenter (recommended) or standalone ESXi |

### 2. Job settings that matter

| Setting | Recommendation |
|---|---|
| Objects | Add containers (host, cluster, folder, tag) rather than individual VMs so new VMs are protected automatically; use exclusions for disks/VMs you must not back up |
| Storage | Target repository/SOBR; retention days; *Advanced*: synthetic full weekly, health check monthly, compression *Optimal*, storage optimization by block size (default 1 MB blocks in v12+; *4 MB* for large-scale) |
| Guest processing | Application-aware processing + guest credentials; indexing only where file search is needed |
| Schedule | Daily in the backup window, automatic retry (default 3 times), backup window termination for long-running jobs |
| Notifications | Email per job or global (Module 06) |

### 3. Application-aware processing (AAP)

AAP makes the backup **application-consistent**: Veeam deploys a temporary
runtime process (or persistent guest agent) into the Windows guest, invokes
**VSS** so applications such as SQL Server, Exchange and AD flush and freeze
their data, and then handles transaction logs.

| Option | Effect |
|---|---|
| Require successful processing | Job fails if VSS fails (strict) vs *Try* (falls back to crash-consistent with a warning) |
| SQL: Truncate logs | Logs truncated after a successful backup (database in FULL recovery stays small) |
| SQL: Do not truncate logs | Another tool manages logs |
| SQL: **Backup logs periodically** (e.g. every 15 min) | Log backups (`.vlb`) shipped to the repository → point-in-time restore |
| Copy-only | Use when another backup product owns the log chain |
| Guest credentials | Account with local Administrators in the guest (plus SQL `sysadmin` for log processing); per-VM overrides allowed |
| Guest interaction proxy | Windows server that deploys the runtime process; place near guests in isolated networks |
| Hyper-V without network path | Guest processing can use **PowerShell Direct** on Hyper-V 2016+ hosts when the guest is not reachable over the network (check requirements for your version) |

Linux guests: pre-/post-freeze scripts and native application support (e.g.
Oracle, PostgreSQL) via SSH credentials.

**Guest file system indexing** builds a catalog of files inside the backup so
operators can search for files without mounting restore points (search is
exposed through Enterprise Manager). It costs time and catalog space — enable it
only where file search is needed (file servers).

### 4. Veeam Agents and protection groups

```mermaid
flowchart LR
    subgraph VBR["Backup server"]
        PG["Protection group<br/>(AD OU / list / CSV / cloud)"]
        JOB["Agent backup JOB<br/>(managed by backup server)"]
        POL["Agent backup POLICY<br/>(managed by agent)"]
    end
    PG -- "rescan, deploy agent" --> A1["SRV-PHY01<br/>Veeam Agent for Windows"]
    PG --> A2["Linux server<br/>Veeam Agent for Linux"]
    JOB -- "server starts the job" --> A1
    POL -- "settings pushed; agent<br/>runs on its own schedule" --> A2
    A1 == "data" ==> REPO[("Repository")]
    A2 == "data" ==> REPO
```

| Item | Detail |
|---|---|
| Protection group | Container of computers: individual computers (DNS/IP), **AD objects** (OU, group), **CSV file**, pre-installed agents (for computers the server cannot reach). Rescan schedule discovers new machines and deploys/upgrades agents automatically. |
| Agent backup **job** (*managed by backup server*) | For always-online **servers** and **failover clusters**; the backup server starts the job, like a VM job. |
| Agent backup **policy** (*managed by agent*) | For **workstations/laptops** that may be offline; the agent runs the backup itself according to the policy pushed from the server. |
| Backup mode | Entire computer (bare-metal recovery), volume-level, or file-level (slower; folder/mask filters) |
| Recovery media | Bootable ISO for bare-metal restore — create and test it |
| Licensing | Agents consume instances (servers and workstations count differently; check VUL rules) |

### 5. Backup copy jobs

| Mode | Behaviour | Use |
|---|---|---|
| **Immediate copy** (mirroring) | Copies every new restore point as soon as it appears; can include SQL/Oracle log backups | Most offsite copies |
| **Periodic copy** (pruning) | Copies the latest restore point once per interval | Low-bandwidth links, GFS-only archive copies |

The copy has its **own** retention and GFS and may target a different
repository type (e.g. hardened repo or object storage). WAN accelerators can be
used for slow links. A backup copy is a *copy*, not a move — the source chain
stays.

### 6. Scheduling and chaining

- Prefer **scheduled start times** with a *backup window* rather than chaining
  jobs ("After this job"): a failed or long job in a chain delays every job
  after it, and resource scheduling already queues tasks.
- Spread heavy jobs; use automatic retries; avoid running active fulls of many
  jobs at the same time.
- Backup copy immediate mode does not need a schedule — it follows the source.

### 7. Encryption

- AES-256 encryption at job level (*Storage → Advanced → Storage → Enable backup
  file encryption*), for backup copy jobs, and for traffic (network traffic
  encryption between data movers, enabled by default across non-private
  networks).
- Passwords are stored in the configuration database with a **hint**. If the
  password is lost and no recovery mechanism exists, the backup is
  **unrecoverable**. Mitigations: **Enterprise Manager password loss protection**
  (Enterprise Manager keyset embedded in encrypted backups) or, in recent
  versions, a **KMS** integration — check your version.
- Scripts must obtain passwords from `Read-Host -AsSecureString` (or a secret
  vault); never from a literal string. See TS-VBR-004.

### 8. Unstructured data (file share and NAS) backup

v13 calls file share and object storage sources **unstructured data**; the job is a **file backup job** (older
versions: *NAS backup job*). It is a file-level backup, not an image: Veeam enumerates the share, builds a CRC tree of
files and folders and transfers only changed files on each run.

```mermaid
flowchart LR
    SRC["Unstructured data source<br/>SMB share / NFS export /<br/>Windows or Linux file server"] -- "read (direct, VSS or<br/>storage snapshot)" --> PX["General-purpose<br/>backup proxy"]
    PX -- "metadata (.vcache)" --> CACHE[("Cache repository<br/>not ReFS, near the proxy")]
    PX == "files and versions" ==> REPO[("Backup repository<br/>short-term retention")]
    REPO -- "older versions" --> ARCH[("Archive repository<br/>object storage, long-term")]
    REPO -. "secondary target<br/>(backup copy)" .-> REPO2[("Second repository")]
```

| Component | Role | Notes |
|---|---|---|
| **Unstructured data source** | What you protect: SMB (CIFS) share, NFS share, Windows/Linux file server, NAS filer, object storage bucket | Added under *Inventory → Unstructured Data*; SMB path format `\\server\share` |
| **Processing mode** | *Direct* (read the live share), *VSS snapshot* (Windows file servers; SMB only under conditions), *storage snapshot* (read a NAS snapshot folder) | Snapshots give a consistent point in time for busy shares |
| **General-purpose backup proxy** | Reads the share and moves data | A Windows/Linux managed server; size it by the number of files, not only by TB |
| **Cache repository** | Holds the metadata (`.vcache`) that makes incremental runs fast | Any repository in the infrastructure; Veeam advises **not** to use ReFS for it; keep it close to the proxy |
| **Backup repository** | Short-term retention (days/months) of all file versions | Block repository or object storage |
| **Archive repository** | Long-term retention of older versions | Object storage; not the capacity tier of a SOBR (file backup jobs cannot target the capacity tier) |
| **Secondary target** | Backup copy of the file share backup | Configured in the job (*secondary target*) or as a copy job |

Restore options: **restore specific files and folders**, **restore the entire share** to the original or another
location, **roll back to a point in time** (reverts only files changed after the chosen point — the ransomware
case), and **instant file share recovery** (publishes a point-in-time state; read-only for NFS, read/write for SMB
with later *migrate to production*). Malware detection can also cover file share backups in v13.1+ (Threat Hunter
scans). Licensing: file share backup is licensed by capacity units/instances — check the current Veeam licensing
policy and Community Edition limits on veeam.com.

PowerShell (verified in the v13 reference):

```powershell
$cache = Get-VBRBackupRepository -Name 'CACHE-NTFS'
$cred  = Get-VBRCredentials -Name 'CORP\svc-vbr-nas'
Add-VBRNASSMBServer -Path '\\srv-fs02.corp.example.com\Projects' -AccessCredentials $cred -CacheRepository $cache -ProcessingMode VSSSnapshot
$share = Get-VBRUnstructuredServer -Name '\\srv-fs02.corp.example.com\Projects'
$obj   = New-VBRNASBackupJobObject -Server $share -Path '\\srv-fs02.corp.example.com\Projects'
Add-VBRNASBackupJob -Name 'FB-PROJECTS' -BackupObject $obj -ShortTermBackupRepository (Get-VBRBackupRepository -Name 'LAB-REPO-01')
```

### 9. Veeam Plug-ins for enterprise applications

Some databases are protected best by their **own** backup tool (RMAN, SAP HANA backint, SQL Server native backup,
Db2). A Veeam Plug-in plugs Veeam storage into that tool: the DBA keeps using RMAN/HANA Studio/SSMS, and the data
lands in a Veeam repository with Veeam retention, encryption, immutability and backup copy.

| Plug-in | Integrates with | Managed from VBR (v13)? |
|---|---|---|
| **Veeam Plug-in for Oracle RMAN** | Oracle RMAN as an `SBT_TAPE` device (Windows, Linux, Solaris, AIX) | Yes — protection group + application backup policy |
| **Veeam Plug-in for SAP HANA** | SAP HANA backint interface | Yes |
| **Veeam Plug-in for SAP on Oracle** | SAP BR*Tools (BRBACKUP/BRARCHIVE) | Yes |
| **Veeam Plug-in for Microsoft SQL Server** | SQL Server native backup | Yes |
| **Veeam Plug-in for IBM Db2** | Db2 vendor library | No — standalone only |
| **Veeam Plug-in for SAP MaxDB** | MaxDB backup | No — standalone only |

v13 also protects **MongoDB** replica sets and **Epic EHR** (InterSystems IRIS) deployments from the backup server,
and Veeam ships plug-ins for hypervisors and clouds (Nutanix AHV, Proxmox, AWS, Azure, Google Cloud) — those are a
different product family and not what "enterprise application plug-ins" means here.

| Mode | How it works | When |
|---|---|---|
| **Standalone** | You install the plug-in on the database server and run its configuration tool (Oracle: `OracleRMANConfigTool --wizard`); RMAN scripts or the DBA's scheduler run the backups | DBA-owned backups, unsupported platforms for management (Db2, MaxDB, AIX/Solaris) |
| **Managed** | VBR discovers the server through a **protection group**, deploys the plug-in, and an **application backup policy** sets schedule, retention, log backups; statistics in the console | Central control by the backup team |

Key facts: the database server talks to the backup server on TCP **10006** (and 443) and sends data **directly** to
the repository data mover on TCP **6162**; a protected database server consumes one licence instance (a VM that is also
backed up image-level is counted once); plug-in backups can be copied with a **backup copy job** and restored with the
application's own tools or with **Veeam Explorer for Oracle/SAP HANA/SQL Server**. Version rule: VBR 13.1 supports
plug-ins from version 13 only — upgrade plug-ins together with the backup server.

Oracle RMAN example after configuration (standalone mode):

```sql
-- RMAN, connected to the target database; Veeam Plug-in configured the SBT_TAPE channel
RUN { BACKUP DATABASE PLUS ARCHIVELOG; }
LIST BACKUP SUMMARY;
```

## Configuration Reference

```powershell
Import-Module Veeam.Backup.PowerShell
Connect-VBRServer -Server localhost -Credential (Get-Credential -Message 'Veeam console')

# Hyper-V VM backup job to the hardened repository
$vms  = Find-VBRHvEntity -Name 'APP01', 'FS01'
$repo = Get-VBRBackupRepository -Name 'HARDENED-01'
$job  = Add-VBRHvBackupJob -Name 'BJ-HV-APP' -Entity $vms -BackupRepository $repo -Description 'Lab Hyper-V job'

# Daily at 22:00 and enable the schedule
Set-VBRJobSchedule -Job $job -Daily -At '22:00' | Out-Null
Enable-VBRJobSchedule -Job $job | Out-Null

# Encryption key from a secure prompt (never a literal)
$pw  = Read-Host -AsSecureString -Prompt 'Backup encryption password'
$key = Add-VBREncryptionKey -Password $pw -Description 'BJ-HV-APP key - hint stored in password vault entry LAB-VBR-01'

# Run and inspect
Start-VBRJob -Job $job -RunAsync
Get-VBRBackupSession | Where-Object JobName -eq 'BJ-HV-APP' |
    Sort-Object CreationTime -Descending | Select-Object -First 3 JobName, Result, CreationTime, EndTime

# Agents
Get-VBRProtectionGroup | Select-Object Name, Type
Get-VBRComputerBackupJob | Select-Object Name, Mode, BackupType
```

Guest processing options (AAP, logs, credentials) and agent jobs are configured
in the console in this track; the PowerShell objects for them differ between
versions — check the reference before scripting them.

## Verification Commands

| Command / place | What to look for |
|---|---|
| `Get-VBRJob \| Select Name, JobType, IsScheduleEnabled` | Job exists, schedule enabled |
| `Get-VBRBackupSession` | `Result` = `Success` (or `Warning` with reason) |
| Console job session → VM details | "Application-aware processing completed", "Using backup proxy HV01 for retrieving..." (`[hvonhost]` mode), "Changed block tracking (RCT)" |
| In guest: `vssadmin list writers` | All writers `Stable`, `No error` |
| `Get-VBRRestorePoint -Backup (Get-VBRBackup -Name BJ-HV-APP)` | New points per run |
| `Get-VBRComputerBackupJob` / console *Physical Infrastructure* | Agent installed, job last result |

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| "Failed to prepare guest for hot backup" / VSS errors | Wrong guest credentials, writer in failed state, insufficient shadow storage | Test credentials in the job wizard, `vssadmin list writers`, restart the service owning the writer; see TS-VBR-002 |
| Job falls back to crash-consistent | *Try application processing* + VSS error | Fix VSS; switch to *Require successful processing* for critical apps |
| SQL log keeps growing | Logs not truncated / log backup disabled | Choose *Truncate logs* or *Backup logs periodically* |
| Hyper-V backup slow or full reads every time | RCT reset after host/VM changes or VM configuration version too old | Update VM configuration version; one full read rebuilds RCT |
| VMware job uses NBD unexpectedly | Hot-add/Direct SAN not possible from chosen proxy | Check proxy placement, datastore access, transport mode selection |
| Agent not deployed | Firewall/admin share on the computer, protection group rescan failed | Check rescan log, 445/135, credentials |
| Backup copy "waiting for new restore point" | Normal for periodic copy between intervals | Use immediate copy if needed |
| Encrypted backup cannot be imported | Password lost | Enterprise Manager key recovery if configured; otherwise unrecoverable (TS-VBR-004) |
| File backup job slow on every run, high load on the proxy | Cache repository on ReFS or far from the proxy; millions of small files | Move the cache repository to NTFS/XFS next to the proxy; add proxies; split the share into several job objects |
| File backup job: access denied on some folders | Share or NTFS permissions of the share account; files locked in *Direct* mode | Grant the backup account read on share and NTFS (or use backup operator rights); use VSS snapshot mode |
| RMAN `ORA-27211`/`ORA-19554` (media management library) | Plug-in not configured for this Oracle home, wrong `SBT_LIBRARY` path, plug-in version older than VBR | Re-run `OracleRMANConfigTool --wizard` as an OSDBA user; check `CONFIGURE CHANNEL` in `SHOW ALL`; upgrade the plug-in |
| Plug-in backup fails with licence error | No free instance in the VBR licence | Check *Licence* in the console; plug-in checks licence on every backup |

## Knowledge Check

**Q1.** Which Hyper-V feature does Veeam use for incremental backups on Windows Server 2016 and later?

<details><summary>Answer</summary>

Resilient Change Tracking (RCT), together with production checkpoints for the point-in-time image.

</details>

**Q2.** Difference between an on-host and an off-host Hyper-V backup proxy?

<details><summary>Answer</summary>

On-host: the Hyper-V host itself reads the VM data (simple, uses host resources). Off-host: a separate Windows server reads data from a transportable hardware VSS snapshot of the shared storage, offloading the hosts (requires compatible storage).

</details>

**Q3.** What does application-aware processing add to an image-level backup?

<details><summary>Answer</summary>

It quiesces applications with VSS inside the guest so the image is application-consistent, and it handles transaction logs (truncate, copy-only, or periodic log backup).

</details>

**Q4.** When would you use an agent backup policy instead of an agent backup job?

<details><summary>Answer</summary>

For workstations/laptops that are not always online — the agent runs the backup itself according to the policy. Jobs managed by the backup server suit always-on servers and clusters.

</details>

**Q5.** What is a protection group?

<details><summary>Answer</summary>

A container of computers for agent management (individual computers, AD objects, CSV list, pre-installed agents, cloud machines). VBR rescans it, deploys/upgrades agents and uses it as the source for agent jobs/policies.

</details>

**Q6.** Immediate copy vs periodic copy in backup copy jobs?

<details><summary>Answer</summary>

Immediate copy mirrors every new restore point (and log backups) as soon as it appears; periodic copy copies the latest point once per interval.

</details>

**Q7.** Why is scheduling preferred to chaining jobs?

<details><summary>Answer</summary>

A failure or delay in one chained job delays all later ones; scheduled starts with resource scheduling are more predictable and resilient.

</details>

**Q8.** How must a script obtain a backup encryption password?

<details><summary>Answer</summary>

Interactively with `Read-Host -AsSecureString` (or from a secret vault) — never as a literal string in the script or with `ConvertTo-SecureString -AsPlainText`.

</details>

**Q9.** What happens if the encryption password is lost and no Enterprise Manager key protection or KMS is configured?

<details><summary>Answer</summary>

The encrypted backups cannot be restored — Veeam has no back door.

</details>

**Q10.** Which repository holds the `.vcache` metadata of a file backup job, and which file system should it avoid?

<details><summary>Answer</summary>

The **cache repository**, selected when you add the unstructured data source. Veeam advises against ReFS for it because it can degrade backup performance; use NTFS or XFS close to the proxy.

</details>

**Q11.** Ransomware encrypted 3 % of the files on a 2 TB SMB share at 10:15. Which file share restore option restores only those files to their 09:00 state?

<details><summary>Answer</summary>

**Roll back to a point in time** — it reverts files changed after the selected restore point and leaves unchanged files alone. Restoring the entire share would rewrite everything.

</details>

**Q12.** Name four enterprise applications for which Veeam provides plug-ins, and two that cannot be managed centrally from VBR.

<details><summary>Answer</summary>

Oracle RMAN, SAP HANA, SAP on Oracle, Microsoft SQL Server, IBM Db2, SAP MaxDB. Db2 and MaxDB plug-ins are standalone only.

</details>

**Q13.** In standalone mode, which network flows does the Oracle server need for Veeam Plug-in for Oracle RMAN?

<details><summary>Answer</summary>

Database server → backup server TCP 10006 (and 443) for control; database server → repository/gateway TCP 6162 for data, which bypasses the backup server.

</details>

## Labs

| Lab | Level | Description |
|---|---|---|
| [vbr-lab-03-02-file-server-agent-and-file-share-backup](labs/vbr-lab-03-02-file-server-agent-and-file-share-backup/README.md) | Fundamentals | Physical file server: Veeam Agent OS backup via a protection group plus an SMB file backup job with cache repository; incremental measurement and restores against a hash manifest |
| [vbr-lab-03-05-oracle-rman-plugin-standalone](labs/vbr-lab-03-05-oracle-rman-plugin-standalone/README.md) | Fundamentals | Veeam Plug-in for Oracle RMAN in standalone mode: install, `OracleRMANConfigTool`, RMAN backups to a Veeam repository, validate and tablespace restore |
| [vbr-lab-03-01-hyperv-and-agent-backup](labs/vbr-lab-03-01-hyperv-and-agent-backup/README.md) | Intermediate | Hyper-V VM backup job with application-aware processing and encryption, Veeam Agent for Windows via a protection group, and a backup copy job |
| [vbr-lab-03-03-file-share-archive-copy-and-restore](labs/vbr-lab-03-03-file-share-archive-copy-and-restore/README.md) | Intermediate | SMB and NFS sources, file version design, archive to object storage, secondary target, entire-share restore measured against an RTO |
| [vbr-lab-03-06-managed-plugin-policy-and-backup-copy](labs/vbr-lab-03-06-managed-plugin-policy-and-backup-copy/README.md) | Intermediate | Managed plug-in: protection group deployment, application backup policy with 15-minute log backups, plug-in backup copy job, measured log RPO, recovery token |
| [vbr-lab-03-04-agent-and-file-share-recovery-drill](labs/vbr-lab-03-04-agent-and-file-share-recovery-drill/README.md) | Advanced | Timed drill: ransomware on a share (instant file share recovery + rollback) and loss of the server (bare-metal recovery), RPO/RTO evidence and faults |

### References

- VBR User Guide for Microsoft Hyper-V / VMware vSphere — Backup, Application-Aware Processing, Backup Copy: <https://helpcenter.veeam.com/docs/vbr/>
- Veeam Agent Management Guide: <https://helpcenter.veeam.com/docs/vbr/>
- Veeam PowerShell Reference: <https://helpcenter.veeam.com/docs/vbr/powershell/>
- Microsoft — Hyper-V Resilient Change Tracking and production checkpoints: <https://learn.microsoft.com/windows-server/virtualization/hyper-v/>

## ملخص بالعربية

**مهمة النسخ** (Backup job) تحدد ما يُنسخ وأين يُخزَّن وكيف ومتى. في Hyper-V
يستخدم Veeam نقاط **production checkpoint** وتقنية **RCT** لتتبع الكتل
المتغيرة، وفي vSphere يستخدم **snapshot** و**CBT** مع أنماط نقل مثل Direct SAN
وhot-add وNetwork. **المعالجة الواعية بالتطبيقات** (Application-aware
processing) تستدعي VSS داخل النظام الضيف لجعل النسخة متسقة على مستوى التطبيق،
وتدير سجلات SQL (اقتطاع أو نسخ دوري للسجلات)، وتحتاج حساباً بصلاحيات مدير محلي
داخل الجهاز. **Veeam Agent** لنظامي Windows وLinux يحمي الخوادم الفيزيائية
والسحابية عبر **Protection group**؛ وتُستخدم **Backup job** للخوادم الدائمة
الاتصال و**Backup policy** للأجهزة المحمولة. **Backup copy job** تنسخ نقاط
الاستعادة إلى مستودع آخر بنمط فوري أو دوري لتحقيق قاعدة 3-2-1. يُفضَّل جدولة
المهام بأوقات محددة بدلاً من ربطها ببعض. وعند تفعيل **التشفير** يجب إدخال كلمة
المرور بشكل آمن وعدم كتابتها في السكربتات، لأن فقدانها يعني فقدان النسخ ما لم
تكن حماية Enterprise Manager أو KMS مفعّلة.

**البيانات غير المهيكلة** (مشاركات SMB/NFS وخوادم الملفات) تُحمى بمهمة **File backup job** تستخدم
**General-purpose proxy** و**Cache repository** (يُفضَّل ألا يكون ReFS) ومستودعاً للاحتفاظ القصير ومستودع أرشفة
للاحتفاظ الطويل، وتتيح الاستعادة استرجاع ملفات محددة أو المشاركة كاملة أو **Rollback** إلى نقطة زمنية أو
**Instant file share recovery**. أما **Veeam Plug-ins** فتربط أدوات قواعد البيانات الأصلية بمستودعات Veeam:
Oracle RMAN وSAP HANA وSAP on Oracle وMicrosoft SQL Server وIBM Db2 وSAP MaxDB، وتعمل بنمط مستقل
(Standalone) أو مُدار من خادم Veeam عبر Protection group وApplication backup policy.
