# Lab 03-02 — Protect a Physical File Server: Veeam Agent for the Operating System and a File Backup Job for Its SMB Share

**Scope:** Exam — VMCE+ (VBR v13). Also valid for v12 (where the job is called *file share backup job*).

| Item | Value |
|---|---|
| Lab ID | `vbr-lab-03-02-file-server-agent-and-file-share-backup` |
| Track / Module | Veeam — [03 Backup Jobs and Agents](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) — first agent job and first file backup job from a clean start |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | Hyper-V (nested), VMware Workstation, GNS3 (via tools/gns3_lab.py) |
| Requirements | VBR v13 (Community Edition, or the free 30-day trial if your edition lacks file share backup); Veeam Agent for Microsoft Windows (deployed by VBR); Windows Server 2022/2025 evaluation (180-day, free) — details in section 3 |
| Exam mapping | VMCE+ 1.5 Protect physical servers with Veeam agents; 1.6 Configure unstructured data (NAS/SMB) backup jobs; 1.4 Configure a backup job |
| Validation status | Static review — scripts checked with the PowerShell parser only; not executed |

## 1. Objective

- Explain why a physical file server needs **two** kinds of protection: an image of the operating system (for bare-metal recovery) and a file-level backup of the share (for many versions of many files).
- Create a **protection group** and deploy **Veeam Agent for Microsoft Windows** from the backup server.
- Create a managed **agent backup job** for the operating system volume.
- Add the SMB share as an **unstructured data source** with a **cache repository** and **VSS snapshot** processing.
- Create a **file backup job** with short-term retention, run it twice, and measure how much the incremental run transfers.
- Restore one file from each backup and verify it against a SHA-256 manifest.

## 2. Scenario

SRV-FS02 is a physical Windows file server in a branch office (here: a VM that you treat as physical — no hypervisor
backup is allowed). It holds the `Projects` share used by 40 engineers. Today it is not backed up at all. You protect
both the server and the share, and prove that a single deleted document can be restored in minutes.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM / Disk | Qty |
|---|---|---|---|---|
| VBR01 | Backup server, general-purpose backup proxy, repository `LAB-REPO-01` (D:), cache repository `CACHE-NTFS` (F:) | Windows Server 2025 evaluation + VBR v13 | 4 / 8 GB / 80 + 200 + 100 GB | 1 |
| SRV-FS02 | "Physical" file server, share `\\srv-fs02\Projects` on D: | Windows Server 2025 evaluation, domain member | 2 / 4 GB / 60 GB C: + 40 GB D: | 1 |
| DC01 | AD DS, DNS | Windows Server 2025 evaluation | 2 / 4 GB / 60 GB | 1 |
| LAB-SW | Server segment | Hyper-V private switch | — | 1 |

Licences: VBR Community Edition (free) covers agent backup of a few machines. File share backup is licensed per
capacity/instance; if your Community Edition build does not allow it, install the free 30-day trial licence. Check
current limits on veeam.com. Veeam Agent for Microsoft Windows is pushed by the backup server — no extra download.

## 4. Topology

