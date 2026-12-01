# Windows Server PowerShell Library

Reusable, lab-safe PowerShell tooling for the Windows Server track. Every script is written for
**Windows Server 2022/2025** (Windows PowerShell 5.1 or PowerShell 7.x on Windows), supports
`-WhatIf`/`-Confirm`, validates its parameters, logs what it does and never accepts a password as
plain text. Addressing and names follow the academy standard (`corp.example.com`, `10.0.100.0/24`).

> **Validation status:** static review. The scripts were written and checked for syntax
> conventions and PSScriptAnalyzer rules in CI, and the Pester tests exercise the helper module, but
> the scripts have **not** been executed against a live domain. Run them in a lab first.

## Index

| Script | Purpose | Changes state? | Required modules | Used in |
|---|---|---|---|---|
| [New-AcademyADUser.ps1](New-AcademyADUser.ps1) | Create one user; password from `Read-Host -AsSecureString` or generated and shown once; `ChangePasswordAtLogon` | Yes | ActiveDirectory | [02-02 OUs, users and groups](../02-active-directory/02-ous-users-and-groups/README.md) |
| [Import-AcademyADUsersFromCsv.ps1](Import-AcademyADUsersFromCsv.ps1) | Idempotent bulk create / update / disable / move from CSV, per-row report | Yes | ActiveDirectory | 02-02, [Project 08](../../projects/08-active-directory-enterprise-deployment/README.md) |
| [Set-AcademyADGroupMembership.ps1](Set-AcademyADGroupMembership.ps1) | Create groups and manage memberships (Add / Sync) with AGDLP checks | Yes | ActiveDirectory | 02-02, [04-01 file permissions](../04-infrastructure-services/01-file-storage-and-permissions/README.md) |
| [Set-AcademyDnsConfiguration.ps1](Set-AcademyDnsConfiguration.ps1) | Zones, reverse zones, conditional forwarders, A/CNAME records, forwarders, scavenging from `.psd1`/`.json` | Yes | DnsServer | [03-01 DNS server](../03-network-services/01-dns-server/README.md) |
| [Set-AcademyDhcpConfiguration.ps1](Set-AcademyDhcpConfiguration.ps1) | Authorisation, server/scope options, scopes, exclusions, reservations, failover from config | Yes | DhcpServer | [03-02 DHCP and IPAM](../03-network-services/02-dhcp-and-ipam/README.md) |
| [Get-AcademyServerHealth.ps1](Get-AcademyServerHealth.ps1) | CPU, memory, disks, stopped auto services, uptime, pending reboot, System errors → HTML + CSV | Report files only | CimCmdlets (built in) | [05-01 hardening](../05-security-and-troubleshooting/01-hardening-and-security-policies/README.md) |
| [Test-AcademyBackupStatus.ps1](Test-AcademyBackupStatus.ps1) | WSB summary/job history, last-success age with Warning/Critical thresholds, exit code 2 on Critical | Report file only | WindowsServerBackup (on targets) | [05-05 backup and DR](../05-security-and-troubleshooting/05-backup-and-disaster-recovery/README.md) |
| [Get-AcademyEventLogSummary.ps1](Get-AcademyEventLogSummary.ps1) | Key security events (4624/4625/4740/4720/4728/4732/4756/4768/4769/4771/1102) and top error sources → CSV + HTML | Report files only | built in | [05-04 auditing](../05-security-and-troubleshooting/04-auditing-and-event-logs/README.md) |
| [New-AcademyInfrastructureReport.ps1](New-AcademyInfrastructureReport.ps1) | One HTML report: AD (FSMO, DCs, counts, stale users, Recycle Bin), DNS zones, DHCP utilisation/failover, server health | Report file only | ActiveDirectory, DnsServer, DhcpServer | [Project 10](../../projects/10-complete-enterprise-infrastructure/README.md) |
| [AcademyCommon.psm1](AcademyCommon.psm1) | Shared helpers: CSV logging, config loading, validation, password generation, thresholds, HTML rendering | — | — | All scripts |

Supporting folders:

