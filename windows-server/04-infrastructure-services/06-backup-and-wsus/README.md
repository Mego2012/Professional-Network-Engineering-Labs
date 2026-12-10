# 04-06 — Windows Server Backup and WSUS

**Scope:** Modern — Windows Server 2022/2025; AZ-802 skill area "Manage Windows Server updates and disaster recovery (backup, update management)"; Legacy MCSA mapping: 70-740 (Maintain server installations — WSUS, Windows Server Backup).

| Technology | Status (checked 2026-12-01) |
|---|---|
| Windows Server Backup (`wbadmin`, WindowsServerBackup module) | Current, in-box, basic; enterprise backup products or **Azure Backup (MARS/MABS)** for scale |
| WSUS | **Deprecated** — Microsoft announced in September 2024 that WSUS is no longer actively developed (no new features), but it remains supported, still ships in Windows Server 2025 and continues to publish updates |
| Azure Update Manager | **Modern alternative** for servers (Azure VMs and Azure Arc-enabled on-premises servers): assessment, scheduled patching, maintenance configurations |
| Windows Autopatch / Intune | Modern alternative for Windows clients |

## Learning Objectives

- Back up and restore files, volumes, system state and bare-metal recovery images with Windows Server Backup and `wbadmin`.
- Explain backup target rules (dedicated disk vs volume vs network share, version retention, critical volumes).
- Perform a non-authoritative and an authoritative AD restore conceptually (DSRM, `ntdsutil`).
- Deploy WSUS (WID or SQL), choose products/classifications/languages, and run synchronizations.
- Organise computers in groups with server-side or client-side targeting, approve updates manually and with automatic approval rules.
- Configure Windows Update clients by GPO and verify reporting; maintain WSUS (cleanup, IIS app pool).
- Describe the WSUS deprecation and plan a migration to Azure Update Manager (servers) and Autopatch/Intune (clients).

## Exam Mapping

| Track | Area | Notes |
|---|---|---|
| Legacy — MCSA 70-740 (retired 2021-01-31) | Implement Windows Server Backup; implement WSUS (groups, approvals, GPO) | Historical mapping |
| Modern — AZ-802 *Windows Server Administrator Associate* | Manage updates (WSUS, Azure Update Manager), implement backup and recovery (Windows Server Backup, Azure Backup, Azure Site Recovery) | Confirm current objective wording on learn.microsoft.com |

## Key Concepts

### Windows Server Backup

| Backup item | Contains | Restore |
|---|---|---|
| Files/folders | Selected paths | `Start-WBFileRecovery`, `wbadmin start recovery -itemType:File` |
| Volume | Block-level VSS image of a volume | Volume recovery |
| System state | Registry, boot files, COM+, AD DS database + SYSVOL (on DCs), certificate services DB, cluster DB | `wbadmin start systemstaterecovery` (DSRM for AD) |
| Bare metal recovery (BMR) | All critical volumes + system state | WinRE → *System Image Recovery* |

| Target | Versions | Notes |
|---|---|---|
| Dedicated disk (`New-WBBackupTarget -Disk`) | Many (block-level incremental, oldest removed automatically) | Disk is formatted and hidden; recommended for schedules |
| Volume (`-VolumePath`) | Many, slower | Shares the volume with other data |
| Network share (`-NetworkPath`) | **Only the latest** — each run overwrites | Simple off-box copy; credentials stored with the policy |

Rules to remember: system state cannot be backed up to a critical volume (one holding OS/system state components) unless `HKLM\SYSTEM\CurrentControlSet\Services\wbengine\SystemStateBackup\AllowSSBToAnyVolume = 1`; only **one** scheduled backup policy per server; backups use VSS and are crash/application-consistent for VSS-aware applications.

**AD restore:** boot into Directory Services Restore Mode (DSRM password), restore system state → **non-authoritative** (DC then receives newer changes from partners). For deleted objects, prefer the **AD Recycle Bin** (`Restore-ADObject`); otherwise mark objects **authoritative** with `ntdsutil "authoritative restore" "restore subtree ..."` and restore SYSVOL authoritatively (`-authsysvol`) when needed.

### WSUS architecture

```mermaid
flowchart LR
    MU["Microsoft Update<br/>(HTTPS)"] --> UP["SRV-WSUS01<br/>upstream / autonomous<br/>WID + D:\WSUS"]
    UP -- "replica or autonomous<br/>downstream (optional)" --> DS["Branch WSUS"]
    UP -- "HTTP 8530 / HTTPS 8531<br/>scan, report, download" --> G1["Group: Servers-Pilot"]
    UP --> G2["Group: Servers-Production"]
    UP --> G3["Group: Workstations"]
    GPO["GPO: WSUS-Servers / WSUS-Workstations<br/>WUServer, TargetGroup, AUOptions"] -.-> G1 & G2 & G3
```

