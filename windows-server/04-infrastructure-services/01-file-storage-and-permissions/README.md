# 04-01 — File Storage and Permissions

**Scope:** Modern — Windows Server 2022/2025; AZ-802 skill area "Manage storage and file services"; Legacy MCSA mapping: 70-740 (Implement storage solutions) / 70-742 (file share permissions).

> Everything in this module is current. Legacy notes: SMB 1.0 is not installed by default since
> Windows Server 2019 and must stay disabled; FSRM *file classification with Windows PowerShell
> classifiers* and *Work Folders* are still present but receive no new development.

## Learning Objectives

- Combine share and NTFS permissions correctly and calculate effective access, including deny entries and group nesting (AGDLP).
- Configure Access-Based Enumeration (ABE), offline caching and SMB encryption/signing on shares.
- Use FSRM for quotas (hard/soft, templates, auto-apply), file screens and storage reports.
- Build resilient storage with Storage Spaces (simple, mirror, parity; thin provisioning; tiers) and choose NTFS vs ReFS.
- Enable and monitor Data Deduplication.
- Harden SMB (disable SMB1, signing, encryption, SMB over QUIC awareness).

## Exam Mapping

| Track | Area | Notes |
|---|---|---|
| Legacy — MCSA 70-740 (retired 2021-01-31) | Implement storage solutions: disks and volumes, Storage Spaces, data deduplication; 70-742 / 70-740 share/NTFS permissions | Historical mapping |
| Modern — AZ-802 *Windows Server Administrator Associate* | Manage storage and file services: configure file shares, SMB, NTFS/ReFS, Storage Spaces, deduplication, FSRM; hybrid file services (Azure File Sync) | Confirm current objective wording on learn.microsoft.com |

## Key Concepts

### Share vs NTFS permissions

| | Share permissions | NTFS permissions |
|---|---|---|
| Applies to | Access over the network (SMB) only | Local and network access |
| Granularity | Full Control, Change, Read on the share root | Full Control, Modify, Read & Execute, List, Read, Write + 14 special permissions, per file/folder, inheritable |
| Stored | Share definition (registry, `LanmanServer\Shares`) | Security descriptor on the file system object |

**Effective network access = the most restrictive of (effective share permission, effective NTFS permission).** Inside each layer, permissions from all the user's groups are cumulative, except that an explicit **Deny** overrides an Allow at the same level. Precedence inside NTFS: explicit Deny → explicit Allow → inherited Deny → inherited Allow (so an explicit Allow on a child beats an inherited Deny from the parent).

```mermaid
flowchart LR
    U["User token<br/>(user + nested groups)"] --> S{"Share ACL<br/>Everyone/Authenticated Users: Full Control?"}
    S --> SE["Effective share = union of allows<br/>minus denies"]
    U --> N{"NTFS ACL<br/>explicit/inherited"}
    N --> NE["Effective NTFS = union of allows<br/>minus denies (precedence rules)"]
    SE --> M["Most restrictive wins"]
    NE --> M
    M --> R["Effective access over SMB"]
```

Common design: share permission **Authenticated Users: Full Control** (or Change) and do all real control in NTFS — fewer places to get wrong. Use **AGDLP**: Accounts → Global groups (role) → Domain Local groups (resource permission, e.g. `DL-FS-Finance-Modify`) → Permission on the folder.

The **Effective Access** tab (Advanced Security Settings) evaluates a user or computer, including share permissions, device claims and central access policies. Changing group membership requires a new logon (new token).

### Access-Based Enumeration and caching

- **ABE** hides files and folders the user has no Read (List) permission on. It is a share property (`-FolderEnumerationMode AccessBased`) and also available for DFS namespaces.
- **Offline files caching:** `Manual` (default), `Documents`, `Programs`, `None`, `BranchCache`. Disable for application data shares.
- **Continuous availability** applies to clustered shares (see [failover clustering](../05-failover-clustering/README.md)).

### SMB security

