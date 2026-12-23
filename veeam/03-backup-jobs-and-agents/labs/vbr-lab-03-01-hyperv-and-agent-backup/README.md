# Lab 03-01 — Hyper-V VM Backup with Application-Aware Processing, Veeam Agent and Backup Copy

**Scope:** Exam — VMCE+ (VBR v13). Also valid for v12 (legacy VMCE v12).

| Item | Value |
|---|---|
| Lab ID | `vbr-lab-03-01-hyperv-and-agent-backup` |
| Track / Module | Veeam — [03 Backup Jobs and Agents](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — application-aware VM backup, agents, encryption and backup copy together |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | Hyper-V (nested), VMware Workstation, GNS3 (via tools/gns3_lab.py) |
| Requirements | VBR v13 (Community Edition or free trial); objects from labs 01-01 and 02-01; Windows Server evaluation (180-day, free) |
| Exam mapping | VMCE+ — backup jobs, application-aware processing, agents, backup copy, encryption |
| Validation status | Static review — scripts written against the Veeam PowerShell reference, not executed |

## 1. Objective

- Put nested VMs on the lab segment and prepare a least-privilege guest processing account.
- Create Hyper-V backup job `BJ-HV-AAP` with PowerShell; enable application-aware processing, indexing (FS01 only) and AES-256 encryption in the console.
- Protect `SRV-PHY01` with Veeam Agent for Microsoft Windows through an AD-based protection group and an agent backup job managed by the backup server.
- Create immediate backup copy job `BCJ-TO-HARDENED` to the hardened repository (3-2-1).
- Report job results with PowerShell and diagnose VSS and credential faults.

## 2. Scenario

Corp's application server APP01 runs a small SQL Server Express database and
FS01 is the departmental file server — both are VMs on HV01. SRV-PHY01 is a
"physical" print/scan server that cannot be virtualised. The backup policy
requires application-consistent nightly backups, encryption at rest, file
search for FS01, and a second immutable copy.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| VBR01 | Backup server, `LAB-REPO-01` | Windows Server 2025 + VBR (labs 01-01, 02-01) | 4 / 8 GB | 1 |
| HV01 | Hyper-V host, on-host proxy | Windows Server 2025 Datacenter, Hyper-V | 4 / 12 GB | 1 |
| APP01 (nested on HV01) | Application VM (SQL Server Express optional) | Windows Server 2025, domain member | 2 / 2 GB | 1 |
| FS01 (nested on HV01) | File server VM | Windows Server 2025 Core, domain member | 1 / 1 GB | 1 |
| SRV-PHY01 | "Physical" server with Veeam Agent | Windows Server 2025, domain member | 2 / 2 GB | 1 |
| LNXREPO01 | Hardened repository `HARDENED-01` (lab 02-01) | Ubuntu Server 24.04 | 2 / 4 GB | 1 |
| DC01 | AD DS / DNS | Windows Server 2025 | 2 / 4 GB | 1 |
| LAB-SW | Lab segment | Hyper-V private virtual switch | — | 1 |

## 4. Topology

```mermaid
flowchart LR
    subgraph SEG["LAB-SW — 10.0.100.0/24"]
        DC01["DC01 10.0.100.10"]
        PHY["SRV-PHY01 10.0.100.21<br/>Veeam Agent for Windows"]
        VBR01["VBR01 10.0.100.40<br/>LAB-REPO-01 (ReFS)"]
        HV01["HV01 10.0.100.41<br/>on-host proxy"]
        REPO["LNXREPO01 10.0.100.45<br/>HARDENED-01"]
    end
    subgraph NEST["HV01 NESTED-SW (external, bound to HV01 Ethernet)"]
        APP01["APP01 10.0.100.51"]
        FS01["FS01 10.0.100.52"]
    end
    HV01 --- NEST
    HV01 == "BJ-HV-AAP data" ==> VBR01
    PHY == "agent job data" ==> VBR01
    VBR01 == "BCJ-TO-HARDENED<br/>immediate copy" ==> REPO
    VBR01 -. "AAP runtime: SMB 445 / RPC" .-> APP01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| SRV-PHY01 | Ethernet | 10.0.100.21/24 | 10.0.100.1 | 10.0.100.10 |
| VBR01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |
| HV01 | Ethernet (vEthernet NESTED-SW after switch change) | 10.0.100.41/24 | 10.0.100.1 | 10.0.100.10 |
| LNXREPO01 | eth0 | 10.0.100.45/24 | 10.0.100.1 | 10.0.100.10 |
| APP01 | Ethernet (nested) | 10.0.100.51/24 | 10.0.100.1 | 10.0.100.10 |
| FS01 | Ethernet (nested) | 10.0.100.52/24 | 10.0.100.1 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — single untagged segment. Nested VMs reach LAB-SW through HV01's external switch; on the physical host enable MAC address spoofing on HV01's network adapter (`Set-VMNetworkAdapter -VMName HV01 -MacAddressSpoofing On`).

## 7. Configuration Files

| Script | Runs on | Purpose |
|---|---|---|
| [scripts/New-VbrLabHvBackupJob.ps1](scripts/New-VbrLabHvBackupJob.ps1) | VBR01 | Create `BJ-HV-AAP`, daily 22:00 schedule, optional encryption key from a secure prompt |
| [scripts/Test-GuestVssReadiness.ps1](scripts/Test-GuestVssReadiness.ps1) | APP01, FS01, SRV-PHY01 | VSS services/writers, guest account membership, free space, SMB rule |
| [scripts/Get-VbrJobReport.ps1](scripts/Get-VbrJobReport.ps1) | VBR01 | Last sessions of all jobs, agent jobs and protection groups |

## 8. Implementation Steps

**Task 1 — Bring nested VMs onto the lab segment.** On the physical host:
`Set-VMNetworkAdapter -VMName HV01 -MacAddressSpoofing On`. On HV01 convert
the switch: `Set-VMSwitch -Name NESTED-SW -NetAdapterName Ethernet -AllowManagementOS $true`.
Give APP01/FS01 the addresses from section 5 and join them to `corp.example.com`.

**Task 2 — Guest processing account.** On DC01:

```powershell
New-ADUser -Name 'svc-vbr-guest' -SamAccountName 'svc-vbr-guest' -Path 'OU=Service Accounts,DC=corp,DC=example,DC=com' `
    -AccountPassword (Read-Host -AsSecureString 'svc-vbr-guest password') -Enabled $true
New-ADGroup -Name 'GG-VBR-GuestAdmins' -GroupScope Global -Path 'OU=Groups,DC=corp,DC=example,DC=com'
Add-ADGroupMember -Identity 'GG-VBR-GuestAdmins' -Members 'svc-vbr-guest'
```

Add `GG-VBR-GuestAdmins` to the local Administrators of APP01, FS01 and
SRV-PHY01 (Group Policy *Restricted Groups* / *Local Users and Groups*
preference, or `Add-LocalGroupMember`). On APP01 with SQL Express, grant
`CORP\svc-vbr-guest` the `sysadmin` role. Run
`.\Test-GuestVssReadiness.ps1` inside each machine — all checks `True`.

**Task 3 — Create the job.** On VBR01:

```powershell
.\New-VbrLabHvBackupJob.ps1 -WhatIf
.\New-VbrLabHvBackupJob.ps1 -CreateEncryptionKey -Verbose
```

**Task 4 — Job settings in the console** (*Home → Jobs → BJ-HV-AAP → Edit*):

1. *Storage*: retention **14 days**; *Advanced → Backup*: synthetic full Saturday;
   *Advanced → Storage*: **Enable backup file encryption** and select the key
   created in Task 3; *Advanced → Maintenance*: health check monthly.
2. *Guest Processing*: **Enable application-aware processing**, guest OS
   credentials `CORP\svc-vbr-guest` (add to Credentials Manager), *Test Now* →
   all green. *Applications → APP01 → SQL*: **Backup logs periodically every
   15 minutes**, retain logs until the corresponding image-level backup is deleted.
3. *Guest Processing*: **Enable guest file system indexing** → *Edit → FS01
   only* (APP01: disable indexing).
4. Run the job (*Start*). Second run should show RCT incremental processing.

**Task 5 — Veeam Agent for SRV-PHY01.**

1. On DC01 create OU `OU=Agent Servers,DC=corp,DC=example,DC=com` and move SRV-PHY01 into it.
2. Console: *Inventory → Physical Infrastructure → Create Protection Group → Microsoft
   Active Directory objects*: name `PG-AGENT-SERVERS`, the OU above, credentials
   `CORP\svc-vbr-guest`, *Install backup agent* enabled, rescan daily.
3. Run *Rescan*; the agent is deployed and the machine appears as managed.
4. *Home → Backup Job → Windows computer*: type **Server**, mode **Managed by
   backup server**, source `PG-AGENT-SERVERS`, backup mode **Entire computer**,
   repository `LAB-REPO-01`, retention 14 days, application-aware processing
   with `CORP\svc-vbr-guest`, schedule 23:00. Name `AJ-SERVERS`. Run it.
5. Create recovery media from the agent on SRV-PHY01 (*Veeam Agent → Create Recovery
   Media*) and store the ISO with the DR documentation.

**Task 6 — Backup copy to the hardened repository.** *Home → Backup Copy →
Image-level backup*: name `BCJ-TO-HARDENED`, **Immediate copy**, include
transaction log backups, sources `BJ-HV-AAP` and `AJ-SERVERS`, target
`HARDENED-01`, retention 14 days, GFS weekly 4 / monthly 3, encryption with the
same key policy. The copy starts as soon as new restore points exist.

**Task 7 — Report.** `.\Get-VbrJobReport.ps1 -Hours 24 -Verbose | Format-Table`.

## 9. Verification

| Check | Proves |
|---|---|
| `.\Get-VbrJobReport.ps1` | `BJ-HV-AAP`, `AJ-SERVERS`, `BCJ-TO-HARDENED` all `Success` |
| Job session details for APP01 | "Application-aware processing" succeeded; SQL log backup sessions every 15 min |
| `Get-VBRRestorePoint -Backup (Get-VBRBackup -Name 'BJ-HV-AAP')` | Restore points for APP01 and FS01 |
| Console *Home → Backups → Disk (Encrypted)* | Backup shown with a key icon (encrypted) |
| Console *Home → Backups → Disk (Copy)* | `BCJ-TO-HARDENED` restore points on `HARDENED-01` |
| On SRV-PHY01: Veeam Agent tray / control panel | Last backup successful, managed by VBR01 |

## 10. Expected Output

Representative output.

```text
PS C:\Lab> .\Get-VbrJobReport.ps1 | Format-Table -AutoSize

JobName            Result  Start               End                 Minutes
-------            ------  -----               ---                 -------
BCJ-TO-HARDENED    Success 2026-12-03 23:21:05 2026-12-03 23:26:44     5.7
AJ-SERVERS         Success 2026-12-03 23:00:02 2026-12-03 23:19:30    19.5
BJ-HV-AAP          Success 2026-12-03 22:00:04 2026-12-03 22:11:58    11.9
```

Session log lines for APP01 (console, representative wording):

```text
Queued for processing at 03.12.2026 22:00:05
Required backup infrastructure resources have been assigned
Preparing guest for hot backup
Using backup proxy hv01.corp.example.com for disk processing [hvonhost]
Creating checkpoint
Releasing guest
Changed block tracking (RCT) is used
Truncating SQL Server transaction logs
Processing finished at 03.12.2026 22:07:41
```

```text
PS C:\> .\Test-GuestVssReadiness.ps1 | Format-Table -AutoSize   # on APP01
Check       Item                   OK   Detail
-----       ----                   --   ------
Service     VSS                    True Stopped / Manual
Service     swprv                  True Stopped / Manual
VSS writer  SqlServerWriter        True Stable / No error
VSS writer  System Writer          True Stable / No error
Local admin CORP\svc-vbr-guest | CORP\GG-VBR-GuestAdmins True APP01\Administrator; CORP\Domain Admins; CORP\GG-VBR-GuestAdmins
...
```

## 11. Troubleshooting Scenarios

### Fault A — Wrong guest credentials

- **Break it:** in the job, override APP01 to use `CORP\svc-vbr-hv` (not admin in guests).
- **Symptoms:** job ends *Warning* (or *Failed* with "Require successful processing"): guest processing cannot connect to APP01 / access denied; the backup is crash-consistent; SQL logs not truncated.
- **Diagnose:** *Guest Processing → Test Now* fails on APP01; `Test-GuestVssReadiness.ps1 -GuestAccount CORP\svc-vbr-hv` on APP01 → Local admin `False`.
- **Root cause:** runtime process deployment needs admin rights in the guest (ADMIN$ + service install).
- **Fix:** remove the override so `CORP\svc-vbr-guest` is used; re-test. See [TS-VBR-002](../../../../troubleshooting/veeam/TS-VBR-002-application-aware-processing-vss-failure/README.md).

### Fault B — VSS writer in failed state

- **Break it:** on APP01 stop SQL Server VSS Writer (`Stop-Service SQLWriter`) and set it to Disabled.
- **Symptoms:** "Failed to prepare guest for hot backup", SqlServerWriter missing from writer list.
- **Diagnose:** `vssadmin list writers` (no SqlServerWriter); `Test-GuestVssReadiness.ps1`; Application event log VSS errors.
- **Root cause:** the writer responsible for SQL Server is not running, so VSS cannot freeze the databases.
- **Fix:** `Set-Service SQLWriter -StartupType Automatic; Start-Service SQLWriter`; rerun the job.

### Fault C — Agent not deployed

- **Break it:** on SRV-PHY01 `Disable-NetFirewallRule -Name FPS-SMB-In-TCP`, uninstall the agent, rescan `PG-AGENT-SERVERS`.
- **Symptoms:** rescan ends with warning; computer shown as *not installed* / unavailable.
- **Diagnose:** rescan session log; `Test-NetConnection srv-phy01 -Port 445` from VBR01 → `False`.
- **Fix:** enable the rule (allow 445 from 10.0.100.40), rescan.

## 12. Final Solution

- Job `BJ-HV-AAP` (APP01, FS01 → `LAB-REPO-01`, 14 days, weekly synthetic full, AAP with `CORP\svc-vbr-guest`, SQL log backup 15 min, indexing on FS01, AES-256 encryption, daily 22:00) — [New-VbrLabHvBackupJob.ps1](scripts/New-VbrLabHvBackupJob.ps1) plus console settings in Task 4.
- Protection group `PG-AGENT-SERVERS` and agent job `AJ-SERVERS` (entire computer, managed by backup server, 23:00).
- Backup copy `BCJ-TO-HARDENED` (immediate, with logs, to `HARDENED-01`, GFS 4W/3M).
- Readiness and reporting — [Test-GuestVssReadiness.ps1](scripts/Test-GuestVssReadiness.ps1), [Get-VbrJobReport.ps1](scripts/Get-VbrJobReport.ps1).

## 13. Lessons Learned

- Application consistency depends on guest credentials **and** healthy VSS writers — test both before the first scheduled run.
- Use container/AD-based selection (hosts, OUs) so new machines are protected automatically.
- Index only where file search is needed; it adds time and catalog space.
- Agent jobs managed by the backup server suit servers; policies suit laptops.
- Encryption without a password-recovery plan is a time bomb (Enterprise Manager key protection / KMS, vault entry, hint).
- A backup copy job to different storage with its own retention is how 3-2-1 is implemented in practice.

> **ملاحظة:** نجاح المهمة بحالة Warning قد يعني أن النسخة crash-consistent فقط؛ راجع سجل المعالجة الواعية بالتطبيقات دائماً.

## 14. Cleanup and Reset

1. Keep `BJ-HV-AAP`, `AJ-SERVERS` and `BCJ-TO-HARDENED` for module 04 restore labs.
2. Otherwise disable the jobs, delete them and their backups (copies on `HARDENED-01` stay until immutability expires), remove `PG-AGENT-SERVERS` and uninstall the agent from SRV-PHY01.
3. Remove the encryption key only after no backup uses it; keep the password in the vault entry until then.
4. Remove `CORP\svc-vbr-guest` from local Administrators on APP01/FS01 if you do not continue.
