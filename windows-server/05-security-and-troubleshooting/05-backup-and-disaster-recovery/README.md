# Module 05-05 — Backup and Disaster Recovery

**Scope:** Modern — Windows Server 2022/2025; AZ-802 skill area *Implement disaster recovery* and *Manage backup and recovery for Windows Server* (inherited from AZ-801; confirm on the official AZ-802 study guide); Legacy MCSA mapping: 70-742/70-740.

> **Legacy vs modern.** **[Legacy]** tape-style full backups, `ntbackup`, and restoring DCs from
> snapshots without VM-GenerationID awareness. **[Modern]** Windows Server Backup / `wbadmin` for
> system state, the AD Recycle Bin, VM-GenerationID-safe virtualised DCs, Azure Backup (MARS agent /
> MABS) and Azure Site Recovery for site-level failover, with immutable/offline copies against ransomware.

## Learning Objectives

- Define RPO, RTO, MTD and retention, and derive a backup schedule from them.
- Explain what **system state** contains on a member server and on a domain controller.
- Choose between **non-authoritative** restore, **authoritative** restore (`ntdsutil`) and the **AD Recycle Bin**.
- Boot into **DSRM**, reset the DSRM password and explain why it must be known and rotated.
- Perform **bare-metal recovery** (BMR) with Windows Server Backup and WinRE.
- Position **Azure Backup** and **Azure Site Recovery** as modern off-site options.
- Write a **DR runbook** with roles, decision points and verification steps, and test it.

## Exam Mapping

| Track | Exam | Objective area | Coverage |
|---|---|---|---|
| **Modern** | AZ-802 | Back up and restore Windows Server (WSB, Azure Backup); implement DR with Azure Site Recovery / Hyper-V Replica; recover AD DS | Full module |
| **Legacy** | 70-742 | Maintain AD DS: back up and restore AD, Recycle Bin, DSRM, snapshots | AD restore |
| **Legacy** | 70-740 | Implement Windows Server Backup; disaster recovery planning | WSB, BMR |

## Key Concepts

### 1. Objectives drive design

| Term | Definition | Example |
|---|---|---|
| **RPO** — Recovery Point Objective | Maximum acceptable data loss, measured in time | 4 h → back up (or replicate) at least every 4 h |
| **RTO** — Recovery Time Objective | Maximum time to restore service | 2 h → need local fast restore or warm standby |
| **MTD** — Maximum Tolerable Downtime | Point where the business is seriously harmed | 24 h |
| Retention | How long restore points are kept | 30 daily, 12 monthly |

The **3-2-1-1-0** rule: 3 copies, 2 media types, 1 off-site, 1 immutable/offline, 0 errors in restore tests.

```mermaid
flowchart LR
    BIA["Business impact analysis"] --> OBJ["RPO / RTO per service"]
    OBJ --> TECH{"Technology"}
    TECH -- "RPO hours, RTO hours" --> WSB["Windows Server Backup<br/>local disk / share"]
    TECH -- "Off-site, long retention" --> AZB["Azure Backup<br/>(MARS / MABS, immutable vault)"]
    TECH -- "RPO minutes, RTO < 1 h, site loss" --> ASR["Azure Site Recovery /<br/>Hyper-V Replica"]
    TECH -- "AD object deletion" --> RB["AD Recycle Bin"]
    WSB --> TEST["Scheduled restore tests<br/>+ DR runbook"]
    AZB --> TEST
    ASR --> TEST
    RB --> TEST
```

### 2. Windows Server Backup (WSB)

Feature `Windows-Server-Backup`; tools `wbadmin.msc`, `wbadmin.exe` and the `WindowsServerBackup`
PowerShell module. Uses VSS; incremental block-level backups to a dedicated disk, volume or share.

| Backup type | Content | Restore use |
|---|---|---|
| **Full server** | All volumes + system state + BMR | Anything |
| **Bare metal recovery (BMR)** | Critical volumes (OS, boot, system reserved, EFI) | Rebuild on new/blank hardware from WinRE |
| **System state** | Registry, COM+ database, boot files, system files under WFP, and on DCs: **NTDS.dit**, **SYSVOL**, AD CS database, cluster database, IIS metabase | AD/role restore |
| Volumes / files | Selected data | File-level restore |