```mermaid
flowchart LR
    subgraph SEG["LAB-SW — 10.0.100.0/24"]
        DC01["DC01 10.0.100.10"]
        VBR01["VBR01 10.0.100.40<br/>proxy, LAB-REPO-01 (D:)<br/>CACHE-NTFS (F:)"]
        FS02["SRV-FS02 10.0.100.22<br/>Veeam Agent<br/>share Projects (D:)"]
    end
    FS02 == "agent job AJ-FS02-OS<br/>TCP 10005 control, 6162 data" ==> VBR01
    VBR01 == "file backup job FB-PROJECTS<br/>reads SMB 445 (VSS snapshot)" ==> FS02
    VBR01 -. "deploy agent: 445/135, 6160" .-> FS02
    FS02 -- "Ethernet - LAB-SW:port12" --- SEG
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| SRV-FS02 | Ethernet | 10.0.100.22/24 | 10.0.100.1 | 10.0.100.10 |
| VBR01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — single untagged server segment.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/New-LabShareData.ps1](scripts/New-LabShareData.ps1) | SRV-FS02 | Seeds 2,000 test files with a SHA-256 manifest, changes files between runs, verifies restores (also used in labs 03-03 and 03-04) |

## 8. Implementation Steps

**Task 1 — Prepare SRV-FS02.** Join it to `corp.example.com`, initialise D:, create the share and seed data:

```powershell
New-Item -ItemType Directory -Path 'D:\Shares\Projects' -Force | Out-Null
New-SmbShare -Name Projects -Path 'D:\Shares\Projects' -FullAccess 'CORP\Domain Admins' -ChangeAccess 'CORP\Domain Users'
.\New-LabShareData.ps1 -Action Seed            # 20 folders x 100 files + manifest in C:\LabManifest
```

On DC01 create the share backup account and give it the rights it needs — read on the share, and membership of the
local *Backup Operators* group on SRV-FS02 so it can read every file and use VSS:

```powershell
# DC01
New-ADUser -Name svc-vbr-nas -SamAccountName svc-vbr-nas -AccountPassword (Read-Host -AsSecureString 'svc-vbr-nas password') -Enabled $true
# SRV-FS02
Add-LocalGroupMember -Group 'Backup Operators' -Member 'CORP\svc-vbr-nas'
Grant-SmbShareAccess -Name Projects -AccountName 'CORP\svc-vbr-nas' -AccessRight Read -Force
```

**Task 2 — Cache repository.** On VBR01 create folder `F:\VeeamCache` on the **NTFS** volume from lab 02-02 (or a new
NTFS disk) and add it as Windows repository `CACHE-NTFS`. Write down why the cache repository should not be on ReFS.

**Task 3 — Protection group and agent.** Console: *Inventory → Physical Infrastructure → Create Protection Group*:
name `PG-FS02`, type **Individual computers**, computer `srv-fs02.corp.example.com`, credential `CORP\svc-vbr-agent`
(local admin on SRV-FS02 — create it like in lab 03-01; do not reuse the NAS account). Options: install the backup
agent, **do not** install the CBT driver for now (lab 03-04 discusses it), reboot if required: no. Finish and watch
the rescan: the agent is pushed over SMB/RPC and appears with status *Installed*.

**Task 4 — Agent backup job for the OS.** *Home → Backup Job → Windows computer*: name `AJ-FS02-OS`, type **Server**,
mode **Managed by backup server**, computers: `PG-FS02`; backup mode **Volume level backup** → select **Operating
system** (system and boot volumes, needed for bare-metal recovery) and **exclude D:** (the share is protected by the
file job). Destination `LAB-REPO-01`, 14 restore points, application-aware processing on (VSS), schedule daily 21:30.
Run it once.

**Task 5 — Unstructured data source.** *Inventory → Unstructured Data → Add → File share → SMB share*:
path `\\srv-fs02.corp.example.com\Projects`, credential `CORP\svc-vbr-nas`, processing **VSS snapshot** (fallback to
direct if allowed), proxy automatic (VBR01), cache repository `CACHE-NTFS`. PowerShell equivalent:

```powershell
$cache = Get-VBRBackupRepository -Name 'CACHE-NTFS'
$cred  = Get-VBRCredentials | Where-Object Name -eq 'CORP\svc-vbr-nas'
Add-VBRNASSMBServer -Path '\\srv-fs02.corp.example.com\Projects' -AccessCredentials $cred -CacheRepository $cache -ProcessingMode VSSSnapshot
```

**Task 6 — File backup job.** *Backup Job → File share*: name `FB-PROJECTS`, source the share, repository
`LAB-REPO-01`, **keep all file versions for 14 days** (short-term retention), no archive repository yet (lab 03-03),
schedule daily 22:00. PowerShell equivalent:

```powershell
$share = Get-VBRUnstructuredServer -Name '\\srv-fs02.corp.example.com\Projects'
$obj   = New-VBRNASBackupJobObject -Server $share -Path '\\srv-fs02.corp.example.com\Projects'
Add-VBRNASBackupJob -Name 'FB-PROJECTS' -BackupObject $obj -ShortTermBackupRepository (Get-VBRBackupRepository -Name 'LAB-REPO-01') `
    -ShortTermRetentionType Daily -ShortTermRetentionPeriod 14
```

**Task 7 — Measure incremental behaviour.** Run `FB-PROJECTS` (first run, all 2,000 files). Then on SRV-FS02 run
`.\New-LabShareData.ps1 -Action Change -Count 25` and run the job again. From the two sessions record: files
processed, data read, data transferred, duration. The second run must transfer roughly the size of the 25 changed files.

**Task 8 — Restores.**

1. File job: delete `D:\Shares\Projects\Project007\doc0042.dat` on SRV-FS02. *Home → Backups → File share →
   FB-PROJECTS → Restore → Restore files and folders* → latest point → restore to original location. Verify:
   `.\New-LabShareData.ps1 -Action Verify` (the 25 changed files are reported as *Changed*, the deleted file must
   not be *Missing*).
2. Agent job: *Backups → Disk → AJ-FS02-OS → Restore guest files (Microsoft Windows)* → copy
   `C:\Windows\System32\drivers\etc\hosts` to `C:\Restore` on VBR01 and compare its hash with the original.

