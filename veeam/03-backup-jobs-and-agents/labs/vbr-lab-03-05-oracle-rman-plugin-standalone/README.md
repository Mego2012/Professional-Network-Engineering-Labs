# Lab 03-05 — Veeam Plug-in for Oracle RMAN in Standalone Mode: Install, Configure, Back Up and Validate an Oracle Database

**Scope:** Exam — VMCE+ (VBR v13). The plug-in exists since v10; menu names below are from v13.

| Item | Value |
|---|---|
| Lab ID | `vbr-lab-03-05-oracle-rman-plugin-standalone` |
| Track / Module | Veeam — [03 Backup Jobs and Agents](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) — first plug-in deployment, DBA-driven backups, read-only validation |
| Difficulty | Intermediate |
| Estimated time | 180 minutes (plus Oracle installation if you do not have a template) |
| Platforms | Hyper-V (nested), VMware Workstation, GNS3 (via tools/gns3_lab.py) |
| Requirements | VBR v13 with the free 30-day trial licence; Veeam Plug-in for Oracle RMAN (Linux package from the VBR v13 media on veeam.com); Oracle Linux 8 (free); Oracle Database 19c Enterprise Edition under the Oracle Technology Network development licence; Windows Server evaluation (180-day, free) — details in section 3 |
| Exam mapping | VMCE+ 1.13 Identify enterprise applications supported by Veeam plug-ins and protect them |
| Validation status | Static review — `rman-lab.sh` checked with `bash -n` and ShellCheck; nothing executed against Oracle or VBR |

## 1. Objective

- List the enterprise applications Veeam provides plug-ins for and explain **standalone** versus **managed** mode.
- Prepare an Oracle database for the plug-in: ARCHIVELOG mode, OSDBA user, FUSE libraries, ports 10006/443 and 6162.
- Create a least-privilege VBR account for the plug-in and give it **access permissions** on one repository.
- Install the plug-in RPMs and run `OracleRMANConfigTool --wizard`; read what it changed in RMAN (`SBT_TAPE`, channels).
- Run RMAN backups, find the auto-created job and the `.vab`/`.vasm`/`.vacm` files, and **validate** restorability.
- Restore one tablespace from the Veeam repository and verify data with a row count.

## 2. Scenario

The finance DBA team runs an Oracle database on a physical Linux server and wants to keep **their** RMAN scripts and
scheduler. The backup team wants the backups in a Veeam repository so that retention, immutability and copies are
managed centrally. You set up the plug-in in standalone mode — the DBA keeps control, Veeam provides the storage — and
prove that the DBA can restore without the backup team's help.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM / Disk | Qty |
|---|---|---|---|---|
| VBR01 | Backup server, repository `LAB-REPO-01` | Windows Server 2025 evaluation + VBR v13 (trial licence) | 4 / 8 GB | 1 |
| ORA01 | Oracle server with the plug-in | Oracle Linux 8 + Oracle Database 19c EE, CDB `ORCL`, PDB `ORCLPDB1` | 2 / 8 GB / 100 GB | 1 |
| DC01 | AD DS, DNS | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| LAB-SW | Server segment | Hyper-V private switch | — | 1 |

Software and licences:

- **Veeam Plug-in for Oracle RMAN**: on the VBR v13 media (or its own setup archive) from veeam.com; for Linux you need
  `openssl-fips-redistributable-*.x86_64.rpm` (archive root) and `VeeamPluginforOracleRMAN-*.x86_64.rpm` (`Linux/x64`).
  Check that the plug-in version matches the VBR build — VBR 13.1 supports plug-ins from version 13 only.
- **Oracle**: Oracle Linux is free. Oracle Database 19c EE may be downloaded from oracle.com under the OTN licence,
  which allows development and testing — read the licence and do not use the lab database for production data. The
  plug-in's supported editions are **Standard and Enterprise** (19c, 21c, 23ai, 26ai …); Oracle Database Free is not
  listed, so do not use it here.
- **VBR licence**: a server protected by a plug-in consumes one instance; use the free 30-day trial licence.

## 4. Topology

```mermaid
flowchart LR
    subgraph SEG["LAB-SW — 10.0.100.0/24"]
        DC01["DC01 10.0.100.10<br/>DNS"]
        VBR01["VBR01 10.0.100.40<br/>backup server<br/>LAB-REPO-01"]
        ORA01["ORA01 10.0.100.55<br/>Oracle 19c + RMAN<br/>Veeam Plug-in"]
    end
    ORA01 -- "control: TCP 10006, 443" --> VBR01
    ORA01 == "data: TCP 6162 to the repository data mover<br/>(bypasses the backup server service)" ==> VBR01
    ORA01 -- "eth0 - LAB-SW:port15" --- SEG
```

In this lab the backup server and the repository are the same machine; in production the data flow goes straight to
the repository or gateway server.

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| VBR01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |
| ORA01 | eth0 | 10.0.100.55/24 | 10.0.100.1 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — single untagged server segment.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/rman-lab.sh](scripts/rman-lab.sh) | ORA01 (as `oracle`) | Checks, ARCHIVELOG switch, test data (`LABAPP.ORDERS`), RMAN backup/list/validate wrappers; OS authentication only |

