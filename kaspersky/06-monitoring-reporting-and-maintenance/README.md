# Module 06 — Monitoring, Reporting and Maintenance

**Scope:** Modern — Kaspersky Security Center 15.1 for Windows (Administration Console and Web Console). Utilities `klbackup` and `klmover` ship with KSC/Network Agent; switches differ between versions — confirm them in the help. Facts checked 2026-12-03.

A KSC deployment is only valuable if somebody notices what it reports and if
it survives hardware failure and upgrades. This module covers the monitoring
surface (dashboard, statuses, events, event selections, notifications,
reports), forwarding events to a SIEM via syslog, and the maintenance tasks
of the Administration Server: backup and restore with `klbackup`, moving the
server to new hardware, upgrades, and recurring health checks.

## Learning Objectives

- Read device and server statuses, the dashboard and the monitoring widgets and know which thresholds drive them.
- Explain event types and retention, build event selections and configure notifications.
- Create, schedule and deliver reports.
- Export events to a SIEM over syslog and verify reception.
- Back up and restore the Administration Server with the backup task and `klbackup`, protecting the backup password correctly.
- Move the Administration Server to new hardware, with or without changing its address (`klmover` on agents).
- Plan an upgrade and run periodic health checks, including the database size limit of SQL Server Express.

## Exam Mapping

