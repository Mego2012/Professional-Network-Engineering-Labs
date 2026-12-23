# Lab 06-01 — KSC Monitoring, Syslog SIEM Export, Backup and Health Checks

**Scope:** Modern — KSC 15.1 for Windows with SQL Server Express; `klbackup` and `klmover` from KSC 15.1 / Network Agent 15.1 (confirm switches in the help).

| Item | Value |
|---|---|
| Lab ID | `ksc-lab-06-01-backup-monitoring-and-siem` |
| Track / Module | Kaspersky — [06 Monitoring, Reporting and Maintenance](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) — core implementation for this module |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | KSC 15.1 + KES for Windows with a learner-obtained Kaspersky trial licence; Windows Server and Windows 11 evaluations (free); Cisco IOSv — details in lab.yaml `requirements` |
| Exam mapping | Kaspersky official KSC administration training — monitoring and maintenance (no public exam code) |
| Validation status | Static review — scripts reviewed, not executed on a hypervisor |

## 1. Objective

- Set event storage limits appropriate for SQL Server Express.
- Create an event selection and a weekly scheduled report.
- Export events to a syslog receiver over TCP and verify reception.
- Back up the Administration Server with a password typed at a secure prompt, including the certificate.
- Automate health checks (services, disks, database size vs Express limit, backup age).
- Practise restore on the same (or a later) version and agent re-pointing with `klmover`.

## 2. Scenario

Corp's KSC has been running for a month. The SOC wants KSC detections in its
SIEM within minutes; auditors ask for proof of daily backups; the database on
SQL Server Express has grown faster than expected. The administrator must put
monitoring, export, backup and health checks in place and document a tested
recovery procedure before the pilot expands.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Router between segments | Cisco IOSv 15.9 | 1 |
| DC01 | DC, DNS, backup share, lab syslog listener | Windows Server 2022/2025 | 1 |
| KSC01 | Administration Server, SQL Server Express | Windows Server 2022/2025 Desktop Experience | 1 |
| CL01 | Managed client with KES | Windows 11 Enterprise | 1 |
| LAB-SW, LAB-CL | Segment switches | Hyper-V private virtual switch | 2 |

Optional: a spare VM *KSC02* (not in the topology file) for a restore test on an
isolated network — never restore onto the production network while KSC01 runs.

## 4. Topology