| Folder | Content |
|---|---|
| [config/](config/) | [dns-config.psd1](config/dns-config.psd1) and [dhcp-config.json](config/dhcp-config.json) — desired-state inputs |
| [sample-data/](sample-data/) | Fictitious inputs: [users.csv](sample-data/users.csv) (one deliberately invalid row), [group-membership.csv](sample-data/group-membership.csv), [servers.txt](sample-data/servers.txt) |
| [sample-output/](sample-output/README.md) | **Representative** outputs, hand-written to show format — not captured from a live run |
| [tests/](tests/AcademyScripts.Tests.ps1) | Pester v5 tests (mocks only, no AD) |

Generated at run time (not committed): `logs/` (CSV logs) and `reports/` (CSV/HTML reports) next to the scripts.

## Prerequisites

| Requirement | How to get it |
|---|---|
| PowerShell | Windows PowerShell 5.1 (in-box) or PowerShell 7.4+ on Windows |
| RSAT modules | Server: `Install-WindowsFeature RSAT-AD-PowerShell, RSAT-DNS-Server, RSAT-DHCP`; Windows 11: `Add-WindowsCapability -Online -Name Rsat.ActiveDirectory.DS-LDS.Tools~~~~0.0.1.0` (and the DNS/DHCP equivalents) |
| Windows Server Backup cmdlets | `Install-WindowsFeature Windows-Server-Backup` on the servers being checked |
| Remoting | WinRM enabled on targets (default on Windows Server), firewall rules *Windows Remote Management* and *Remote Event Log Management* |
| Execution policy | `Set-ExecutionPolicy -Scope Process RemoteSigned` for a session; unblock downloaded files with `Unblock-File` |
| Pester (tests only) | `Install-Module Pester -MinimumVersion 5.5 -Scope CurrentUser` |

## Permissions

| Script | Least privilege that works |
|---|---|
| New-/Import-AcademyADUser… | Delegated *Create/Delete/Manage user objects* on the target OUs (not Domain Admin) |
| Set-AcademyADGroupMembership | *Write Members* on the groups; group creation rights on the group OU |
| Set-AcademyDnsConfiguration | Member of `DnsAdmins` (zone creation in AD also requires rights on the DNS application partitions) |
| Set-AcademyDhcpConfiguration | `DHCP Administrators` on both partners; Enterprise Admin or delegated rights for `Add-DhcpServerInDC` |
| Get-AcademyServerHealth / Test-AcademyBackupStatus | Local Administrators on targets (Backup Operators suffices for WSB queries) |
| Get-AcademyEventLogSummary | `Event Log Readers` on targets (Security log on DCs) |
| New-AcademyInfrastructureReport | Authenticated user for AD reads; read access on DNS/DHCP servers; plus health permissions |

## Safe Execution

1. **Always run with `-WhatIf` first.** Every state-changing call is wrapped in `ShouldProcess`, so
   `-WhatIf` prints exactly what would change and changes nothing. Read-only scripts use `-WhatIf` to
   skip writing report files.
2. Use **`-Confirm`** for interactive, item-by-item approval; `Sync` mode of the group script and
   destructive actions have `ConfirmImpact` set so PowerShell prompts by default.
3. Run against a **lab or pilot OU** before production; scripts are idempotent, so rerunning a file is safe.
4. **Secrets:** passwords are accepted only as `SecureString` (`Read-Host -AsSecureString`) or
   `PSCredential` (`Get-Credential`). Generated passwords are shown once on the console with
   `[Console]::WriteLine`, which is not captured by `Start-Transcript`, the pipeline or logs.
5. **Logging:** each run appends to `logs/<Script>-<date>.csv` (timestamp, level, target, message, user).
   For a full session record add `Start-Transcript -Path .\logs\session.txt` — but not around a
   generated-password run if transcripts are shipped to a central store you do not want it in.
6. Review the CSV/HTML report and the `logs/` entries after every change run.

## Usage

