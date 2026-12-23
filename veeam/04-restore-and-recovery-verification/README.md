# Module 04 — Restore Operations and Recovery Verification

**Scope:** Exam — VMCE+ (Veeam Backup & Replication v13). Legacy mapping: VMCE v12 (exam retired 2026-03-31).

Nobody needs backups; everybody needs **restores**. This module covers every
restore type in VBR — full VM restore, Instant Recovery, disk and file-level
restore, application item restore with Veeam Explorers, restore to Hyper-V or
Azure from any backup — plus **secure restore** (malware scanning before data
returns to production) and **SureBackup**, the automated recovery verification
that turns the "0" of 3-2-1-1-0 into evidence.

## Learning Objectives

- Choose the right restore type for a given incident by RTO, scope and risk.
- Perform full VM restore to the original or a new location and explain the *quick rollback* option.
- Run Instant Recovery, explain where writes go while the VM runs from backup, and finalize with *Migrate to production*.
- Restore guest files (Windows and Linux) and application items with Veeam Explorers for Active Directory, SQL Server and Exchange.
- Describe cross-platform restore: Instant Recovery to Hyper-V from any backup and restore to Microsoft Azure.
- Configure secure restore (antivirus scan of mounted disks) and interpret its outcomes.
- Build a SureBackup job with an application group and virtual lab and interpret verification results; use the content scan only mode for daily integrity and malware checks.
- Recover databases from Veeam Plug-in backups (point in time, another server) and delegate file restores through Enterprise Manager.

## Exam Mapping

| Track | Objective area | Notes |
|---|---|---|
| **VMCE+** (VBR v13) | Restore scenarios (VM, file, application items, Instant Recovery); recovery verification (SureBackup); secure restore and malware detection | Confirm the current exam guide on veeam.com. |
| **Legacy — VMCE v12** (retired 2026-03-31) | Same | v12 added SureBackup backup-verification-only mode and enhanced malware scanning options. |

## Key Concepts

### 1. Choosing a restore type

```mermaid
flowchart TD
    A["What was lost?"] --> B{"Whole machine?"}
    B -- Yes --> C{"RTO minutes?"}
    C -- Yes --> IR["Instant Recovery<br/>run from backup, then migrate"]
    C -- No --> FULL["Entire VM restore<br/>(quick rollback if VM still exists)"]
    B -- No --> D{"Disk?"}
    D -- Yes --> DISK["Virtual disk restore /<br/>Instant disk recovery"]
    D -- No --> E{"Application object?"}
    E -- Yes --> EXP["Veeam Explorer<br/>AD / SQL / Exchange / SharePoint / Oracle"]
    E -- No --> FLR["Guest file restore<br/>(Windows / Linux)"]
    IR --> S["Secure restore scan<br/>if ransomware suspected"]
    FULL --> S
```

| Restore type | What happens | RTO | Notes |
|---|---|---|---|
| **Entire VM restore** | Data copied back from repository to the host | Hours for large VMs | Original or new location; **quick rollback** restores only changed blocks (uses CBT/RCT) — ideal after a guest OS problem, not after hardware/storage failure |
| **Instant Recovery** | VM started directly from the backup file; Veeam presents the disks through the mount server; writes go to a cache/redo area | Minutes | Performance depends on repository speed; finalize with **Migrate to production** or discard |
| **Instant disk recovery** | Publish one disk to an existing VM | Minutes | |
| **Virtual disk restore** | Copy one VHDX/VMDK back | | Attach to original or other VM |
| **Guest file restore (Windows)** | Disks mounted on the mount server; browse, restore/copy | Minutes | NTFS/ReFS; permissions preserved |
| **Guest file restore (Linux/other FS)** | Helper appliance or helper host mounts the file systems | Minutes | |
| **Veeam Explorers** | Application-aware item restore from image backups | Minutes | AD: objects, attributes, GPOs, DNS records; SQL: database, point-in-time (with log backups), export; Exchange: mailboxes/items, export to PST; also SharePoint, Oracle |
| **Instant Recovery to Hyper-V** | Any VM/agent backup started as a Hyper-V VM | Minutes | Cross-platform DR (e.g. vSphere backup started on Hyper-V) |
| **Restore to Microsoft Azure** | Backup converted and uploaded to an Azure VM (helper appliance in Azure speeds it up) | Hours | Cloud DR / migration |
| **Bare-metal recovery** (agents) | Boot recovery media, restore entire computer | Hours | Test the recovery media driver set |