Limitations: only one schedule per server; a network share target keeps only the latest version;
no application-aware log truncation for SQL beyond VSS full. Use MABS/DPM or Azure Backup for more.

```powershell
Install-WindowsFeature Windows-Server-Backup
wbadmin start systemstatebackup -backupTarget:E: -quiet
wbadmin get versions -backupTarget:E:
wbadmin get items -version:12/01/2026-02:00 -backupTarget:E:
Get-WBSummary ; Get-WBJob -Previous 5
```

### 3. Active Directory restore options

| Situation | Method | Requires DSRM? | Effect |
|---|---|---|---|
| Single DC failed, others healthy | **Rebuild or non-authoritative restore** (simplest: demote metadata cleanup + promote new DC) | Yes, for restore | DC gets current data from partners via replication |
| Object(s) deleted, Recycle Bin **enabled** | `Restore-ADObject` | No | Object returns with all attributes, group memberships, SID history |
| Object(s) deleted, Recycle Bin **not** enabled | **Authoritative restore** of system state + `ntdsutil` | Yes | Restored objects get version numbers +100000 per day since backup, overwrite partners |
| Whole forest lost / corrupted | **Forest recovery** (restore one DC per domain from backup, seize FSMO, clean up) | Yes | Follow Microsoft forest recovery guide |
| SYSVOL lost on all DCs | Authoritative SYSVOL restore (DFSR `msDFSR-Options=1` on primary) | — | GPO files replicated out |

**Non-authoritative restore:** boot DSRM → `wbadmin start systemstaterecovery -version:<v>` →
reboot normally → DC receives newer changes from partners (USN-based). Objects deleted after the
backup stay deleted (tombstones win).

**Authoritative restore:** same restore, but **before rebooting** run
`ntdsutil "activate instance ntds" "authoritative restore" "restore subtree OU=Sales,DC=corp,DC=example,DC=com" quit quit`.
ntdsutil writes `.ldf` files with back-links (group memberships for restored users in other domains /
linked attributes) — import them with `ldifde -i -f <file>.ldf` after replication.

**Tombstone lifetime** (default 180 days) limits how old a usable AD backup can be; a DC restored
from an older backup introduces *lingering objects*.

### 4. AD Recycle Bin

Requires forest functional level 2008 R2+ and is **irreversible** once enabled. Deleted objects
keep all attributes for the *deleted object lifetime* (default = tombstone lifetime, 180 days),
then become recycled objects (attributes stripped) for another tombstone lifetime.

```mermaid
stateDiagram-v2
    [*] --> Live
    Live --> Deleted: Remove-ADObject (isDeleted = TRUE, attributes kept)
    Deleted --> Live: Restore-ADObject
    Deleted --> Recycled: msDS-deletedObjectLifetime expires
    Recycled --> [*]: tombstoneLifetime expires (garbage collection)
```

Restore parent containers first (OU, then users) or use `-NewName`/`-TargetPath`.

### 5. DSRM

Directory Services Restore Mode boots a DC with AD DS offline and logs on with the local **DSRM
administrator** (set during promotion). Ways to enter: `bcdedit /set safeboot dsrepair` + reboot
(remember `bcdedit /deletevalue safeboot` afterwards), F8 menu, or stop the *Active Directory
Domain Services* service for offline tasks (not for system state restore).

```text
ntdsutil "set dsrm password" "reset password on server null" quit quit
ntdsutil "set dsrm password" "sync from domain account dsrm-sync" quit quit
```

The second form syncs the DSRM password from a disabled domain account — convenient rotation.
Windows LAPS (Module 05-01) can back up the DSRM password of each DC to AD automatically.

### 6. Virtualised DCs and snapshots

Hypervisors that expose **VM-GenerationID** (Hyper-V 2012+, current VMware/Azure) let a DC detect
that it was reverted: it resets its invocation ID and discards the RID pool, preventing USN rollback.
Still, **checkpoints are not backups**; use system-state backups for AD recovery.

### 7. Azure options