| Setting | Recommendation |
|---|---|
| SMB 1.0 | Removed/disabled (`Set-SmbServerConfiguration -EnableSMB1Protocol $false`, feature `FS-SMB1` uninstalled) |
| Signing | Windows Server 2025 requires **outbound** (client) signing by default; inbound (server) signing is required by default only on domain controllers. Windows 11 24H2 Enterprise/Pro/Education requires both. Set `RequireSecuritySignature` on the server (inbound) where you want it enforced, and on older versions |
| Encryption | Per share (`-EncryptData $true`) or server-wide; SMB 3.1.1 uses AES-128/256-GCM; set `RejectUnencryptedAccess` to refuse SMB 2 clients |
| Guest/anonymous | Insecure guest logons disabled; no null-session shares |
| SMB over QUIC | TLS 1.3 over UDP 443 for remote users without VPN (Windows Server 2022 Datacenter: Azure Edition originally; all editions of 2025) |
| Firewall | TCP 445 only from client networks |

### FSRM

| Feature | Detail |
|---|---|
| Quota | Per folder; **hard** (deny writes when exceeded) or **soft** (monitor only); thresholds trigger e-mail, event log, command or report |
| Quota template | Reusable definition; changes can be pushed to derived quotas |
| Auto-apply quota | Applies a template to every existing and new subfolder (home folders) |
| File group | Set of patterns (`*.mp3`, `*.exe`); built-in groups e.g. *Audio and Video Files*, *Executable Files* |
| File screen | **Active** (blocks) or **passive** (audit) against file groups; exceptions per subfolder |
| Storage reports | Large files, duplicate files, files by owner, quota usage — scheduled or on demand |
| Classification / file management tasks | Tag files (e.g. Confidentiality=High) and expire or protect them |

FSRM quotas are measured on the **physical size on disk** of files below the path, by folder, independently of the user; NTFS disk quotas (legacy) are per user per volume.

### Storage Spaces

| Resiliency | Min disks | Tolerates | Capacity efficiency |
|---|---|---|---|
| Simple | 1 | 0 failures | 100 % |
| Two-way mirror | 2 | 1 disk | 50 % |
| Three-way mirror | 5 | 2 disks | 33 % |
| Parity (single) | 3 | 1 disk | (n-1)/n, slow writes |
| Dual parity | 7 | 2 disks | Better on large pools |

Pool → virtual disk (fixed or thin, optionally tiered SSD/HDD) → partition → volume. Storage Spaces Direct (S2D) extends this across cluster nodes with local disks (Datacenter edition).

### NTFS vs ReFS

| Feature | NTFS | ReFS |
|---|---|---|
| Boot volume | Yes | No |
| Max volume | 256 TB (64 KB clusters) practical | 35 PB |
| Integrity streams / self-healing with Storage Spaces mirror | No | Yes |
| Block cloning (fast VHDX merge, checkpoint) | No | Yes |
| Disk quotas, NTFS file/folder compression, short names, transactions, ODX | Yes | No (space saving on ReFS comes from deduplication; Azure Local also documents ReFS-native dedup and compression with `Enable-ReFSDedup -Type DedupAndCompress`) |
| EFS (file-system encryption) | Yes | Windows Server 2025 only |
| Data Deduplication | Yes | Yes (Windows Server 2019+) |
| Recommended for | General file servers, boot | Hyper-V VHDX storage, S2D/CSV, backup repositories |

### Data Deduplication

Variable-size chunking (32–128 KB) with compression; optimized files become reparse points pointing to a chunk store in `System Volume Information`. Usage types: **Default** (general file server), **HyperV** (VDI), **Backup** (virtualized backup targets). Jobs: Optimization, GarbageCollection, Scrubbing, Unoptimization. Not for system/boot volumes, or files that change constantly (running VMs outside VDI, SQL data files).

## Configuration Reference