| Design element | Options |
|---|---|
| Database | Windows Internal Database (single server) or SQL Server (shared, NLB front ends) |
| Content | Stored locally (clients download from WSUS) or clients download from Microsoft Update (metadata only on WSUS) |
| Hierarchy | Upstream; downstream **replica** (inherits approvals/groups) or **autonomous** (own approvals) |
| Ports | 8530 HTTP / 8531 HTTPS (default for 2012+); use **HTTPS** to prevent update-metadata spoofing on the LAN |
| Targeting | **Server-side**: admin moves computers in the console; **client-side**: GPO `TargetGroup` (enable "Use Group Policy or registry settings on computers" in Options → Computers) |
| Approvals | Install / Decline / Remove, with deadlines; **automatic approval rules** (e.g. Definition Updates → All Computers) |
| Maintenance | Server Cleanup Wizard (`Invoke-WsusServerCleanup`), decline superseded updates, re-index WID, IIS *WsusPool* private memory limit |

### Client configuration (GPO)

Path: *Computer Configuration → Policies → Administrative Templates → Windows Components → Windows Update* (on 2022/Windows 11: *Manage updates offered from Windows Server Update Service*).

| Policy | Registry value (`HKLM\Software\Policies\Microsoft\Windows\WindowsUpdate`) |
|---|---|
| Specify intranet Microsoft update service location | `WUServer`, `WUStatusServer` = `https://srv-wsus01.corp.example.com:8531` |
| Enable client-side targeting | `TargetGroupEnabled` = 1, `TargetGroup` = `Servers-Pilot` |
| Configure Automatic Updates | `AU\UseWUServer` = 1, `AU\AUOptions` = 3 (download + notify) for servers, 4 (auto install + schedule) for clients |
| Do not connect to any Windows Update Internet locations | `DoNotConnectToWindowsUpdateInternetLocations` = 1 |

### Migration path (WSUS deprecation)

- Servers: onboard to **Azure Arc**, enable **Azure Update Manager** periodic assessment, create maintenance configurations (schedule, classifications, reboot), optionally hotpatching for Windows Server 2025 Azure Edition / Arc-enabled 2025.
- Clients: Windows Autopatch / Windows Update for Business rings via Intune.
- Keep WSUS where disconnected networks or third-party tooling (e.g. ConfigMgr software update points) still require it — it remains supported.

## Configuration Reference

```powershell
# ---- Windows Server Backup ----
Install-WindowsFeature -Name Windows-Server-Backup
wbadmin start systemstatebackup -backupTarget:E: -quiet          # one-off system state to non-critical volume E:
wbadmin get versions -backupTarget:E:

$policy = New-WBPolicy
Add-WBSystemState -Policy $policy
Add-WBBareMetalRecovery -Policy $policy
$target = New-WBBackupTarget -VolumePath 'E:'
Add-WBBackupTarget -Policy $policy -Target $target
Set-WBSchedule -Policy $policy -Schedule 21:00
Set-WBPolicy -Policy $policy -Force
Get-WBSummary; Get-WBJob -Previous 1; Get-WBBackupSet

# Network share target (keeps only the latest version), credential from secure prompt
$share = New-WBBackupTarget -NetworkPath '\\SRV-FS01\Backups$\DC01' -Credential (Get-Credential 'CORP\svc-backup')

# ---- WSUS ----
Install-WindowsFeature -Name UpdateServices-WidDB, UpdateServices-Services -IncludeManagementTools
& "$env:ProgramFiles\Update Services\Tools\wsusutil.exe" postinstall CONTENT_DIR=D:\WSUS
$wsus = Get-WsusServer -Name localhost -PortNumber 8530
Set-WsusServerSynchronization -SyncFromMU
$config = $wsus.GetConfiguration()
$config.AllUpdateLanguagesEnabled = $false; $config.SetEnabledUpdateLanguages('en')
$config.TargetingMode = 'Client'; $config.Save()
Get-WsusProduct | Where-Object { $_.Product.Title -in 'Windows Server 2022', 'Windows 11' } | Set-WsusProduct
Get-WsusClassification | Where-Object { $_.Classification.Title -in 'Critical Updates', 'Security Updates', 'Definition Updates' } |
    Set-WsusClassification
$wsus.GetSubscription().StartSynchronization()
$wsus.CreateComputerTargetGroup('Servers-Pilot')
Get-WsusUpdate -Approval Unapproved -Classification Security -Status FailedOrNeeded |
    Approve-WsusUpdate -Action Install -TargetGroupName 'Servers-Pilot'
Invoke-WsusServerCleanup -DeclineSupersededUpdates -DeclineExpiredUpdates -CleanupObsoleteUpdates `
    -CleanupUnneededContentFiles -CompressUpdates

