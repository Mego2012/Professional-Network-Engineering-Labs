# Lab 01-04 — Backup Server Loss Drill: Rebuild the Software Appliance from an Encrypted Configuration Backup and Assess Windows-to-Appliance Migration

**Scope:** Exam — VMCE+ (VBR v13).

| Item | Value |
|---|---|
| Lab ID | `vbr-lab-01-04-backup-server-loss-drill` |
| Track / Module | Veeam — [01 Architecture and Deployment](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — timed disaster-recovery drill of the backup server itself, multi-fault troubleshooting and support escalation |
| Difficulty | Expert |
| Estimated time | 240 minutes |
| Platforms | Hyper-V (nested), VMware Workstation, GNS3 (via tools/gns3_lab.py) |
| Requirements | VSA01/VIA01 from labs 01-02/01-03; VBR01 from lab 01-01 on the same v13 build; free 30-day trial licence recommended; Windows Server evaluation (180-day, free); TOTP app — details in section 3 |
| Exam mapping | VMCE+ 1.3 Configure and manage the Veeam Software Appliance; 1.16 Troubleshooting and working with support; 1.2 Core components |
| Validation status | Static review — written from the Veeam v13 Help Center, not executed on a hypervisor |

## 1. Objective

- Design configuration-backup protection for an appliance-based backup server: encryption, Security Officer passphrase, a copy outside the appliance, retention.
- Destroy the backup server at a recorded time **T0** and rebuild it within a **90-minute RTO**.
- Restore the configuration database through **Veeam Host Management** with Security Officer approval, then rescan and prove recovery by measurement, not by impression.
- Explain what the configuration database contains and what it does not (backup data stays on repositories).
- Run the **Windows-to-appliance Migration Tool** on VBR01 up to the system check and turn its findings into a migration plan.
- Diagnose at least three injected faults and escalate one to Veeam support with a complete case.

## 2. Scenario

At 02:00 a storage failure destroys the VM disks of the backup server VSA01. The backups themselves are safe on the
immutable repository VIA01, but without the backup server nobody can restore, schedule jobs or see restore points.
Management's continuity plan promises the backup service back within **90 minutes** and the configuration no older
than **24 hours**. You are the on-call engineer; a colleague plays Security Officer and must approve sensitive
steps. A second task from management: decide whether the remaining Windows backup server VBR01 can be migrated to an
appliance next quarter.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM / Disk | Qty |
|---|---|---|---|---|
| VSA01 | Backup server (destroyed, then redeployed with the same name and IP) | Veeam Software Appliance ISO v13 | 8 / 16 GB / 2 × 256 GB | 1 |
| VIA01 | Immutable repository `VIA-HR-01` (from lab 01-03) | Veeam Infrastructure Appliance v13 | 4 / 8 GB / 128 + 256 GB | 1 |
| VBR01 | Windows backup server (from lab 01-01), migration readiness check | Windows Server 2025 evaluation + VBR v13 (same build as VSA01) | 4 / 8 GB / 80 + 200 GB | 1 |
| HV01 | Hyper-V host with nested APP01 | Windows Server 2025 Datacenter evaluation | 4 / 12 GB / 200 GB | 1 |
| DC01 | AD DS, DNS, NTP | Windows Server 2025 evaluation | 2 / 4 GB / 60 GB | 1 |
| ADM01 | Console; Windows repository `CFG-REPO` on `D:\VeeamConfig` for configuration backups | Windows Server 2025 evaluation + 60 GB data disk | 2 / 4 GB / 60 + 60 GB | 1 |
| LAB-SW | Server segment | Hyper-V private switch | — | 1 |

Licence: the free 30-day trial licence (same licence file on VSA01 and VBR01). Keep the licence file on ADM01 — a
rebuilt appliance needs it. Download ISOs only from veeam.com.

## 4. Topology

```mermaid
flowchart LR
    subgraph SEG["LAB-SW — 10.0.100.0/24"]
        DC01["DC01 10.0.100.10"]
        VBR01["VBR01 10.0.100.40<br/>Windows VBR v13<br/>(migration check)"]
        HV01["HV01 10.0.100.41"]
        VSA01["VSA01 10.0.100.47<br/>backup server<br/>(destroyed at T0, rebuilt)"]
        VIA01["VIA01 10.0.100.48<br/>VIA-HR-01 immutable"]
        ADM01["ADM01 10.0.100.30<br/>console + CFG-REPO D:"]
    end
    VSA01 -- "configuration backup (encrypted)" --> ADM01
    HV01 == "VM backups" ==> VIA01
    ADM01 -- "Browse .bco during restore (HTTPS 10443)" --> VSA01
    VBR01 -. "Migration Tool check only" .-> VSA01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Name |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 | dc01.corp.example.com |
| ADM01 | Ethernet | 10.0.100.30/24 | 10.0.100.1 | 10.0.100.10 | adm01.corp.example.com (A record, workgroup) |
| VBR01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 | vbr01.corp.example.com |
| HV01 | Ethernet | 10.0.100.41/24 | 10.0.100.1 | 10.0.100.10 | hv01.corp.example.com |
| VSA01 | eth0 | 10.0.100.47/24 | 10.0.100.1 | 10.0.100.10 | vsa01.corp.example.com |
| VIA01 | eth0 | 10.0.100.48/24 | 10.0.100.1 | 10.0.100.10 | via01.corp.example.com |

## 6. VLAN Table

Not applicable — single untagged server segment.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Measure-BackupServerRecovery.ps1](scripts/Measure-BackupServerRecovery.ps1) | ADM01 | Records T0 and checkpoints, then measures RTO, configuration RPO and recovery evidence (jobs, repositories, restore points, last session) |

## 8. Implementation Steps

### Part A — Prepare (before the disaster)

**Task 1 — Configuration backup design.** Answer in the notebook, then implement:

| Question | Decision for this lab |
|---|---|
| Where does the configuration backup go? | `CFG-REPO` on ADM01 (`D:\VeeamConfig`), so the file can be browsed and uploaded during restore. Production: an immutable repository **plus** a copy you can reach without the backup server |
| Encrypted? | Yes — on v13 appliances unencrypted configuration backups cannot be restored, and encryption is what keeps stored credentials in the backup |
| Which secrets do you need at restore time? | Encryption password (backup server *Manage passwords*), Security Officer **configuration backup passphrase**, licence file, Host Administrator/Security Officer MFA, recovery token |
| Schedule / restore points | Daily 21:00, 14 restore points → configuration RPO ≤ 24 h |

Steps: add ADM01 as a Windows managed server on VSA01 (lockdown from lab 01-03 is on — submit *Revoke*, Security
Officer approves, add ADM01, re-enable lockdown). Create Windows repository `CFG-REPO` on `D:\VeeamConfig`. Main
menu → *Configuration Backup*: target `CFG-REPO`, 14 restore points, daily 21:00, **Enable backup file encryption**
with a new password (hint: "drill 01-04"). Click **Backup now**. Store the encryption password and the Security
Officer passphrase in a password manager or sealed envelope — never in this repository.

**Task 2 — Baseline.** Run job `BJ-VSA-APP01` once more, then capture the baseline evidence:

```powershell
.\Measure-BackupServerRecovery.ps1 -Phase Baseline -BackupServer vsa01.corp.example.com
```

The script writes `C:\Drill\drill.xml` (job names, repositories, restore point count per VM, newest
configuration backup file time).

### Part B — The disaster (T0)

**Task 3 — Destroy VSA01.** Record T0 and power off the VM *without* a clean shutdown, then remove its disks:

```powershell
.\Measure-BackupServerRecovery.ps1 -Phase T0
Stop-VM VSA01 -TurnOff -Force       # on the physical host
Get-VMHardDiskDrive -VMName VSA01 | Remove-VMHardDiskDrive
```

Keep the old VHDX files in a quarantine folder until the drill ends; never attach them to the rebuilt VM.

### Part C — Recover (the clock runs)

**Task 4 — Redeploy.** Attach two new empty 256 GB disks, boot the ISO, install the Veeam Backup & Replication
appliance and run the TUI initial configuration with the **same** host name and IP (`vsa01`, 10.0.100.47), DNS and
NTP 10.0.100.10, new Host Administrator and **a Security Officer** (the target of a restore from a server with a
Security Officer must also have one). Log the time as checkpoint `Deployed`:
`.\Measure-BackupServerRecovery.ps1 -Phase Checkpoint -Name Deployed`.

**Task 5 — Security Officer preparation.** Security Officer logs on to `https://vsa01.corp.example.com:10443`,
completes the first log-on and then *Configuration → Configuration Restore → Add*: the **passphrase of the previous
backup server** and its hint.

**Task 6 — Request and run the configuration restore.** Host Administrator: *Backup Infrastructure → Configuration
Restore → Submit Request*. Security Officer approves (check the request details first: who, when, what). Host
Administrator: **Start configuration restore** → mode **Restore**, select **Scan infrastructure for restore points
created after the configuration backup was taken** → *Browse* to the newest `.bco` file (copy it from
`D:\VeeamConfig` on ADM01 to the local browser machine) → enter the encryption password → *Finish*. Install the
licence if prompted. Checkpoint `Restored`.

**Task 7 — Re-establish the infrastructure.** Connect the console from ADM01 (accept the new certificate after
checking its thumbprint on the appliance console). Rescan HV01, VIA01 and `CFG-REPO`. If VIA01 does not reconnect,
go to Fault B. Re-enable lockdown if it is off. Checkpoint `InfraOnline`.

**Task 8 — Prove recovery.** Run `BJ-VSA-APP01` and restore one file from APP01 (guest file restore to ADM01).
Then measure:

```powershell
.\Measure-BackupServerRecovery.ps1 -Phase Verify -BackupServer vsa01.corp.example.com | Format-Table -AutoSize
```

### Part D — Migration readiness (VBR01)

**Task 9 — Migration Tool check.** On VBR01 (same v13 build as the appliance; disable MFA for the account that runs
the tool, as the prerequisites require) run `"%ProgramFiles%\Veeam\Backup and Replication\Backup\Veeam.Backup.Migration.Tool.exe"`
as administrator. Complete *Select migration options* and stop at **Review system configuration check results** —
click *Cancel* there. Do **not** migrate: migration disables jobs and backup services on VBR01 and cannot be reversed
back to Windows. Write a one-page plan: blockers reported, prerequisites (same build, licence, DNS resolution of VBR01
from the appliance, managed-server removal, custom registry values and `appsettings.json` changes not migrated),
Security Officer approval, expected downtime, rollback (restore VBR01 from its own configuration backup).

**Task 10 — Support escalation (1.16).** Pick the fault that took you longest. Open a *simulated* support case: build
numbers of VSA01, VIA01, VBR01; T0 and checkpoint times in UTC; exact messages; support bundle from Host Management
(*Logs and Services → Create support bundle*); console *Export Logs* for the affected job; what you tried. Agree a
severity with your instructor using the business impact (backup service down = highest). Remove the bundle from the
appliance after download.

## 9. Verification

Pass criteria for the drill:

| # | Criterion | Target | Evidence |
|---|---|---|---|
| 1 | RTO (T0 → `InfraOnline`) | ≤ 90 min | `Measure-BackupServerRecovery.ps1 -Phase Verify` row `RTO` |
| 2 | Configuration RPO (newest `.bco` used → T0) | ≤ 24 h | row `Config RPO` |
| 3 | All baseline jobs and repositories present | 100 % | rows `Jobs`, `Repositories` |
| 4 | Restore points per VM ≥ baseline (rescan found the newer ones) | ≥ baseline | row `Restore points` |
| 5 | First backup after recovery succeeds | `Success` | row `First job after recovery` |
| 6 | File restore from APP01 matches its SHA-256 | equal hash | `Get-FileHash` before/after |
| 7 | Restore request approved by the Security Officer | event present | Host Management *Events* |
| 8 | Migration readiness plan and support case written | reviewed | notebook |

## 10. Expected Output

Representative output; times and counts differ.

```text
PS C:\Drill> .\Measure-BackupServerRecovery.ps1 -Phase Verify | Format-Table -AutoSize

Check                    Target         Passed Detail
-----                    ------         ------ ------
RTO                      <= 90 min      True   T0 02:00:05 -> InfraOnline 03:12:40 = 72.6 min
Checkpoints              timeline       True   Deployed 02:41:10; Restored 03:01:55; InfraOnline 03:12:40
Config RPO               <= 24 h        True   backup 2026-12-20 21:00 -> T0 = 5.0 h
Jobs                     baseline 2     True   2 of 2 present
Repositories             baseline 3     True   3 of 3 present
Restore points           APP01          True   baseline 6, now 7
First job after recovery BJ-VSA-APP01   True   Success 2026-12-21 03:20
```

## 11. Troubleshooting Scenarios

Inject these during Part C (the instructor picks two; you do not know which in advance).

### Fault A — Restore refuses the configuration backup

- **Break it:** skip Task 5 (no previous passphrase added), or try a `.bco` created with encryption disabled.
- **Symptoms:** the restore wizard cannot read sensitive data / does not accept the file.
- **Diagnose:** Help Center limitations: on v13 only v13 configuration backups can be restored, unencrypted backups are not supported, and a Security Officer on the target must add the previous server's passphrase.
- **Fix:** Security Officer adds the passphrase (*Configuration → Configuration Restore → Add*); use an encrypted backup. Lesson: test that the secrets are retrievable *before* the disaster.

### Fault B — Infrastructure appliance or managed servers do not reconnect

- **Break it:** redeploy VSA01 with a different IP (10.0.100.49) and leave DNS pointing to 10.0.100.47, or keep the original IP but let VIA01 still trust the old server identity.
- **Symptoms:** rescan of VIA01 or HV01 fails; `VIA-HR-01` shows as unavailable; jobs fail at start.
- **Diagnose:** `Resolve-DnsName vsa01.corp.example.com` vs. the appliance network page; on VIA01's local console check the integration/connection status.
- **Fix:** restore the original IP or correct DNS (A and PTR). If VIA01 requires re-pairing in your build, delete the old connection on its TUI, generate a pairing code and enter it when you re-add or rescan it from VSA01. Record whether pairing was needed — that is a finding for the runbook.

### Fault C — MFA and time

- **Break it:** deploy the new appliance with the default NTP server (`time.nist.gov`, unreachable in the lab).
- **Symptoms:** MFA enrolment works but later log-ons fail; schedule times look wrong.
- **Fix:** set NTP 10.0.100.10 (TUI), synchronise, log on again. Add "NTP reachable" to the runbook's pre-checks.

### Fault D — Capacity tier sealed after restore (discussion)

If the restored configuration contained a scale-out repository with a capacity tier (lab 02-03), its extents are put
into *Sealed* mode after a configuration restore. Explain why, and the documented fix (rescan, then remove the
extents from Sealed mode).

## 12. Final Solution

- Configuration backup: encrypted, daily 21:00, 14 points, target `CFG-REPO` on ADM01; secrets (encryption password, Security Officer passphrase, recovery token, licence) stored outside the backup server.
- Rebuilt VSA01 with the original name/IP and a Security Officer; configuration restored via Host Management after approval; infrastructure rescanned; lockdown re-enabled.
- Measured RTO, configuration RPO and recovery evidence — [Measure-BackupServerRecovery.ps1](scripts/Measure-BackupServerRecovery.ps1).
- Migration readiness plan for VBR01 and a support case with bundle and exported logs.

## 13. Lessons Learned

- The backup server is stateless *if* its configuration backup is encrypted, recent, reachable without the backup server, and its secrets are known. Losing any one of these turns a 1-hour rebuild into days of re-creating jobs and importing backups.
- On the appliance, configuration restore is a Security Officer-approved operation — plan for the approver's availability at 02:00.
- *Scan infrastructure for restore points created after the configuration backup* closes the gap between the configuration RPO and the newest backups.
- Migration to the appliance is one-way and disables the source server's backup services; check first, migrate later.
- Measure the drill (timestamps, counts, hashes). "It looks fine in the console" is not evidence.

## 14. Cleanup and Reset

1. Delete the quarantined old VSA01 disks once the drill is accepted.
2. On VBR01 re-enable MFA for the account you used with the Migration Tool, and confirm its jobs are still enabled (the check does not change them; a real migration would).
3. Keep or remove `CFG-REPO`: to remove it, delete the configuration backup target first, then the repository, then ADM01 as managed server (lockdown revoke needs Security Officer approval).
4. Delete `C:\Drill` and `C:\Support` on ADM01; remove support bundles from the appliance.
5. To repeat the drill, revert VSA01, VIA01 and ADM01 to the checkpoints `post-lab-01-03`.