No public exam code. The topics map to the monitoring, reporting and
maintenance chapters of Kaspersky's official KSC training
(<https://www.kaspersky.com/enterprise-security/training>).

| Training area | This module |
|---|---|
| Monitoring, events, notifications, reports | Key Concepts — Monitoring |
| SIEM integration | Key Concepts — SIEM |
| Backup, restore, migration, upgrade | Key Concepts — Maintenance |

## Key Concepts

### Monitoring surface

| Element | Purpose |
|---|---|
| **Device status** (OK / Warning / Critical) | Computed from conditions you can tune per group: real-time protection not running, databases outdated N days, not connected for N days, too many threats, not scanned for long, license expiring, reboot required… |
| **Dashboard (Web Console) / Monitoring tab (MMC)** | Widgets: protection status, update status, threat activity, deployment, license usage, Administration Server status |
| **Events** | Each managed application and the server generate events with a **severity**: Critical, Functional failure, Warning, Info. Stored in the database with limits. |
| **Event selections** | Saved queries over events (predefined: *Recent events*, *Critical events*, *Functional failures*, *Warnings*; custom by app, device group, time, event type) |
| **Notifications** | Per event type: email, SMS, run an executable/script, syslog/SIEM; can be configured at server level or in a policy |
| **Reports** | Templates (protection status, threats, errors, deployment, licenses, vulnerabilities…), scope by group, schedule, email delivery, export to PDF/HTML/XML (format list depends on console) |

```mermaid
flowchart LR
    KES["KES on devices"] -- "events via Network Agent" --> AS["Administration Server"]
    AS --> DB[("Database<br/>event store with limits")]
    AS --> SEL["Event selections"]
    AS --> REP["Reports (scheduled, emailed)"]
    AS --> NOT["Notifications<br/>email / script"]
    AS -- "syslog TCP/UDP/TLS" --> SIEM["SIEM / syslog collector"]
```

**Event storage limits.** Administration Server properties define how many
events are kept in total and per device, and how long each event type is kept.
Generous retention fills the database — fatal on SQL Server Express with its
10 GB limit ([TS-KSC-005](../../troubleshooting/kaspersky/TS-KSC-005-sql-express-database-full/README.md)). Long-term retention belongs in the SIEM.

### SIEM integration

- KSC can export events to SIEM systems using **Syslog** (RFC 5424 / RFC 3164 style messages) over UDP, TCP or TLS; some versions also offer CEF/LEEF formats for specific SIEMs — the available formats and whether they need an additional license depend on the version; check the help topic *Exporting events to SIEM systems*.
- Configure in Administration Server properties (*SIEM* / *Event export* section in the console; *Integration* in the Web Console): SIEM address, port, protocol, and which events (per application, per severity) to export.
- Prefer TCP or TLS for reliability; UDP silently drops under load.
- Test with a simple syslog listener first ([Receive-SyslogTestMessage.ps1](labs/ksc-lab-06-01-backup-monitoring-and-siem/scripts/Receive-SyslogTestMessage.ps1)), then point to the real SIEM.

### Backup and restore

| Method | What it backs up | Notes |
|---|---|---|
| **Backup of Administration Server data** task (created at install) | Database, server settings, certificate, encryption key data, shared folder contents optional | Scheduled; set a destination folder on another disk/host and a **backup password**. |
| **klbackup** utility (KSC installation folder) | Same data, run interactively or from the command line | Interactive wizard, or silent mode with `-path` (backup folder), `-use_ts` (timestamped subfolder), `-logfile` and `-password`. If `-password` is omitted, klbackup prompts for it. The backup includes the server certificate (`-cert_only` backs up only the certificate where supported). Syntax differs by version and edition: see the help topic *Data backup and recovery in silent mode*. |

Rules:

- The backup contains the server **certificate** and the private data needed by encryption recovery (Module 04). Without the certificate a restored server cannot be trusted by existing agents.
- Protect the backup password: type it at a prompt, store it in a password manager / vault, never in scripts or task descriptions. If you script klbackup, read the password with `Read-Host -AsSecureString` and pass it only at run time (the lab wrapper does this and warns that command-line arguments may be visible to local administrators while the process runs).
- Keep at least one copy off the Administration Server host.
- Test a restore on an isolated VM regularly.
- Restore is done with `klbackup` (restore mode) on a server with the **same or a later KSC version** (same or later patch) and a DBMS of the **same type** (same or later DBMS version) as the backup.

### Moving the Administration Server

```mermaid
flowchart TB
    A["1. Back up on old server<br/>(klbackup incl. certificate)"] --> B["2. Install same (or later) KSC version<br/>on new host + same DBMS type"]
    B --> C["3. Restore with klbackup"]
    C --> D{"Same name/IP?"}
    D -- "yes (DNS alias moved)" --> E["Agents reconnect automatically"]
    D -- "no" --> F["Before step 1: run klmover on agents<br/>via a task, or change the address in<br/>Network Agent policy / package"]
    E --> G["4. Verify, decommission old host"]
    F --> G
```

- **Easiest:** agents point to a DNS alias (for example `ksc.corp.example.com`). Move the alias to the new host; nothing changes on agents.
- **If the address changes:** use `klmover` on each device (it reconfigures the Administration Server address in Network Agent, for example `klmover -address <new server>`; other switches set ports, SSL, certificate — check the help) — typically distributed as a *Change Administration Server* task for Network Agent or a script, executed **while the old server is still reachable**.
- `klmover -dupfix` is also used to fix duplicated agent IDs after cloning.

### Upgrade path

1. Read the release notes: supported upgrade paths from your current version, DBMS support changes (for example, SQL Server 2025 support expected in KSC 15.1 Update 3), required Web Console version.
2. Back up with `klbackup`; snapshot the VM if possible.
3. Run the new KSC setup over the existing installation (in-place upgrade).
4. Upgrade the Web Console to the matching version, then **management/web plug-ins**.
5. Upgrade Network Agents (remote installation task with the new package) in waves.
6. Verify dashboard, tasks, policies, event export, backup task.

### Health checks

| Check | How | Threshold (lab) |
|---|---|---|
| Services running | `Get-Service kladminserver, klnagent` and Web Console service | Running |
| Database size | SQL query (lab script) | < 80 % of 10 GB on Express |
| Free disk on DB / shared folder drives | `Get-PSDrive` | > 20 % |
| Last successful backup | Backup task results; backup folder timestamps | < 24 h |
| Devices not connected for long | Status widget / report | < 5 % |
| Update download task | Last result | Successful < 4 h |
| License | License widget / expiry | > 30 days |
| Event export | SIEM shows recent KSC events | < 15 min old |

## Configuration Reference

| Setting | Lab value |
|---|---|
| Event storage | Max events in database: lower than default for Express (for example 200 000); per-device limit; Info events kept 7 days |
| Notification | Critical events and *Functional failure*: email to `soc@corp.example.com` via an SMTP relay if available (lab: skip email, use script notification to a log) |
| Report | *Protection status report* for Managed devices, weekly Monday 07:00, email |
| SIEM export | Syslog, TCP, `10.0.100.10:1514` (lab listener on DC01), Critical + Functional failure + Warning |
| Backup task | Daily 02:00, destination `\\DC01.corp.example.com\KSCBackup$`, keep 7 copies, password prompted at task creation |

## Verification Commands

| Where | Command / view | Proves |
|---|---|---|
| KSC01 | `.\Test-KscServerHealth.ps1` (lab) | Services, disk, database size vs Express limit, last backup age |
| KSC01 | `.\Backup-KscAdministrationServer.ps1 -WhatIf` | Wrapper resolves klbackup path and destination |
| DC01 | `.\Receive-SyslogTestMessage.ps1` | Syslog messages from KSC01 arrive |
| Console | Event selection *Critical events* | Recent critical events visible |
| Console | Backup task results | Last run successful |
| Client | `& "${env:ProgramFiles(x86)}\Kaspersky Lab\NetworkAgent\klnagchk.exe"` after a move | Agent connects to the new server |

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Server errors, events not saved, console slow | Database full (Express 10 GB), disk full | Reduce event retention, purge, move to full SQL — [TS-KSC-005](../../troubleshooting/kaspersky/TS-KSC-005-sql-express-database-full/README.md) |
| SIEM receives nothing | Wrong port/protocol, firewall, export not enabled for those events | Test with listener, check firewall on SIEM host, event selection for export |
| Restore fails | Different KSC version, wrong password, no certificate in backup | Install exact version; use the right password; back up with certificate |
| Agents disconnected after server move | Address changed, certificate changed | Restore certificate from backup; `klmover` or DNS alias |
| Reports empty | Wrong scope/group, events purged by retention | Adjust scope; retention |

## Knowledge Check

**Q1.** Which four event severities does KSC use?

<details><summary>Answer</summary>

Critical, Functional failure, Warning and Info.

</details>

**Q2.** Why should long-term event retention be in a SIEM rather than in the KSC database?

<details><summary>Answer</summary>

Events grow the database and slow the server; on SQL Server Express the 10 GB limit can be reached. A SIEM is designed for long-term storage and correlation.

</details>

**Q3.** Which transport should you choose for syslog export and why?

<details><summary>Answer</summary>

TCP or TLS: delivery is reliable (and with TLS confidential); UDP can silently drop messages.

</details>

**Q4.** Why must the Administration Server certificate be part of the backup?

<details><summary>Answer</summary>

Agents trust the server by its certificate. A restored server with a new certificate is not trusted by existing agents, which then need reconfiguration.

</details>

**Q5.** How should a script pass the klbackup password?

<details><summary>Answer</summary>

Read it at run time with `Read-Host -AsSecureString` (or from a vault), convert it only in memory to pass to klbackup, and never store it in the script, a task or a log.

</details>

**Q6.** The new server has a different name. What do you do on agents, and when?

<details><summary>Answer</summary>

Reconfigure the server address with `klmover` (or the *Change Administration Server* task / package settings) while the old server is still reachable, or avoid the problem with a DNS alias that you move to the new host.

</details>

**Q7.** In which order do you upgrade KSC components?

<details><summary>Answer</summary>

Backup → Administration Server → Web Console → management/web plug-ins → Network Agents in waves → verify.

</details>

**Q8.** Name three health checks you would automate.

<details><summary>Answer</summary>

Service state, database size versus limit, free disk space, last successful backup, update download task result, license expiry, devices not connected.

</details>

**Q9.** Can you restore a KSC 15.1 backup to a server where a newer KSC version is installed?

<details><summary>Answer</summary>

Yes. The KSC 15.1 help allows restoring to an Administration Server of the same or a later version (and the same or a later patch), provided the DBMS is of the same type and the same or a later version. Restoring to an older version is not supported.

</details>

## Labs

| Lab | Level | Description |
|---|---|---|
| [ksc-lab-06-01-backup-monitoring-and-siem](labs/ksc-lab-06-01-backup-monitoring-and-siem/README.md) | Fundamentals | Event retention for SQL Express, event selection and scheduled report, syslog SIEM export to a lab listener, klbackup wrapper with secure password prompt, health checks, restore drill and klmover re-pointing |
| [ksc-lab-06-02-device-status-notifications-and-maintenance](labs/ksc-lab-06-02-device-status-notifications-and-maintenance/README.md) | Intermediate | Device status conditions, email notifications and scheduled reports to a lab SMTP sink, dashboard widgets, Administration Server maintenance task and a KSC patch-update readiness checklist |
| [ksc-lab-06-03-disaster-recovery-and-incident-timeline](labs/ksc-lab-06-03-disaster-recovery-and-incident-timeline/README.md) | Advanced | Full Administration Server rebuild and klbackup restore matched against a backup manifest, agents reconnecting through the preserved certificate, three restore faults, and an incident timeline across the backup-restore gap from the SIEM copy |

Previous: [Module 05](../05-updates-vulnerabilities-and-patches/README.md).

### References

- Kaspersky Security Center 15.1 help (sections *Monitoring and reporting*, *Exporting events to SIEM systems*, *Backup copying and restoration of Administration Server data*, *Moving Administration Server to another device*, *klmover*): <https://support.kaspersky.com/KSC/15.1/en-US/>
- RFC 5424 — The Syslog Protocol: <https://www.rfc-editor.org/rfc/rfc5424>
- RFC 5425 — TLS Transport Mapping for Syslog: <https://www.rfc-editor.org/rfc/rfc5425>
- SQL Server editions and capacity limits: <https://learn.microsoft.com/sql/sql-server/editions-and-components-of-sql-server-2022>

## ملخص بالعربية

يوفر KSC حالة لكل جهاز (OK أو تحذير أو حرج) حسب شروط قابلة للضبط، ولوحة معلومات Dashboard، و**أحداث**
بأربع درجات: Critical و Functional failure و Warning و Info، و**Event selections** للاستعلام عنها،
و**تنبيهات** بالبريد أو تشغيل سكربت، و**تقارير** مجدولة. الاحتفاظ بالأحداث يملأ قاعدة البيانات، وهذا خطر
مع SQL Express المحدودة بـ 10 GB، لذا نرسل الأحداث إلى **SIEM** عبر Syslog ويفضل TCP أو TLS.

النسخ الاحتياطي يتم بمهمة *Backup of Administration Server data* أو الأداة **klbackup**، ويجب أن يشمل
**شهادة الخادم** لأن الوكلاء يثقون به عبرها. كلمة مرور النسخة تُقرأ عند التشغيل بـ `Read-Host -AsSecureString`
ولا تُخزن أبداً. الاستعادة تتم على الإصدار نفسه أو إصدار أحدث، وعلى نوع DBMS نفسه. لنقل الخادم نستخدم اسم DNS بديل Alias، أو الأداة **klmover**
على الوكلاء قبل إيقاف الخادم القديم. الترقية: نسخ احتياطي ثم الخادم ثم Web Console ثم الإضافات ثم الوكلاء.
ونجري فحوصات دورية للخدمات وحجم قاعدة البيانات والمساحة وآخر نسخة احتياطية وانتهاء الترخيص.
