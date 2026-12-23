# Module 02 — Backup Repositories, Backup Chains and Immutability

**Scope:** Exam — VMCE+ (Veeam Backup & Replication v13). Legacy mapping: VMCE v12 (exam retired 2026-03-31).

Backups are only as good as the place they are stored. Ransomware operators
know this: they look for the backup console and the repositories before they
encrypt production. This module covers every repository type, the scale-out
backup repository (SOBR) with its performance, capacity and archive tiers, the
**hardened Linux repository** and object-storage immutability, Veeam backup file
formats and chain types, GFS retention, and the **3-2-1-1-0** rule that ties it
all together.

## Learning Objectives

- Compare repository types (Windows/Linux direct-attached, SMB/NFS shares, deduplicating appliances, object storage, hardened Linux) and choose one for a given requirement.
- Explain why ReFS (Windows) and XFS with reflink (Linux) matter: block cloning / *fast clone* for synthetic fulls and space savings.
- Design a scale-out backup repository with performance, capacity and archive tiers and choose between data-locality and performance placement policies.
- Build a hardened Linux repository with single-use credentials, XFS reflink and immutability, and explain what it protects against and what it does not.
- Describe object-storage immutability (S3 Object Lock, Azure Blob immutability) and the effect of *block generation* on the immutability period.
- Identify Veeam backup files (`.vbk`, `.vib`, `.vrb`, `.vbm`, `.vlb`) and explain forward incremental, forever forward incremental and reverse incremental chains, synthetic and active fulls.
- Configure short-term and GFS retention and predict how many restore points and how much space a policy needs.
- Apply the 3-2-1-1-0 rule to a design.

## Exam Mapping

| Track | Objective area | Notes |
|---|---|---|
| **VMCE+** (VBR v13) | Backup repositories and SOBR; immutability and hardened repository; backup methods and retention; data protection strategy (3-2-1-1-0) | Confirm the current exam guide on veeam.com. |
| **Legacy — VMCE v12** (retired 2026-03-31) | Repositories, SOBR, hardened repository, retention | v12 introduced direct-to-object primary repositories and made per-machine backup files the default for new repositories. |

## Key Concepts

### 1. Repository types

| Type | Data mover runs on | Fast clone | Immutability | Typical use |
|---|---|---|---|---|
| Windows server, local/DAS/SAN disk | The Windows server | ReFS (64 KB clusters) | No (Windows) | Simple primary repository |
| Linux server, local/DAS/SAN disk | The Linux server (persistent or temporary data mover over SSH) | XFS with `reflink=1` | No (unless hardened) | Primary repository |
| **Hardened Linux repository** | Linux server, non-root data mover, **no stored SSH credentials** | XFS reflink (required) | **Yes** — file-level immutable flag for N days | Primary or secondary immutable copy |
| SMB share / NAS | Gateway server | No | No | Low-cost secondary copy; weakest option |
| NFS share | Gateway server (Linux/Windows) | No | No | Secondary copy |
| Deduplicating storage appliance | Appliance integration (e.g. DD Boost, Catalyst) or gateway | Appliance-specific | Appliance-specific | Long retention |
| Object storage (S3-compatible, Amazon S3, Azure Blob, Google Cloud) | Gateway or direct from proxies | n/a (object) | **Yes** — S3 Object Lock / Azure immutability | Capacity tier, offsite, v12+ direct primary |

> **Rule of thumb:** the primary repository should be fast and close to the
> production data (quick restores, Instant Recovery); at least one copy must be
> immutable or offline and in another location.

### 2. Scale-out backup repository (SOBR)

```mermaid
flowchart LR
    JOB["Backup jobs"] --> PERF
    subgraph SOBR["SOBR-LAB"]
        PERF["Performance tier<br/>extents: REPO-A, REPO-B<br/>(block storage)"]
        CAP["Capacity tier<br/>object storage<br/>copy and/or move mode"]
        ARC["Archive tier<br/>S3 Glacier / Azure Archive<br/>GFS fulls older than N days"]
        PERF -- "copy: immediately<br/>move: outside operational<br/>restore window" --> CAP
        CAP -- "GFS backups<br/>older than N days" --> ARC
    end
```

