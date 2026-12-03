# TS-VBR-003 — Hardened repository fills up: retention cannot remove immutable restore points

| Item | Value |
|---|---|
| Domain | Backup and recovery (Veeam Backup & Replication) |
| Difficulty | Advanced |
| Systems | VBR01, LNXREPO01 (Ubuntu 24.04, XFS reflink, hardened repository HARDENED-01) — VBR v12/v13 |
| Related lab | [Lab 02-01 — Hardened Linux Repository](../../../veeam/02-repositories-and-immutability/labs/vbr-lab-02-01-hardened-linux-repository/README.md) |
| Related module | [Veeam 02 — Repositories and Immutability](../../../veeam/02-repositories-and-immutability/README.md) |
| Validation status | Static review — not executed on a lab host |

## Scenario

```mermaid
flowchart LR
    HV01["HV01 10.0.100.41<br/>APP01, FS01"] == "BJ-HV-APP nightly" ==> REPO
    VBR01["VBR01 10.0.100.40"] -. "6162 control" .-> REPO
    subgraph REPO["LNXREPO01 10.0.100.45"]
        FS[("/mnt/veeam-repo1 XFS reflink<br/>immutable 14 days<br/>Use% 87 %")]
    end
```

> **Ticket #8201 (Monitoring):** "Veeam ONE alarm: HARDENED-01 free space below
> 15 %. BJ-HV-APP has ended with *Warning* every night for two weeks. Retention
> is 3 days but I can see 25 restore points per VM."

Two weeks ago a weekend operator changed the job "to reduce space usage on the
Linux repository": retention 7 → 3 days and periodic fulls disabled.

## Symptoms

| Works | Does not work |
|---|---|
| New increments are written every night; restores work | Retention step fails: old restore points are not removed |
| Immutability itself (files cannot be deleted) | Space usage grows daily; restore point count exceeds retention |
| Other jobs on HARDENED-01 with weekly synthetic full | Job result is *Warning* every night |

## Diagnostic Commands

**1. Job session — retention step** (console, representative wording)

```text
Applying retention policy
Unable to apply retention policy: failed to merge restore point into full backup file:
  the file is immutable until 2026-11-23 (hardened repository)
Job finished with warning
```

**2. Restore points vs retention** (VBR01)

```powershell
Import-Module Veeam.Backup.PowerShell
Connect-VBRServer -Server localhost -Credential (Get-Credential)
Get-VBRRestorePoint -Backup (Get-VBRBackup -Name 'BJ-HV-APP') | Group-Object Name |
    Select-Object Name, Count
```

```text
Name  Count
----  -----
APP01    25
FS01     25
```

25 points for a 3-day retention.

**3. Job storage settings** — *Storage → Advanced → Backup*: synthetic full **off**,
active full **off** → *forever forward incremental*. See
[broken/job-BJ-HV-APP-storage.json](broken/job-BJ-HV-APP-storage.json).

**4. Chain on the repository** (LNXREPO01 console, as root)

```text
root@lnxrepo01:~# bash report-immutable-chains.sh /mnt/veeam-repo1
job/machine folder                          vbk  vib oldest_file          immutable_files
BJ-HV-APP/APP01.vm-1a2b                       1   24 2026-11-09 22:01     25
BJ-HV-APP/FS01.vm-3c4d                        1   24 2026-11-09 22:02     25
/dev/sdb1       200G  174G   27G  87% /mnt/veeam-repo1
```

One full and an ever-growing list of increments — see
[broken/lnxrepo01-chain-report.txt](broken/lnxrepo01-chain-report.txt).

**5. Rule out the other usual suspects**

```text
root@lnxrepo01:~# timedatectl show -p NTPSynchronized --value
yes
root@lnxrepo01:~# xfs_info /mnt/veeam-repo1 | grep -o 'reflink=1'
reflink=1
```

Time is synchronised (immutability dates are correct) and fast clone is available.

## Root Cause Analysis

With no periodic full, a forward incremental job becomes **forever forward
incremental**: to honour retention, VBR must *merge* the oldest increment into
the full backup file, i.e. rewrite the `.vbk`. On a hardened repository the
`.vbk` and `.vib` files carry the immutable attribute for 14 days and Veeam's
own data mover is not allowed to change them, so every merge fails. The chain
therefore can never be shortened and will grow until the disk is full.
Forever forward incremental and reverse incremental are not supported with
immutability; jobs must create periodic synthetic or active fulls so that whole
old chains can be deleted once retention **and** immutability have expired.

## Correction

1. Edit `BJ-HV-APP` → *Storage → Advanced → Backup*: enable **Create synthetic
   full backups periodically** (Saturday). Fast clone on XFS makes it nearly free.
2. Restore retention to the agreed 7 days and add GFS weekly 4 if required —
   [fixed/job-BJ-HV-APP-storage.json](fixed/job-BJ-HV-APP-storage.json).
3. Optionally run an **active full** now to start a new chain immediately
   (*Home → Jobs → BJ-HV-APP → Active Full*), if space allows. The old forever
   chain will be removed automatically once it is outside retention and its
   immutability period has expired — it cannot (and must not) be deleted earlier.
4. If space is critical before that, extend the volume (LVM/new disk) rather than
   trying to bypass immutability.
5. Add a change-control rule: storage settings of jobs on immutable repositories
   require review by the backup owner (four-eyes, Module 06).

## Verification

| Check | Expected |
|---|---|
| Next Saturday session | "Synthetic full backup created" using fast clone; job `Success` |
| `report-immutable-chains.sh` ([fixed/report-immutable-chains.sh](fixed/report-immutable-chains.sh)) after 3 weeks | Several `.vbk` per VM, `.vib` count bounded |
| Restore point count | ≤ retention + one chain + immutability window, then stable |
| `df -h /mnt/veeam-repo1` | Usage stops growing, drops when the old chain expires |
| Job warnings | No retention/merge warnings |

## Lessons Learned

- Immutability changes what backup methods are possible: forward incremental with periodic full only.
- Capacity on immutable storage = retention + immutability period + one chain (+ GFS); shortening retention does not free space quickly.
- Never try to "clean up" by removing the immutable attribute as root — that is exactly the attack the hardened repository is meant to stop.
- Treat job storage settings on immutable repositories as security-relevant configuration.

> **ملاحظة:** طريقة forever forward incremental تحتاج إلى دمج الملفات وتعديلها، وهذا مستحيل على المستودع المُحصَّن؛ استخدم synthetic full أسبوعياً.
