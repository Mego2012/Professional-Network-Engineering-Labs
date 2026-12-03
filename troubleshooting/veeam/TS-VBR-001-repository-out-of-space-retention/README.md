# TS-VBR-001 — File server backup job fails: repository out of space despite 14-day retention

| Item | Value |
|---|---|
| Domain | Backup and recovery (Veeam Backup & Replication) |
| Difficulty | Intermediate |
| Systems | VBR01 (backup server + repository LAB-REPO-01 on D:), FS01 (source) — VBR v12/v13 |
| Related lab | [Lab 02-01 — Hardened Linux Repository](../../../veeam/02-repositories-and-immutability/labs/vbr-lab-02-01-hardened-linux-repository/README.md) |
| Related module | [Veeam 02 — Repositories and Immutability](../../../veeam/02-repositories-and-immutability/README.md) |
| Validation status | Static review — not executed on a lab host |

## Scenario

```mermaid
flowchart LR
    FS01["FS01<br/>80 GB used, ~4 %/day change"] -- "BJ-FS-DAILY<br/>daily 22:00" --> VBR01
    subgraph VBR01["VBR01 10.0.100.40"]
        D[("D: 400 GB NTFS 4 KB<br/>LAB-REPO-01<br/>3.1 GB free")]
    end
```

> **Ticket #8113 (Service desk):** "Backup e-mail says *Failed* for the file
> server three nights in a row. The disk on the backup server is full. Retention
> is only 14 days for an 80 GB server — how can 400 GB be full? Please increase
> the disk."

The repository was created on the existing D: volume of VBR01 a year ago. A
previous administrator configured the job "to be safe" with weekly active
fulls and 12 monthly GFS fulls. An old job `FS-Backup-OLD` was deleted in March.

## Symptoms

| Works | Does not work |
|---|---|
| Other small jobs that target other repositories | `BJ-FS-DAILY` fails: *There is not enough space on the disk* / repository free space below threshold |
| Restores from existing restore points | New restore points are not created; RPO violated for FS01 |
| Backup server console and services | Retention appears to "not delete anything" |

## Diagnostic Commands

**1. How full is the volume and what file system is it?** (on VBR01)

```text
PS C:\> Get-Volume -DriveLetter D | Select-Object DriveLetter, FileSystem, AllocationUnitSize, Size, SizeRemaining
DriveLetter FileSystem AllocationUnitSize         Size SizeRemaining
----------- ---------- ------------------         ---- -------------
          D NTFS                     4096 429496729600    3328599654
```

NTFS with 4 KB clusters: no block cloning, so every full is a full-size file.

**2. What is on the volume?**

```text
PS C:\> Get-ChildItem D:\VeeamBackups -Recurse -File | Group-Object Extension |
>>   Select-Object Name, Count, @{n='GB';e={[math]::Round(($_.Group | Measure-Object Length -Sum).Sum/1GB,1)}}
Name Count    GB
---- -----    --
.vbk    10 367.3
.vib    24  21.9
.vbm     2   0.1
```

Ten fulls for one 80 GB server. One `.vbk` belongs to `FS-Backup-OLD`.

**3. Restore points and job settings** (console or PowerShell)

```powershell
Import-Module Veeam.Backup.PowerShell
Connect-VBRServer -Server localhost -Credential (Get-Credential)
Get-VBRRestorePoint -Backup (Get-VBRBackup -Name 'BJ-FS-DAILY') | Sort-Object CreationTime |
    Select-Object CreationTime, Type
Get-VBRBackup | Select-Object Name, JobName      # an entry without a job = orphaned
```

Representative result: 33 restore points — 3 active fulls inside the
short-term chains, 6 monthly GFS fulls (so far), 24 increments. Console
*Home → Backups → Disk (Orphaned)* lists `FS-Backup-OLD` (58 GB).
Job settings (*Storage → Advanced → Backup*): **Active full weekly**, synthetic
full off; *GFS*: monthly 12 — see [broken/job-BJ-FS-DAILY-settings.json](broken/job-BJ-FS-DAILY-settings.json).

**4. Model the expected capacity**