| Feature | Detail |
|---|---|
| **Performance tier** | One or more *extents* (any block repository type). Jobs target the SOBR, not the extent. |
| Placement policy | **Data locality**: all files of one chain on the same extent (needed for fast clone). **Performance**: fulls and increments on different extents (spreads I/O, loses fast clone across extents). |
| Extent modes | Maintenance mode (no new tasks, can restore), evacuate (move backups to other extents before decommissioning). |
| **Capacity tier** | Object storage. **Copy mode** copies new backups as soon as they are created (an offsite copy). **Move mode** offloads *inactive* (sealed) chains older than the *operational restore window* to save performance-tier space. Can be immutable. |
| **Archive tier** | Cheapest cold object storage for GFS fulls kept for years. Restores require retrieval (hours) and cost money. |

### 3. Hardened Linux repository

A hardened repository is a Linux server on which Veeam makes backup files
**immutable** for a configured number of days. Even the Veeam backup server and
a Veeam administrator cannot delete or modify those files until the period ends.

```mermaid
sequenceDiagram
    participant Admin as Linux admin (console)
    participant VBR as VBR01
    participant REPO as LNXREPO01 (Ubuntu, XFS reflink)
    Admin->>REPO: create user veeamrepo, temporary sudo, SSH on
    VBR->>REPO: add repository with SINGLE-USE credentials (SSH 22)
    REPO-->>VBR: Data Mover (non-root) + immutability service installed
    Note over VBR: credentials are NOT stored in VBR
    Admin->>REPO: remove sudo, disable SSH
    VBR->>REPO: backup data TCP 6162 + 2500-3300 (certificate-based trust)
    REPO->>REPO: immutability service sets immutable attribute for N days
```

| Requirement / practice | Why |
|---|---|
| XFS with `reflink=1,crc=1` | Fast clone (required for the hardened repository; synthetic fulls cost almost no space) |
| **Single-use credentials** | Used once over SSH to deploy the data mover, then discarded. A compromised VBR does not hold credentials to the repository. |
| Non-root `veeamrepo` user; sudo only during deployment | Data mover runs unprivileged; only the Veeam immutability service runs as root. |
| Disable SSH after deployment | Removes the remote shell attack path. Re-enable from the physical/VM console only for upgrades. |
| Immutability period (minimum 7 days in the UI; check limits per version) | How long files cannot be changed; size the disk for retention + immutability. |
| Backup chain must use **periodic full backups** (synthetic or active) | Immutable files cannot be merged; *forever forward incremental* and *reverse incremental* are not supported on immutable storage. |
| Per-machine backup files | Required for hardened repositories; default for new repositories since v12. |
| Accurate time (NTP), physical/console access controlled | Immutability is time-based; protect the clock and the console. |
| Dedicated server, no other roles, minimal packages, firewall | Smaller attack surface. |

What it does **not** protect against: someone with root on the repository
(console access, iLO/iDRAC, hypervisor admin for a VM), destruction of the
hardware, or a backup that was already infected when it was written. That is
why the "1" in 3-2-1-1-0 asks for an *offline or immutable* copy **and** the
"0" asks for verified restores.

> **v13 note:** Veeam also offers pre-hardened, Veeam-managed Linux images for
> infrastructure components (including repositories). Check the v13
> documentation for the current *infrastructure appliance* options before
> building your own Ubuntu-based repository in production.

### 4. Object storage immutability

- **Amazon S3 / S3-compatible:** S3 **Object Lock** (bucket must be created
  with Object Lock and versioning enabled). Veeam sets retention on each object.
- **Azure Blob:** version-level immutability on the container/storage account.
- **Block generation:** to limit API calls Veeam extends the lock in blocks, so
  objects may stay immutable for up to about 10 days longer than the configured
  period — factor this into capacity and cost.
- Immutability is set on the repository (capacity tier or direct object
  repository); the bucket must be prepared **before** it is added.

### 5. Backup files and chains

