# Lab 03-03 — Unstructured Data at Scale: SMB and NFS Sources, File Versions, Archive to Object Storage, Secondary Copy and Restore Measurements

**Scope:** Exam — VMCE+ (VBR v13). Most steps work on v12 (*file share backup job*).

| Item | Value |
|---|---|
| Lab ID | `vbr-lab-03-03-file-share-archive-copy-and-restore` |
| Track / Module | Veeam — [03 Backup Jobs and Agents](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — real-world retention design for unstructured data, two protocols, three storage targets |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | Hyper-V (nested), VMware Workstation, GNS3 (via tools/gns3_lab.py) |
| Requirements | VBR v13 with the free 30-day trial licence (copy mode / secondary targets are not in Community Edition); lab 03-02 objects; MINIO01 from lab 02-03 (lab-only MinIO build) or Ceph RGW; Ubuntu Server 24.04 (free); Windows Server evaluation (180-day, free) — details in section 3 |
| Exam mapping | VMCE+ 1.6 Configure unstructured data backup jobs (NAS/SMB shares, etc.); 1.4 Backup and backup copy job scenarios |
| Validation status | Static review — scripts checked with `bash -n`, ShellCheck and the PowerShell parser; not executed |

## 1. Objective

- Add an **NFS** export as a second unstructured data source and compare it with SMB (permissions, snapshot options).
- Design **file version retention**: short-term period, active/deleted version limits, exclusions.
- Add an **archive repository** on object storage for long-term versions, and a **secondary target** (backup copy) on another repository.
- Restore an **entire share** to an alternate location and a **previous version** of one file; measure throughput and compare with an RTO target.
- Explain the licensing and immutability side effects of archive copy mode.

## 2. Scenario

Legal asks Corp to keep every version of engineering documents for one year, but the primary repository only has room
for 30 days. The engineering team also stores CAD parts on a Linux NFS server. You must design a policy that keeps
30 days on fast disk, a year on cheaper object storage, a second copy on another repository, and you must show how
long it takes to bring back the whole Projects share if the file server dies — the business target is **15 minutes**
for this test data set.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM / Disk | Qty |
|---|---|---|---|---|
| VBR01 | Backup server, proxy, `LAB-REPO-01`, `REPO-NTFS`, `CACHE-NTFS` | Windows Server 2025 evaluation + VBR v13 (trial licence) | 4 / 8 GB | 1 |
| SRV-FS02 | SMB file server (lab 03-02) | Windows Server 2025 evaluation | 2 / 4 GB / 60 + 40 GB | 1 |
| LNX-NFS01 | NFS server | Ubuntu Server 24.04 LTS + nfs-kernel-server | 1 / 2 GB / 30 GB | 1 |
| MINIO01 | Object storage, bucket `veeam-archive` (lab 02-03) | Ubuntu 24.04 + MinIO built from source (lab only) or Ceph RGW | 2 / 4 GB / 30 + 200 GB | 1 |
| DC01 | AD DS, DNS | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| LAB-SW | Server segment | Hyper-V private switch | — | 1 |

Licence: **free 30-day trial**. The Help Center states that copy mode for unstructured data requires a licence and is
not supported in Community Edition. MinIO: see the warning in lab 02-03 (archived upstream, build from source, lab
only).

## 4. Topology

```mermaid
flowchart LR
    subgraph SEG["LAB-SW — 10.0.100.0/24"]
        FS02["SRV-FS02 10.0.100.22<br/>SMB \\\\srv-fs02\\Projects"]
        NFS["LNX-NFS01 10.0.100.23<br/>NFS /srv/nfs/engineering"]
        VBR01["VBR01 10.0.100.40<br/>proxy + CACHE-NTFS<br/>LAB-REPO-01 (30 days)<br/>REPO-NTFS (secondary)"]
        MINIO["MINIO01 10.0.100.49<br/>bucket veeam-archive (1 year)"]
        DC01["DC01 10.0.100.10"]
    end
    FS02 -- "SMB 445" --> VBR01
    NFS -- "NFS 2049/111 (ro export)" --> VBR01
    VBR01 == "archive versions HTTPS 9000" ==> MINIO
    NFS -- "eth0 - LAB-SW:port13" --- SEG
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| SRV-FS02 | Ethernet | 10.0.100.22/24 | 10.0.100.1 | 10.0.100.10 |
| LNX-NFS01 | eth0 | 10.0.100.23/24 | 10.0.100.1 | 10.0.100.10 |
| VBR01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |
| MINIO01 | eth0 | 10.0.100.49/24 | 10.0.100.1 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — single untagged server segment.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/setup-nfs-export.sh](scripts/setup-nfs-export.sh) | LNX-NFS01 | NFS export (read-only to the proxy), test data with mixed owners and a root-only folder, manifest |
| [scripts/Measure-VbrFileRestore.ps1](scripts/Measure-VbrFileRestore.ps1) | VBR01 / SRV-FS02 | Verifies a restored share against the manifest; computes MB/s and RTO |
| [../vbr-lab-03-02-file-server-agent-and-file-share-backup/scripts/New-LabShareData.ps1](../vbr-lab-03-02-file-server-agent-and-file-share-backup/scripts/New-LabShareData.ps1) | SRV-FS02 | Test data and changes on the SMB share (from lab 03-02) |

## 8. Implementation Steps

**Task 1 — NFS server.** On LNX-NFS01: `sudo ./setup-nfs-export.sh setup -n 500`. Check `sudo exportfs -v` — the
export is **read-only** and limited to 10.0.100.40. Add `lnx-nfs01` to DNS.

**Task 2 — Add the NFS source.** *Inventory → Unstructured Data → Add → File share → NFS share*:
`lnx-nfs01.corp.example.com:/srv/nfs/engineering`, proxy VBR01, cache repository `CACHE-NTFS`. (PowerShell:
`Add-VBRNASNFSServer`, check its parameters in the reference.) Explain why an NFS source has no credential field
(access is controlled by the export's host list and UID/GID mapping).

**Task 3 — Archive repository.** On MINIO01 run the bucket mode of the lab 02-03 script
([setup-minio-objectlock.sh](../../../02-repositories-and-immutability/labs/vbr-lab-02-03-sobr-object-lock-capacity-tier/scripts/setup-minio-objectlock.sh)):
`sudo ./setup-minio-objectlock.sh bucket -b veeam-archive -k veeam-archive` — it creates the bucket **with Object
Lock**, a bucket-scoped policy and a separate access key (secret typed interactively). Add it in VBR as S3-compatible
object storage `OBJ-ARCHIVE` with **immutability 30 days**, using a new credential for `veeam-archive`.

**Task 4 — Retention design (write it down first).**

| Setting | Value | Reason |
|---|---|---|
| Short-term retention (backup repository) | 30 days on `LAB-REPO-01` | Operational restores |
| File versions | Keep all versions within 30 days; active versions limit 10, deleted versions limit 3 for the archive | Bound archive growth |
| Archive repository | `OBJ-ARCHIVE`, **archive previous file versions for 12 months** | Legal hold of one year |
| Archive recent file versions (copy mode) | Off for Projects, On for Engineering | Engineering needs an immediate off-box copy; note the immutability side effect from the Help Center |
| Secondary target | `REPO-NTFS`, 30 days | A second copy on another repository (3-2-1) |
| Exclusions | `*.tmp`, `~$*`, `Thumbs.db` | No value, high churn |

**Task 5 — Reconfigure `FB-PROJECTS` and create `FB-ENGINEERING`.** Edit `FB-PROJECTS` with the table above
(*Backup Repository → Advanced → File Versions*; *Archive Repository* step; *Secondary Target* step; exclusions on
the *Files and Folders* step). Create `FB-ENGINEERING` for the NFS source with archive copy mode on. Run both jobs.
Then generate changes and run again:

```powershell
# SRV-FS02
.\New-LabShareData.ps1 -Action Change -Count 100
New-Item 'D:\Shares\Projects\Project001\~$draft.docx' -ItemType File -Force | Out-Null   # must be excluded
```

```bash
# LNX-NFS01
sudo ./setup-nfs-export.sh change -n 50
```

Record per job: files processed, transferred size, session duration, and the archive/secondary copy sessions.

**Task 6 — Measure what each target holds.** In the console open each backup (*Backups → File share*,
*Backups → Object storage / archive*, the secondary copy). Note the number of restore points and the size on each
target. On MINIO01 run `./setup-minio-objectlock.sh status -b veeam-archive` (lab 02-03) for object count and
retention.

**Task 7 — Restore the entire share (RTO test).** Create share `ProjectsRestore` (`D:\Shares\ProjectsRestore`) on
SRV-FS02. *Restore → Entire share* from the newest restore point of `FB-PROJECTS` → **to another location**
`\\srv-fs02.corp.example.com\ProjectsRestore`, preserve permissions. Note start and end times from the session, then:

```powershell
.\Measure-VbrFileRestore.ps1 -RestoredPath '\\srv-fs02.corp.example.com\ProjectsRestore' `
    -ManifestPath 'C:\LabManifest\projects-manifest.csv' -Start '<session start>' -End '<session end>' -RtoMinutes 15
```

Before the restore, refresh the manifest on SRV-FS02 so it describes the restored point:
`.\New-LabShareData.ps1 -Action Manifest` right after the last backup run.

**Task 8 — Previous version.** On SRV-FS02 pick one file from the change log of Task 5. *Restore files and folders* →
select the file → **All versions** → restore the version **before** the change to `D:\Restore` and verify its hash
against the old manifest (`C:\LabManifest\projects-manifest.csv` backed up in Task 5 before refreshing it).

**Task 9 — NFS restore.** Restore `designs/` from `FB-ENGINEERING` to the original location after deleting 10 files
on LNX-NFS01, then `sudo ./setup-nfs-export.sh status` must report 0 files differing from the manifest except the 50
changed in Task 5 (rerun `setup` only on a fresh VM — it regenerates data).

## 9. Verification

| # | Criterion | Check |
|---|---|---|
| 1 | Both sources registered with cache repository `CACHE-NTFS` | Console *Inventory → Unstructured Data* |
| 2 | Excluded file `~$draft.docx` is not in the backup | *Restore files and folders* browser does not show it |
| 3 | Archive and secondary copy sessions succeed | Console *History*; job statistics |
| 4 | Entire-share restore: `Missing = 0`, `Changed = 0`, `RtoMet = True` | `Measure-VbrFileRestore.ps1` |
| 5 | Previous version restored and hash equals the old manifest entry | `Get-FileHash` |
| 6 | NFS restore leaves only the expected 50 changed files | `setup-nfs-export.sh status` |
| 7 | Written retention design with the copy-mode/immutability side effect explained | Notebook, peer review |

## 10. Expected Output

Representative output.

```text
PS C:\Lab> .\Measure-VbrFileRestore.ps1 -RestoredPath \\srv-fs02.corp.example.com\ProjectsRestore -ManifestPath C:\LabManifest\projects-manifest.csv -Start '2026-12-21 10:02:11' -End '2026-12-21 10:05:40'

RestoredPath : \\srv-fs02.corp.example.com\ProjectsRestore
InManifest   : 2000
Ok           : 2000
Changed      : 0
Missing      : 0
RestoredGB   : 0.26
DurationMin  : 3.5
MBps         : 1.3
RtoMet       : True
```

Small files restore slowly in MB/s terms — file count, not size, dominates. Extrapolate with care.

## 11. Troubleshooting Scenarios

### Fault A — NFS backup skips the restricted folder

- **Break it:** change the export to `root_squash` (`sed -i 's/no_root_squash/root_squash/' /etc/exports && exportfs -ra`) and run `FB-ENGINEERING`.
- **Symptoms:** job warning; `restricted/payroll.bin` skipped with permission denied.
- **Diagnose:** `exportfs -v` shows `root_squash`; `ls -l /srv/nfs/engineering/restricted` → mode 700 root.
- **Root cause:** with root squashing the proxy's root user is mapped to `nobody` and cannot read root-only files.
- **Fix:** `no_root_squash` on a **read-only** export limited to the proxy IP (as the script does), or adjust ownership. Discuss the security trade-off.

### Fault B — Exclusion mask too broad

- **Break it:** add the exclusion `*.d*` "to skip temp files" and run `FB-PROJECTS`.
- **Symptoms:** job is green but processes almost no files; restore verification shows thousands of `Missing`.
- **Diagnose:** session statistics (files processed) drop sharply; `Measure-VbrFileRestore.ps1` after a test restore.
- **Fix:** remove the mask, use exact patterns. Lesson: verify backups by restoring and counting, not by job colour.

### Fault C — Archive repository unreachable

- **Break it:** on MINIO01 `sudo ufw deny from 10.0.100.40 to any port 9000` (insert it before the allow rule: `ufw insert 1 deny ...`).
- **Symptoms:** primary backup succeeds, archive/copy session fails with a connection error; versions accumulate on the primary.
- **Fix:** remove the deny rule (`ufw status numbered`, `ufw delete <n>`), rerun; confirm archive catches up.

## 12. Final Solution

- Sources: `\\srv-fs02.corp.example.com\Projects` (SMB, VSS), `lnx-nfs01.corp.example.com:/srv/nfs/engineering` (NFS, ro export to 10.0.100.40) — [setup-nfs-export.sh](scripts/setup-nfs-export.sh).
- `FB-PROJECTS`: 30 days on `LAB-REPO-01`, version limits, exclusions, archive of previous versions 12 months to `OBJ-ARCHIVE`, secondary target `REPO-NTFS`. `FB-ENGINEERING`: same plus archive recent versions (copy mode).
- Restore evidence — [Measure-VbrFileRestore.ps1](scripts/Measure-VbrFileRestore.ps1).

## 13. Lessons Learned

- Unstructured data retention is about **versions**, not restore points; design version limits and archive periods with the data owner.
- Archive (long-term) and secondary target (copy) are different tools; copy mode to an immutable archive can lock primary retention too.
- NFS security is host- and UID-based; a read-only export to the proxy is the safe way to allow full reads.
- Restore throughput for many small files is low; test the real RTO with representative file counts.

## 14. Cleanup and Reset

1. Disable `FB-ENGINEERING` and `FB-PROJECTS` (keep `FB-PROJECTS` for lab 03-04). Delete `FB-ENGINEERING` and its backups; locked archive objects remain until their retention ends — delete MINIO01 bucket data only by deleting the lab VM.
2. Remove the NFS source and `OBJ-ARCHIVE` if not needed; remove the `ProjectsRestore` share and `D:\Restore` on SRV-FS02.
3. On LNX-NFS01: remove the export line from `/etc/exports`, `exportfs -ra`, or delete the VM.
4. Remove any ufw deny rule added in Fault C on MINIO01.