## 8. Implementation Steps

**Task 1 — Oracle server.** Install Oracle Linux 8 (minimal), hostname `ora01.corp.example.com`, IP 10.0.100.55, DNS
record on DC01. Install the Oracle preinstall package and the FUSE library the plug-in needs:

```bash
sudo dnf install -y oracle-database-preinstall-19c fuse-libs
```

Install Oracle Database 19c EE (software only), then create CDB `ORCL` with PDB `ORCLPDB1` with DBCA (fast recovery
area 20 GB). The database passwords are typed in DBCA — never into a file. Then, as `oracle`:

```bash
. oraenv <<< ORCL
./rman-lab.sh check          # LOG_MODE = NOARCHIVELOG at this point
./rman-lab.sh archivelog     # restarts the instance in ARCHIVELOG mode
./rman-lab.sh seed           # tablespace LABTS + LABAPP.ORDERS (10,000 rows)
```

**Task 2 — Account and repository permissions on VBR01.** Create local user `VBR01\svc-ora-plugin` (password via
`Read-Host -AsSecureString` or the GUI). In *Menu → Users and Roles* give it **Backup Operator** and **Restore
Operator** (not Backup Administrator). In *Backup Infrastructure → Backup Repositories → LAB-REPO-01 → Set Access
Permissions → Standalone applications* allow **only** `svc-ora-plugin`. Optionally enable encryption for standalone
application backups here (password typed in the dialog). Firewall: VBR01 must accept TCP 10006 and 6162 from 10.0.100.55.

**Task 3 — Install the plug-in.** Copy the two RPMs to ORA01 (for example with `scp` from ADM01) and install:

```bash
sudo rpm -i openssl-fips-redistributable-*.x86_64.rpm
sudo rpm -i VeeamPluginforOracleRMAN-*.x86_64.rpm
rpm -qa | grep -i veeam
ls /opt/veeam/VeeamPluginforOracleRMAN/
```

Check the prerequisites from the Help Center: `/opt/veeam` writable, `/tmp` and `/var` not mounted `noexec`.

**Task 4 — Configure.** As `oracle` (member of `dba`, SYSDBA via OS authentication):

```bash
/opt/veeam/VeeamPluginforOracleRMAN/OracleRMANConfigTool --wizard
```

Answers: backup server `vbr01.corp.example.com`, port `10006`, user `VBR01\svc-ora-plugin` (password typed at the
prompt), confirm the server **fingerprint** (compare with the VBR01 certificate thumbprint), repository `LAB-REPO-01`,
**2** channels (EE allows more than one; Standard Edition only one), Veeam compression **yes** (then do not also use
RMAN compression), authentication **operating system**. Afterwards:

```bash
./rman-lab.sh check     # DEFAULT DEVICE TYPE TO 'SBT_TAPE'; CHANNEL ... PARMS 'SBT_LIBRARY=/opt/veeam/.../libOracleRMANPlugin.so'
ls -l /opt/veeam/VeeamPluginforOracleRMAN/veeam_config.xml /opt/veeam/VeeamPluginforOracleRMAN/RMANParameters.xml
```

Write down: which RMAN settings the wizard changed, and where the original settings were saved (`RMANParameters.xml`).
Restrict the config file to the DBA group (`chgrp dba` and `chmod 660` on `veeam_config.xml`) as the Help Center
recommends.

**Task 5 — Back up with RMAN.** As `oracle`: `./rman-lab.sh backup` (`BACKUP DATABASE PLUS ARCHIVELOG`), then
`./rman-lab.sh addrows -n 500` and `./rman-lab.sh archlog`. In the VBR console: *Home → Jobs → Backup* shows a job
named after the Oracle server and repository — open its statistics and session report. Note that you **cannot** start
or edit this job from VBR; you can only disable it. On VBR01 look at the job folder in the repository: `.vab` (data),
`.vasm` (per-file metadata), `.vacm` (job metadata).

**Task 6 — Validate and restore.**

1. `./rman-lab.sh validate` — `RESTORE DATABASE VALIDATE` reads the backup pieces back through the plug-in without writing.
2. Simulate the loss of tablespace `LABTS` in the PDB and restore it (as `oracle`, `rman target /`):

```sql
ALTER PLUGGABLE DATABASE ORCLPDB1 CLOSE IMMEDIATE;   -- in SQL*Plus as sysdba: keeps the CDB open
```

```text
RMAN> RUN { RESTORE TABLESPACE ORCLPDB1:LABTS; RECOVER TABLESPACE ORCLPDB1:LABTS; }
RMAN> ALTER PLUGGABLE DATABASE ORCLPDB1 OPEN;
RMAN> EXIT;
```

   Then `./rman-lab.sh count` must report the same row count as after Task 5 (10,500).

## 9. Verification