| File | Meaning |
|---|---|
| `.vbk` | Full backup |
| `.vib` | Forward incremental (changes since the previous point) |
| `.vrb` | Reverse incremental rollback (blocks needed to go back one point from the newer full) |
| `.vbm` | Backup metadata (chain description); rebuilt if lost |
| `.vlb` | Transaction log backup (SQL Server / Oracle log shipping) |

```mermaid
flowchart LR
    subgraph FWD["Forward incremental + weekly synthetic full"]
        F1["VBK Sun"] --> I1["VIB Mon"] --> I2["VIB Tue"] --> F2["VBK Sun<br/>(synthetic)"] --> I3["VIB Mon"]
    end
    subgraph FFI["Forever forward incremental"]
        F3["VBK (oldest)"] --> I4["VIB"] --> I5["VIB"] --> I6["VIB newest"]
        M["merge oldest VIB into VBK<br/>when retention exceeded"] -.-> F3
    end
    subgraph REV["Reverse incremental"]
        R1["VRB oldest"] --> R2["VRB"] --> R3["VBK newest"]
    end
```

| Method | Pros | Cons |
|---|---|---|
| **Forward incremental** with periodic **synthetic full** | Fast backups; synthetic full is cheap with fast clone; works with immutability | Several fulls on disk (mitigated by fast clone) |
| Forward incremental with periodic **active full** | Fresh independent full read from source | Heavy load on production and network |
| **Forever forward incremental** | Only one full; least space | Daily merge I/O; not usable with immutability |
| **Reverse incremental** | Latest point is always a full (fast restore of latest) | 3× I/O per changed block on the repository; slow; not usable with immutability |

### 6. Retention and GFS

- **Short-term retention** — number of days (or restore points) kept for
  operational restores. Jobs keep *at least* the configured number of points;
  for forward incremental chains the whole old chain is deleted only after the
  next full plus enough increments exist, so disk usage peaks just before a
  chain is removed.
- **GFS (Grandfather-Father-Son)** — selected full backups are flagged as
  weekly, monthly or yearly and kept for the configured period. GFS fulls are
  created synthetically (no extra active full needed with fast clone).
- On immutable storage, files stay until both retention **and** immutability
  have expired.

Worked space example — 1 TB source, 5 % daily change, compression ≈ 50 %,
7-day retention with weekly synthetic full on non-fast-clone storage:
2 fulls × 500 GB + 12 increments × 25 GB ≈ 1.3 TB at the peak. With fast clone
the second full shares blocks with the first, so the real usage is far lower —
one reason ReFS/XFS reflink is the default choice.

### 7. The 3-2-1-1-0 rule

| Digit | Meaning | In this track |
|---|---|---|
| 3 | Three copies of data (production + two backups) | Backup job + backup copy job |
| 2 | Two different media | Block repository + object storage / tape |
| 1 | One copy offsite | Capacity tier or remote copy |
| 1 | One copy offline, air-gapped or **immutable** | Hardened repository, Object Lock, tape |
| 0 | Zero errors after automated recovery verification | SureBackup (Module 04) |

## Configuration Reference

Hardened repository host (Ubuntu, run as root on the repository console; full
script in the lab):

```bash
mkfs.xfs -b size=4096 -m reflink=1,crc=1 /dev/sdb1       # XFS with reflink
useradd -m -s /bin/bash veeamrepo && passwd veeamrepo     # non-root data mover user
mkdir -p /mnt/veeam-repo1 && chown veeamrepo:veeamrepo /mnt/veeam-repo1 && chmod 700 /mnt/veeam-repo1
usermod -aG sudo veeamrepo                                # TEMPORARY - for deployment only
# ... add the repository in VBR with single-use credentials, then:
gpasswd -d veeamrepo sudo
systemctl disable --now ssh.socket ssh.service
```

Backup server side (PowerShell, read-only inventory):

```powershell
Import-Module Veeam.Backup.PowerShell
Connect-VBRServer -Server localhost -Credential (Get-Credential)
Get-VBRBackupRepository | Select-Object Name, Path, Type
Get-VBRBackupRepository -ScaleOut | Select-Object Name, PolicyType
Get-VBRBackup | Select-Object Name, JobName, RepositoryId
```

