# Lab 04-03 — Oracle Recovery Drill: Point-in-Time Recovery of a PDB, Restore to a New Server from Veeam Plug-in Backups and Metadata Recovery on a Hardened Repository

**Scope:** Exam — VMCE+ (VBR v13). RMAN commands are Oracle 19c syntax; plug-in options are from the v13 Help Center.

| Item | Value |
|---|---|
| Lab ID | `vbr-lab-04-03-oracle-recovery-drill` |
| Track / Module | Veeam — [04 Restore and Recovery Verification](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — timed application recovery drill with fault injection and support evidence |
| Difficulty | Expert |
| Estimated time | 240 minutes |
| Platforms | Hyper-V (nested), VMware Workstation, GNS3 (via tools/gns3_lab.py) |
| Requirements | VBR v13 with the free 30-day trial licence; ORA01 and its plug-in backups from lab 03-05; ORA03 with Oracle 19c EE software only (OTN development licence) and the plug-in RPMs from the VBR v13 media; optional hardened repository (lab 02-01 or 01-03) |
| Exam mapping | VMCE+ 1.13 Enterprise application plug-ins; 1.12 Recover applications from backups; 1.16 Troubleshooting and working with support |
| Validation status | Static review — `oracle-drill.sh` checked with `bash -n` and ShellCheck and its text output tested; no database or VBR server was used |

## 1. Objective

- Recover from a **logical error** with RMAN point-in-time recovery of a single PDB from Veeam plug-in backups, losing only the transactions after the error.
- Recover from **server loss** by restoring an Oracle database onto a different server with `SET DBID`, `SEND "srcBackup=..."` and a control file autobackup stored by the plug-in.
- Recover **backup visibility** when plug-in job metadata (`.vacm`) is missing on a hardened repository, by rescanning the repository (metadata regenerated from `.vasm`).
- Measure detection time, RPO and RTO for each incident and compare with targets.
- Diagnose three injected faults and assemble the evidence Veeam support would ask for.

## 2. Scenario

Targets agreed with the finance team for `ORCL`: **RPO ≤ 15 min** (archived logs backed up at least every 15 min —
run `rman-lab.sh archlog` from cron every 10 minutes on ORA01 for this lab), **RTO ≤ 60 min** for a logical error,
**≤ 2 h** for loss of the server. During the drill a script deletes most of the orders table, later the Oracle server's
disks are lost, and finally an attacker deletes metadata files on the backup repository.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM / Disk | Qty |
|---|---|---|---|---|
| VBR01 | Backup server, `LAB-REPO-01` (and optional hardened repository) | Windows Server 2025 evaluation + VBR v13 (trial) | 4 / 8 GB | 1 |
| ORA01 | Production Oracle (lab 03-05) | Oracle Linux 8 + Oracle 19c EE, plug-in configured | 2 / 8 GB / 100 GB | 1 |
| ORA03 | Recovery target | Oracle Linux 8 + Oracle 19c EE **software only** (same version and patch level), plug-in RPMs | 2 / 8 GB / 100 GB | 1 |
| DC01 | AD DS, DNS | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| LAB-SW | Server segment | Hyper-V private switch | — | 1 |

Help Center constraint for restore to another server: the target must run the **same OS and distribution** as the
source (Oracle Linux → Oracle Linux) and Veeam Plug-in must be installed and configured on it.

## 4. Topology

```mermaid
flowchart LR
    subgraph SEG["LAB-SW — 10.0.100.0/24"]
        DC01["DC01 10.0.100.10"]
        VBR01["VBR01 10.0.100.40<br/>LAB-REPO-01"]
        ORA01["ORA01 10.0.100.55<br/>production (lost in Part C)"]
        ORA03["ORA03 10.0.100.57<br/>recovery target"]
    end
    ORA01 == "RMAN backups + logs (SBT_TAPE)" ==> VBR01
    VBR01 == "restore: SEND srcBackup=&lt;ORA01 backup ID&gt;" ==> ORA03
    ORA03 -- "eth0 - LAB-SW:port18" --- SEG
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| VBR01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |
| ORA01 | eth0 | 10.0.100.55/24 | 10.0.100.1 | 10.0.100.10 |
| ORA03 | eth0 | 10.0.100.57/24 | 10.0.100.1 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — single untagged server segment.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/oracle-drill.sh](scripts/oracle-drill.sh) | ORA01 / ORA03 (as `oracle`) | Drill timeline (`mark`, `report`) and generated RMAN scripts for PDB PITR (`pitr`) and restore to another server (`other`); prints commands, never runs them |
| [../../../03-backup-jobs-and-agents/labs/vbr-lab-03-05-oracle-rman-plugin-standalone/scripts/rman-lab.sh](../../../03-backup-jobs-and-agents/labs/vbr-lab-03-05-oracle-rman-plugin-standalone/scripts/rman-lab.sh) | ORA01 / ORA03 | Test data, `addrows` (prints SCN), `count`, `archlog`, `logrpo`, `list` |

## 8. Implementation Steps

### Part A — Baseline (not timed)

1. On ORA01: `./rman-lab.sh backup`, then schedule log backups for the drill: `crontab -e` as `oracle` →
   `*/10 * * * * . /home/oracle/.bash_profile && /home/oracle/rman-lab.sh archlog >> /home/oracle/archlog.log 2>&1`.
   Set `ALTER SYSTEM SET archive_lag_target = 600 SCOPE=BOTH;` so quiet periods still produce archived logs.
2. Record the DBID (`rman target /` prints it; also `SELECT dbid FROM v$database;`) and copy `oracle-drill.sh` to
   ORA01 and ORA03. Store the DBID **outside** ORA01 (your drill notebook) — you will need it when ORA01 is gone.
3. `RMAN> CONFIGURE CONTROLFILE AUTOBACKUP ON;` (check with `SHOW CONTROLFILE AUTOBACKUP`). Run `./rman-lab.sh backup`
   again so a control file autobackup exists on `SBT_TAPE`; `LIST BACKUP OF CONTROLFILE;` shows its piece name.

### Part B — Incident 1: logical error (timed, target RTO 60 min, RPO = last good transaction)

4. `./rman-lab.sh addrows -n 1000` → note the printed **SCN** and time (last good state). Wait 1 minute.
5. **T0:** `./oracle-drill.sh mark T0` and run the "faulty batch job":

```sql
-- sqlplus / as sysdba
ALTER SESSION SET CONTAINER = ORCLPDB1;
DELETE FROM labapp.orders WHERE order_id > 2000;
COMMIT;
```

6. **Detect** (the application owner calls): `./oracle-drill.sh mark DETECTED`, `./rman-lab.sh count` (rows ≈ 2000).
   Find the SCN just before the delete — use the SCN from step 4, or LogMiner/flashback query if you want to be more
   precise (discuss). Wait until the next log backup ran (`./rman-lab.sh logrpo`) or run `./rman-lab.sh archlog`.
7. **Restore:** `./oracle-drill.sh mark RESTORE_START`, then generate and review the RMAN script:

```bash
./oracle-drill.sh pitr -s <SCN_from_step_4> -p ORCLPDB1 > pitr.rman
cat pitr.rman            # read it before running
rman target / cmdfile=pitr.rman log=pitr.log
```

8. `./oracle-drill.sh mark OPEN`; `./rman-lab.sh count` must show the row count from step 4 (11,000+ rows in total);
   `./oracle-drill.sh mark VERIFIED`; `./oracle-drill.sh report -r 60`. Take a new full backup (a PDB opened with
   RESETLOGS starts a new incarnation of that PDB).

### Part C — Incident 2: loss of ORA01 (timed, target RTO 120 min)

9. Run `./rman-lab.sh archlog`, note the time (last protected point), then **T0**: `./oracle-drill.sh mark T0` on ORA03
   and power off ORA01, disconnect its network adapter (it never comes back).
10. **Prepare ORA03:** install the plug-in RPMs (lab 03-05 Task 3), run `OracleRMANConfigTool --wizard` with the
    same backup server and repository, then give it access to ORA01's backups:

```bash
cd /opt/veeam/VeeamPluginforOracleRMAN
./OracleRMANConfigTool --set-auth-data-for-restore   # 1 = credentials of the account that created the backups (svc-ora-plugin)
./OracleRMANConfigTool --get-backup-for-restore      # note the backup ID (GUID) of ORA01's backup
```

11. Create a minimal `initORCL.ora` (`db_name=ORCL`, same `db_block_size`, `control_files`, `db_recovery_file_dest`
    and `_size`, `enable_pluggable_database=true`, `compatible` as the source) and the directories it references;
    `export ORACLE_SID=ORCL`; `sqlplus / as sysdba` → `STARTUP NOMOUNT PFILE=...`. `./oracle-drill.sh mark RESTORE_START`.
12. Generate, review and run the restore script with the DBID, backup ID and the control file autobackup piece name
    (`c-<DBID>-<date>-<seq>_RMAN_AUTOBACKUP.vab` style, from your Part A listing):

```bash
./oracle-drill.sh other -d <DBID> -b <BACKUP_GUID> -c <AUTOBACKUP_PIECE> > other.rman
cat other.rman
rman target / cmdfile=other.rman log=other.log
```

    `RMAN-06054` at the end of `RECOVER DATABASE` (media recovery requesting an unknown log) is expected when no
    `SET UNTIL` is given — the database is recovered to the last backed-up archived log; then `OPEN RESETLOGS` runs.
    If datafile paths differ on ORA03 add `SET NEWNAME FOR DATABASE TO '/u02/oradata/%b';` and `SWITCH DATAFILE ALL;`.
13. `ALTER PLUGGABLE DATABASE ALL OPEN;` → `./oracle-drill.sh mark OPEN`; `./rman-lab.sh count` → compare with the
    last state before T0 (that difference is your **measured RPO**). `./oracle-drill.sh mark VERIFIED`;
    `./oracle-drill.sh report -r 120`. Re-point the application (DNS alias) to ORA03 and take a full backup from ORA03.

### Part D — Incident 3: missing metadata on the repository (optional, needs a hardened repository)

14. Configure a second plug-in target or copy job so that ORA03 backups land on `HARDENED-01` (or `VIA-HR-01`), run one backup.
15. Simulate the attacker: on the repository host, with the temporary access your lab allows (Security Officer-approved
    root on the VIA, or console on LNXREPO01), **rename** the job's `.vacm` file — note that immutable `.vab`/`.vasm`
    files cannot be changed or deleted. In the console the backup disappears or shows errors.
16. *Backup Infrastructure → Backup Repositories → HARDENED-01 → Rescan*. VBR detects the missing `.vacm`, regenerates
    it from `.vasm` and imports the backup (it appears as an **imported** backup). Run `RESTORE DATABASE VALIDATE`
    from ORA03 against it. Record the time to visibility.

### Part E — Evidence for support

17. Collect: `pitr.log`, `other.log`, the RMAN `LIST BACKUP SUMMARY` output, the drill log; plug-in logs from
    `/var/log/veeam/` on ORA01/ORA03 (check the exact plug-in log folder in the Help Center for your version); VBR
    logs with *Menu → Help → Support Information* (Export Logs wizard) for the time window of the drill. Write a
    one-paragraph incident summary per part with T0, detection, RPO and RTO.

## 9. Verification

| # | Criterion | Target | Check |
|---|---|---|---|
| 1 | PDB PITR restores the deleted rows, no rows after the SCN | count = value at step 4 | `rman-lab.sh count` |
| 2 | Incident 1 RTO | ≤ 60 min | `oracle-drill.sh report -r 60` → MET |
| 3 | ORCL open on ORA03 from ORA01's backups | OPEN READ WRITE | `SELECT open_mode FROM v$database;` |
| 4 | Incident 2 RPO (rows lost) and RTO | RPO ≤ 15 min of transactions; RTO ≤ 120 min | count difference; `report -r 120` |
| 5 | New full backup from ORA03 succeeds | Success | VBR job session; `LIST BACKUP SUMMARY` |
| 6 | (Optional) backup visible again after rescan and validate succeeds | — | Console *Imported*; RMAN validate |
| 7 | Evidence pack and incident summaries complete | — | Drill folder |

## 10. Expected Output

Representative output.

```text
$ ./oracle-drill.sh report -r 60
2026-12-22T10:15:02Z T0
2026-12-22T10:21:40Z DETECTED
2026-12-22T10:27:15Z RESTORE_START
2026-12-22T10:41:58Z OPEN
2026-12-22T10:44:10Z VERIFIED
DETECTED       +6 min
RESTORE_START  +12 min
OPEN           +26 min
VERIFIED       +29 min
RTO target 60 min: MET

$ ./rman-lab.sh count
ROW_COUNT     MAX_ID
---------- ----------
     11500      11500
```

## 11. Troubleshooting Scenarios

### Fault A — Restore on ORA03 returns "backup not found" / restores nothing

- **Break it:** in Part C skip `--set-auth-data-for-restore`, or remove the `SEND "srcBackup=..."` from the channel.
- **Symptoms:** `RMAN-06026`/`RMAN-06023` (no backup or copy found) or the plug-in looks only for ORA03's own backups.
- **Root cause:** without `SEND srcBackup`, the plug-in uses backups of the server it runs on (Help Center); without auth data it cannot open another account's backup.
- **Fix:** set auth data (credentials or recovery token), get the backup ID, keep `SEND` inside the `RUN` block.

### Fault B — Media management library errors on the target

- **Break it:** run the restore on ORA03 before `OracleRMANConfigTool --wizard`, or with a plug-in version older than VBR.
- **Symptoms:** `ORA-27211` / `ORA-19511` errors on channel allocation.
- **Fix:** configure the plug-in on the target; keep plug-in and VBR versions aligned (VBR 13.1 supports plug-ins v13+).

### Fault C — PITR fails: archived logs not in the backup

- **Break it:** stop the cron log backup (`crontab -r`) and run step 5 right after a log switch; then try PITR to an SCN newer than the last backed-up log.
- **Symptoms:** `RMAN-06025: no backup of archived log for thread 1 with sequence ...`.
- **Fix:** if ORA01 still has the archived log on disk, back it up (`rman-lab.sh archlog`) and retry; otherwise pick an earlier SCN — that is real data loss and must appear in the incident report. Lesson: log backup frequency **is** the RPO.

## 12. Final Solution

- Incident 1: PDB `ORCLPDB1` recovered to the SCN before the delete with `SET UNTIL SCN` / `RESTORE` / `RECOVER PLUGGABLE DATABASE` / `OPEN RESETLOGS`; new full backup.
- Incident 2: `ORCL` restored on ORA03 from ORA01's backups with `--set-auth-data-for-restore`, `--get-backup-for-restore`, `SET DBID`, `SEND "srcBackup=<GUID>"`, control file autobackup, `OPEN RESETLOGS`; protection continued from ORA03.
- Incident 3 (optional): `.vacm` regenerated by repository rescan; backup imported and validated.
- Evidence: drill log ([oracle-drill.sh](scripts/oracle-drill.sh)), RMAN logs, plug-in and VBR logs, incident summaries.

## 13. Lessons Learned

- With database plug-ins the **restore is done by the application's own tool**; you must know RMAN — Veeam provides the media.
- Keep the DBID, backup IDs and plug-in auth procedure in the runbook **outside** the server you may lose.
- RPO for a database = log backup interval + log switch interval; measure it, do not assume it.
- Immutable data files survive an attacker who deletes metadata; a rescan rebuilds what is needed to restore.

## 14. Cleanup and Reset

1. Remove the cron entry on ORA01 (`crontab -r` as `oracle`) and reset `archive_lag_target` to 0.
2. Decide which server keeps `ORCL`: never run ORA01 and ORA03 with the same DBID on the network at the same time if both still back up to the same repository — remove the plug-in configuration from the one you retire.
3. Delete drill files (`pitr.rman`, `other.rman`, logs) once the report is written; they contain the DBID and backup IDs.
4. If you renamed a `.vacm` file in Part D, rename it back or leave the regenerated one; end any temporary root/SSH session on the VIA through the Security Officer.
5. Shut down or delete ORA03 (OTN development licence only).