```powershell
# SMB baseline
Set-SmbServerConfiguration -EnableSMB1Protocol $false -RequireSecuritySignature $true -Confirm:$false
Uninstall-WindowsFeature -Name FS-SMB1

# Folder + NTFS (break inheritance, AGDLP groups)
New-Item -Path 'E:\Shares\Finance' -ItemType Directory
$acl = Get-Acl -Path 'E:\Shares\Finance'
$acl.SetAccessRuleProtection($true, $false)            # disable inheritance, drop inherited ACEs
$rights = [System.Security.AccessControl.FileSystemRights]
$inherit = [System.Security.AccessControl.InheritanceFlags]'ContainerInherit,ObjectInherit'
$prop = [System.Security.AccessControl.PropagationFlags]::None
$acl.AddAccessRule([System.Security.AccessControl.FileSystemAccessRule]::new('BUILTIN\Administrators', $rights::FullControl, $inherit, $prop, 'Allow'))
$acl.AddAccessRule([System.Security.AccessControl.FileSystemAccessRule]::new('NT AUTHORITY\SYSTEM', $rights::FullControl, $inherit, $prop, 'Allow'))
$acl.AddAccessRule([System.Security.AccessControl.FileSystemAccessRule]::new('CORP\DL-FS-Finance-Modify', $rights::Modify, $inherit, $prop, 'Allow'))
Set-Acl -Path 'E:\Shares\Finance' -AclObject $acl
icacls 'E:\Shares\Finance'

# Share with ABE and encryption
New-SmbShare -Name 'Finance$' -Path 'E:\Shares\Finance' -FullAccess 'NT AUTHORITY\Authenticated Users' `
    -FolderEnumerationMode AccessBased -EncryptData $true -CachingMode None
Get-SmbShareAccess -Name 'Finance$'

# FSRM
Install-WindowsFeature -Name FS-Resource-Manager -IncludeManagementTools
$warn = New-FsrmAction -Type Event -EventType Warning -Body 'Quota for [Quota Path] is at [Quota Threshold]%.'
$t85 = New-FsrmQuotaThreshold -Percentage 85 -Action $warn
New-FsrmQuotaTemplate -Name 'Dept 500 MB Hard' -Size 500MB -Threshold $t85
New-FsrmQuota -Path 'E:\Shares\Finance' -Template 'Dept 500 MB Hard'
New-FsrmAutoQuota -Path 'E:\Home' -Template 'Dept 500 MB Hard'
New-FsrmFileGroup -Name 'Lab Blocked Media' -IncludePattern @('*.mp3','*.mp4','*.mkv','*.iso')
New-FsrmFileScreen -Path 'E:\Shares' -IncludeGroup 'Lab Blocked Media','Executable Files' -Active
New-FsrmFileScreenException -Path 'E:\Shares\IT' -IncludeGroup 'Executable Files'

# Storage Spaces: two-way mirror, thin, ReFS
$disks = Get-PhysicalDisk -CanPool $true
New-StoragePool -FriendlyName 'Pool1' -StorageSubSystemFriendlyName 'Windows Storage*' -PhysicalDisks $disks
New-VirtualDisk -StoragePoolFriendlyName 'Pool1' -FriendlyName 'Data' -ResiliencySettingName Mirror `
    -NumberOfDataCopies 2 -ProvisioningType Thin -Size 200GB
Get-VirtualDisk -FriendlyName 'Data' | Get-Disk | Initialize-Disk -PartitionStyle GPT -PassThru |
    New-Partition -DriveLetter E -UseMaximumSize | Format-Volume -FileSystem ReFS -NewFileSystemLabel 'Data'

# Deduplication
Install-WindowsFeature -Name FS-Data-Deduplication
Enable-DedupVolume -Volume 'E:' -UsageType Default
Set-DedupVolume -Volume 'E:' -MinimumFileAgeDays 3
Start-DedupJob -Volume 'E:' -Type Optimization
```

## Verification Commands