### 2. Instant Recovery internals

```mermaid
sequenceDiagram
    participant Op as Operator
    participant VBR as Backup server
    participant MS as Mount server / repository
    participant HV as Hyper-V host
    Op->>VBR: Instant Recovery APP01 (restore point, host HV01)
    VBR->>MS: mount restore point (read-only)
    MS->>HV: present virtual disks
    HV->>HV: register and start APP01 (writes to redo/cache)
    Note over HV: users back online - RTO minutes
    Op->>VBR: Migrate to production
    VBR->>HV: copy disks to production storage, switch over
    VBR->>MS: unmount, remove cache
```

Rules: keep the cache on fast storage, do not leave VMs in Instant Recovery for
days, and remember the repository now serves production I/O.

### 3. Secure restore

Before restoring a VM, disk or files, VBR can mount the disks and scan them
with an antivirus installed on the **mount server** (Microsoft Defender and
other supported products defined in the antivirus integration XML). If malware
is found you choose to **abort** the restore, or **continue and disable network
adapters** of the restored VM (VM restore) / skip infected files. The scan log is
in the session details. VBR also offers malware detection during backup (inline
entropy analysis, file-system indexing analysis — Module 06) and v12+ allows
scanning backups for threats with YARA rules (check your version).

### 4. SureBackup

| Building block | Purpose |
|---|---|
| **Virtual lab** | Isolated environment on a Hyper-V host (isolated virtual switches) or ESXi host plus a *proxy appliance* that routes/masquerades so the backup server can reach the isolated VMs |
| **Masquerade network** | Each isolated production subnet (e.g. 10.0.100.0/24) is reachable from the backup server through a masquerade subnet (e.g. 10.199.100.0/24) via a static route to the proxy appliance |
| **Application group** | VMs that must run first so the verified VM can work (DC/DNS before an application server); started in order, kept running for the job |
| **Linked jobs / verified VMs** | Backup jobs whose VMs are verified, with roles (DC, DNS, SQL, web…) |
| **Tests** | Heartbeat (integration services), ping, **application scripts** (port test e.g. 53, 389, 1433, 80), plus **backup file integrity** (CRC of the restore point) and malware scan |
| **Backup verification and content scan only** mode (v12+) | CRC integrity check and malware/YARA content scan of VM and file share backups without booting anything — no virtual lab, no application group (`Add-VBRSureBackupContentScanJob`) |

```mermaid
flowchart LR
    VBR["VBR01 10.0.100.40<br/>route 10.199.100.0/24 via 10.0.100.60"] --> PA
    subgraph VLAB["Virtual lab VLAB-HV01 on HV01"]
        PA["Proxy appliance<br/>prod side 10.0.100.60<br/>isolated side 10.0.100.1"]
        ISO["Isolated switch<br/>(copy of 10.0.100.0/24)"]
        DCI["DC01 (app group)<br/>10.0.100.10 isolated<br/>= 10.199.100.10 masquerade"]
        APPI["APP01 (verified)<br/>10.0.100.51 isolated"]
        PA --- ISO --- DCI
        ISO --- APPI
    end
```

The isolated VMs keep their production IPs; the proxy appliance takes the
production gateway address *inside* the isolated network and translates
masquerade addresses so nothing collides with production.

### 5. Restoring application data from plug-in backups

Backups made by Veeam Plug-ins (Oracle RMAN, SAP HANA, SAP on Oracle, SQL Server, Db2, MaxDB) are restored with the
**application's own tool** — for Oracle, RMAN talks to the plug-in through the `SBT_TAPE` channel:

| Case | How |
|---|---|
| Same server | `RESTORE` / `RECOVER` in RMAN; the plug-in finds the server's own backups |
| Point in time | `SET UNTIL SCN/TIME` + `RESTORE/RECOVER` (whole database or one PDB) |
| Another server | Same OS distribution; plug-in installed there; `OracleRMANConfigTool --set-auth-data-for-restore` (credentials or a **recovery token** from VBR) and `--get-backup-for-restore`; RMAN channel with `SEND "srcBackup=<ID>"` |
| GUI alternative | **Veeam Explorer for Oracle** can restore plug-in backups and export recovery scripts |
| Metadata lost on a hardened repository | Rescan the repository: `.vacm` is regenerated from `.vasm` and the backup is imported |