| Service | What it protects | RPO/RTO profile | Notes |
|---|---|---|---|
| **Azure Backup — MARS agent** | Files/folders, system state of on-prem servers | Up to 3× daily, restore hours | Direct to Recovery Services vault; soft delete, immutable vaults |
| **Azure Backup Server (MABS)** | Hyper-V/VMware VMs, SQL, Exchange, SharePoint, system state, BMR | Disk-to-disk-to-cloud | Free server, pay per protected instance |
| **Azure Site Recovery (ASR)** | Whole Hyper-V/VMware/physical servers replicated to Azure | RPO seconds–minutes, RTO minutes | Recovery plans, test failover in isolated VNet, failback |
| **Hyper-V Replica** | VM replication between on-prem hosts | 30 s / 5 min / 15 min | No extra licence; extended replica to a third site |

A DC in Azure (IaaS VM in a dedicated site) is usually better than replicating DCs with ASR:
AD has its own multi-master replication.

### 8. DR runbook essentials

1. **Trigger and declaration** — who declares a disaster, communication tree.
2. **Priorities** — restore order: network/DNS → AD DS (one DC per domain) → PKI → file/app servers.
3. **Access** — break-glass accounts, DSRM passwords (LAPS), offline copies of the runbook.
4. **Procedures** — per system: backup location, restore commands, expected duration.
5. **Validation** — `dcdiag`, `repadmin /replsummary`, application smoke tests.
6. **Return to normal / failback** and **post-incident review**.
7. **Test schedule** — at least yearly full DR test, quarterly restore tests; record actual RTO.

## Configuration Reference

```powershell
# Daily 02:00 system state + BMR backup to a dedicated disk (WindowsServerBackup module)
$policy = New-WBPolicy
Add-WBSystemState -Policy $policy
Add-WBBareMetalRecovery -Policy $policy
$disk = Get-WBDisk | Where-Object { $_.DiskNumber -eq 1 }
$target = New-WBBackupTarget -Disk $disk
Add-WBBackupTarget -Policy $policy -Target $target
Set-WBSchedule -Policy $policy -Schedule 02:00
Set-WBPolicy -Policy $policy -Force

# Enable and use the AD Recycle Bin
Enable-ADOptionalFeature -Identity 'Recycle Bin Feature' -Scope ForestOrConfigurationSet -Target corp.example.com
Get-ADObject -Filter 'isDeleted -eq $true -and Name -like "*jdoe*"' -IncludeDeletedObjects
Get-ADObject -Filter 'samAccountName -eq "jdoe"' -IncludeDeletedObjects | Restore-ADObject

# DSRM boot and return
bcdedit /set safeboot dsrepair
bcdedit /deletevalue safeboot

# Non-authoritative system state restore (in DSRM)
wbadmin get versions
wbadmin start systemstaterecovery -version:12/01/2026-02:00 -backupTarget:E: -quiet

# Authoritative restore of an OU (in DSRM, after the restore, before reboot)
ntdsutil "activate instance ntds" "authoritative restore" "restore subtree OU=Sales,DC=corp,DC=example,DC=com" quit quit
```

## Verification Commands

| Command | What it proves |
|---|---|
| `Get-WBSummary` | Last successful backup time, last result, next scheduled backup, number of versions |
| `Get-WBJob -Previous 5` | Recent job results and error descriptions |
| `wbadmin get versions -backupTarget:E:` | Available restore points and what each can recover |
| `Get-ADOptionalFeature -Filter 'Name -like "Recycle*"'` | Recycle Bin enabled (`EnabledScopes` not empty) |
| `repadmin /showbackup` | Last backup of each NC per DC (AD records backups on the `dSASignature`) |
| `repadmin /showobjmeta DC01 "CN=John Doe,OU=Sales,DC=corp,DC=example,DC=com"` | Attribute versions after authoritative restore (+100000) |
| `dcdiag /v`, `repadmin /replsummary` | DC healthy after restore |
| `Get-WinEvent -LogName 'Microsoft-Windows-Backup' -MaxEvents 10` | Event 4 success / event 5 failure history |

## Troubleshooting

