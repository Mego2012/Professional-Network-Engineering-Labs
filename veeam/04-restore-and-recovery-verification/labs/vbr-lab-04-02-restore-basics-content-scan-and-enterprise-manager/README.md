# Lab 04-02 — Restore Basics: Pick the Restore Type, Verify Backups with a Content Scan SureBackup Job and Delegate File Restores through Enterprise Manager

**Scope:** Exam — VMCE+ (VBR v13). Content scan SureBackup mode exists since v12; Enterprise Manager on Windows also exists in v12.

| Item | Value |
|---|---|
| Lab ID | `vbr-lab-04-02-restore-basics-content-scan-and-enterprise-manager` |
| Track / Module | Veeam — [04 Restore and Recovery Verification](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) — restore decision, first verification job, first Enterprise Manager installation |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | Hyper-V (nested), VMware Workstation, GNS3 (via tools/gns3_lab.py) |
| Requirements | VBR v13 with the free 30-day trial licence (Self-Service File Restore Portal needs Enterprise Plus features); Enterprise Manager from the VBR v13 ISO; `BJ-HV-AAP` from lab 03-01; Windows Server / Windows 11 evaluation (free) — details in section 3 |
| Exam mapping | VMCE+ 1.12 Recover data from backups; 1.9 Ensure recoverability with SureBackup; 1.15 Implement Enterprise Manager |
| Validation status | Static review — script checked with the PowerShell parser only; not executed |

## 1. Objective

- Choose the right restore type for an incident from RTO, scope and risk, and justify it in one sentence.
- Restore guest files from a VM backup in the console and prove the result with a hash.
- Create a **SureBackup job in backup verification and content scan only mode** (CRC integrity + malware scan, no virtual lab) and read its results.
- Install **Veeam Backup Enterprise Manager** on Windows, add a backup server, collect data, and understand its ports.
- Configure Enterprise Manager **roles** (Portal Administrator, Restore Operator) with a **restore scope**, and restore a file from the web UI.
- Delegate file restores to server owners with the **Self-Service File Restore Portal** (`https://em01/selfrestore`).

## 2. Scenario

The service desk keeps calling the backup team for single-file restores. Management wants (1) a restore playbook so
that the on-call engineer picks the right method, (2) daily proof that backups are readable and clean without
building a full virtual lab, and (3) delegated file restores for the file server owners — without giving them access
to the backup console.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM / Disk | Qty |
|---|---|---|---|---|
| VBR01 | Backup server, mount server (workgroup) | Windows Server 2025 evaluation + VBR v13 (trial) | 4 / 8 GB | 1 |
| EM01 | Veeam Backup Enterprise Manager (bundled PostgreSQL) | Windows Server 2025 evaluation, domain member | 2 / 8 GB / 80 GB | 1 |
| HV01 | Hyper-V host with nested APP01, FS01 | Windows Server 2025 Datacenter | 4 / 12 GB | 1 |
| DC01 | AD DS, DNS | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| ADM01 | User workstation and browser | Windows 11 Enterprise evaluation, domain member | 2 / 4 GB | 1 |
| LAB-SW | Server segment | Hyper-V private switch | — | 1 |

Licence notes from the v13 Help Center: the Self-Service File Restore Portal is supported only with Enterprise Plus
features, and custom restore scopes need Enterprise Plus; PowerShell SureBackup session cmdlets need Enterprise or
higher. Install the free 30-day trial licence on VBR01 (and in Enterprise Manager, which then distributes it).

## 4. Topology