| Command | Look for |
|---|---|
| `Get-SmbShare -Name Finance$ \| Format-List *` | FolderEnumerationMode AccessBased, EncryptData True, CachingMode |
| `Get-SmbShareAccess -Name Finance$` | Share ACL |
| `icacls E:\Shares\Finance` / `(Get-Acl E:\Shares\Finance).Access` | NTFS ACEs, `(I)` = inherited, `(OI)(CI)` = inheritance flags |
| Advanced Security → **Effective Access** | Calculated permissions for a user, including share |
| `Get-SmbServerConfiguration \| Select EnableSMB1Protocol,RequireSecuritySignature,EncryptData` | Hardening state |
| `Get-SmbSession`, `Get-SmbOpenFile`, `Get-SmbConnection` (client: `Dialect`, `Encrypted`) | Who is connected, dialect 3.1.1, encryption |
| `Get-FsrmQuota -Path E:\Shares\Finance` | Size, Usage, SoftLimit False, Threshold |
| `Get-FsrmFileScreen`, `Get-FsrmFileScreenException` | Active screen, exception paths |
| `Get-StoragePool`, `Get-VirtualDisk`, `Get-PhysicalDisk` | HealthStatus Healthy, OperationalStatus OK |
| `Get-DedupStatus`, `Get-DedupVolume` | SavedSpace, OptimizedFilesCount, SavingsRate |

## Troubleshooting

| Symptom | Likely cause | Diagnostic |
|---|---|---|
| User "Access denied" although in the Modify group | Explicit Deny for another group (e.g. *Contractors*), stale token, share permission Read | Effective Access tab; `whoami /groups` on client after re-logon; `Get-SmbShareAccess` |
| User can open folder locally (RDP) but not over the share | Share permission more restrictive than NTFS | `Get-SmbShareAccess` |
| Users see folders they cannot open | ABE not enabled on the share | `Get-SmbShare ... FolderEnumerationMode` |
| "There is not enough space on the disk" with free disk space | FSRM hard quota reached | `Get-FsrmQuota`, event 12325 |
| Copy of a file fails with "Access denied" for a specific extension | Active file screen | Event 8215, `Get-FsrmFileScreen` |
| Old clients cannot connect | SMB1-only device, or share requires encryption (`RejectUnencryptedAccess`) | SMBServer/Operational log |
| Virtual disk Degraded / Warning | Failed physical disk | `Get-PhysicalDisk \| Where HealthStatus -ne Healthy`, `Repair-VirtualDisk` after replacement |
| Dedup savings 0 % | Files younger than MinimumFileAgeDays, job not run, excluded file types | `Get-DedupVolume`, `Get-DedupJob` |

## Knowledge Check

**Q1.** Share permission: Everyone Read. NTFS: Finance group Modify. What can a Finance user do over the network? Locally?

<details><summary>Answer</summary>

Over the network: Read only (most restrictive of Read and Modify). Locally (console/RDP): Modify, because share permissions do not apply to local access.

</details>

**Q2.** A user is in group A (inherited Deny Write) and group B (explicit Allow Modify on the same folder). Can she write?

<details><summary>Answer</summary>

Yes. Explicit Allow takes precedence over an inherited Deny. An *explicit* Deny would win.

</details>

**Q3.** What does ABE change, and what does it not change?

<details><summary>Answer</summary>

ABE hides items the user cannot list/read when browsing the share. It does not change permissions — a user who knows the path still gets "access denied", and a user with permission sees the item.

</details>

**Q4.** What is the difference between a hard and soft FSRM quota?

<details><summary>Answer</summary>

A hard quota prevents writes beyond the limit; a soft quota only monitors and triggers threshold notifications.

</details>

**Q5.** Why use an auto-apply quota for home folders?

<details><summary>Answer</summary>

It applies the template to every existing subfolder and automatically to new subfolders, so each user's home folder gets its own quota without manual work.

</details>

**Q6.** Which resiliency would you pick for five disks where you must survive two disk failures with good write performance?

<details><summary>Answer</summary>

Three-way mirror (minimum five disks). Dual parity would also survive two failures but needs at least seven disks and has slower writes.

</details>

**Q7.** Give two reasons to put Hyper-V VHDX files on ReFS.

<details><summary>Answer</summary>

