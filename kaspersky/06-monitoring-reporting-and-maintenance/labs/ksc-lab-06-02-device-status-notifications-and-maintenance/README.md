# Lab 06-02 — Device Status Rules, Email Notifications, Dashboards and Scheduled Reports, Database Maintenance and Patch-Update Readiness

**Scope:** Modern — KSC 15.1 for Windows with SQL Server Express. Names of device status conditions, report templates and the *Administration Server maintenance* task follow the 15.1 help; confirm them for your build: <https://support.kaspersky.com/KSC/15.1/en-US/>.

| Item | Value |
|---|---|
| Lab ID | `ksc-lab-06-02-device-status-notifications-and-maintenance` |
| Track / Module | Kaspersky — [06 Monitoring, Reporting and Maintenance](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — operational monitoring design and routine maintenance |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | KSC 15.1 + KES for Windows with a learner-obtained Kaspersky trial licence; SQL Server Express (free); Windows Server and Windows 11 evaluations (free); Cisco IOSv — details in section 3 |
| Exam mapping | Kaspersky official KSC administration training — monitoring and maintenance (no public exam code) |
| Validation status | Static review — scripts reviewed, not executed against a real KSC installation |

## 1. Objective

- Configure the device status conditions (*Critical* / *Warning*) of the `Managed devices` group so that statuses mean something to the operations team.
- Send notifications and scheduled reports by email to a lab SMTP sink and verify the received messages.
- Build a dashboard with the widgets the team needs and trigger every configured status on purpose.
- Run and schedule the *Administration Server maintenance* task and record the database size before and after.
- Prepare a KSC patch update: scripted readiness checklist, fresh backup, release-notes check, rollback decision.

## 2. Scenario

After Lab 06-01 the SOC receives KSC events in its SIEM, but the endpoint
operations team still looks at a console full of yellow devices that "are
always like that". The team lead wants: statuses that are red only when action
is needed, an email when a device needs action, a Monday report for management
and a monthly maintenance routine — including a safe procedure for the next
KSC patch, which the vendor has just released.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Router between segments | Cisco IOSv 15.9 | 1 |
| DC01 | DC, DNS, lab SMTP sink | Windows Server 2022/2025 | 1 |
| KSC01 | Administration Server, SQL Server Express | Windows Server 2022/2025 Desktop Experience | 1 |
| CL01, CL02 | Managed clients with KES | Windows 11 Enterprise | 2 |
| LAB-SW, LAB-CL | Segment switches | Hyper-V private virtual switch | 2 |

Software and licences: KSC 15.1 and KES for Windows from the official Kaspersky
website (where available) with your own **trial licence**; SQL Server Express,
Windows evaluations (free). The SMTP sink is a lab script; no mail server
licence is needed.

## 4. Topology

```mermaid
flowchart LR
    subgraph SRV["LAB-SW servers 10.0.100.0/24"]
        DC01["DC01 10.0.100.10<br/>SMTP sink TCP 25 -> C:\LabMail"]
        KSC01["KSC01 10.0.100.20<br/>statuses, notifications, reports<br/>maintenance task, backup D:\KSCBackup"]
    end
    R1["R1 IOSv<br/>Gi0/0 10.0.100.1<br/>Gi0/1 10.0.10.1"]
    subgraph CLI["LAB-CL clients 10.0.10.0/24"]
        CL01["CL01 .51"]
        CL02["CL02 .52"]
    end
    SRV ---|"Gi0/0"| R1
    R1 ---|"Gi0/1"| CLI
    KSC01 -. "SMTP 25 notifications and reports" .-> DC01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| R1 | GigabitEthernet0/0 | 10.0.100.1/24 | — | — | Server segment |
| R1 | GigabitEthernet0/1 | 10.0.10.1/24 | — | — | Client segment |
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 | DC, DNS, SMTP sink |
| KSC01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10 | Administration Server |
| CL01 | Ethernet | 10.0.10.51/24 | 10.0.10.1 | 10.0.100.10 | Managed client |
| CL02 | Ethernet | 10.0.10.52/24 | 10.0.10.1 | 10.0.100.10 | Managed client |

## 6. VLAN Table

Not applicable — two untagged virtual switches routed by R1 (VLAN 100 SERVERS and VLAN 10 USERS in a physical design).

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | Routing between the segments |
| [scripts/Start-LabSmtpSink.ps1](scripts/Start-LabSmtpSink.ps1) | DC01 | Minimal SMTP sink saving `.eml` files; temporary firewall rule for KSC01 (`-WhatIf`) |
| [scripts/Test-KscUpgradeReadiness.ps1](scripts/Test-KscUpgradeReadiness.ps1) | KSC01 | Pre-update checklist: version, services, free space, database size/edition, backup age, pending reboot |

## 8. Implementation Steps

### Task 1 — SMTP sink and notification settings

1. On DC01: `Add-DnsServerResourceRecordCName -ZoneName corp.example.com -Name smtp -HostNameAlias DC01.corp.example.com`, then:

```powershell
.\Start-LabSmtpSink.ps1 -DurationSeconds 7200
```

2. KSC01 → Administration Server properties → *Notification* (Web Console: *Monitoring & reporting → Notifications* settings): email server `smtp.corp.example.com`, port 25, no authentication, no TLS (lab only), sender `ksc01@corp.example.com`, recipient `endpoint-ops@corp.example.com`. Send a **test message**; a `.eml` file appears in `C:\LabMail`.

### Task 2 — Device status conditions

`Managed devices` group properties → *Device status* (conditions for *Critical* and *Warning*). Set and document:

| Condition | Warning | Critical |
|---|---|---|
| Security application is not installed | — | On |
| Real-time protection is not running | — | On |
| Databases are outdated | > 3 days | > 7 days |
| Device has not connected for a long time | > 3 days | > 14 days |
| Too many viruses detected / Active threats detected | — | On (threshold 1 active threat) |
| Restart is required | > 2 days | — |
| Licence expired / expiring | expiring 14 days | expired |

Inherit the conditions to subgroups (or lock them, depending on your build).
Remove conditions nobody acts on.

### Task 3 — Notifications per event

1. KES policy / Administration Server event settings: for *Object detected* and *Object not disinfected* (KES, Critical), *Real-time protection is disabled*, and Administration Server events *Device status is Critical* and *Task failed*: enable **Notify by email**.
2. Generate each event:
   - CL01: `New-KesDetectionTest.ps1 -Test Eicar` (Lab 04-01 script) → *Object detected*.
   - CL02: shut it down and change the "not connected" threshold temporarily to 1 hour (or wait) → status change.
   - Run a task that fails on purpose (for example an *Install application remotely* task with a package for a missing file) → *Task failed*.
3. Check `C:\LabMail`: one message per event, subject and body readable. Note the delay between event and mail.

### Task 4 — Dashboard and scheduled reports

1. Web Console → *Monitoring & reporting → Dashboard* → *Add or restore web widget*: protection status, threat activity / detected threats, device status summary, update status of databases, most frequently detected threats. Arrange them for a wall display.
2. *Reports*: create from templates *Protection status report*, *Report on threats* and *Report on versions of anti-virus databases* (names per your build), scope `Managed devices`, period 7 days.
3. Schedule each weekly on Monday 07:00 with email delivery to `management@corp.example.com` (PDF) — check the next morning's (or a manual run's) mail in `C:\LabMail`.

### Task 5 — Database maintenance

1. On KSC01 note the database size: `.\Test-KscUpgradeReadiness.ps1 | Where-Object Check -EQ 'Database size'`.
2. Create (or open) the task **Administration Server maintenance** (scan and compress the database / rebuild indexes as your build offers); schedule weekly Sunday 03:00. Run it now.
3. Record the size after the run and the task duration. Note: compressing reclaims space only if old data was deleted — the event retention limits from Lab 06-01 are what keeps SQL Server Express under its 10 GB limit.

### Task 6 — Patch-update readiness for KSC

1. Read the release notes of the newest KSC 15.1 patch/update on support.kaspersky.com: supported upgrade path from your build, plug-in versions required, known issues.
2. Fresh backup (Lab 06-01 wrapper) and readiness check:

```powershell
.\Backup-KscAdministrationServer.ps1 -NonInteractive -Destination D:\KSCBackup -UseTimestamp   # Lab 06-01 script
.\Test-KscUpgradeReadiness.ps1 -BackupFolder D:\KSCBackup | Format-Table -AutoSize
```

3. Every line must be OK (WARN only with a written justification). Checkpoint KSC01 (`pre-ksc-update`).
4. If you have the update package from the official site, install it in the maintenance window; otherwise stop here and keep the checklist. After installing: rerun the readiness script (services, version), check the Web Console and the management plug-ins, run `klnagchk` on a client.
5. Rollback decision: if the update fails, revert `pre-ksc-update` or restore the backup on the previous build (Lab 06-03 rehearses the restore).

## 9. Verification

| Command / view (where) | Proves |
|---|---|
| `C:\LabMail\*.eml` (DC01) | Test message, one notification per triggered event, scheduled reports |
| Device statuses in `Managed devices` (KSC01) | CL01 Critical after the detection (until resolved), CL02 Warning/Critical after the "not connected" threshold, back to OK after fixes |
| Dashboard | Widgets show the triggered events |
| *Administration Server maintenance* task results | Completed; database size recorded before/after |
| `Test-KscUpgradeReadiness.ps1` (KSC01) | All checks OK before an update; version after the update |

## 10. Expected Output

Representative output; values differ.

```text
PS C:\Lab> .\Start-LabSmtpSink.ps1 -DurationSeconds 7200
SMTP sink listening on TCP 25 until 12/23/2026 14:05:12 (Ctrl+C to stop).
2026-12-23T12:06:40 mail from <ksc01@corp.example.com> to <endpoint-ops@corp.example.com> saved as C:\LabMail\20261223-120640-001.eml
2026-12-23T12:21:03 mail from <ksc01@corp.example.com> to <endpoint-ops@corp.example.com> saved as C:\LabMail\20261223-122103-002.eml
```

```text
PS C:\Lab> .\Test-KscUpgradeReadiness.ps1 -BackupFolder D:\KSCBackup | Format-Table -AutoSize
Check                  Status Value
-----                  ------ -----
InstalledVersion       OK     Kaspersky Security Center 15.1 Administration Server 15.1.0.xxxxx
Service kladminserver  OK     Running
Service klnagent       OK     Running
Free space C:          OK     41.2 GB
Free space D:          OK     47.8 GB
Database size          OK     1834 MB data (Express Edition (64-bit))
Newest backup          OK     0.2 h old (20261223-1201)
Pending reboot         OK     none
```

## 11. Troubleshooting Scenarios

### Fault A — No email arrives

- **Break it:** Stop the SMTP sink, or set the notification port to 587.
- **Symptoms:** *Test message* fails; events appear in KSC but nothing in `C:\LabMail`.
- **Diagnose:** `Test-NetConnection smtp.corp.example.com -Port 25` from KSC01; the KSC notification error text; on DC01 `Get-NetTCPConnection -LocalPort 25 -State Listen`.
- **Root cause:** No listener on the configured host/port.
- **Fix:** Start the sink / correct the port. In production confirm relay permission for KSC01 on the real mail server.

### Fault B — Every device is yellow

- **Break it:** Enable *Warning* for *Databases are outdated* after 1 day and *Restart is required* immediately.
- **Symptoms:** Most devices Warning most of the time; the team stops looking.
- **Diagnose:** Device status reason (device properties → status description) is the same for nearly all devices.
- **Root cause:** Thresholds below the normal operating rhythm (update interval, patch-day restarts).
- **Fix:** Set thresholds above normal variation (Task 2 table) and make every Critical condition actionable.

### Fault C — Maintenance task fails or takes hours

- **Break it:** Run the maintenance task while a large report and the backup task run.
- **Symptoms:** Task *Failed* or very long; console slow.
- **Diagnose:** Task history, overlapping schedules, SQL Server Express CPU/memory limits.
- **Root cause:** Resource contention on a small SQL Express instance.
- **Fix:** Separate schedules (backup 02:00, maintenance Sunday 03:00, reports Monday 07:00), keep event retention low.

## 12. Final Solution

- Notifications by email via `smtp.corp.example.com:25` (lab sink); test and event notifications verified.
- Device status conditions documented in Task 2, inherited by subgroups.
- Dashboard with protection, threats, statuses and database widgets; three weekly scheduled reports by email.
- *Administration Server maintenance* task weekly; database size tracked.
- KSC update procedure: release notes, backup, readiness checklist, checkpoint, post-checks, rollback decision.
- R1 routes the segments ([R1.cfg](configs/final/R1.cfg)).

## 13. Lessons Learned

- A status is useful only if someone acts on it; tune thresholds to the operating rhythm.
- Test notifications end to end (event → mail) and measure the delay.
- Reports are for people outside the console; schedule them where those people read.
- Maintenance and retention limits keep SQL Server Express healthy; schedule heavy jobs apart.
- Never update KSC without a fresh backup, a checkpoint and the release notes' upgrade path.

## 14. Cleanup and Reset

1. Stop the SMTP sink on DC01 (Ctrl+C; the firewall rule is removed), delete `C:\LabMail` and the `smtp` CNAME (`Remove-DnsServerResourceRecord -ZoneName corp.example.com -Name smtp -RRType CName -Force`).
2. In KSC remove the email notification settings or point them to your real relay; restore the default device status conditions if you do not keep the tuned ones.
3. Delete the failed test task, the lab reports and their schedules; keep or delete the maintenance task.
4. If you installed a KSC update and want the earlier state, revert KSC01 to `pre-ksc-update`.
