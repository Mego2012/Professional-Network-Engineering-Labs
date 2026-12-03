# TS-KSC-005 — KSC errors and missing events: SQL Server Express database at 10 GB

| Item | Value |
|---|---|
| Domain | Endpoint security (Kaspersky Security Center) |
| Difficulty | Advanced |
| Systems | KSC01 (KSC 15.1, SQL Server Express instance `KSCSQL`, database `KAV`), 1,450 managed devices |
| Related lab | [ksc-lab-06-01-backup-monitoring-and-siem](../../../kaspersky/06-monitoring-reporting-and-maintenance/labs/ksc-lab-06-01-backup-monitoring-and-siem/README.md) |
| Validation status | Static review — not executed on a lab host |

## Scenario

```mermaid
flowchart LR
    DEV["1,450 devices<br/>KES + Network Agent"] -- "events (incl. Info)" --> AS["KSC01 Administration Server"]
    AS -- "INSERT events" --x DB[("KAV on SQL Express<br/>data 10,238 MB / limit 10,240 MB")]
    AS -. "no SIEM export" .-> SIEM["SIEM (not connected)"]
```

> **Ticket #KSC-2402 (Service desk):** "The Kaspersky console takes minutes to
> open, and the SOC says no detections have shown up since this morning even
> though a user reported a blocked file."

Background: in August, change CHG-2026-087 raised event retention ("keep events
for half a year for audits"); the device count grew from 600 to 1,450 since the
pilot. The database was never moved off SQL Server Express.

## Symptoms

| Works | Does not work |
|---|---|
| KES still protects devices locally; detections are blocked on endpoints | New events (detections, task results) do not appear in KSC |
| Agents connect intermittently | Console slow, operations time out; `kladminserver` restarts several times a day |
| Policies already on devices remain in force | Policy changes and new tasks are saved inconsistently or fail |
| SQL Server service runs | SQL error log: errors **1105** and **1827** ([broken/sqlserver-errorlog-excerpt.log](broken/sqlserver-errorlog-excerpt.log)) |

## Diagnostic Commands

1. **Server health** (lab script from Lab 06-01):

```text
PS C:\Lab> .\Test-KscServerHealth.ps1 | Where-Object Status -ne 'OK'
Check                    Status Detail
-----                    ------ ------
Database KAV (Express)   FAIL   data 10,238 MB = 100% of 10 GB limit; log 1,460 MB
```

2. **Database usage and growth source:** [fixed/Get-KscDatabaseUsage.ps1](fixed/Get-KscDatabaseUsage.ps1)

```text
Edition           : Express Edition (64-bit)
DataFileMB        : 10238.0
DataUsedMB        : 10221.4
LogFileMB         : 1460.0
ExpressLimitUsage : 100.0 % of 10240 MB (file size)

Largest 10 tables:
TableName             RowCnt  ReservedMB
...                   (event tables account for most of the reserved space)
```

3. **Windows Application log:** `Get-WinEvent -LogName Application -MaxEvents 50 | Where-Object ProviderName -match 'Kaspersky|MSSQL'` → database-full errors and unexpected service stops.
4. **KSC settings:** Administration Server properties → *Events repository*: 3,000,000 events, Info events kept 180 days ([broken/EventStorageSettings.json](broken/EventStorageSettings.json)).
5. **Rule out disk:** `Get-Volume` shows free space on D: — the limit is the edition, not the disk.

## Root Cause Analysis

SQL Server Express limits each database to 10,240 MB of data. The KSC database
grows mainly with stored events; retention was raised to 3 million events and
180 days of Info events while the fleet more than doubled. When the data file
reached the limit, SQL Server could not allocate pages (1105) or grow the file
(1827). The Administration Server cannot write events, task states or
configuration changes and restarts on persistent database errors. Endpoint
protection is unaffected; management and visibility are lost.

## Correction

**Immediate (same day):**

1. Back up first: `Backup-KscAdministrationServer.ps1 -NonInteractive -UseTimestamp` (Lab 06-01) to a disk with space.
2. In KSC (*Events repository*) reduce the maximum stored events (for example 400,000) and retention (Info 7 days, Warning 30, Critical 90). The Administration Server purges excess events itself — do **not** delete rows directly in the database.
3. Enable **SIEM export** (syslog over TCP) for Critical, Functional failure and Warning events so long-term retention moves to the SIEM.
4. Restart `kladminserver` if it is stopped; re-run `Get-KscDatabaseUsage.ps1` until `DataUsedMB` falls clearly below the limit (the file keeps its size; free space inside is reused).

**Permanent (planned change CHG-2026-140):**

5. Migrate to a full SQL Server edition: back up with `klbackup` (with certificate) → install the **same** KSC build pointing to the new SQL Server → restore with `klbackup`. Agents are unaffected if the server name stays the same.
6. Schedule `Test-KscServerHealth.ps1` daily with WARN at 80 % of the Express limit until the migration is done.

Target settings: [fixed/EventStorageSettings.json](fixed/EventStorageSettings.json).

## Verification

- `Get-KscDatabaseUsage.ps1` → `DataUsedMB` around 3 GB after purge; warning gone.
- New detection from a test client (EICAR) appears in *Critical events* within a minute and in the SIEM.
- No new 1105/1827 errors in the SQL error log; `kladminserver` uptime stable for 24 h.
- Console opens normally; task results update.
- After migration: `Test-KscServerHealth.ps1` reports the full SQL edition and OK.

## Lessons Learned

- SQL Server Express is for pilots and small sites; size the database by **event retention × device count**, not by device count alone.
- Long-term event retention belongs in a SIEM; keep KSC retention short.
- Monitor database size against the edition limit with an early warning; this incident was predictable weeks ahead.
- Changes to retention settings need capacity review (CHG-2026-087 had none).
- Never manipulate the KSC database directly; use KSC settings and supported backup/restore for migrations.
