# Lab 06-02 — Enterprise Manager Operations and Veeam ONE Alerting: Password Loss Protection, Keyset Lifecycle, Roles, Audit Reports and Measured Alert Latency

**Scope:** Exam — VMCE+ (VBR v13, Enterprise Manager v13, Veeam ONE v13).

| Item | Value |
|---|---|
| Lab ID | `vbr-lab-06-02-enterprise-manager-keys-and-veeam-one-alerting` |
| Track / Module | Veeam — [06 Security, Monitoring and Automation](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — key lifecycle, delegation, alarm tuning and a measured alerting SLA |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | Hyper-V (nested), VMware Workstation, GNS3 (via tools/gns3_lab.py) |
| Requirements | VBR v13 with the free 30-day trial licence (password loss protection needs a paid licence); EM01 from lab 04-02; Veeam ONE on MON01 and the lab SMTP relay from lab 06-01; Windows Server / Windows 11 evaluation (free) |
| Exam mapping | VMCE+ 1.15 Implement Enterprise Manager; 1.14 Monitoring, reporting and alerting; 1.10 Security concepts |
| Validation status | Static review — script checked with the PowerShell parser only; not executed |

## 1. Objective

- Enable **encryption password loss protection** in Enterprise Manager and explain which backups it protects.
- Run the **keyset lifecycle**: generate, activate, set retention, export to an offline PEM file.
- Delegate work with EM roles (**Portal User** for operators, **Restore Operator** for application owners) and produce an **audit report**.
- Configure **Veeam ONE** alarms and notification routing for backup failures, repository space and suspicious activity.
- Trigger each alarm and **measure** the time from event to email against a 10-minute target; tune what is too slow or too noisy.

## 2. Scenario

After lab 06-01 the backup server is hardened, but two gaps remain from the audit: (1) if an encryption password is
lost, encrypted backups are unrecoverable; (2) nobody can prove how fast the team learns about a failed backup or a
full repository. The target agreed with the CISO: **alert within 10 minutes**, routed to the right team, and a key
recovery path documented and tested (lab 06-03 tests it in anger).

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| VBR01 | Backup server | Windows Server 2025 + VBR v13 (trial) | 4 / 8 GB | 1 |
| EM01 | Enterprise Manager (lab 04-02) | Windows Server 2025 evaluation | 2 / 8 GB | 1 |
| MON01 | Veeam ONE + SMTP relay drop folder (lab 06-01) | Windows Server 2025 | 4 / 8 GB | 1 |
| DC01 | AD DS, DNS | Windows Server 2025 | 2 / 4 GB | 1 |
| ADM01 | Browser | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |
| LAB-SW | Server segment | Hyper-V private switch | — | 1 |

The script assumes the relay writes messages as `.eml` files to `C:\inetpub\mailroot\Drop` (IIS SMTP drop folder); if
your lab relay stores mail elsewhere, pass `-DropFolder`.

## 4. Topology

```mermaid
flowchart LR
    subgraph SEG["LAB-SW — 10.0.100.0/24"]
        VBR01["VBR01 10.0.100.40<br/>encrypted job BJ-ENC-EM"]
        EM01["EM01 10.0.100.44<br/>keyset, roles, audit"]
        MON01["MON01 10.0.100.42<br/>Veeam ONE alarms<br/>SMTP drop folder"]
        ADM01["ADM01 10.0.100.30"]
        DC01["DC01 10.0.100.10"]
    end
    EM01 -- "9392: data collection,<br/>public EM key to VBR01" --> VBR01
    MON01 -- "collects VBR data" --> VBR01
    MON01 -. "email alerts (SMTP 25, local)" .-> MON01
    ADM01 -- "HTTPS 9443 / Veeam ONE web client" --> EM01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| ADM01 | Ethernet | 10.0.100.30/24 | 10.0.100.1 | 10.0.100.10 |
| VBR01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |
| MON01 | Ethernet | 10.0.100.42/24 | 10.0.100.1 | 10.0.100.10 |
| EM01 | Ethernet | 10.0.100.44/24 | 10.0.100.1 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — single untagged server segment.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Measure-AlertLatency.ps1](scripts/Measure-AlertLatency.ps1) | MON01 | Marks trigger events and computes event-to-email latency from the SMTP drop folder |

## 8. Implementation Steps

### Part A — Password loss protection and keyset lifecycle (Enterprise Manager)

1. EM web UI as Portal Administrator: *Configuration → Settings → Key Management* → **Enable encryption password loss
   protection** → Save. Look at the keyset created during installation (state *Active*).
2. **Generate** a new keyset (description `EM-KEY-2026-12`), **Activate** it, set **retention** so old keysets are kept
   at least as long as your longest backup retention (explain why deleting an old keyset early is dangerous).
3. **Export** the active keyset to a PEM file and move it **off** EM01 to the offline/vault location of your lab
   (e.g. a removable VHDX you detach afterwards). Record where it is — lab 06-03 needs it.
4. Make sure VBR01 received the new public key: run the EM data collection (*Backup Servers → VBR01 → Collect data*).
5. On VBR01 create job `BJ-ENC-EM` (copy of `BJ-HV-AAP` for APP01 only) with **encryption**, password typed in the
   dialog, hint `vault entry LAB-ENC-EM`. Run it. Only backups created **after** password loss protection was active
   on the connected server can be recovered with EM keys — explain why `BJ-HV-AAP` points from lab 03-01 may not be.

### Part B — Roles and audit

6. On DC01 create groups `CORP\GG-BackupOps` and `CORP\GG-AppOwners` with one user each (passwords typed at the prompt).
7. EM *Configuration → Roles*: `GG-BackupOps` = **Portal User** (dashboards, jobs, reports, quick backup; restore
   scope all), `GG-AppOwners` = **Restore Operator** (scope APP01, guest file restore only).
8. As the operator: start and stop `BJ-ENC-EM` from the *Jobs* tab; try to open *Configuration* (must be denied).
   As the app owner: confirm only APP01 is visible.
9. *Configuration → Backup Servers → VBR01 → Audit report* for today → CSV. Find the job start/stop by the operator
   (user, SID, operation, result).

### Part C — Veeam ONE alarms and routing

10. In Veeam ONE (client or web client) review and tune these alarms (names can differ slightly between versions —
    search the alarm list): **job state / backup job failed**, **backup repository free space** (warning 20 %, error 10 %),
    **suspicious incremental backup size** / possible ransomware activity, **backup server configuration backup state**.
11. Notification routing: backup failures → `backup-team@corp.example.com`; suspicious activity → `security@corp.example.com`;
    repository space → both. Use the lab SMTP relay; no real mailboxes or passwords.
12. Add a weekly report (for example *Protected VMs* or *Backup Infrastructure Audit*) emailed to the auditors' address.

### Part D — Trigger and measure (target ≤ 10 min)

13. **JobFailed:** on MON01 `.\Measure-AlertLatency.ps1 -Action Mark -Event JobFailed`, then make `BJ-ENC-EM` fail
    in a reversible way: on HV01 stop APP01's VM and rename it to `APP01-x` in Hyper-V Manager (the job can no longer
    find the VM), run the job, then rename it back.
14. **RepoFull:** mark `RepoFull`, then fill `LAB-REPO-01` below 10 % free with a dummy file
    (`fsutil file createnew D:\filler.bin <bytes>` on VBR01).
15. **Suspicious:** mark `Suspicious`, then follow the suspicious-activity trigger of lab 06-03 Part A on a test VM
    (mass file rename/encryption simulation) and run its backup.
16. After 20 minutes: `.\Measure-AlertLatency.ps1 -Action Report -SubjectMatch @{ JobFailed = 'Failed'; RepoFull = 'space'; Suspicious = 'malware' } -TargetMinutes 10`
    (adjust the subject fragments after looking at one real message). For every miss find the cause (data collection
    interval, alarm evaluation delay, notification schedule, SMTP issue) and change one setting, then re-test.

## 9. Verification

| # | Criterion | Check |
|---|---|---|
| 1 | Password loss protection enabled; new keyset active with retention | EM *Key Management* |
| 2 | Exported PEM stored off EM01; location recorded | Notebook; file not present on EM01 |
| 3 | `BJ-ENC-EM` encrypted point created after protection enabled | VBR01 job session; backup properties show encryption |
| 4 | Operator can run jobs but not configure; app owner sees only APP01 | Logons as each user |
| 5 | Audit report lists the operator's actions | CSV |
| 6 | Three alarm types delivered to the right recipients ≤ 10 min | `Measure-AlertLatency.ps1 -Action Report` → `WithinTarget = True` |

## 10. Expected Output

Representative output.

```text
PS C:\Drill> .\Measure-AlertLatency.ps1 -Action Report -SubjectMatch @{ JobFailed = 'Failed'; RepoFull = 'space'; Suspicious = 'malware' }

Event      Triggered            FirstAlert           Subject                                        LatencyMinutes WithinTarget
-----      ---------            ----------           -------                                        -------------- ------------
JobFailed  22/12/2026 10:02:00  22/12/2026 10:05:41  [Failed] BJ-ENC-EM ...                                    3.7         True
RepoFull   22/12/2026 10:15:30  22/12/2026 10:27:02  Veeam ONE alarm: Backup repository free space ...        11.5        False
Suspicious 22/12/2026 10:40:10  22/12/2026 10:46:55  Veeam ONE alarm: ... malware activity ...                 6.8         True
```

## 11. Troubleshooting Scenarios

### Fault A — Password recovery impossible for older backups

- **Break it:** (analysis) try to plan recovery of a `BJ-HV-AAP` restore point created before Part A.
- **Symptoms:** the key restore request cannot be served — the storage keys of that backup were never encrypted with an EM public key.
- **Fix:** none for old points; run a new active full after enabling protection. Lesson: enable password loss protection **before** the first encrypted backup.

### Fault B — No emails at all

- **Break it:** stop the SMTP service on MON01, or set Veeam ONE's SMTP server to a wrong port.
- **Symptoms:** alarms fire in the console, nothing in the drop folder; Veeam ONE shows notification errors.
- **Fix:** restore the relay; use *Send test email*. Monitor the monitoring: add an alarm or a daily "all green" report so silence is noticed.

### Fault C — Alarm storm

- **Break it:** set the repository space warning to 90 % free.
- **Symptoms:** constant alerts, operators start ignoring mail.
- **Fix:** thresholds that reflect action points, suppression during maintenance windows, routing by severity.

## 12. Final Solution

- EM01: password loss protection on; keyset `EM-KEY-2026-12` active, retention set, exported PEM stored offline; roles Portal User (`GG-BackupOps`) and Restore Operator (`GG-AppOwners`, APP01 scope); audit report process.
- VBR01: encrypted job `BJ-ENC-EM` protected by EM keys.
- MON01: tuned alarms with routing and a weekly audit report; measured latency table — [Measure-AlertLatency.ps1](scripts/Measure-AlertLatency.ps1).

## 13. Lessons Learned

- Enterprise Manager keys are the only way back from a lost encryption password — and only for backups made after protection was enabled; export the keyset and keep it offline.
- Delegate with roles and scopes, then check the audit report — delegation without audit is not control.
- An alert nobody receives within the target is not an alert; measure end-to-end latency, not just "alarm enabled".

## 14. Cleanup and Reset

1. Keep password loss protection, the keyset and `BJ-ENC-EM` for lab 06-03.
2. Delete `D:\filler.bin` on VBR01; make sure APP01 has its original name and is running.
3. Remove the test users/groups and EM role entries if you do not continue; restore Veeam ONE thresholds you changed in Fault C.
4. Never delete an old EM keyset while backups encrypted under it still exist.