# ---- Client GPO (excerpt) ----
$key = 'HKLM\Software\Policies\Microsoft\Windows\WindowsUpdate'
Set-GPRegistryValue -Name 'WSUS-Servers' -Key $key -ValueName 'WUServer' -Type String -Value 'http://srv-wsus01.corp.example.com:8530'
Set-GPRegistryValue -Name 'WSUS-Servers' -Key $key -ValueName 'TargetGroupEnabled' -Type DWord -Value 1
Set-GPRegistryValue -Name 'WSUS-Servers' -Key "$key\AU" -ValueName 'UseWUServer' -Type DWord -Value 1
```

## Verification Commands

| Command | Look for |
|---|---|
| `Get-WBPolicy`, `Get-WBSchedule` | Items, target, schedule |
| `Get-WBSummary` | LastSuccessfulBackupTime, LastBackupResultHR = 0 |
| `wbadmin get versions` / `Get-WBBackupSet` | Available versions and recoverable items |
| `Get-WinEvent -LogName Microsoft-Windows-Backup -MaxEvents 10` | 4 (success), 5/9/19/49 (failures) |
| `$wsus.GetSubscription().GetLastSynchronizationInfo()` | Result Succeeded |
| `$wsus.GetComputerTargetGroups()` | Groups exist |
| `Get-WsusComputer -All` | Clients registered, LastReportedStatusTime recent, group membership |
| `Get-WsusUpdate -Approval Approved -Status Needed` | Outstanding approved updates |
| Client: `Get-ItemProperty HKLM:\Software\Policies\Microsoft\Windows\WindowsUpdate` | WUServer, TargetGroup |
| Client: `UsoClient StartScan`, `Get-WindowsUpdateLog` | Scan against WSUS URL, no 0x8024401C/0x80244022 |

## Troubleshooting

| Symptom | Likely cause | Diagnostic |
|---|---|---|
| Clients never appear in WSUS | Wrong URL/port in GPO, firewall 8530/8531, GPO not applied, cloned image with duplicate SusClientId | `gpresult /r`, `Test-NetConnection srv-wsus01 -Port 8530`, WindowsUpdate.log |
| Clients appear in *Unassigned Computers* despite TargetGroup | WSUS still in server-side targeting mode, or group name mismatch (case-insensitive but exact) | Options → Computers; `$wsus.GetConfiguration().TargetingMode` |
| Console crashes / 0x80244022 on clients | WsusPool app pool stopped (memory limit) | IIS manager, raise private memory limit, cleanup |
| Sync fails | No Internet/proxy settings, TLS 1.2 issues on old OS | `$sub.GetLastSynchronizationInfo()`, SoftwareDistribution.log |
| System state backup error "target volume is a critical volume" | Target on a volume with system files | Use a non-critical volume or set AllowSSBToAnyVolume |
| Scheduled backup to network share keeps only one version | By design | Use a dedicated disk or a backup product with retention |
| Backup fails with VSS errors | Writer in failed state | `vssadmin list writers`, restart service of failed writer |

## Knowledge Check

**Q1.** What did Microsoft announce about WSUS in September 2024, and what does it mean for existing deployments?

<details><summary>Answer</summary>

WSUS was deprecated: no new features or active development, but it remains supported, still ships in Windows Server 2025 and continues to receive and distribute updates. Existing deployments keep working; plan a migration to Azure Update Manager (servers, via Azure Arc) and Autopatch/Intune (clients).

</details>

**Q2.** What is the difference between server-side and client-side targeting?

<details><summary>Answer</summary>

Server-side: computers register in *Unassigned Computers* and an administrator moves them into groups in the console. Client-side: WSUS is set to use GPO/registry settings and clients place themselves in the group named by the `TargetGroup` policy value.

</details>

**Q3.** Why is HTTPS (8531) recommended for WSUS?

<details><summary>Answer</summary>

Update metadata over HTTP can be intercepted and spoofed on the LAN (WSUS attacks inject malicious "updates" signed by Microsoft binaries such as PsExec). TLS protects metadata integrity; the binaries themselves are signed either way.

</details>

**Q4.** Which backup target keeps multiple versions automatically with block-level incrementals?

<details><summary>Answer</summary>

A dedicated disk (and, less efficiently, a volume). A network share holds only the most recent backup.

</details>

**Q5.** A DC's system state backup to `C:\Backups` fails. Why?

<details><summary>Answer</summary>

C: is a critical volume; Windows Server Backup refuses to store system state on a critical volume (source) unless the `AllowSSBToAnyVolume` registry value is set. Use a separate non-critical volume.

</details>

**Q6.** When do you need an authoritative restore instead of a non-authoritative one?

<details><summary>Answer</summary>

When you must bring back objects that were deleted (or wrongly modified) and replicated to all DCs and the AD Recycle Bin is not available or the objects are outside its retention: after a non-authoritative system state restore in DSRM, mark the objects authoritative with `ntdsutil` so their higher version numbers replicate out.

</details>

**Q7.** What does an automatic approval rule typically cover, and why?

<details><summary>Answer</summary>

Definition updates (Microsoft Defender) for all computers — they are frequent, low risk and time-critical. Security/critical OS updates usually go to a pilot group first, then production after testing.

</details>

**Q8.** Which tool replaces WSUS for Azure Arc-enabled servers?

<details><summary>Answer</summary>

Azure Update Manager, which assesses update compliance and installs updates through maintenance configurations (schedules) for Azure VMs and Arc-enabled on-premises servers.

</details>

## Labs

| Lab | Level | Purpose |
|---|---|---|
| [win-lab-04-06-wsus-and-backup](labs/win-lab-04-06-wsus-and-backup/README.md) | Fundamentals | WSUS with WID, client-side targeting by GPO, pilot approvals and cleanup; scheduled system state + BMR backup of DC01 and a file restore |
| [win-lab-04-06-02-wsus-rings-and-reporting](labs/win-lab-04-06-02-wsus-rings-and-reporting/README.md) | Intermediate | Update rings with an automatic approval rule and deadlines, soak-based promotion, compliance reports, client event logs, WSUS maintenance, pre-patch BMR backup |
| [win-lab-04-06-03-bmr-recovery-and-wsus-client-repair](labs/win-lab-04-06-03-bmr-recovery-and-wsus-client-repair/README.md) | Advanced | Bare-metal restore onto a blank disk via Windows RE with RTO measurement; five-fault "WSUS clients not reporting" investigation and client reset |

Related: [Backup and disaster recovery](../../05-security-and-troubleshooting/05-backup-and-disaster-recovery/README.md), [Group Policy](../../02-active-directory/03-group-policy/README.md), [Failover clustering CAU](../05-failover-clustering/README.md).

### References

- Microsoft Learn — Windows Server Update Services overview: <https://learn.microsoft.com/windows-server/administration/windows-server-update-services/get-started/windows-server-update-services-wsus>
- Microsoft Learn — Deprecated features for Windows Server (WSUS): <https://learn.microsoft.com/windows-server/get-started/removed-deprecated-features-windows-server>
- Microsoft Learn — Azure Update Manager overview: <https://learn.microsoft.com/azure/update-manager/overview>
- Microsoft Learn — wbadmin and WindowsServerBackup module: <https://learn.microsoft.com/windows-server/administration/windows-commands/wbadmin>, <https://learn.microsoft.com/powershell/module/windowsserverbackup/>

## ملخص بالعربية

**Windows Server Backup** يحفظ الملفات أو الأحجام أو **system state** (السجل وقاعدة AD وSYSVOL) أو صورة **bare metal recovery** كاملة. القرص المخصص يحتفظ بعدة نسخ تلقائياً، أما مجلد الشبكة فيحتفظ بآخر نسخة فقط. لا يمكن حفظ system state على حجم حرج مثل C:. استعادة AD تتم في وضع DSRM بشكل non-authoritative، وعند الحاجة لاسترجاع كائنات محذوفة يُستخدم ntdsutil لجعلها authoritative أو AD Recycle Bin.

**WSUS** يزامن التحديثات من Microsoft Update ويوزعها على الأجهزة ضمن مجموعات، ويمكن إدخال الأجهزة في المجموعات من الخادم أو من جهة العميل عبر GPO (`TargetGroup`). يُفضّل استخدام HTTPS على المنفذ 8531 وتشغيل التنظيف الدوري. أعلنت Microsoft في سبتمبر 2024 أن WSUS أصبح **deprecated**: لا ميزات جديدة لكنه ما زال مدعوماً ويعمل في Windows Server 2025. البديل الحديث للخوادم هو **Azure Update Manager** عبر Azure Arc، وللعملاء Windows Autopatch وIntune.