## 9. Verification

| # | Criterion | Check |
|---|---|---|
| 1 | Agent installed on SRV-FS02, `AJ-FS02-OS` last result Success | `Get-VBRComputerBackupJob \| Select Name, Mode`; console session; on SRV-FS02 `Get-Service Veeam*` |
| 2 | Agent backup excludes D: and includes the OS volumes | Session details (volumes processed) |
| 3 | Share registered with cache repository `CACHE-NTFS` and VSS mode | `Get-VBRUnstructuredServer \| Select Path`; console properties |
| 4 | Second `FB-PROJECTS` run transfers only changed files | Session: files processed ≈ 25 changed, transferred ≈ their size |
| 5 | Deleted file restored, hash matches manifest | `New-LabShareData.ps1 -Action Verify` → `Missing = 0` |
| 6 | File from the agent backup restored, hash matches | `Get-FileHash` comparison |

## 10. Expected Output

Representative output.

```text
PS C:\Lab> .\New-LabShareData.ps1 -Action Verify

Root            : D:\Shares\Projects
InManifest      : 2000
Ok              : 1975
Changed         : 25
Missing         : 0
RansomArtifacts : 0

FB-PROJECTS session 2 (console):  Processed 25 of 2000 files, Read 3.1 MB, Transferred 3.0 MB, Duration 0:00:41
```

## 11. Troubleshooting Scenarios

### Fault A — File backup job: access denied on a folder

- **Break it:** on SRV-FS02 remove inherited NTFS rights on `D:\Shares\Projects\Project003` and grant only `CORP\Domain Admins`; remove `svc-vbr-nas` from *Backup Operators*.
- **Symptoms:** `FB-PROJECTS` finishes with *Warning* — files in Project003 skipped with access-denied messages.
- **Diagnose:** session log lists the path; `icacls D:\Shares\Projects\Project003`; `Get-LocalGroupMember 'Backup Operators'`.
- **Root cause:** the share account cannot read files it has no NTFS rights to unless it holds backup privileges.
- **Fix:** restore *Backup Operators* membership (or grant read), re-run, confirm 0 skipped files. Lesson: always read file-job warnings — a "green-ish" job can silently miss a project.

### Fault B — Agent deployment fails

- **Break it:** on SRV-FS02 disable *File and Printer Sharing (SMB-In)* and rescan `PG-FS02`.
- **Symptoms:** protection group rescan shows the computer *Not installed / Unavailable*; deployment error about the admin share or RPC.
- **Diagnose:** from VBR01 `Test-NetConnection srv-fs02 -Port 445` → False.
- **Fix:** re-enable SMB-In (scope it to 10.0.100.40), rescan. Same deployment path as managed servers in lab 01-01.

## 12. Final Solution

- SRV-FS02: share `Projects` on D:, Veeam Agent for Microsoft Windows installed by `PG-FS02`; account `CORP\svc-vbr-nas` in *Backup Operators* with read on the share.
- VBR01: `CACHE-NTFS` (F:\VeeamCache, NTFS); agent job `AJ-FS02-OS` (OS volumes, managed by backup server, 14 points, 21:30); unstructured data source `\\srv-fs02.corp.example.com\Projects` (VSS snapshot); file backup job `FB-PROJECTS` (14 days, 22:00).
- Test data and verification — [New-LabShareData.ps1](scripts/New-LabShareData.ps1).

## 13. Lessons Learned

- An image of a file server and a file-level backup of its share answer different questions: "rebuild the server" versus "give me Tuesday's version of this file".
- File backup jobs scale with the **number of files**; the cache repository is what makes incremental runs cheap — put it on fast, non-ReFS storage next to the proxy.
- Separate accounts for agent deployment and for share reading limit the blast radius of a leaked password.
- Warnings in file jobs usually mean skipped files; treat them as failures until explained.

## 14. Cleanup and Reset

1. Keep SRV-FS02, `PG-FS02`, `AJ-FS02-OS`, `FB-PROJECTS` and `CACHE-NTFS` if you continue with labs 03-03 and 03-04.
2. Otherwise: disable and delete both jobs (*Delete from disk* for their backups), remove the unstructured data source, remove `PG-FS02` and uninstall the agent from SRV-FS02 (*Physical Infrastructure → computer → Uninstall*), remove `CACHE-NTFS`.
3. On SRV-FS02: `Remove-SmbShare -Name Projects -Force`, `Remove-Item D:\Shares, C:\LabManifest -Recurse -Force`; on DC01 `Remove-ADUser svc-vbr-nas`.
4. Or revert SRV-FS02 and VBR01 to their pre-lab checkpoints.