```mermaid
flowchart LR
    subgraph SRV["LAB-SW 10.0.100.0/24"]
        DC01["DC01 10.0.100.10<br/>share KSCBackup$<br/>syslog listener TCP 1514"]
        KSC01["KSC01 10.0.100.20<br/>Administration Server<br/>SQL Express KAV"]
    end
    R1["R1<br/>10.0.100.1 | 10.0.10.1"]
    subgraph CLI["LAB-CL 10.0.10.0/24"]
        CL01["CL01 10.0.10.51<br/>KES events"]
    end
    CL01 -- "events TCP 13000" --> KSC01
    KSC01 -- "syslog TCP 1514" --> DC01
    KSC01 -- "SMB 445 backup" --> DC01
    SRV --- R1 --- CLI
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| R1 | GigabitEthernet0/0 | 10.0.100.1/24 | — | — | Server segment |
| R1 | GigabitEthernet0/1 | 10.0.10.1/24 | — | — | Client segment |
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 | DC, backup share, syslog listener |
| KSC01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10 | Administration Server |
| CL01 | Ethernet | 10.0.10.51/24 | 10.0.10.1 | 10.0.100.10 | Managed client |

## 6. VLAN Table

Not applicable — untagged segments routed by R1.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | Routing |
| [scripts/Receive-SyslogTestMessage.ps1](scripts/Receive-SyslogTestMessage.ps1) | DC01 | Lab syslog receiver with temporary firewall rule |
| [scripts/Backup-KscAdministrationServer.ps1](scripts/Backup-KscAdministrationServer.ps1) | KSC01 | klbackup wrapper with secure password prompt |
| [scripts/Test-KscServerHealth.ps1](scripts/Test-KscServerHealth.ps1) | KSC01 | Health checks with OK/WARN/FAIL |

## 8. Implementation Steps

### Task 1 — Backup share (DC01)

```powershell
New-Item -Path C:\KSCBackup -ItemType Directory
New-SmbShare -Name 'KSCBackup$' -Path C:\KSCBackup -FullAccess 'CORP\Domain Admins', 'CORP\svc-ksc'
```

Grant `CORP\svc-ksc` Modify on the NTFS folder. The Administration Server
service account writes the scheduled backups.

### Task 2 — Event storage and event selection

1. Administration Server properties → *Events repository*: set the maximum number of stored events lower than the default (for example 200 000) and keep Info events only a few days. (Exact option names: see *Events repository* in the help.)
2. *Monitoring → Event selections → New*: name `KES detections last 24 h`, application KES for Windows, event types *Object detected*, *Object not disinfected*, period 1 day.
3. Generate an event on CL01 with `New-KesDetectionTest.ps1` from Lab 04-01; confirm it appears.

### Task 3 — Report and notification

1. *Reports → New report template* → *Report on threats* (or *Protection status report*), scope `Managed devices`.
2. Schedule weekly Monday 07:00, delivery by email if an SMTP relay exists; otherwise save to a folder.
3. Notification: Administration Server properties → *Notification* → for *Critical* events of KES choose email (or *Run executable file* writing to a log in the lab).

### Task 4 — SIEM export over syslog

1. On DC01: `.\Receive-SyslogTestMessage.ps1 -Protocol TCP -Port 1514 -OpenFirewall -DurationSeconds 600`.
2. On KSC01: Administration Server properties → *SIEM / Event export*: enable automatic export, format Syslog, SIEM address `10.0.100.10`, port 1514, protocol TCP. Select the events to export (KES: Critical, Functional failure, Warning).
3. Use the *Test connection / Check* button where your version offers it; trigger an EICAR detection on CL01.

### Task 5 — Backup

1. Edit the *Backup of Administration Server data* task: destination `\\DC01.corp.example.com\KSCBackup$`, keep 7 copies, set a backup password (typed in the console), daily 02:00. Run it now.
2. Manual backup with the wrapper (local disk; the backup includes the server certificate). klbackup itself prompts for the backup password, so it never appears on a command line:

```powershell
.\Backup-KscAdministrationServer.ps1 -NonInteractive -Destination D:\KSCBackup -UseTimestamp -WhatIf
.\Backup-KscAdministrationServer.ps1 -NonInteractive -Destination D:\KSCBackup -UseTimestamp
```

Store the password in your password manager. Never write it into the script, the task description or a ticket.

### Task 6 — Health checks

```powershell
.\Test-KscServerHealth.ps1 -BackupFolder D:\KSCBackup | Format-Table -AutoSize
```

Schedule it daily with Task Scheduler under a gMSA or service account and send
non-OK lines to your monitoring system.

### Task 7 — Restore drill (isolated)

1. On an isolated VM with the **same** KSC 15.1 build and SQL Server Express, copy a backup folder.
2. Run `klbackup` interactively (wizard → *Restore*), select the folder, type the password.
3. Start the console: groups, policies, tasks and devices are present. Do not connect this VM to the lab network.

### Task 8 — Agent re-pointing (concept drill)

If the restored server had to use a new name, agents would need the new
address. On CL01, in a maintenance window and with KSC01 still reachable:

```powershell
$na = Join-Path ${env:ProgramFiles(x86)} 'Kaspersky Lab\NetworkAgent'
& (Join-Path $na 'klmover.exe') -address KSC01.corp.example.com   # same address: harmless rehearsal
& (Join-Path $na 'klnagchk.exe')
```

In production prefer a DNS alias (`ksc.corp.example.com`) so a move needs no agent change.

## 9. Verification

| Check | Expected |
|---|---|
| Event selection `KES detections last 24 h` | EICAR detection from CL01 |
| DC01 listener window | Syslog lines from 10.0.100.20 containing the KES event |
| Backup task results | *Completed successfully*; files in `\\DC01\KSCBackup$` |
| `.\Test-KscServerHealth.ps1` | Services OK; database well below 80 % of 10 GB; last backup < 26 h |
| Restore drill VM | Console shows the same group tree and policies |
| `klnagchk` on CL01 after Task 8 | Connection to KSC01 OK |

## 10. Expected Output

Representative output; the KSC syslog message layout depends on version and format settings.

```text
PS C:\Lab> .\Receive-SyslogTestMessage.ps1 -Protocol TCP -Port 1514 -OpenFirewall
Listening on TCP/1514 until 12/03/2026 10:25:00 or 50 messages (Ctrl+C to stop)...
2026-12-03T10:16:41  10.0.100.20      <129>1 2026-12-03T10:16:40.000Z KSC01 KES - GNRL_EV_VIRUS_FOUND [...] ... CL01 ... EICAR-Test-File
Received 1 message(s).
```

```text
PS C:\Lab> .\Test-KscServerHealth.ps1 -BackupFolder D:\KSCBackup | Format-Table -AutoSize
Check                     Status Detail
-----                     ------ ------
Service kladminserver     OK     Running
Service klnagent          OK     Running
Drive C: free             OK     58.2% free (46.5 GB)
Drive D: free             OK     81.0% free (48.6 GB)
SQL Server                OK     Express Edition (64-bit) 16.0.x
Database KAV (Express)    OK     data 412 MB = 4% of 10 GB limit; log 96 MB
Last backup               OK     0.2 h old (12/03/2026 10:05:12)
```

## 11. Troubleshooting Scenarios

### Fault A — SIEM receives nothing

- **Break it:** configure the KSC export with protocol UDP while the listener runs TCP (or leave the listener without `-OpenFirewall`).
- **Symptoms:** detections appear in KSC event selections, nothing in the listener; KSC may report an export error event.
- **Diagnose:** on DC01 `Get-NetTCPConnection -LocalPort 1514 -State Listen` (listening); `Get-NetFirewallRule -DisplayName 'Lab syslog receiver*'`; on KSC01 `Test-NetConnection 10.0.100.10 -Port 1514`; compare protocol in KSC export settings.
- **Root cause:** protocol mismatch or blocked port.
- **Fix:** align the protocol (TCP), allow the port from 10.0.100.20 only, re-test.

### Fault B — Database approaching the Express limit

- **Break it (simulation):** set event storage to a very high number and run `Test-KscServerHealth.ps1 -WarnPercent 10` to simulate a warning at low usage.
- **Symptoms:** WARN line for the database; in real cases: event write failures, slow console, server errors.
- **Diagnose:** health script; SQL query of data-file size; event counts per application in the console.
- **Root cause:** event retention too generous for a 10 GB database.
- **Fix:** lower event limits, export to SIEM for long-term retention, plan migration to a full SQL Server edition. Ticket: [TS-KSC-005](../../../../troubleshooting/kaspersky/TS-KSC-005-sql-express-database-full/README.md).

### Fault C — Backup password lost

- **Break it:** take a backup, then "forget" the password (record a different one in the lab notes).
- **Symptom:** a restore with klbackup fails at the password check, and the restored server never comes up.
- **Root cause:** the password protects the sensitive data in the backup. Kaspersky documents that it cannot be recovered.
- **Fix:** there is none for that backup. Restore an older backup whose password is known, then take a new backup.
- **Prevention:** store the password in the organisation's password manager or vault at the moment the backup task is
  created, test a restore on an isolated server every quarter, and keep more than one generation of backups.

## 12. Final Solution

- Event storage limited; event selection `KES detections last 24 h`; weekly threat report; critical-event notification.
- Syslog export to 10.0.100.10:1514/TCP (replace with the SIEM in production).
- Daily backup task to `\\DC01.corp.example.com\KSCBackup$` with password in a vault; manual backups via [Backup-KscAdministrationServer.ps1](scripts/Backup-KscAdministrationServer.ps1) including the certificate.
- Daily [Test-KscServerHealth.ps1](scripts/Test-KscServerHealth.ps1); restore drill documented; DNS alias recommended for future moves.
- Router: [R1.cfg](configs/final/R1.cfg).

## 13. Lessons Learned

- Monitoring is useless without a consumer: export to the SIEM and route critical notifications to people on call.
- Event retention and SQL Express are a dangerous mix; size the database by retention, not by device count alone.
- A backup without its password and certificate is not a backup.
- Test restores on the same (or a later) version and the same DBMS type, in isolation, on a schedule.
- A DNS alias for the Administration Server turns a server move from an agent migration into a DNS change.

## 14. Cleanup and Reset

1. Stop the syslog receiver on DC01 (Ctrl+C); the script removes its temporary firewall rule, otherwise run `Remove-NetFirewallRule -DisplayName 'Lab syslog receiver*'`.
2. In KSC disable SIEM export, delete the lab event selection, report template and notification, and restore the event repository limits if you changed them for a reason other than the lab.
3. Delete lab backups you no longer need from `D:\KSCBackup` and `\\DC01\KSCBackup$`, then remove the share on DC01 (`Remove-SmbShare -Name 'KSCBackup$' -Force`). Keep at least one backup if KSC01 continues to be used.
4. Shut down and delete the isolated restore VM; never connect it to the lab network while KSC01 runs.
5. Remove the scheduled task for `Test-KscServerHealth.ps1` if you created one (`Unregister-ScheduledTask`).