| Symptom | Likely cause | Diagnose | Fix |
|---|---|---|---|
| Restored user immediately disappears again | Non-authoritative restore; partners replicate the deletion back | `repadmin /showobjmeta` versions | Use Recycle Bin or authoritative restore |
| Restored users lost group memberships | Back-links not restored (memberships in groups not in subtree / other domains) | Compare `memberOf` | Import `ntdsutil` generated `.ldf` with `ldifde -i` |
| `Restore-ADObject` fails *object's parent is deleted* | Parent OU also deleted | `Get-ADObject -IncludeDeletedObjects` on parent | Restore the OU first, or use `-TargetPath` |
| Cannot log on in DSRM | Unknown DSRM password | — | Reset from a healthy session with `ntdsutil "set dsrm password"`; back up with Windows LAPS |
| WSB job fails with VSS error | VSS writer failed, insufficient shadow storage | `vssadmin list writers`, `Get-WBJob -Previous 1` | Restart failed writer service, enlarge shadow storage, re-run |
| Event 2042 after restore / reconnect | Replication with partner older than tombstone lifetime | `repadmin /showrepl` | Do not force; demote/rebuild the stale DC, remove lingering objects |
| USN rollback (event 2095) | DC restored from snapshot without VM-GenerationID support | Directory Service log | Demote forcibly and rebuild the DC |

## Knowledge Check

**Q1.** RPO is 1 hour and RTO is 4 hours for a file server. Is a nightly WSB backup enough?

<details><summary>Answer</summary>

No. A nightly backup gives up to 24 hours of data loss. Use more frequent backups/shadow copies (WSB can run several times a day), DFS Replication, Hyper-V Replica or Azure Backup/ASR to meet a 1-hour RPO.

</details>

**Q2.** What does system state contain on a domain controller that it does not contain on a member server?

<details><summary>Answer</summary>

The AD DS database (NTDS.dit and logs) and SYSVOL — plus AD CS database or cluster database if those roles are present.

</details>

**Q3.** After a non-authoritative restore, why does a user deleted after the backup remain deleted?

<details><summary>Answer</summary>

Replication partners hold the deletion (tombstone) with a higher version/USN than the restored copy, so the deletion replicates back to the restored DC.

</details>

**Q4.** What does `ntdsutil ... authoritative restore` change on the restored objects?

<details><summary>Answer</summary>

It increments the version number of every attribute (by 100000 per day since the backup by default) so the restored objects win conflict resolution and replicate outward.

</details>

**Q5.** Name two prerequisites/characteristics of the AD Recycle Bin.

<details><summary>Answer</summary>

Forest functional level Windows Server 2008 R2 or higher; enabling it is irreversible. Deleted objects keep all attributes (including memberships) during the deleted object lifetime (default 180 days).

</details>

**Q6.** How do you boot a DC into DSRM from the command line, and what must you remember afterwards?

<details><summary>Answer</summary>

`bcdedit /set safeboot dsrepair` and reboot. Afterwards run `bcdedit /deletevalue safeboot`, otherwise the DC keeps booting into DSRM.

</details>

**Q7.** Why are hypervisor checkpoints not an AD backup strategy even with VM-GenerationID?

<details><summary>Answer</summary>

VM-GenerationID only prevents USN rollback damage when a checkpoint is applied; it does not give a supported, consistent, retained recovery point, and checkpoints live on the same storage as the VM. System state backups (and off-site copies) are still required.

</details>

**Q8.** When would you use Azure Site Recovery rather than Azure Backup?

<details><summary>Answer</summary>

When the goal is fast failover of whole servers to another site with low RPO/RTO (minutes) — continuity. Azure Backup provides restore points with long retention but restores take longer.

</details>

**Q9.** What is the maximum useful age of an AD system state backup by default, and why?

<details><summary>Answer</summary>

180 days — the tombstone lifetime. Older backups may reintroduce objects that partners have already garbage-collected (lingering objects).

</details>

## Labs