The hardened repository itself is added in the console: *Backup Infrastructure
→ Backup Repositories → Add Repository → Direct attached storage → Linux
(Hardened Repository)*, choosing **single-use credentials**, the XFS path,
*Use fast cloning on XFS volumes* and *Make recent backups immutable for N days*.

## Verification Commands

| Where | Command | Expect |
|---|---|---|
| Repository | `xfs_info /mnt/veeam-repo1 \| grep reflink` | `reflink=1` |
| Repository | `lsattr /mnt/veeam-repo1/<job>/*.vbk` | `i` flag on immutable files |
| Repository | `systemctl is-active ssh.socket ssh.service` | `inactive` after deployment |
| Repository | `id veeamrepo` | not in `sudo` group |
| Repository | `chronyc tracking` | small offset, synchronised source |
| Backup server | `Get-VBRBackupRepository \| Select Name, Type` | hardened repository listed (type name varies by version) |
| Backup server | Console: delete a backup from disk on the hardened repository | Fails: files are immutable until `<date>` |

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Job fails "not enough free space" though retention is 7 days | Forward incremental chains are deleted only as a whole; GFS fulls and immutability extend lifetime | Size for peak (two chains + GFS + immutability); see TS-VBR-001 |
| Hardened repository cannot be added: fast clone unavailable | XFS created without `reflink=1` or unsupported FS | Reformat with `mkfs.xfs -m reflink=1,crc=1` |
| Adding repository fails at SSH/elevation step | User not temporarily in sudoers, SSH disabled too early | Add to sudo, enable SSH, add repo, then remove both |
| Retention cannot delete files on hardened repo; chain grows | Forever forward incremental selected / immutability longer than retention | Enable periodic synthetic full; see TS-VBR-003 |
| Capacity tier does not offload | Move mode only offloads *sealed* chains outside the operational restore window | Enable copy mode, check window, schedule active/synthetic full |
| Object repository rejected for immutability | Bucket created without Object Lock / versioning | Create a new bucket with Object Lock enabled |
| Restore points "missing" after reverse incremental to SMB fails | Interrupted transforms on non-resilient storage | Prefer block storage with fast clone; run health check |

## Knowledge Check

**Q1.** Which Linux file system option must be enabled for fast clone on a hardened repository?

<details><summary>Answer</summary>

XFS formatted with `reflink=1` (and `crc=1`), e.g. `mkfs.xfs -b size=4096 -m reflink=1,crc=1`.

</details>

**Q2.** What are single-use credentials and why are they used for hardened repositories?

<details><summary>Answer</summary>

Credentials entered once during repository deployment to install the data mover over SSH; Veeam does not store them. A compromised backup server therefore holds no credentials to log on to the repository. Trust afterwards is certificate-based.

</details>

**Q3.** Which backup methods cannot be used with immutable repositories and why?

<details><summary>Answer</summary>

Forever forward incremental and reverse incremental — both modify existing files (merge or in-place rollback injection), which immutable files forbid. Use forward incremental with periodic synthetic or active full.

</details>

**Q4.** Explain the difference between copy mode and move mode in the capacity tier.

<details><summary>Answer</summary>

Copy mode copies every new backup to object storage as soon as it is created (an extra offsite copy). Move mode offloads only inactive, sealed backup chains older than the operational restore window, freeing performance-tier space.

</details>

**Q5.** What do the extensions `.vbk`, `.vib` and `.vrb` mean?

<details><summary>Answer</summary>

`.vbk` full backup, `.vib` forward incremental, `.vrb` reverse incremental rollback.

</details>

**Q6.** A job keeps 7 days with weekly synthetic fulls. Why can 13 or more restore points exist on disk?

<details><summary>Answer</summary>

Forward incremental chains depend on their full. The old chain can be deleted only when the newest chain alone satisfies retention, so just before deletion two chains (up to 13–14 points) exist.

</details>