### 6. Delegated restores with Enterprise Manager

Veeam Backup Enterprise Manager (module 06) federates backup servers in a web UI. For restores it offers: search
across indexed guest files and file share backups, 1-click guest file restore or download, application item restore,
and the **Self-Service File Restore Portal** (`https://<em>/selfrestore`, Windows guests, domain users who are local
administrators of the machine; Enterprise Plus feature). Roles: **Portal Administrator**, **Portal User**, **Restore
Operator**, each limited by a **restore scope** and allowed operations (custom scopes need Enterprise Plus). Restores
done there are audited.

## Configuration Reference

```powershell
Import-Module Veeam.Backup.PowerShell
Connect-VBRServer -Server localhost -Credential (Get-Credential)

# Restore points of APP01, newest first
$backup = Get-VBRBackup -Name 'BJ-HV-AAP'
$rp = Get-VBRRestorePoint -Backup $backup -Name 'APP01' | Sort-Object CreationTime -Descending | Select-Object -First 1

# Entire VM restore to the original location (overwrites APP01) - reason is logged
Start-VBRRestoreVM -RestorePoint $rp -Reason 'CHG-1042 restore APP01 after failed update' -WhatIf

# SureBackup jobs (v12+ cmdlets; older versions used Get-VSBJob)
Get-VBRSureBackupJob | Select-Object Name
Start-VBRSureBackupJob -Job (Get-VBRSureBackupJob -Name 'SB-APP01')

# Sessions
Get-VBRBackupSession | Sort-Object CreationTime -Descending | Select-Object -First 5 JobName, Result
```

Instant Recovery, file-level restore and Veeam Explorer operations are run
from the console in this track (*Home → Backups → Disk → right-click the
machine*). Instant Recovery and Explorer cmdlets differ by platform and
version; consult the PowerShell reference before scripting them.

## Verification Commands

| Check | What to look for |
|---|---|
| Restore session in console / `Get-VBRBackupSession` | `Success`; restore reason recorded (audit) |
| After Instant Recovery: console *Home → Instant Recovery* | VM listed as *Mounted/Running*; after migration it disappears |
| In restored guest | Services up, application test (e.g. `Invoke-Sqlcmd`, `Get-ADUser`) |
| SureBackup session | Heartbeat, ping, application script tests **passed**, integrity check **passed** |
| `route print 10.199.100.0` on VBR01 | Static route to the proxy appliance during the SureBackup run |
| Secure restore log | "No threats detected" or list of infected files and chosen action |

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Instant Recovery VM very slow | Repository on slow/dedup storage; cache on slow disk | Use block repository with fast disks for IR; migrate to production quickly |
| File-level restore cannot mount | Mount server missing/unreachable, unsupported file system (Linux: helper appliance needed) | Configure mount server on repository; for Linux FS use helper host/appliance |
| AD Explorer restores user but cannot log on | Object restored without password / disabled | Restore with password attribute or reset password; check tombstone/recycle bin |
| SQL point-in-time not offered | No log backups (*Backup logs periodically* not enabled) | Enable log backup in job (Module 03) |
| SureBackup fails heartbeat | Integration services/IC missing, VM booting slowly, wrong startup options | Increase boot timeout; check guest integration services |
| SureBackup ping fails | Masquerade route missing, wrong proxy appliance IP, isolated network mapping wrong | Check virtual lab network mapping and route on backup server |
| Application test fails for app server | Dependency (DC/DNS) not in application group | Add DC01 to application group with DNS/DC roles |
| Encrypted backup restore asks for password | Encryption key not in this backup server's DB (imported backup) | Provide password or use Enterprise Manager key recovery (TS-VBR-004) |

## Knowledge Check

**Q1.** When is quick rollback appropriate?

<details><summary>Answer</summary>

When the VM still exists on healthy storage and the problem is inside the guest (bad update, deleted data) — only changed blocks are restored. Not after storage or hardware failure.

</details>

**Q2.** Where do writes go during Instant Recovery?

<details><summary>Answer</summary>

To a cache/redo area, not into the backup file; the backup stays read-only. Migrating to production copies the disks and the changes to production storage.