| Lab | Level | Purpose | Time |
|---|---|---|---|
| [win-lab-05-05-ad-backup-and-restore](labs/win-lab-05-05-ad-backup-and-restore/README.md) | Fundamentals | System state backup, Recycle Bin restore, authoritative OU restore in DSRM and a first DR runbook | 150 min |
| [win-lab-05-05-02-ad-snapshots-gpo-and-bitlocker-recovery](labs/win-lab-05-05-02-ad-snapshots-gpo-and-bitlocker-recovery/README.md) | Intermediate | AD snapshots for attribute restore, GPO backup/restore, DSRM password sync, BitLocker-encrypted backup volume with AD escrow and recovery | 150 min |
| [win-lab-05-05-03-dc-loss-fsmo-and-sysvol-recovery](labs/win-lab-05-05-03-dc-loss-fsmo-and-sysvol-recovery/README.md) | Advanced | Timed drill: FSMO seizure, metadata cleanup, SYSVOL/GPO recovery, replacement DC and secure-channel repair | 210 min |
| [win-lab-05-05-04-sysvol-and-secure-channel-recovery](labs/win-lab-05-05-04-sysvol-and-secure-channel-recovery/README.md) | Fundamentals | GPO backup/restore, DFSR non-authoritative SYSVOL resync (4114/4614/4604), dirty shutdown recovery, secure channel repair after a checkpoint restore | 140 min |
| [win-lab-05-05-05-recycle-bin-and-gpo-restore-tickets](labs/win-lab-05-05-05-recycle-bin-and-gpo-restore-tickets/README.md) | Intermediate | Four restore tickets: deleted OU tree (restore order), deleted group (linked attributes), deleted GPO (same GUID), logon scripts lost on all DCs | 150 min |
| [win-lab-05-05-06-dsrm-authoritative-recovery-incident](labs/win-lab-05-05-06-dsrm-authoritative-recovery-incident/README.md) | Advanced | DSRM incident: tombstones without Recycle Bin, ntdsutil authoritative subtree restore, back-link LDF import, unknown DSRM password, blocked partner DC | 210 min |

Monitoring: [Test-AcademyBackupStatus.ps1](../../scripts/Test-AcademyBackupStatus.ps1) in the [scripts library](../../scripts/README.md).
Related: [Module 04-06 Backup and WSUS](../../04-infrastructure-services/06-backup-and-wsus/README.md).

### References

- AD Forest Recovery Guide: <https://learn.microsoft.com/windows-server/identity/ad-ds/manage/forest-recovery-guide/ad-forest-recovery-guide>
- AD Recycle Bin: <https://learn.microsoft.com/windows-server/identity/ad-ds/get-started/adac/active-directory-recycle-bin>
- wbadmin: <https://learn.microsoft.com/windows-server/administration/windows-commands/wbadmin>
- Azure Backup MARS agent: <https://learn.microsoft.com/azure/backup/backup-azure-about-mars>
- Azure Site Recovery overview: <https://learn.microsoft.com/azure/site-recovery/site-recovery-overview>
- Virtualized domain controller architecture: <https://learn.microsoft.com/windows-server/identity/ad-ds/get-started/virtual-dc/virtualized-domain-controller-architecture>

## ملخص بالعربية

يبدأ تخطيط النسخ الاحتياطي والتعافي من الكوارث بتحديد RPO (أقصى فقدان مقبول للبيانات) وRTO (أقصى
زمن لاستعادة الخدمة)، ثم اختيار التقنية المناسبة: Windows Server Backup للنسخ المحلية، وAzure Backup
للنسخ خارج الموقع مع خزائن غير قابلة للتعديل، وAzure Site Recovery أو Hyper-V Replica للتحويل السريع
إلى موقع آخر. القاعدة 3-2-1-1-0 تضمن وجود نسخة معزولة واختبارات استعادة بلا أخطاء.

حالة النظام (System State) على وحدة التحكم بالمجال تشمل قاعدة NTDS.dit ومجلد SYSVOL. الاستعادة غير
الرسمية (Non-authoritative) تعيد الـ DC ثم يستقبل التغييرات الأحدث من الشركاء، أما الاستعادة الرسمية
(Authoritative) عبر `ntdsutil` فترفع أرقام الإصدارات لتفرض الكائنات المستعادة على باقي الـ DCs، وكلاهما
يتطلب الإقلاع في وضع DSRM بكلمة مرور معروفة.

سلة محذوفات AD (Recycle Bin) هي الحل الأسرع لاستعادة كائن محذوف مع كل خصائصه وعضوياته عبر
`Restore-ADObject` دون DSRM، وتتطلب مستوى غابة 2008 R2 ولا يمكن تعطيلها بعد التفعيل. لا تعتمد على
لقطات الأجهزة الافتراضية كنسخ احتياطي، واكتب Runbook واضحاً للتعافي يحدد الأدوار وترتيب الاستعادة
(DNS ثم AD ثم PKI ثم الخوادم) واختبره دورياً.