```powershell
Set-Location C:\Academy\windows-server\scripts

# Single user (prompted password)
.\New-AcademyADUser.ps1 -SamAccountName jdoe -GivenName John -Surname Doe -Path 'OU=Staff,DC=corp,DC=example,DC=com' -WhatIf
.\New-AcademyADUser.ps1 -SamAccountName jdoe -GivenName John -Surname Doe -Path 'OU=Staff,DC=corp,DC=example,DC=com' -GeneratePassword

# Bulk users from CSV (dry run, then real run with one prompted initial password)
.\Import-AcademyADUsersFromCsv.ps1 -CsvPath .\sample-data\users.csv -WhatIf
$pw = Read-Host -Prompt 'Initial password for new accounts' -AsSecureString
.\Import-AcademyADUsersFromCsv.ps1 -CsvPath .\sample-data\users.csv -InitialPassword $pw -DisabledOU 'OU=Disabled,OU=Staff,DC=corp,DC=example,DC=com'

# AGDLP group model
.\Set-AcademyADGroupMembership.ps1 -CsvPath .\sample-data\group-membership.csv -EnforceAgdlp -WhatIf

# DNS and DHCP desired state
.\Set-AcademyDnsConfiguration.ps1 -ConfigPath .\config\dns-config.psd1 -WhatIf
.\Set-AcademyDhcpConfiguration.ps1 -ConfigPath .\config\dhcp-config.json -WhatIf

# Monitoring and reporting
.\Get-AcademyServerHealth.ps1 -ComputerName (Get-Content .\sample-data\servers.txt) -OutputFolder C:\Reports
.\Test-AcademyBackupStatus.ps1 -ComputerName DC01, DC02 -WarningHours 26 -CriticalHours 50 -FailOnCritical
.\Get-AcademyEventLogSummary.ps1 -ComputerName DC01, DC02 -Hours 24 -Top 5
.\New-AcademyInfrastructureReport.ps1 -DomainController DC01 -DnsServer DC01 -DhcpServer DC01 -ComputerName DC01, DC02, SRV01

# Built-in help for any script
Get-Help .\Set-AcademyDhcpConfiguration.ps1 -Full
```

Schedule the backup check daily (exit code 2 can trigger an alert in the task's history or a monitoring agent):

```powershell
$action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument '-NoProfile -File C:\Academy\windows-server\scripts\Test-AcademyBackupStatus.ps1 -ComputerName DC01,DC02 -FailOnCritical'
Register-ScheduledTask -TaskName 'Academy-BackupCheck' -Action $action -Trigger (New-ScheduledTaskTrigger -Daily -At 07:30) -User 'CORP\svc-monitor$' -RunLevel Highest
```

## Sample Output

Representative (not captured from a live run) — more in [sample-output/](sample-output/README.md):

```text
PS C:\Academy\windows-server\scripts> .\Import-AcademyADUsersFromCsv.ps1 -CsvPath .\sample-data\users.csv -WhatIf
What if: Performing the operation "Create user in OU=Sales,OU=Staff,DC=corp,DC=example,DC=com" on target "asmith".
What if: Performing the operation "Add to group GG-Sales" on target "asmith".
...
Name     Count
----     -----
Create       4
NoChange     2
Update       1
Disable      1
Invalid      1
```

```text
PS C:\Academy\windows-server\scripts> .\Test-AcademyBackupStatus.ps1 -ComputerName DC01, DC02, SRV01
WARNING: DC02: backup status Warning (age 31.7 h, failures 1)
WARNING: SRV01: backup status Critical (age  h, failures 0)

ComputerName Status   LastSuccess          AgeHours RecentFailures Source
------------ ------   -----------          -------- -------------- ------
DC01         OK       12/1/2026 2:14:51 AM      7.6              0 Get-WBSummary
DC02         Warning  11/30/2026 2:09:12 AM    31.7              1 Get-WBSummary
SRV01        Critical                                            0 EventLog
```

## Testing and Static Analysis

```powershell
Invoke-Pester -Path .\tests -Output Detailed
Invoke-ScriptAnalyzer -Path . -Recurse -Severity Error, Warning
```

The tests import [AcademyCommon.psm1](AcademyCommon.psm1), mock registry and clock access, and
inspect script parameter metadata with `Get-Command` — no domain, DNS or DHCP server is required,
so they run in CI on Linux `pwsh` as well.

## ملخص بالعربية

هذه مكتبة سكربتات PowerShell قابلة لإعادة الاستخدام لإدارة Active Directory وDNS وDHCP ومراقبة صحة
الخوادم والنسخ الاحتياطي والسجلات. كل سكربت يدعم `-WhatIf` و`-Confirm`، ويتحقق من المدخلات، ويسجّل
عملياته في ملف CSV، ولا يقبل كلمات المرور كنص صريح (فقط SecureString أو Get-Credential). شغّل أي سكربت
أولاً مع `-WhatIf` في بيئة المختبر، ثم راجع التقارير والسجلات. ملفات sample-output أمثلة توضيحية مكتوبة
يدوياً وليست ناتجة عن تشغيل فعلي.