</details>

**Q3.** Which tool restores a single deleted AD user with its group memberships?

<details><summary>Answer</summary>

Veeam Explorer for Microsoft Active Directory (from an application-aware backup of a DC).

</details>

**Q4.** What is required for SQL Server point-in-time restore?

<details><summary>Answer</summary>

An application-aware backup with periodic transaction log backup enabled; then Veeam Explorer for SQL Server can roll forward to a chosen time or transaction.

</details>

**Q5.** What are the two options when secure restore finds malware during a VM restore?

<details><summary>Answer</summary>

Abort the restore, or continue and restore with network adapters disconnected (for file restore: skip infected files).

</details>

**Q6.** What is the role of the application group in SureBackup?

<details><summary>Answer</summary>

It starts dependency VMs (e.g. DC/DNS) in the virtual lab before the verified VMs so their application tests can succeed.

</details>

**Q7.** Why does SureBackup need a masquerade network?

<details><summary>Answer</summary>

Isolated VMs keep production IPs; the proxy appliance maps them to masquerade addresses so the backup server can reach them without IP conflicts with production.

</details>

**Q8.** What does "backup verification only" mode in SureBackup do?

<details><summary>Answer</summary>

Checks restore point integrity (and content scan) without starting VMs in a virtual lab — useful when no lab capacity exists. Available in v12 and later.

</details>

**Q9.** Can a vSphere VM backup be started on Hyper-V?

<details><summary>Answer</summary>

Yes — Instant Recovery to Microsoft Hyper-V works for VM and agent backups from other platforms (cross-platform restore).

</details>

## Labs

| Lab | Level | Description |
|---|---|---|
| [vbr-lab-04-02-restore-basics-content-scan-and-enterprise-manager](labs/vbr-lab-04-02-restore-basics-content-scan-and-enterprise-manager/README.md) | Fundamentals | Restore decision exercise, guest file restore, content scan SureBackup job without a virtual lab, Enterprise Manager installation, roles, restore scope and self-service file restore |
| [vbr-lab-04-01-restore-and-surebackup](labs/vbr-lab-04-01-restore-and-surebackup/README.md) | Intermediate | Full VM restore, Instant Recovery, file and AD item restore, secure restore and a SureBackup job with a Hyper-V virtual lab |
| [vbr-lab-04-03-oracle-recovery-drill](labs/vbr-lab-04-03-oracle-recovery-drill/README.md) | Advanced | Timed Oracle drill: PDB point-in-time recovery, restore to a new server with `SEND srcBackup`, `.vacm` regeneration by rescan, RPO/RTO and support evidence |

### References

- VBR User Guide — Restore, Instant Recovery, Secure Restore, SureBackup: <https://helpcenter.veeam.com/docs/vbr/>
- Veeam Explorers User Guide: <https://helpcenter.veeam.com/docs/vbr/explorers/>
- Veeam PowerShell Reference: <https://helpcenter.veeam.com/docs/vbr/powershell/>

## ملخص بالعربية

الهدف من النسخ الاحتياطي هو **الاستعادة**. يوفّر VBR أنواعاً متعددة: **استعادة
الجهاز الافتراضي كاملاً** (مع خيار quick rollback لاستعادة الكتل المتغيرة فقط)،
و**Instant Recovery** لتشغيل الجهاز مباشرة من ملف النسخة خلال دقائق ثم نقله إلى
الإنتاج عبر Migrate to production، واستعادة الأقراص والملفات، واستعادة عناصر
التطبيقات عبر **Veeam Explorers** (Active Directory وSQL Server وExchange)،
والاستعادة إلى Hyper-V أو Azure من أي نسخة. **Secure restore** يفحص الأقراص
ببرنامج مكافحة الفيروسات قبل الاستعادة، ويمكن إيقاف العملية أو الاستعادة مع فصل
الشبكة. أما **SureBackup** فيتحقق آلياً من صلاحية النسخ بتشغيلها في **Virtual
lab** معزول مع **Application group** (مثل DC وDNS) واختبارات heartbeat وping
وسكربتات التطبيقات وفحص سلامة الملفات، مستخدماً **Masquerade network** لتجنّب
تعارض العناوين. هذا ما يحقق الصفر في قاعدة 3-2-1-1-0.
