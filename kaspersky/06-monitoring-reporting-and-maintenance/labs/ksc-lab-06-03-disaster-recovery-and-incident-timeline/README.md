# Lab 06-03 — Administration Server Disaster Recovery with klbackup and an Incident Timeline Across the Restore Gap

**Scope:** Modern — KSC 15.1 for Windows, SQL Server Express, `klbackup` (help topics *Backup and restoration of Administration Server data* and *Data backup and recovery in interactive mode*). klbackup restores data only onto the **same** KSC version; the backup contains the Administration Server certificate. Confirm both statements for your build in the help: <https://support.kaspersky.com/KSC/15.1/en-US/>.

| Item | Value |
|---|---|
| Lab ID | `ksc-lab-06-03-disaster-recovery-and-incident-timeline` |
| Track / Module | Kaspersky — [06 Monitoring, Reporting and Maintenance](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — full server rebuild and restore, three restore faults, incident reconstruction |
| Difficulty | Expert |
| Estimated time | 240 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | KSC 15.1 (same build as the backup) + KES for Windows with a learner-obtained Kaspersky trial licence; SQL Server Express (free); Windows Server and Windows 11 evaluations (free); Cisco IOSv — details in section 3 |
| Exam mapping | Kaspersky official KSC administration training — backup/restore, monitoring and event export (no public exam code) |
| Validation status | Static review — scripts reviewed, not executed against a real KSC installation |

## 1. Objective

- Write a restore manifest with every backup (name, FQDN, address, KSC build, SQL version, service account, certificate thumbprint).
- Rebuild a lost Administration Server so that it matches the manifest, restore it with `klbackup`, and prove that agents reconnect **without** touching them.
- Diagnose three restore faults: wrong KSC build, different server name, and a "rebuild without restore" that created a new certificate.
- Reconstruct the timeline of a detection that happened between the last backup and the failure, from the SIEM copy of the events.
- Write the disaster-recovery runbook with measured recovery time and data-loss window.

## 2. Scenario

At 14:10 the KSC01 VM is lost (storage corruption). The last scheduled backup
ran at 02:00, the SIEM export from Lab 06-01 kept running all day. At 11:37 a
detection on CL01 had been raised; the SOC asks for its full timeline, but the
restored KSC database will not contain it. Management asks two questions after
the incident: *how long did recovery take* and *what did we lose*.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Router between segments | Cisco IOSv 15.9 | 1 |
| DC01 | DC, DNS, backup share `KSCBackup$`, lab syslog receiver | Windows Server 2022/2025 | 1 |
| KSC01 | Original server, then a **new** VM with the same name and address | Windows Server 2022/2025 Desktop Experience | 1 (+1 rebuild) |
| CL01, CL02 | Managed clients with KES | Windows 11 Enterprise | 2 |
| LAB-SW, LAB-CL | Segment switches | Hyper-V private virtual switch | 2 |

Software and licences: the KSC 15.1 distribution of **exactly the build** that
is installed on KSC01 (keep the installer with the backups), KES for Windows,
your own Kaspersky **trial licence** (the restored server keeps the licence
information from the backup; re-add your key only if the console asks for it),
SQL Server Express of the same or a newer supported version, Windows
evaluations (free).

## 4. Topology

```mermaid
flowchart LR
    subgraph SRV["LAB-SW servers 10.0.100.0/24"]
        DC01["DC01 10.0.100.10<br/>\\DC01\KSCBackup$ + manifest<br/>syslog receiver TCP 1514 -> siem.log"]
        KSC01["KSC01 10.0.100.20<br/>rebuilt VM, same name, IP, build<br/>klbackup restore"]
    end
    R1["R1 IOSv<br/>Gi0/0 10.0.100.1<br/>Gi0/1 10.0.10.1"]
    subgraph CLI["LAB-CL clients 10.0.10.0/24"]
        CL01["CL01 .51 incident device"]
        CL02["CL02 .52"]
    end
    SRV ---|"Gi0/0"| R1
    R1 ---|"Gi0/1"| CLI
    KSC01 -. "syslog TCP 1514 (SIEM export)" .-> DC01
    CL01 -. "TCP 13000 reconnect after restore" .-> KSC01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| R1 | GigabitEthernet0/0 | 10.0.100.1/24 | — | — | Server segment |
| R1 | GigabitEthernet0/1 | 10.0.10.1/24 | — | — | Client segment |
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 | DC, DNS, backup share, syslog receiver |
| KSC01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10 | Administration Server (original and rebuild) |
| CL01 | Ethernet | 10.0.10.51/24 | 10.0.10.1 | 10.0.100.10 | Incident device |
| CL02 | Ethernet | 10.0.10.52/24 | 10.0.10.1 | 10.0.100.10 | Managed client |

## 6. VLAN Table

Not applicable — two untagged virtual switches routed by R1 (VLAN 100 SERVERS and VLAN 10 USERS in a physical design).

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | Routing between the segments |
| [scripts/New-KscBackupManifest.ps1](scripts/New-KscBackupManifest.ps1) | KSC01 (original) | JSON manifest next to the backup: name, FQDN, IPv4, KSC build, SQL version, service account, certificate thumbprint (no secrets) |
| [scripts/Test-KscRestoreReadiness.ps1](scripts/Test-KscRestoreReadiness.ps1) | KSC01 (rebuild) | Compares the rebuild with the manifest; `-AfterRestore` adds certificate and service checks |
| [scripts/Export-KscIncidentTimeline.ps1](scripts/Export-KscIncidentTimeline.ps1) | DC01 or admin PC | Merges KSC event CSV and SIEM syslog copy into one timeline, flags events in the backup-restore gap |

Scripts from Lab 06-01 are reused: `Backup-KscAdministrationServer.ps1` (backup
with the password typed at klbackup's prompt) and `Receive-SyslogTestMessage.ps1`
(SIEM receiver).

## 8. Implementation Steps

### Task 1 — Backup with manifest (before the disaster)

1. On DC01 start the SIEM receiver with a file: `.\Receive-SyslogTestMessage.ps1 -Protocol TCP -Port 1514 -OpenFirewall -DurationSeconds 36000 -MaxMessages 100000 -OutFile C:\IR\siem.log` (create `C:\IR` first). SIEM export on KSC01 as configured in Lab 06-01.
2. On KSC01 take a backup to the share and write the manifest into the same folder:

```powershell
.\Backup-KscAdministrationServer.ps1 -NonInteractive -Destination '\\DC01.corp.example.com\KSCBackup$' -UseTimestamp
$last = Get-ChildItem '\\DC01.corp.example.com\KSCBackup$' -Directory | Sort-Object LastWriteTime | Select-Object -Last 1
.\New-KscBackupManifest.ps1 -BackupPath $last.FullName
```

3. Copy the KSC 15.1 installer of the installed build to `\\DC01\KSCBackup$\installer\`. Note the backup time (= **BackupTime**).

### Task 2 — Events after the backup, then the disaster

1. On CL01 run `New-KesDetectionTest.ps1 -Test Eicar` (Lab 04-01). Confirm the event in KSC and a line in `C:\IR\siem.log`.
2. Create a small change in KSC as well (for example a new tag on CL02) — it will be lost, which you will document.
3. Note the time, then "lose" KSC01: turn the VM off and **never start it again** in this lab (keep it only for Cleanup). Start a stopwatch: recovery time begins.

### Task 3 — Rebuild to match the manifest

1. New VM: Windows Server, name `KSC01`, IP 10.0.100.20. On DC01 reset the old computer account (*Active Directory Users and Computers → KSC01 → Reset Account*), then join the new VM: `Add-Computer -DomainName corp.example.com -Credential (Get-Credential CORP\Administrator) -Restart`.
2. Data disk `D:`, SQL Server Express instance `KSCSQL` (same or newer supported version), service account `CORP\svc-ksc` with the same database rights.
3. Install KSC 15.1 **from the saved installer** (same build), same database name and shared folder path as in Lab 01-01.
4. Compare with the manifest before restoring:

```powershell
.\Test-KscRestoreReadiness.ps1 -ManifestPath '\\DC01.corp.example.com\KSCBackup$\<folder>\kscbackup-manifest.json' | Format-Table -AutoSize
```

Every row except `CertificateThumbprint` (not checked yet) must be `MATCH`.

### Task 4 — Restore

1. Copy the backup folder locally (`D:\Restore`). Run `klbackup` interactively (`Backup-KscAdministrationServer.ps1` without parameters starts the wizard), choose **Restore**, the folder, and type the backup password from your password manager.
2. After klbackup finishes, check:

```powershell
.\Test-KscRestoreReadiness.ps1 -ManifestPath D:\Restore\kscbackup-manifest.json -AfterRestore | Format-Table -AutoSize
```

`CertificateThumbprint MATCH` and `kladminserver / TCP 13000 MATCH`.
3. Open the console: groups, policies and tasks as at BackupTime. Do **not** run klmover on clients. Wait one synchronization interval (or restart `klnagent` on CL01 to speed up) and check that CL01 and CL02 are connected. Stop the stopwatch: this is the measured **recovery time**.

### Task 5 — Incident timeline across the gap

1. In KSC export the event selection *KES detections last 24 h* (Lab 06-01) to CSV (`C:\IR\ksc-events.csv`). Note the column names of your export (language-dependent).
2. Build the timeline:

```powershell
.\Export-KscIncidentTimeline.ps1 -KscCsv C:\IR\ksc-events.csv -SyslogFile C:\IR\siem.log -Device CL01 `
    -From '<today> 00:00' -To '<now>' -BackupTime '<BackupTime>' -RestoreTime '<restore end>' `
    -TimeColumn '<time column>' -DeviceColumn '<device column>' -EventColumn '<event column>' `
    -OutFile C:\IR\timeline-CL01.csv | Format-Table Time, Source, Event, Gap -AutoSize
```

3. The 11:37-style detection from Task 2 appears only from `SIEM` and is flagged `between backup and restore`.
4. Write the incident note: timeline, data-loss window (BackupTime → failure), lost configuration changes (the CL02 tag), recovery time, and an improvement (for example backup every 4 hours, or SIEM as system of record for events).

## 9. Verification

| Command / view (where) | Proves |
|---|---|
| `kscbackup-manifest.json` in each backup folder | Restore requirements recorded with every backup |
| `Test-KscRestoreReadiness.ps1` before restore | Name, FQDN, IP, KSC build, SQL version and account match |
| `Test-KscRestoreReadiness.ps1 -AfterRestore` | Certificate thumbprint identical; server running and listening on 13000 |
| Console after restore | Groups, policies, tasks present; CL01/CL02 connected without klmover |
| `klnagchk.exe` on CL01 | Connection to `KSC01.corp.example.com` OK |
| `timeline-CL01.csv` | Detection in the gap present from the SIEM source |
| Incident note | Recovery time and data-loss window measured |

## 10. Expected Output

Representative output; values differ.

```text
PS C:\Lab> .\Test-KscRestoreReadiness.ps1 -ManifestPath D:\Restore\kscbackup-manifest.json -AfterRestore | Format-Table Check, Status, Actual -AutoSize
Check                     Status Actual
-----                     ------ ------
ComputerName              MATCH  KSC01
Fqdn                      MATCH  KSC01.corp.example.com
IPv4                      MATCH  10.0.100.20
KscVersion                MATCH  15.1.0.xxxxx
SqlVersion                MATCH  16.0.xxxx.x Express Edition (64-bit)
ServiceAccount            MATCH  CORP\svc-ksc
CertificateThumbprint     MATCH  3F2A...9C1D
kladminserver / TCP 13000 MATCH  Running / listening
```

```text
Time                Source Event                                              Gap
----                ------ -----                                              ---
2026-12-23 01:58:12 KSC    Object detected                                    
2026-12-23 11:37:40 SIEM   ... KSC01 ... CL01 ... Object detected ... EICAR... between backup and restore
2026-12-23 11:37:41 SIEM   ... CL01 ... Object deleted ...                    between backup and restore
```

## 11. Troubleshooting Scenarios

### Fault A — Restore onto an older KSC build or a different DBMS type

- **Break it:** Install an older 15.x build (or a different DBMS type) on the rebuild, or pretend: compare a manifest with an edited, lower `KscVersion`.
- **Symptoms:** `KscVersion OLDER (not supported)` (or `DIFFERENT` when a version string cannot be parsed); klbackup refuses or the restored server does not start correctly.
- **Diagnose:** Manifest comparison; klbackup log; Application event log on KSC01.
- **Root cause:** The KSC 15.1 help supports restore only onto the same or a later Administration Server version (same or later patch) with a DBMS of the same type and the same or later version; an older build or another DBMS type is not supported.
- **Fix:** Reinstall the exact (or a later) build from the saved installer on the same DBMS type, restore, then upgrade with the normal update procedure (Lab 06-02). Keep the installer with the backups.

### Fault B — Rebuilt under a different name

- **Break it:** Rebuild as `KSC01-NEW` with 10.0.100.21 and restore.
- **Symptoms:** Restore succeeds, console works, but agents stay *not connected*: they still look for `KSC01.corp.example.com`.
- **Diagnose:** `ComputerName`/`Fqdn`/`IPv4 DIFFERENT`; on CL01 `Get-KscAgentConnectivityReport.ps1` (Lab 02-03) shows the old server name.
- **Root cause:** Agents store the server address chosen at installation.
- **Fix:** Preferred: rebuild with the original name and address. Otherwise reconnect every agent with `klmover -address <new name>` — impossible at scale without access to every device. Lesson: use a stable FQDN or alias from day one.

### Fault C — "Rebuild without restore" creates a new certificate

- **Break it:** On the rebuild, skip klbackup and recreate groups and policies by hand.
- **Symptoms:** Agents do not connect although name, address and port are correct; `CertificateThumbprint DIFFERENT`.
- **Diagnose:** `Test-KscRestoreReadiness.ps1 -AfterRestore`; klnagchk on CL01 reports a connection/certificate error.
- **Root cause:** A fresh installation generates a new certificate; agents trust only the one they know.
- **Fix:** Restore the backup (it contains the certificate). Without a backup, every agent needs `klmover -address KSC01.corp.example.com -cert <new klserver.cer>` or reinstallation — the reason backups must include the certificate.

## 12. Final Solution

- Each backup on `\\DC01\KSCBackup$` has a manifest and the matching KSC installer is stored with the backups.
- KSC01 rebuilt with the same name, address, KSC build, SQL instance and service account; restored with klbackup including the certificate; agents reconnected without changes.
- Incident timeline for CL01 reconstructed from the SIEM copy for the backup-restore gap.
- Runbook records the measured recovery time, the data-loss window and the improvements.
- R1 routes the segments ([R1.cfg](configs/final/R1.cfg)).

## 13. Lessons Learned

- A restore needs more than the backup file: the same KSC build, the same name/address, the backup password and the service account rights. Record them with every backup.
- The certificate is what makes a restore invisible to agents.
- The KSC database loses events after the last backup; an external SIEM copy closes the gap.
- Measure recovery time in a drill; the first real restore is the wrong time to learn it.

## 14. Cleanup and Reset

1. Keep the rebuilt KSC01 as the lab server, or delete it and restore the original VM: power off the rebuild, delete it, start the original KSC01 (only after the rebuild is gone — two servers with the same name and certificate must never run together).
2. Stop the syslog receiver on DC01 (its firewall rule is removed); delete `C:\IR` and `D:\Restore` when the incident note is written.
3. Delete test backups that are no longer needed from `\\DC01\KSCBackup$`, keeping at least one with its manifest.
4. If you practised Fault B, delete `KSC01-NEW` and its computer account and DNS record; restore CL01's agent address with `klmover -address KSC01.corp.example.com` if you changed it.