```mermaid
flowchart LR
    subgraph SEG["LAB-SW — 10.0.100.0/24"]
        DC01["DC01 10.0.100.10"]
        ADM01["ADM01 10.0.100.30<br/>browser"]
        VBR01["VBR01 10.0.100.40<br/>SB-SCAN-LAB"]
        HV01["HV01 10.0.100.41<br/>APP01, FS01"]
        EM01["EM01 10.0.100.44<br/>Enterprise Manager"]
    end
    ADM01 -- "HTTPS 9443<br/>/ and /selfrestore" --> EM01
    EM01 -- "TCP 9392 (data collection, restores)" --> VBR01
    VBR01 -- "mount, file restore" --> HV01
    EM01 -- "Ethernet - LAB-SW:port17" --- SEG
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| ADM01 | Ethernet | 10.0.100.30/24 | 10.0.100.1 | 10.0.100.10 |
| VBR01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |
| HV01 | Ethernet | 10.0.100.41/24 | 10.0.100.1 | 10.0.100.10 |
| EM01 | Ethernet | 10.0.100.44/24 | 10.0.100.1 | 10.0.100.10 |
| FS01 (nested) | Ethernet | 10.0.100.52/24 | 10.0.100.1 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — single untagged server segment.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/New-VbrContentScanJob.ps1](scripts/New-VbrContentScanJob.ps1) | VBR01 | Creates the content scan SureBackup job (`-Action Create`) and reports sessions and task results (`-Action Report`) |

## 8. Implementation Steps

### Part A — Restore decision (paper exercise, 20 min)

For each incident write the restore type, the expected RTO and one risk. Discuss with a partner, then check against the
module README section 1.

| # | Incident | Your choice |
|---|---|---|
| 1 | A user deleted `D:\Data\budget.xlsx` on FS01 yesterday | |
| 2 | APP01 does not boot after a Windows update; users need it in 10 minutes | |
| 3 | A whole department's OU was deleted in AD | |
| 4 | FS01's data disk is corrupt, the OS disk is fine | |
| 5 | APP01 was encrypted by ransomware; backups from the last 3 days may be infected | |
| 6 | A physical server (agent backup) has a dead system disk | |

Expected direction: 1 guest file restore (or self-service), 2 Instant Recovery then migrate, 3 Veeam Explorer for AD,
4 virtual disk restore, 5 secure restore / scan backups to find the last clean point, 6 bare-metal recovery (lab 03-04).

### Part B — Guest file restore from the console

1. On FS01 create `D:\Data\budget.xlsx` (any content), record `Get-FileHash`, run `BJ-HV-AAP`, then delete the file.
2. *Home → Backups → Disk → BJ-HV-AAP → FS01 → Restore guest files → Microsoft Windows* → latest point → browse to
   `D:\Data` → **Restore → Keep** (restores as `RESTORED-budget.xlsx`) or **Overwrite**. Compare the hash.
3. Note in the session log which mount server was used and how long the mount took.

### Part C — Content scan SureBackup job (no virtual lab)

1. Make sure a malware scan engine is available on the mount server (Microsoft Defender on VBR01).
2. Create the job:

```powershell
.\New-VbrContentScanJob.ps1 -Action Create -Name 'SB-SCAN-LAB' -BackupJob 'BJ-HV-AAP' -FileBackupJob 'FB-PROJECTS'
```

   (Omit `-FileBackupJob` if you skipped lab 03-02.) In the console open the job: mode **Backup verification and
   content scan only**; verification options: backup file integrity (CRC) and malware scan. Add a schedule: daily
   06:00, after the nightly jobs.
3. Start the job, then `.\New-VbrContentScanJob.ps1 -Action Report -Name 'SB-SCAN-LAB'`. Record the duration and the
   result per machine.
4. Explain in two sentences what this mode **does not** prove compared with a full SureBackup job with a virtual lab
   (lab 04-01): it does not boot the VM, so OS and application startup are untested.

### Part D — Install Enterprise Manager on EM01

1. Join EM01 to `corp.example.com`. Mount the VBR v13 ISO and choose **Veeam Backup Enterprise Manager**. Accept the
   default installation (bundled PostgreSQL, service account *Local System*) or customise: website **HTTPS port 9443**
   (default), self-signed certificate for the lab. Licence: provide the trial licence file.
2. On VBR01 allow inbound TCP 9392 from 10.0.100.44 only (the Veeam firewall rules may already allow it).
3. Open `https://em01.corp.example.com:9443` from ADM01 as `CORP\Administrator` (members of local Administrators on
   EM01 are **Portal Administrators** by default). *Configuration → Backup Servers → Add*: `vbr01.corp.example.com`,
   port 9392, account `VBR01\Administrator` (password typed in the form). Enterprise Manager on Windows uses NTLM for a
   workgroup backup server. Run the data collection and wait until jobs appear on the *Jobs* tab.
4. Note the version rule: Enterprise Manager must be the **same or newer** version than every backup server it manages.

### Part E — Roles, restore scope and a delegated restore

1. On DC01 create group `CORP\GG-FileRestore` and user `CORP\fsowner1` (password typed at the prompt), member of the group.
2. *Configuration → Roles → Add*: `CORP\GG-FileRestore`, role **Restore Operator**, restore scope **FS01 only**
   (Enterprise Plus feature — trial), allowed operations: **guest file restore**, restore to original location: **no**
   (download only) — discuss why.
3. Log on to the web UI as `CORP\fsowner1`: *Files* tab → search `budget.xlsx` (requires guest indexing of FS01 from
   lab 03-01; otherwise browse the restore point on the *Machines* tab) → **Download**. Compare the hash.
4. Self-service: add `CORP\fsowner1` to the local Administrators group of FS01, run `BJ-HV-AAP` again (only restore
   points created **after** the user became local admin are visible), open `https://em01.corp.example.com:9443/selfrestore`
   as `fsowner1`, and restore `budget.xlsx` to the original location.