Block cloning makes checkpoint merges and fixed VHDX creation nearly instant; integrity streams with mirrored Storage Spaces detect and repair corruption.

</details>

**Q8.** Which share setting forces SMB 3 encryption and what happens to SMB 2 clients?

<details><summary>Answer</summary>

`Set-SmbShare -EncryptData $true` (or server-wide `EncryptData`). If `RejectUnencryptedAccess` is true (default), clients that cannot encrypt (SMB 2.x) are refused.

</details>

**Q9.** Why is AGDLP recommended for file permissions?

<details><summary>Answer</summary>

Permissions are granted once to domain local resource groups; role membership changes happen only in global groups. ACLs stay short, auditable and stable, and cross-domain access is easy.

</details>

## Labs

| Lab | Level | Purpose |
|---|---|---|
| [win-lab-04-01-ntfs-fsrm-abe](labs/win-lab-04-01-ntfs-fsrm-abe/README.md) | Fundamentals | Mirrored ReFS Storage Space, AGDLP NTFS permissions, encrypted ABE shares, FSRM quotas and file screens, deduplication |
| [win-lab-04-01-02-disks-fsrm-classification-smb-quic](labs/win-lab-04-01-02-disks-fsrm-classification-smb-quic/README.md) | Intermediate | Disks/volumes and mount points, FSRM classification + file management task + reports, shadow copies, SMB hardening and SMB over QUIC through an IOSv edge |
| [win-lab-04-01-03-access-denied-hunt-acl-smb-audit](labs/win-lab-04-01-03-access-denied-hunt-acl-smb-audit/README.md) | Advanced | Six-fault access-denied hunt: protected ACL, orphaned owner, broken AGDLP chain, share layer, SMB encryption vs legacy client, file-access auditing |

Related: [DFS Namespaces and Replication](../02-dfs-namespaces-and-replication/README.md), [OUs, users and groups](../../02-active-directory/02-ous-users-and-groups/README.md).

### References

- Microsoft Learn — File Server Resource Manager: <https://learn.microsoft.com/windows-server/storage/fsrm/fsrm-overview>
- Microsoft Learn — SMB security hardening: <https://learn.microsoft.com/windows-server/storage/file-server/smb-security-hardening>
- Microsoft Learn — Storage Spaces: <https://learn.microsoft.com/windows-server/storage/storage-spaces/overview>
- Microsoft Learn — ReFS overview: <https://learn.microsoft.com/windows-server/storage/refs/refs-overview>
- Microsoft Learn — Data Deduplication: <https://learn.microsoft.com/windows-server/storage/data-deduplication/overview>

## ملخص بالعربية

صلاحيات **Share** تُطبق فقط عند الوصول عبر الشبكة، بينما صلاحيات **NTFS** تُطبق محلياً وعبر الشبكة، والصلاحية الفعلية عبر الشبكة هي **الأكثر تقييداً** بين الاثنين. داخل NTFS تتجمع صلاحيات المجموعات، لكن **Deny** الصريح يتغلب على Allow، والـ Allow الصريح يتغلب على Deny الموروث. أفضل ممارسة: إعطاء Authenticated Users صلاحية كاملة على الـ share والتحكم الحقيقي في NTFS باستخدام نموذج AGDLP.

**ABE** يخفي المجلدات التي لا يملك المستخدم صلاحية قراءتها. **FSRM** يوفر حصص تخزين (hard تمنع الكتابة وsoft للمراقبة فقط) وقوالب وauto-apply للمجلدات الشخصية، وfile screens لمنع أنواع ملفات مثل الصوت والفيديو والملفات التنفيذية.

**Storage Spaces** يجمع الأقراص في pool وينشئ أقراصاً افتراضية mirror أو parity، و**ReFS** مناسب لملفات Hyper-V والنسخ الاحتياطي بفضل block cloning وintegrity streams. **Data Deduplication** يوفر المساحة بتقسيم الملفات إلى أجزاء مشتركة. يجب تعطيل SMB1 وتفعيل التوقيع والتشفير في SMB.