| # | Criterion | Check |
|---|---|---|
| 1 | Database in ARCHIVELOG mode | `rman-lab.sh check` → `LOG_MODE = ARCHIVELOG` |
| 2 | Plug-in installed and configured, default device `SBT_TAPE` | `rpm -qa \| grep -i veeam`; `SHOW DEFAULT DEVICE TYPE` |
| 3 | Repository accessible only to `svc-ora-plugin` for standalone apps | *Access Permissions* dialog |
| 4 | RMAN job visible in VBR with session statistics | *Home → Jobs → Backup* |
| 5 | `LIST BACKUP SUMMARY` shows pieces on device `SBT_TAPE` | `rman-lab.sh list` |
| 6 | `RESTORE DATABASE VALIDATE` completes without errors | RMAN output: "Finished restore" without RMAN-/ORA- errors |
| 7 | Tablespace restore: row count 10,500 | `rman-lab.sh count` |

## 10. Expected Output

Representative output.

```text
$ ./rman-lab.sh list
List of Backups
===============
Key     TY LV S Device Type Completion Time #Pieces #Copies Compressed Tag
------- -- -- - ----------- --------------- ------- ------- ---------- ---
12      B  A  A SBT_TAPE    22-DEC-26       1       1       NO         TAG20261222T101503
13      B  F  A SBT_TAPE    22-DEC-26       1       1       NO         TAG20261222T101511
...
RMAN configuration parameters for database with db_unique_name ORCL are:
CONFIGURE DEFAULT DEVICE TYPE TO 'SBT_TAPE';
CONFIGURE DEVICE TYPE 'SBT_TAPE' PARALLELISM 2 BACKUP TYPE TO BACKUPSET;
CONFIGURE CHANNEL DEVICE TYPE 'SBT_TAPE' PARMS 'SBT_LIBRARY=/opt/veeam/VeeamPluginforOracleRMAN/libOracleRMANPlugin.so' ...;
```

The exact `FORMAT` string and the job name generated in VBR depend on the plug-in version.

## 11. Troubleshooting Scenarios

### Fault A — Repository not listed in the wizard

- **Break it:** in *Access Permissions* of `LAB-REPO-01` remove `svc-ora-plugin` (deny everyone), then run the wizard again.
- **Symptoms:** the wizard shows no repositories (or not `LAB-REPO-01`).
- **Root cause:** the plug-in account only sees repositories it has standalone-application access to.
- **Fix:** grant access again; rerun the wizard. Lesson: repository access permissions are the security boundary between DBA accounts and backup data.

### Fault B — RMAN cannot load the media management library

- **Break it:** as root `mv /opt/veeam/VeeamPluginforOracleRMAN/libOracleRMANPlugin.so /root/` and run `./rman-lab.sh backup`.
- **Symptoms:** `ORA-27211: Failed to load Media Management Library` and the channel allocation fails.
- **Diagnose:** `SHOW CHANNEL` shows the library path; `ls` the path.
- **Fix:** move the file back (or reinstall the RPM). The same error appears when the plug-in is removed or the path in RMAN differs from the installed location.

### Fault C — Backup fails after a licence or port problem

- **Break it:** on VBR01 block inbound TCP 6162 from 10.0.100.55.
- **Symptoms:** RMAN channel errors after connecting; the VBR job session fails with a data mover connection error while control traffic (10006) still works.
- **Fix:** allow 6162 again. Lesson: control and data paths are separate; test both (`nc -zv vbr01 10006`, `nc -zv vbr01 6162`).

## 12. Final Solution

- ORA01: Oracle 19c EE, ARCHIVELOG, `LABAPP.ORDERS`; plug-in RPMs installed; `veeam_config.xml` (group `dba`, mode 660); RMAN default device `SBT_TAPE`, parallelism 2.
- VBR01: user `svc-ora-plugin` with Backup Operator + Restore Operator; `LAB-REPO-01` standalone-application access limited to it; auto-created Oracle RMAN job with sessions.
- Commands — [rman-lab.sh](scripts/rman-lab.sh).

## 13. Lessons Learned

- Plug-ins keep the application's native tool in charge; Veeam supplies storage, retention, immutability and copies.
- In standalone mode the job in VBR is created by the plug-in and cannot be edited or started from the console.
- The plug-in needs two network paths: control to the backup server (10006/443) and data to the repository (6162).
- A backup is proven by a restore — `RESTORE ... VALIDATE` is cheap; a tablespace restore is the real test.

## 14. Cleanup and Reset

1. Keep ORA01 and the plug-in if you continue with labs 03-06 and 04-03.
2. Otherwise on ORA01 restore the original RMAN settings (re-apply the values from `RMANParameters.xml`, at least `CONFIGURE DEFAULT DEVICE TYPE TO DISK;`), then `sudo rpm -e VeeamPluginforOracleRMAN`.
3. In VBR delete the Oracle RMAN backups (*Backups → Disk (Plug-ins)* → *Delete from disk*), the job and `svc-ora-plugin`; reset the repository access permissions.
4. Shut down or delete ORA01 (the OTN licence allows development use only — do not keep it as a production server).
