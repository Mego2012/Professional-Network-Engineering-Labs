# Lab 01-02-02 — CIM Inventory Module, HTML/CSV Reporting and a gMSA Scheduled Task

**Scope:** Modern — Windows Server 2022/2025, Windows PowerShell 5.1; maps to AZ-802. Legacy MCSA mapping: 70-740 / 70-742.

| Item | Value |
|---|---|
| Lab ID | `win-lab-01-02-02-cim-inventory-reporting` |
| Track / Module | Windows Server — [01-02 PowerShell Administration](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 evaluation (180 days), domain from Lab 02-01, RSAT AD module; not CML-Free compatible |
| Exam mapping | AZ-802 — remote management with PowerShell, service accounts (gMSA), event logs; legacy 70-740/70-742 |
| Validation status | Static review — not executed on an emulator or hypervisor |

## 1. Objective

- Turn ad-hoc commands into a **script module** (`LabReporting.psm1`) with comment-based help, pipeline input and exported functions.
- Use **CIM sessions** instead of repeated `Get-WmiObject` calls: one session per server, several queries, explicit cleanup; fall back to **DCOM** for hosts without WinRM and record which protocol was used.
- Discover targets from **Active Directory** instead of a static list.
- Produce **CSV** (for machines) and **HTML** (for people) reports, apply retention and write an **event-log** entry other tools can alert on.
- Schedule the report under a **group Managed Service Account** so no password is stored anywhere.

## 2. Scenario

The operations manager wants a daily one-page view of every Windows server: build, uptime, free space on C:,
stopped automatic services and last hotfix. The fan-out one-liner from [Lab 01-02](../win-lab-01-02-powershell-remoting-jea/README.md)
works when an admin runs it, but it uses a hard-coded list, fails on SRV02 (a legacy-style host whose WinRM is
blocked by a vendor firewall policy) and depends on someone's interactive logon. You will package it, make it
discover servers itself, tolerate partial failures and run it nightly under a gMSA.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC/DNS, KDS root key, gMSA | Windows Server 2025 (from Lab 02-01) | 2 / 2 GB | 1 |
| SRV01 | Target (WSMan) | Windows Server 2025 Server Core, domain member | 2 / 2 GB | 1 |
| SRV02 | Target (WinRM blocked → DCOM) | Windows Server 2025 Server Core, domain member (from Lab 01-01-02, joined to CORP) | 2 / 2 GB | 1 |
| MGMT01 | Reporting host, scheduled task | Windows Server 2025 Desktop Experience, RSAT-AD-PowerShell | 2 / 4 GB | 1 |
| LAB-SW | Virtual switch | Hyper-V internal switch `LAB-SW` | — | 1 |

All Windows images: evaluation editions (180 days) are sufficient; no other licences are needed.
**Not CML-Free compatible** (CML ships no Windows images). If SRV02 is not available, any second domain-joined
server works; join it with `Add-Computer -DomainName corp.example.com -Credential (Get-Credential CORP\Administrator) -Restart`.

## 4. Topology

```mermaid
flowchart LR
    subgraph LAB["LAB-SW — 10.0.100.0/24"]
    end
    DC01["DC01<br/>DC/DNS, KDS, gmsaReport<br/>Ethernet 10.0.100.10"] -- "Ethernet — port1" --- LAB
    SRV01["SRV01<br/>Ethernet 10.0.100.20"] -- "Ethernet — port2" --- LAB
    SRV02["SRV02<br/>WinRM blocked<br/>Ethernet 10.0.100.21"] -- "Ethernet — port3" --- LAB
    MGMT01["MGMT01<br/>Task 'Lab\Daily Inventory'<br/>Ethernet 10.0.100.40"] -- "Ethernet — port4" --- LAB
    MGMT01 -. "CIM over WSMan 5985" .-> SRV01
    MGMT01 -. "CIM over DCOM 135 + dynamic RPC" .-> SRV02
    MGMT01 -. "LDAP 389 (Get-ADComputer), Kerberos" .-> DC01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1, 10.0.100.11 | Domain controller |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10 | Target |
| SRV02 | Ethernet | 10.0.100.21/24 | 10.0.100.1 | 10.0.100.10 | Target (DCOM) |
| MGMT01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 | Reporting host |

DC02 (10.0.100.11) from Lab 02-01 may be running; it is discovered and reported like any other server.

## 6. VLAN Table

Not applicable — single untagged segment on the Hyper-V internal switch `LAB-SW`.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/LabReporting.psm1](scripts/LabReporting.psm1) | MGMT01 | `Get-LabCimInventory` (CIM sessions, DCOM fallback), `ConvertTo-LabHtmlReport` |
| [scripts/Invoke-LabDailyReport.ps1](scripts/Invoke-LabDailyReport.ps1) | MGMT01 | AD discovery, CSV + HTML, retention, Application event 1000/1001; `-WhatIf` |
| [scripts/Register-LabReportTask.ps1](scripts/Register-LabReportTask.ps1) | MGMT01 | Installs the gMSA and registers task `\Lab\Daily Inventory`; `-WhatIf` |

## 8. Implementation Steps

**Task 1 — Simulate the legacy host (SRV02)**

```powershell
# SRV02: WinRM blocked by "vendor policy"; WMI over DCOM allowed
Disable-NetFirewallRule -DisplayGroup 'Windows Remote Management'
Enable-NetFirewallRule -DisplayGroup 'Windows Management Instrumentation (WMI)'
```

**Task 2 — Explore CIM sessions interactively (MGMT01, as CORP\Administrator)**

```powershell
$s = New-CimSession -ComputerName srv01.corp.example.com
Get-CimInstance -CimSession $s -ClassName Win32_OperatingSystem | Select-Object Caption, BuildNumber, LastBootUpTime
Get-CimInstance -CimSession $s -ClassName Win32_Service -Filter "StartMode='Auto' AND State<>'Running'"
Remove-CimSession $s
New-CimSession -ComputerName srv02.corp.example.com                               # fails: WinRM blocked
$d = New-CimSession -ComputerName srv02.corp.example.com -SessionOption (New-CimSessionOption -Protocol Dcom)
$d | Select-Object ComputerName, Protocol; Remove-CimSession $d
```

Note that `-Filter` is evaluated by WMI **on the target** (WQL), so only matching objects cross the network;
`Where-Object` after the call filters locally after transferring everything.

**Task 3 — Use the module**

```powershell
New-Item C:\Lab\Reporting -ItemType Directory -Force
Copy-Item .\scripts\* C:\Lab\Reporting\
Import-Module C:\Lab\Reporting\LabReporting.psm1 -Force
Get-Command -Module LabReporting
Get-Help Get-LabCimInventory -Examples
Get-ADComputer -Filter "OperatingSystem -like '*Server*'" -Properties DNSHostName |
    Get-LabCimInventory -AllowDcomFallback | Format-Table ComputerName, Protocol, Status, CFreePct
```

**Task 4 — Event source and first manual run**

```powershell
New-EventLog -LogName Application -Source LabReporting          # once, elevated
C:\Lab\Reporting\Invoke-LabDailyReport.ps1 -WhatIf
C:\Lab\Reporting\Invoke-LabDailyReport.ps1 -Verbose
Start-Process (Get-ChildItem C:\Reports\Inventory\*.html | Sort-Object LastWriteTime | Select-Object -Last 1).FullName
```

**Task 5 — gMSA for the task (DC01)**

```powershell
# Lab only: make the KDS root key usable immediately. In production use Add-KdsRootKey -EffectiveImmediately and wait 10 h.
if (-not (Get-KdsRootKey)) { Add-KdsRootKey -EffectiveTime ((Get-Date).AddHours(-10)) }
New-ADGroup -Name GG-Report-Readers -GroupScope Global -Path 'OU=Lab,DC=corp,DC=example,DC=com'
New-ADServiceAccount -Name gmsaReport -DNSHostName gmsaReport.corp.example.com `
    -PrincipalsAllowedToRetrieveManagedPassword 'MGMT01$' -Path 'OU=Lab,DC=corp,DC=example,DC=com'
Add-ADGroupMember -Identity GG-Report-Readers -Members 'gmsaReport$'
```

Give the reader group access on the targets. The simple lab approach is local Administrators; the least-privilege
alternative is *Remote Management Users* plus WMI namespace *Remote Enable* on `root\cimv2` and *Distributed COM
Users* for DCOM (see References). Both are best deployed by GPO (Module 02-03).

```powershell
Invoke-Command -ComputerName srv01.corp.example.com, dc01.corp.example.com { Add-LocalGroupMember -Group Administrators -Member 'CORP\GG-Report-Readers' }
# SRV02 has no WinRM: use its console or PowerShell Direct from the Hyper-V host for the same command.
```

Grant the gMSA *Modify* on `C:\Reports\Inventory` on MGMT01:
`icacls C:\Reports\Inventory /grant 'CORP\gmsaReport$:(OI)(CI)M'`.

**Task 6 — Register and run the scheduled task (MGMT01, elevated)**

```powershell
klist purge -li 0x3e7        # refresh MGMT01$'s Kerberos tickets so its new right to the gMSA password is seen
C:\Lab\Reporting\Register-LabReportTask.ps1 -WhatIf
C:\Lab\Reporting\Register-LabReportTask.ps1
Start-ScheduledTask -TaskPath '\Lab\' -TaskName 'Daily Inventory'
Get-ScheduledTaskInfo -TaskPath '\Lab\' -TaskName 'Daily Inventory' | Select-Object LastRunTime, LastTaskResult
```

## 9. Verification

| Command | What it proves |
|---|---|
| `Get-Module LabReporting -ListAvailable; Get-Command -Module LabReporting` | Module loads and exports two functions |
| `Import-Csv (latest Inventory-*.csv) \| Format-Table ComputerName, Protocol, Status` | SRV01 via WSMan, SRV02 via DCOM, no *Unreachable* rows |
| `Test-ADServiceAccount gmsaReport` (MGMT01) | MGMT01 can retrieve the gMSA password |
| `Get-ScheduledTask -TaskPath '\Lab\' \| Select TaskName, @{n='RunAs';e={$_.Principal.UserId}}` | Task runs as `CORP\gmsaReport$` and stores no password |
| `Get-ScheduledTaskInfo …` → `LastTaskResult 0` | Last run succeeded |
| `Get-WinEvent -FilterHashtable @{LogName='Application'; ProviderName='LabReporting'} -MaxEvents 3` | Event 1000/1001 written for monitoring |

## 10. Expected Output

Representative output (values will differ):

```text
PS C:\> C:\Lab\Reporting\Invoke-LabDailyReport.ps1

ComputerName           Protocol Status  CFreePct UptimeDays StoppedAutoServices
------------           -------- ------  -------- ---------- -------------------
DC01.corp.example.com  WSMan    OK          71.4        2.3
DC02.corp.example.com  WSMan    OK          74.0        2.3
SRV01.corp.example.com WSMan    Warning     68.9        1.1 sppsvc
SRV02.corp.example.com DCOM     OK          80.2        0.9
Inventory of 4 server(s): 1 not OK (SRV01.corp.example.com). Report: C:\Reports\Inventory\Inventory-20261209-0230.html
```

```text
PS C:\> Get-ScheduledTaskInfo -TaskPath '\Lab\' -TaskName 'Daily Inventory' | Select-Object LastRunTime, LastTaskResult

LastRunTime          LastTaskResult
-----------          --------------
09/12/2026 14:52:07               0
```

`sppsvc` (Software Protection) is often reported as a stopped automatic (delayed/trigger-start) service; a real
report keeps an exclusion list for such services — add one as an extension exercise.

## 11. Troubleshooting Scenarios

**Fault A — Task fails with 0x1 / "logon failure" under the gMSA**

- *Break it:* on DC01 `Set-ADServiceAccount gmsaReport -PrincipalsAllowedToRetrieveManagedPassword 'DC01$'` (removes MGMT01).
- *Symptoms:* `LastTaskResult` is non-zero; Task Scheduler Operational log shows a logon failure for `CORP\gmsaReport$` (event 101/104); `Test-ADServiceAccount gmsaReport` on MGMT01 returns `False`.
- *Diagnose:* `Get-ADServiceAccount gmsaReport -Properties PrincipalsAllowedToRetrieveManagedPassword`; `Get-WinEvent -LogName Microsoft-Windows-TaskScheduler/Operational -MaxEvents 10`.
- *Root cause:* only principals listed in `PrincipalsAllowedToRetrieveManagedPassword` can read `msDS-ManagedPassword`; MGMT01 can no longer obtain the password.
- *Fix:* reset the attribute to `MGMT01$` (or a group of reporting hosts), `klist purge -li 0x3e7` on MGMT01, rerun `Test-ADServiceAccount`.

**Fault B — Report runs but SRV02 is Unreachable**

- *Break it:* on SRV02 `Disable-NetFirewallRule -DisplayGroup 'Windows Management Instrumentation (WMI)'`.
- *Symptoms:* SRV02 row *Unreachable*, `Error` reads *WSMan and DCOM failed: The RPC server is unavailable* (0x800706BA); event 1001 is logged.
- *Diagnose:* `Test-NetConnection srv02 -Port 135` (fails), `Test-NetConnection srv02 -Port 5985` (fails); ping works.
- *Root cause:* DCOM needs TCP 135 **and** the dynamic RPC range (49152–65535) to the WMI service; both protocol paths are now filtered.
- *Fix:* re-enable the WMI firewall group — or, better, enable WinRM on SRV02 (`Enable-PSRemoting`) so the fallback is no longer needed. Track the `Protocol` column to retire DCOM over time.

**Fault C — Event 1000/1001 never appears**

- *Break it:* run the script on a host where `New-EventLog -Source LabReporting` was never executed.
- *Symptoms:* reports are written but no Application event; monitoring never alerts.
- *Diagnose:* `[System.Diagnostics.EventLog]::SourceExists('LabReporting')` returns `False`.
- *Root cause:* creating an event source needs administrative rights and is a one-time install step; the script (rightly) does not try as the gMSA.
- *Fix:* run `New-EventLog -LogName Application -Source LabReporting` once as an administrator on every reporting host.

## 12. Final Solution

MGMT01 runs task `\Lab\Daily Inventory` daily at 02:30 as `CORP\gmsaReport$`. The task discovers all enabled
server computer objects in corp.example.com, inventories them with CIM (WSMan, DCOM fallback for SRV02), keeps
14 days of CSV and HTML reports in `C:\Reports\Inventory` and writes Application event 1000 (all OK) or 1001
(warnings). Files: [LabReporting.psm1](scripts/LabReporting.psm1) ·
[Invoke-LabDailyReport.ps1](scripts/Invoke-LabDailyReport.ps1) ·
[Register-LabReportTask.ps1](scripts/Register-LabReportTask.ps1).

## 13. Lessons Learned

- One CIM session per server with several queries is faster and cleaner than one connection per query; always remove sessions.
- Filter on the target (`-Filter` WQL) rather than with `Where-Object` after the transfer.
- Report the **protocol used** and unreachable hosts as data — a report that silently skips servers is worse than none.
- gMSAs remove stored passwords from scheduled tasks and services; the password is rotated by AD every 30 days by default.
- Event-log entries turn a report into something monitoring can alert on.

> **ملاحظة:** حساب الخدمة المُدار جماعياً (gMSA) يلغي الحاجة إلى تخزين كلمة مرور في المهمة المجدولة.

### References

- CIM cmdlets: <https://learn.microsoft.com/powershell/module/cimcmdlets/new-cimsession>
- Group Managed Service Accounts overview: <https://learn.microsoft.com/windows-server/security/group-managed-service-accounts/group-managed-service-accounts-overview>
- Securing a remote WMI connection: <https://learn.microsoft.com/windows/win32/wmisdk/securing-a-remote-wmi-connection>

## 14. Cleanup and Reset

```powershell
# MGMT01 (elevated)
Unregister-ScheduledTask -TaskPath '\Lab\' -TaskName 'Daily Inventory' -Confirm:$false
Uninstall-ADServiceAccount -Identity gmsaReport
Remove-EventLog -Source LabReporting
Remove-Item C:\Reports\Inventory, C:\Lab\Reporting -Recurse -Force

# Targets: remove the reader group from local Administrators
Invoke-Command srv01.corp.example.com, dc01.corp.example.com { Remove-LocalGroupMember -Group Administrators -Member 'CORP\GG-Report-Readers' }

# DC01
Remove-ADServiceAccount -Identity gmsaReport -Confirm:$false
Remove-ADGroup -Identity GG-Report-Readers -Confirm:$false
```

Keep the KDS root key — later labs (02-02 gMSA) use it. On SRV02 restore remoting:
`Enable-NetFirewallRule -DisplayGroup 'Windows Remote Management'`. Alternatively revert the VMs to the
checkpoint taken after Lab 01-02 (revert both DCs together, never one DC alone). In GNS3 delete the project.