**Q7.** What does each digit in 3-2-1-1-0 stand for?

<details><summary>Answer</summary>

3 copies, 2 media, 1 offsite, 1 offline/air-gapped/immutable, 0 errors after recovery verification.

</details>

**Q8.** Which SOBR placement policy preserves fast clone, and why?

<details><summary>Answer</summary>

Data locality — all files of a chain stay on the same extent, so block cloning can reference blocks of the previous full. The performance policy splits fulls and increments across extents.

</details>

**Q9.** Why can object-storage backups stay locked longer than the configured immutability period?

<details><summary>Answer</summary>

Block generation: Veeam extends Object Lock retention in blocks (up to about 10 days) to reduce API calls and cost.

</details>

**Q10.** Name two threats a hardened repository does not stop.

<details><summary>Answer</summary>

An attacker with root/console access to the repository (or the hypervisor hosting it), physical destruction, and backups that already contain malware or corrupted data.

</details>

## Labs

| Lab | Level | Description |
|---|---|---|
| [vbr-lab-02-02-backup-chains-and-3-2-1-1-0-baseline](labs/vbr-lab-02-02-backup-chains-and-3-2-1-1-0-baseline/README.md) | Fundamentals | ReFS vs NTFS repositories, forward incremental chains, synthetic full with fast clone measured, retention and a 3-2-1-1-0 scorecard |
| [vbr-lab-02-03-sobr-object-lock-capacity-tier](labs/vbr-lab-02-03-sobr-object-lock-capacity-tier/README.md) | Intermediate | Scale-out repository with an S3 Object Lock capacity tier (copy + move, encryption), offload checks, deletion attempts and restore with an extent in maintenance |
| [vbr-lab-02-01-hardened-linux-repository](labs/vbr-lab-02-01-hardened-linux-repository/README.md) | Advanced | Build an Ubuntu hardened repository with XFS reflink, single-use credentials and 7-day immutability; prove that backups cannot be deleted |

### References

- VBR User Guide — Backup Repositories, Hardened Repository, Scale-Out Backup Repository, Backup Methods, Retention: <https://helpcenter.veeam.com/docs/vbr/>
- Veeam PowerShell Reference: <https://helpcenter.veeam.com/docs/vbr/powershell/>
- Veeam Best Practices — repository design: <https://bp.veeam.com/>
- `mkfs.xfs(8)` manual page — reflink option: <https://man7.org/linux/man-pages/man8/mkfs.xfs.8.html>

## ملخص بالعربية

**المستودع** (Backup repository) هو مكان تخزين ملفات النسخ، وأنواعه: أقراص
Windows (يُفضّل ReFS) أو Linux (يُفضّل XFS مع reflink)، ومشاركات SMB/NFS،
وأجهزة إزالة التكرار، و**Object storage**. يجمع **SOBR** عدّة مستودعات في
طبقة أداء (Performance tier) مع **Capacity tier** على التخزين الكائني بنمطَي
copy وmove، و**Archive tier** للنسخ طويلة الأمد. **المستودع المُحصَّن**
(Hardened repository) خادم Linux يجعل ملفات النسخ **غير قابلة للتعديل أو
الحذف** لعدد أيام محدد، ويُضاف باستخدام **بيانات اعتماد لمرة واحدة** لا تُحفظ
في Veeam، مع مستخدم غير جذري وتعطيل SSH بعد التثبيت ومزامنة الوقت. لا يدعم
التخزين غير القابل للتعديل طريقتَي forever forward incremental وreverse
incremental، لذا يجب استخدام forward incremental مع synthetic full دوري. ملفات
Veeam هي `.vbk` للنسخة الكاملة و`.vib` للتزايدية و`.vrb` للعكسية. سياسة
**GFS** تحتفظ بنسخ كاملة أسبوعية وشهرية وسنوية. وتلخّص قاعدة **3-2-1-1-0**
الاستراتيجية: ثلاث نسخ، على وسيطين، واحدة خارج الموقع، وواحدة غير متصلة أو غير
قابلة للتعديل، وصفر أخطاء بعد التحقق من الاستعادة.