5. *Reports / History*: find both restores and the user who did them (audit).

## 9. Verification

| # | Criterion | Check |
|---|---|---|
| 1 | Restore decision table complete with justification | Peer review against the module README |
| 2 | Console file restore: hash equals the original | `Get-FileHash` |
| 3 | `SB-SCAN-LAB` succeeds: integrity OK, no malware for each machine | `New-VbrContentScanJob.ps1 -Action Report` |
| 4 | Enterprise Manager reachable on 9443 and VBR01 data collected | Web UI *Jobs* tab lists `BJ-HV-AAP` |
| 5 | Restore Operator sees only FS01 | Logged on as `fsowner1`: *Machines* tab |
| 6 | Self-service restore succeeded and is audited | Hash check; EM history shows user and file |

## 10. Expected Output

Representative output.

```text
PS C:\Lab> .\New-VbrContentScanJob.ps1 -Action Report -Name SB-SCAN-LAB

Name        Result  State   CreationTime         EndTime              Minutes
----        ------  -----   ------------         -------              -------
SB-SCAN-LAB Success Stopped 23/12/2026 06:00:04  23/12/2026 06:21:47     21.7

Name   Result  Status
----   ------  ------
APP01  Success Success
FS01   Success Success
```

## 11. Troubleshooting Scenarios

### Fault A — Enterprise Manager cannot add the backup server

- **Break it:** on VBR01 block inbound TCP 9392 from 10.0.100.44.
- **Symptoms:** *Add backup server* fails with a connection error; data collection fails for an existing server.
- **Diagnose:** from EM01 `Test-NetConnection vbr01.corp.example.com -Port 9392`.
- **Fix:** allow 9392 from EM01 only. Also check that EM01 resolves `vbr01` in DNS and that EM01's version is not older than VBR01.

### Fault B — Self-service user sees no restore points

- **Break it:** open `/selfrestore` as `fsowner1` **before** adding them to FS01's local Administrators, or before the next backup.
- **Symptoms:** no machines/restore points listed.
- **Root cause:** access is granted from local administrator membership captured in the backup; only points created after the user was granted rights are visible; local (non-domain) accounts are not supported.
- **Fix:** add the domain user to local Administrators, run the job, try again.

### Fault C — Content scan reports a malware detection

- **Break it:** on FS01 place the harmless EICAR test string file (create it from the text published by EICAR; Defender may quarantine it immediately — disable real-time protection on FS01 for the test only), run `BJ-HV-AAP`, then `SB-SCAN-LAB`.
- **Symptoms:** SureBackup task for FS01 *Failed/Warning* with an infected file; the restore point is marked suspicious/infected.
- **Fix:** follow module 06 malware remediation (lab 06-03): identify the clean point, use secure restore, mark the object clean only after investigation. Re-enable Defender on FS01.

## 12. Final Solution

- Restore playbook table (Part A) stored with the runbooks.
- `SB-SCAN-LAB`: content scan SureBackup job for `BJ-HV-AAP` (+ `FB-PROJECTS`), CRC + malware scan, daily 06:00 — [New-VbrContentScanJob.ps1](scripts/New-VbrContentScanJob.ps1).
- EM01: Enterprise Manager on HTTPS 9443, VBR01 added (9392), trial licence; role `CORP\GG-FileRestore` = Restore Operator, scope FS01, guest file download only; self-service portal for local admins of FS01.

## 13. Lessons Learned

- Pick the restore by blast radius: file → disk → VM → site. The smallest restore is usually the fastest and safest.
- A content scan SureBackup job is cheap daily evidence that backup files are readable and clean; a virtual-lab SureBackup job proves the system boots and works — use both.
- Enterprise Manager is how restores are delegated without console rights; the restore scope and allowed operations are the security controls.
- Keep Enterprise Manager at the same or newer version than the backup servers.

## 14. Cleanup and Reset

1. Keep EM01 for labs 06-02 and 06-03 (key management and reporting).
2. Disable or delete `SB-SCAN-LAB` if you do not want daily scans in the lab.
3. Remove `CORP\fsowner1` from FS01's local Administrators; delete the role entry and `CORP\GG-FileRestore` if not needed.
4. Delete `D:\Data\budget.xlsx` / `RESTORED-budget.xlsx` on FS01 and any EICAR file; make sure Defender real-time protection is on again.
5. To remove Enterprise Manager: remove VBR01 from *Backup Servers* (this deletes its public key from EM — do it only if you do not rely on EM key recovery), then uninstall Enterprise Manager and its PostgreSQL instance on EM01.