```text
PS C:\> .\Measure-VbrRepositoryCapacity.ps1 -SourceGB 80 -DailyChangePercent 4 -GfsFulls 12
FullSizeGB        : 40
IncrementSizeGB   : 1.6
ChainsAtPeak      : 3
RestorePointsPeak : 21
FullsGB           : 120
IncrementsGB      : 28.8
GfsGB             : 480
PeakTotalGB       : 628.8
FastClone         : False
```

The design needs about 630 GB on this volume — it was never going to fit in 400 GB.

## Root Cause Analysis

Three independent design errors add up:

1. **Retention misunderstanding.** "14 days" does not mean 14 restore points.
   Forward incremental chains depend on their full; the oldest chain is deleted
   only when the newer chains alone cover 14 days, so up to three weekly chains
   (21 points) exist at the peak.
2. **No fast clone + weekly active full.** On NTFS each weekly full costs the
   full compressed size (~40 GB). On ReFS (64 KB) or XFS reflink a synthetic
   full references existing blocks and costs roughly one increment.
3. **GFS on the primary repository** — 12 monthly fulls at 40 GB each = 480 GB —
   plus an **orphaned** 58 GB backup of a deleted job that retention no longer
   manages.

## Correction

Minimal change set (see [fixed/](fixed/)):

1. **Immediate relief:** delete the orphaned backup (*Backups → Disk (Orphaned)
   → FS-Backup-OLD → Delete from disk*) after confirming nobody needs it.
2. **Move long-term retention off the primary:** set job GFS to none; configure
   GFS (4 weekly / 12 monthly) on backup copy job `BCJ-TO-HARDENED` to the
   hardened repository (Module 03, lab 03-01).
3. **Enable fast clone:** add a new disk, format it ReFS 64 KB
   (`Format-Volume -FileSystem ReFS -AllocationUnitSize 65536`), create a new
   repository and **move** the backup to it (*Backups → Disk → BJ-FS-DAILY →
   Move backup*), or point the job to the new repository and let the old chain
   age out.
4. **Job method:** disable weekly active full, enable **synthetic full** weekly,
   keep monthly health check — [fixed/job-BJ-FS-DAILY-settings.json](fixed/job-BJ-FS-DAILY-settings.json).
5. Re-run the model: `.\Measure-VbrRepositoryCapacity.ps1 -SourceGB 80 -DailyChangePercent 4 -GfsFulls 0 -FastClone`
   → about 72 GB peak — [fixed/Measure-VbrRepositoryCapacity.ps1](fixed/Measure-VbrRepositoryCapacity.ps1).

Do not "fix" it by shortening retention below the business requirement or by
deleting restore points by hand inside the folder (this corrupts the chain
metadata).

## Verification

| Check | Expected |
|---|---|
| `Get-Volume` on the new repository volume | ReFS, 65536 allocation unit |
| Next job session log | "Synthetic full backup created" with **fast clone** used; job `Success` |
| `Get-VBRRestorePoint` count after 3 weeks | ≤ 21 points, no GFS flags on the primary |
| Free space on the repository | > 20 % and stable week over week |
| `BCJ-TO-HARDENED` | GFS weekly/monthly points appear on the hardened repository |
| Console *Backups → Disk (Orphaned)* | Empty |

## Lessons Learned

- Size repositories with the **peak** (retention + one extra chain + GFS), not with "days × increment".
- Use ReFS 64 KB or XFS reflink for primary repositories and synthetic fulls; avoid periodic active fulls unless storage corruption is a concern.
- Put long-term GFS on a secondary copy (hardened repository, object storage, tape) — it is also your 3-2-1 copy.
- Review *Disk (Orphaned)* after deleting jobs; retention no longer manages those files.
- Alert on repository free space (VBR repository threshold and Veeam ONE alarm) long before 0 bytes.

> **ملاحظة:** الاحتفاظ لمدة 14 يوماً لا يعني 14 نقطة استعادة فقط؛ السلسلة القديمة لا تُحذف إلا عندما تغطي السلسلة الجديدة فترة الاحتفاظ كاملة.
