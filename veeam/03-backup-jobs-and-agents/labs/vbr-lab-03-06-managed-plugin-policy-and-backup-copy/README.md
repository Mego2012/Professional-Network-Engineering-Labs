# Lab 03-06 — Managed Veeam Plug-ins: Protection Group Deployment, Application Backup Policy with Log Backups, Plug-in Backup Copy and Log RPO Measurement

**Scope:** Exam — VMCE+ (VBR v13). Managed plug-ins (protection group + application backup policy) are a v12.1+/v13 feature.

| Item | Value |
|---|---|
| Lab ID | `vbr-lab-03-06-managed-plugin-policy-and-backup-copy` |
| Track / Module | Veeam — [03 Backup Jobs and Agents](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — central management, retention design, copy job and a measured log RPO |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | Hyper-V (nested), VMware Workstation, GNS3 (via tools/gns3_lab.py) |
| Requirements | VBR v13 with the free 30-day trial licence; ORA02 built like ORA01 in lab 03-05 (Oracle Linux 8 + Oracle 19c EE, OTN development licence), **without** the plug-in; `REPO-NTFS` (lab 02-02) or the hardened repository (lab 02-01); Windows Server evaluation (180-day, free) |
| Exam mapping | VMCE+ 1.13 Enterprise application plug-ins; 1.4 Backup copy job scenarios |
| Validation status | Static review — scripts checked with the PowerShell parser, `bash -n` and ShellCheck; not executed |

## 1. Objective

- Deploy Veeam Plug-in for Oracle RMAN **from VBR** with a protection group (discovery over SSH, automatic install).
- Create an **application backup policy** for Oracle RMAN: storage and short-term retention, GFS, archived redo log
  backup interval, authentication mode, schedule — and relate each setting to an RPO or retention requirement.
- Copy the plug-in backups to a second repository with a **plug-in backup copy job**.
- **Measure** the achieved log-backup RPO on the Oracle side and the copy lag on the Veeam side.
- Use a **recovery token** to let a DBA restore from a backup they do not own.
- Compare managed and standalone mode (lab 03-05) and choose one per scenario.

## 2. Scenario

The backup team wants all Oracle servers under one policy: nightly backups, archived logs at least every 15 minutes
(**RPO ≤ 15 min** for committed transactions), 14 days on primary storage, monthly fulls for 6 months, and an offsite
copy. DBAs should still be able to restore with RMAN when needed. ORA02 is the first server to onboard.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM / Disk | Qty |
|---|---|---|---|---|
| VBR01 | Backup server; `LAB-REPO-01` (primary), `REPO-NTFS` (copy target) | Windows Server 2025 evaluation + VBR v13 (trial licence) | 4 / 8 GB | 1 |
| ORA02 | Oracle server managed by VBR | Oracle Linux 8 + Oracle 19c EE, CDB `ORCL2`, PDB `ORCL2PDB1`, ARCHIVELOG | 2 / 8 GB / 100 GB | 1 |
| DC01 | AD DS, DNS | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| LAB-SW | Server segment | Hyper-V private switch | — | 1 |

Licences: free 30-day trial licence for VBR (one instance for ORA02). Oracle: OTN development licence — read the terms.
The plug-in package is pushed by VBR from its own installation (no separate download in managed mode).

## 4. Topology

```mermaid
flowchart LR
    subgraph SEG["LAB-SW — 10.0.100.0/24"]
        DC01["DC01 10.0.100.10"]
        VBR01["VBR01 10.0.100.40<br/>PG-ORACLE, AP-ORACLE-PROD<br/>LAB-REPO-01 → REPO-NTFS"]
        ORA02["ORA02 10.0.100.56<br/>Oracle 19c<br/>plug-in deployed by VBR"]
    end
    VBR01 -- "discovery + deployment SSH 22, 6160" --> ORA02
    ORA02 == "backups + logs every 15 min" ==> VBR01
    VBR01 -. "plug-in backup copy job<br/>LAB-REPO-01 → REPO-NTFS" .-> VBR01
    ORA02 -- "eth0 - LAB-SW:port16" --- SEG
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| VBR01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |
| ORA02 | eth0 | 10.0.100.56/24 | 10.0.100.1 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — single untagged server segment.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Measure-VbrPluginPolicy.ps1](scripts/Measure-VbrPluginPolicy.ps1) | VBR01 | Read-only: protection group, discovered Oracle objects, plug-in copy jobs, newest point per backup |
| [../vbr-lab-03-05-oracle-rman-plugin-standalone/scripts/rman-lab.sh](../vbr-lab-03-05-oracle-rman-plugin-standalone/scripts/rman-lab.sh) | ORA02 (as `oracle`) | Test data, `addrows` (prints SCN/time), `logrpo` (age of newest log backup), `count` |

## 8. Implementation Steps

**Task 1 — Prepare ORA02.** Build it as in lab 03-05 Task 1 (`fuse-libs` installed, ARCHIVELOG, `rman-lab.sh seed -p
ORCL2PDB1`). Create a Linux account for VBR: `sudo useradd -m -G dba svc-veeam` with a password typed at
`sudo passwd svc-veeam`, and grant it sudo for the deployment (`/etc/sudoers.d/svc-veeam`, `svc-veeam ALL=(ALL) ALL`,
validated with `visudo -cf`). Set `CONTROL_FILE_RECORD_KEEP_TIME` larger than the retention you will configure
(the Help Center warns retention cannot work otherwise):

```sql
ALTER SYSTEM SET control_file_record_keep_time = 30 SCOPE = BOTH;
```

**Task 2 — Protection group.** *Inventory → Physical Infrastructure → Create Protection Group* (web UI or console):
name `PG-ORACLE`, type **Individual computers**, computer `ora02.corp.example.com`, credentials **Stored SSH
credentials** for `svc-veeam` with *elevate to root* (sudo) and the password typed in the dialog. *Test Connection*.
Options: rescan daily, **install Veeam Plug-in** for Oracle RMAN (application plug-ins section), reboot not needed.
Finish and watch the discovery session: computer *Installed*, plug-in version shown. Run the inventory script:

```powershell
.\Measure-VbrPluginPolicy.ps1 -ProtectionGroup 'PG-ORACLE' -BackupNameLike '*ORACLE*'
```

**Task 3 — Application backup policy.** *Home → Backup Job → Application → Oracle RMAN* (console) or *Policies* (web
UI). Fill in from this design table — write the "why" column yourself first:

| Wizard step | Setting | Why |
|---|---|---|
| Name | `AP-ORACLE-PROD` | |
| Databases | `PG-ORACLE` → ORA02 → `ORCL2` | Policy at computer, DB system or DB level |
| Storage | `LAB-REPO-01`, retention **14 days** | Operational restores |
| Long-term retention (GFS) | Monthly full kept **6 months** | Audit |
| Advanced → Backup | Weekly active full on Saturday, incremental (level 1) daily | Restore time vs space |
| Log processing → Processing | OS authentication with `svc-veeam` (SYSDBA via `dba` group), **back up archived redo logs every 15 min**, 2 channels, delete archived logs older than 24 h after backup | RPO ≤ 15 min, FRA not filling |
| Schedule | Daily 22:00 | |

Run the policy once manually. In *Home → Jobs* note that this job — unlike the standalone one in lab 03-05 — **can**
be started and edited from VBR.

**Task 4 — Plug-in backup copy job.** *Home → Backup Copy → Application* (or PowerShell):

```powershell
$src = Get-VBRBackupRepository -Name 'LAB-REPO-01'
$dst = Get-VBRBackupRepository -Name 'REPO-NTFS'
$copy = Add-VBRPluginBackupCopyJob -Name 'BCJ-ORACLE' -SourceRepository $src -TargetRepository $dst -ApplicationDataRetention 30 `
    -Description 'Copy of Oracle plug-in backups (lab 03-06)'
Enable-VBRPluginJob -Job $copy
```

Check in the console which backups the copy job selected (it copies backups found in the source repository; the job
is created disabled — hence `Enable-VBRPluginJob`). If you want the copy only for this policy, select the policy as
source in the GUI instead.

**Task 5 — Measure log RPO.** On ORA02 as `oracle` generate activity for 45 minutes in steps:

```bash
for i in 1 2 3; do ./rman-lab.sh addrows -p ORCL2PDB1 -n 500; sleep 900; ./rman-lab.sh logrpo; done
```

Record every `ARCHIVELOG age_minutes` value. Note that the policy backs up **archived** logs: a transaction in the
current online redo log is only protected after a log switch. Discuss with the DBA whether `ARCHIVE_LAG_TARGET`
(for example 900 s) is needed to force switches on a quiet database, and set it if your measured age exceeds 15 min.
On VBR01, run `Measure-VbrPluginPolicy.ps1` and compare the newest point of the primary backup with the copy.

**Task 6 — Recovery token and DBA restore check.** In *Home → Backups → Disk (Plug-ins)* right-click the ORA02 backup →
**Create recovery token** (valid 24 h). On ORA02 the DBA runs
`/opt/veeam/VeeamPluginforOracleRMAN/OracleRMANConfigTool --set-auth-data-for-restore`, chooses **2. Recovery token**,
checks the backup server fingerprint and pastes the token; then `OracleRMANConfigTool --get-backup-for-restore`
lists the backup and its ID. Finally the DBA runs `RESTORE DATABASE VALIDATE;` in RMAN with a channel that sends
`srcBackup=<ID>` (syntax in lab 04-03). Record who could restore before and after the
token.

**Task 7 — Compare modes.** Fill the table: who schedules, who sets retention, where statistics appear, whether
VBR can start the job, how upgrades are done, which mode fits (a) a DBA-owned AIX server, (b) 30 Linux Oracle servers.

## 9. Verification

| # | Criterion | Target | Check |
|---|---|---|---|
| 1 | Plug-in deployed by `PG-ORACLE` | Installed | Discovery session; `Measure-VbrPluginPolicy.ps1` |
| 2 | `AP-ORACLE-PROD` first run succeeds | Success | Console session |
| 3 | Archived log backups run every 15 min | 3 consecutive log sessions | Policy history |
| 4 | Measured log RPO | every `logrpo` value ≤ 15 min (≤ 30 min if you explain why) | `rman-lab.sh logrpo` |
| 5 | `BCJ-ORACLE` enabled and copies to `REPO-NTFS` | Newest copy ≤ 1 h behind primary | `Measure-VbrPluginPolicy.ps1` |
| 6 | Recovery token allows a validate-restore by the DBA | `RESTORE DATABASE VALIDATE` OK | RMAN output |
| 7 | Mode comparison completed | — | Notebook |

## 10. Expected Output

Representative output.

```text
$ ./rman-lab.sh logrpo
KIND         NEWEST              AGE_MINUTES
------------ ------------------- -----------
ARCHIVELOG   2026-12-22 14:45:31           6
FULL         2026-12-22 13:02:10         109

PS C:\Lab> .\Measure-VbrPluginPolicy.ps1 -ProtectionGroup PG-ORACLE -BackupNameLike '*ORACLE*'
Backup                     Repository   NewestPoint          AgeMinutes
------                     ----------   -----------          ----------
AP-ORACLE-PROD             LAB-REPO-01  22/12/2026 14:45:31           6
BCJ-ORACLE                 REPO-NTFS    22/12/2026 14:31:02          21
```

## 11. Troubleshooting Scenarios

### Fault A — Discovery fails: SSH account cannot elevate

- **Break it:** remove `/etc/sudoers.d/svc-veeam` and rescan `PG-ORACLE`.
- **Symptoms:** rescan warning/failure; plug-in not installed or not upgraded.
- **Diagnose:** rescan session log; on ORA02 `sudo -l -U svc-veeam`.
- **Fix:** restore the sudoers entry (validate with `visudo -cf`), rescan. Also note: VBR does not support accounts whose shell prompt/PS1 changes command output.

### Fault B — Log backups fail with authentication errors

- **Break it:** `sudo gpasswd -d svc-veeam dba` on ORA02.
- **Symptoms:** archived log sessions fail; RMAN cannot connect with OS authentication (`ORA-01031: insufficient privileges`).
- **Fix:** add the user back to `dba` (OSDBA). Lesson: OS authentication depends on group membership; database authentication separates OS and DB rights.

### Fault C — Retention does not delete old points

- **Break it:** `ALTER SYSTEM SET control_file_record_keep_time = 3 SCOPE=BOTH;` while retention is 14 days.
- **Symptoms:** after a few days, RMAN no longer knows older pieces; retention and restore listings disagree.
- **Fix:** keep `CONTROL_FILE_RECORD_KEEP_TIME` above the recovery window (Task 1). Discuss why a recovery catalog helps.

## 12. Final Solution

- `PG-ORACLE` (individual computer ora02, stored SSH credentials with sudo, plug-in auto-install, daily rescan).
- `AP-ORACLE-PROD`: ORCL2 → `LAB-REPO-01`, 14 days + monthly GFS 6 months, weekly full / daily incremental, archived logs every 15 min, OS authentication, daily 22:00.
- `BCJ-ORACLE`: plug-in backup copy job to `REPO-NTFS`, 30 days.
- Evidence: `logrpo` values, inventory output, recovery token check — [Measure-VbrPluginPolicy.ps1](scripts/Measure-VbrPluginPolicy.ps1).

## 13. Lessons Learned

- Managed mode centralises deployment, schedule, retention and statistics; standalone mode leaves control with the DBA. Both store in Veeam repositories and both support backup copy.
- The log RPO is bounded by **log switch frequency + log backup interval**, not only by the interval in the policy.
- Oracle's own metadata (control file record keep time, recovery catalog) must agree with Veeam retention.
- Recovery tokens give time-limited access to one backup instead of sharing backup administrator rights.

## 14. Cleanup and Reset

1. Disable `BCJ-ORACLE` and `AP-ORACLE-PROD`; keep them if you continue with lab 04-03.
2. Otherwise delete the policy and copy job and their backups (*Delete from disk*), remove ORA02 from `PG-ORACLE` (VBR offers to uninstall the plug-in) and delete the protection group.
3. On ORA02 remove `/etc/sudoers.d/svc-veeam` and the `svc-veeam` user; reset `ARCHIVE_LAG_TARGET` if you changed it.
4. Shut down or delete ORA02 (OTN development licence only).
