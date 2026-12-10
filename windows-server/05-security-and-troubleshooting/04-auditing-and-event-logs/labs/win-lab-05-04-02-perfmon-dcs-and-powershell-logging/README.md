# Lab 05-04-02 — Operational Telemetry: PerfMon Baseline, Data Collector Set Alerts, System Insights and PowerShell Logging

| Item | Value |
|---|---|
| Lab ID | `win-lab-05-04-02-perfmon-dcs-and-powershell-logging` |
| Track / Module | Windows Server — [05-04 Auditing and Event Logs](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 evaluation (System Insights on 2019+); optional Windows Admin Center (free); not CML-Free compatible |
| Exam mapping | AZ-802 — 7.1.a Performance Monitor, 7.1.b data collector sets, 7.1.d System Insights, 7.1.e event logs, 7.1.g alerts (on-premises half) |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Build a **performance baseline** with Performance Monitor and a user-defined **data collector set** (DCS), and read it back as a report.
- Create a **performance counter alert** that writes an event, turn it into a forwarded Application event with an **event-triggered task**, and see it on the collector.
- Enable **System Insights**, run its forecasting capabilities, schedule them and attach a remediation action.
- Turn on **PowerShell script block, module logging and transcription**, size the logs and find suspicious script blocks.

## 2. Scenario

The `corp.example.com` operations team only learns about problems from users. After Lab 05-04 forwards security
events to WEC01, management wants the same for health: a baseline for the new application server SRV01, an alert when
CPU or memory runs out that reaches the central collector, capacity forecasts before disks fill up, and full PowerShell
visibility because the SOC found an obfuscated script in another branch.

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | AD DS, DNS, GPO for PowerShell logging | Windows Server 2025/2022 Datacenter | 2 / 4 GB | 1 |
| SRV01 | Application server: DCS, alert, System Insights | Windows Server 2025 Standard (Desktop Experience) | 2 / 4 GB | 1 |
| WEC01 | Windows Event Collector from Lab 05-04 (optional: Windows Admin Center) | Windows Server 2025/2022 Standard | 2 / 4 GB | 1 |
| LAB-SW | Isolated virtual switch | Hyper-V private virtual switch | — | 1 |

Prerequisite: Lab 05-04 (WEF subscription `Academy-Security` and GPO `SEC-WEF-Sources`). Windows Server evaluation
(180 days). System Insights is a built-in feature of Windows Server 2019 and later; Windows Admin Center is a free
download and optional here. Four nodes; not CML-Free compatible (no Windows images in CML).

## 4. Topology

```mermaid
flowchart LR
    DC01["DC01<br/>10.0.100.10/24<br/>AD DS, GPO"] -- "Ethernet / port1" --- SW(("LAB-SW<br/>VLAN 100<br/>10.0.100.0/24"))
    SRV01["SRV01 (WS2025)<br/>10.0.100.20/24<br/>DCS, alert, System Insights"] -- "Ethernet / port2" --- SW
    WEC01["WEC01<br/>10.0.100.40/24<br/>Event collector"] -- "Ethernet / port3" --- SW
    SRV01 -. "WEF HTTP 5985<br/>Application 900, PowerShell 4104" .-> WEC01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 (reserved) | 127.0.0.1 | Domain controller |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10 | Monitored server |
| WEC01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 | Collector |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Members |
|---|---|---|---|---|
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 (reserved, no router) | DC01, SRV01, WEC01 (untagged) |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/New-LabDataCollectorSet.ps1](scripts/New-LabDataCollectorSet.ps1) | SRV01 | Baseline DCS, counter alert, event-triggered forwarding task |
| [scripts/Enable-LabPowerShellLogging.ps1](scripts/Enable-LabPowerShellLogging.ps1) | SRV01 (test before the GPO) | Script block/module logging, transcription, log sizes; `-Disable` |
| [scripts/Get-LabPerformanceSnapshot.ps1](scripts/Get-LabPerformanceSnapshot.ps1) | WEC01 or SRV01 | Read-only Get-Counter snapshot with thresholds and top processes |

## 8. Implementation Steps

**Task 1 — Explore Performance Monitor (SRV01)**

Open `perfmon.msc` > *Monitoring Tools > Performance Monitor*, add `\Processor(_Total)\% Processor Time`,
`\Memory\Available MBytes`, `\PhysicalDisk(_Total)\Avg. Disk sec/Read` and `\Network Interface(*)\Bytes Total/sec`;
switch between *Line*, *Histogram* and *Report* views. Then the same from PowerShell:

```powershell
Get-Counter -ListSet Processor, Memory, PhysicalDisk | Select-Object CounterSetName, Description
.\Get-LabPerformanceSnapshot.ps1 -MaxSamples 15 | Format-Table -AutoSize
```

**Task 2 — Baseline DCS and alert (SRV01, elevated)**

```powershell
.\New-LabDataCollectorSet.ps1 -WhatIf
.\New-LabDataCollectorSet.ps1 -CpuThreshold 85 -MemoryThresholdMB 300
logman query LAB-Baseline
```

Also create the built-in *System Performance* DCS run once (*Data Collector Sets > System > System Performance >
Start*, 60 seconds) and open its report under *Reports > System*. After an hour of baseline data, open
`C:\PerfLogs\LAB-Baseline\baseline*.blg` in Performance Monitor (*View Log Data*) or summarise it:

```powershell
relog C:\PerfLogs\LAB-Baseline\baseline_000001.blg -f csv -o C:\PerfLogs\baseline.csv
```

**Task 3 — Fire the alert and forward it**

Add Application event ID 900 to the WEF subscription on WEC01 (*Subscriptions > Academy-Security > Select Events*,
or create a second subscription `Academy-Health` for *Application* level *Warning*, *Microsoft-Windows-Diagnosis-PLA/Operational*
and *Microsoft-Windows-PowerShell/Operational*). Generate load on SRV01 for two minutes:

```powershell
$jobs = 1..[Environment]::ProcessorCount | ForEach-Object { Start-Job { $end = (Get-Date).AddMinutes(2); while ((Get-Date) -lt $end) { } } }
Get-WinEvent -LogName 'Microsoft-Windows-Diagnosis-PLA/Operational' -MaxEvents 5 | Format-Table TimeCreated, Id, Message -Wrap
$jobs | Wait-Job | Remove-Job
```

On WEC01: `Get-WinEvent -LogName ForwardedEvents -MaxEvents 20 | Where-Object Id -eq 900`.

**Task 4 — System Insights (SRV01)**

```powershell
Install-WindowsFeature System-Insights -IncludeManagementTools
Get-InsightsCapability
Invoke-InsightsCapability -Name 'CPU capacity forecasting' -Confirm:$false
Get-InsightsCapabilityResult -Name 'CPU capacity forecasting'
Get-InsightsCapabilitySchedule -Name 'Volume consumption forecasting'
Set-InsightsCapabilitySchedule -Name 'Volume consumption forecasting' -Daily -At 03:00
Add-InsightsCapabilityAction -Name 'Volume consumption forecasting' -Type Warning `
    -Action 'C:\Scripts\Clear-LabTempFiles.ps1' -ActionCredential (Get-Credential CORP\svc-insights)
```

`C:\Scripts\Clear-LabTempFiles.ps1` is any small cleanup script you write (for example removing files older than 7 days
from `C:\Temp`); `svc-insights` is a lab account with local admin rights on SRV01. A fresh lab has little history, so results often report *insufficient data* — that is the expected first result; the
capabilities need days of data. Windows Admin Center shows the same in its *System Insights* extension.

**Task 5 — PowerShell logging (SRV01, then DC01 GPO)**

```powershell
.\Enable-LabPowerShellLogging.ps1 -WhatIf
.\Enable-LabPowerShellLogging.ps1
# simulate an obfuscated command (harmless)
powershell.exe -NoProfile -EncodedCommand ([Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes('Get-Process | Select-Object -First 1')))
Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-PowerShell/Operational'; Id = 4104 } -MaxEvents 10 |
    Format-List TimeCreated, Message
Get-ChildItem C:\PSTranscripts -Recurse | Select-Object -Last 3
```

Event 4104 shows the **decoded** script block. Then make it permanent: GPO `SEC-PowerShell-Logging` linked to
`OU=Servers` and *Domain Controllers*: *Computer Configuration > Administrative Templates > Windows Components >
Windows PowerShell* > *Turn on PowerShell Script Block Logging*, *Turn on Module Logging* (module names `*`),
*Turn on PowerShell Transcription* (output to a write-only share in production). Remove the local values with
`.\Enable-LabPowerShellLogging.ps1 -Disable` and confirm the GPO re-creates them (`gpupdate /force`).

**Task 6 — Event log management (WEC01, DC01)**

```powershell
Get-WinEvent -ListLog Security, ForwardedEvents, 'Microsoft-Windows-PowerShell/Operational' |
    Format-Table LogName, MaximumSizeInBytes, LogMode, RecordCount
wevtutil sl ForwardedEvents /ms:2147483648
wevtutil epl Security C:\Logs\DC01-Security.evtx      # archive before clearing
```

Set Security log size and retention by GPO for all servers (*Computer Configuration > Policies > Windows Settings >
Security Settings > Event Log*).

## 9. Verification

| Command | Run on | What it proves |
|---|---|---|
| `logman query LAB-Baseline` | SRV01 | Status *Running*, output path, 15 s interval |
| `logman query LAB-Alert` | SRV01 | Alert *Running* with both thresholds |
| `Get-WinEvent -LogName Microsoft-Windows-Diagnosis-PLA/Operational -MaxEvents 5` | SRV01 | Event 2031 during the load test |
| `Get-WinEvent -LogName ForwardedEvents \| ? Id -eq 900` | WEC01 | Alert reached the collector |
| `Get-InsightsCapability` | SRV01 | Four built-in capabilities *Enabled*, schedule set |
| 4104 event with decoded text | SRV01 / WEC01 | Script block logging works and is forwarded |
| `gpresult /scope computer /r` | SRV01 | `SEC-PowerShell-Logging` applied |

## 10. Expected Output

Representative output (values will differ):

```text
PS C:\> logman query LAB-Alert

Name:                 LAB-Alert
Status:               Running
Root Path:            %systemdrive%\PerfLogs\Admin
...
Name:                 LAB-Alert\LAB-Alert
Type:                 Alert
Sample Interval:      15 second(s)
Threshold:            \Processor(_Total)\% Processor Time>85
                      \Memory\Available MBytes<300
Event Log:            On
The command completed successfully.
```

```text
PS C:\Labs> .\Get-LabPerformanceSnapshot.ps1 -ComputerName SRV01 | Format-Table -AutoSize

ComputerName Counter                                  Average Threshold      Status
------------ -------                                  ------- ---------      ------
SRV01        \Processor(_Total)\% Processor Time       97.412 > 85           CHECK
SRV01        \System\Processor Queue Length              6.2  > 4            CHECK
SRV01        \Memory\Available MBytes                  2210   < 410          OK
SRV01        \PhysicalDisk(_Total)\Avg. Disk sec/Read     0.002 > 0.02        OK
SRV01        TopProcess: powershell                      48.9 % of total CPU   INFO
```

```text
PS C:\> Get-InsightsCapabilityResult -Name 'CPU capacity forecasting'

Status Description
------ -----------
None   There is not enough data to make a prediction ...
```

## 11. Troubleshooting Scenarios

**Fault A — Alert never fires**

- *Break it:* `logman stop LAB-Alert`, or create the alert without `-el`.
- *Symptoms:* CPU at 100 % but no event 2031 and no forwarded event 900.
- *Diagnose:* `logman query LAB-Alert` (*Status Stopped* or *Event Log: Off*); `Get-ScheduledTask -TaskPath \Lab\ | Get-ScheduledTaskInfo` (*LastTaskResult*).
- *Fix:* `logman start LAB-Alert`, or recreate with `-el`. Set the DCS to restart at boot in *Properties > Schedule* (or recreate it after a reboot) — counter alerts do not start by themselves.

**Fault B — Forwarded health events missing on WEC01**

- *Break it:* the subscription filters only the Security log.
- *Symptoms:* event 900 exists on SRV01 but not in ForwardedEvents.
- *Diagnose:* `wecutil gs Academy-Security`, `wecutil gr Academy-Security` (runtime status per source).
- *Fix:* add *Application* (and PLA/PowerShell logs) to the query or create a dedicated subscription; for PowerShell/Operational, NETWORK SERVICE needs read access, granted by *Event Log Readers* membership as in Lab 05-04.

**Fault C — No 4104 events although the policy is set**

- *Break it:* set `EnableScriptBlockLogging` under `HKCU` instead of `HKLM`, or run only `powershell.exe -Version 2`.
- *Symptoms:* the log stays empty for commands you run.
- *Diagnose:* `Get-ItemProperty HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging`; `Get-WindowsOptionalFeature -Online -FeatureName MicrosoftWindowsPowerShellV2Root` (on Windows Server use `Get-WindowsFeature PowerShell-V2`).
- *Root cause:* policy in the wrong hive, or the PowerShell 2.0 engine bypasses script block logging.
- *Fix:* computer policy in HKLM/GPO; remove PowerShell 2.0 (`Uninstall-WindowsFeature PowerShell-V2`).

## 12. Final Solution

SRV01 runs `LAB-Baseline` (15 s counter DCS, 512 MB circular) and `LAB-Alert` (CPU > 85 % or Available MBytes < 300) whose
event 2031 triggers task `\Lab\LAB-PerfAlert-Forward`, writing Application event 900 that WEF delivers to WEC01. System
Insights capabilities are enabled and scheduled, with a remediation script on volume forecasting. `SEC-PowerShell-Logging`
turns on script block, module logging and transcription on servers and DCs; log sizes are set centrally.
Scripts: [New-LabDataCollectorSet.ps1](scripts/New-LabDataCollectorSet.ps1) ·
[Enable-LabPowerShellLogging.ps1](scripts/Enable-LabPowerShellLogging.ps1) ·
[Get-LabPerformanceSnapshot.ps1](scripts/Get-LabPerformanceSnapshot.ps1).

## 13. Lessons Learned

- A baseline is what makes a counter value meaningful; collect it before you need it.
- Counter alerts are local; bridge them into the event pipeline (event → task → forwarded event) or to Azure Monitor/WAC for central alerting.
- System Insights is useful only after it has history — enable it on day one.
- Script block logging (4104) records decoded code; it is the single most valuable PowerShell security log, and PowerShell 2.0 must be removed to keep it honest.
- Size and archive logs deliberately; a 20 MB Security log on a DC holds minutes, not days.

> **ملاحظة:** الخط الأساسي (Baseline) للأداء يجب جمعه قبل حدوث المشكلة؛ وسجل 4104 يُظهر نص سكربت PowerShell بعد فك التشفير.

## 14. Cleanup and Reset

Lab 05-04-03 benefits from PowerShell logging and the forwarding of event 900; keep them if you continue.

**Option A — revert checkpoints** (Hyper-V host): restore `pre-05-04-02` on DC01, SRV01 and WEC01.

**Option B — remove what the lab created.**

```powershell
# SRV01
logman stop LAB-Alert; logman delete LAB-Alert
logman stop LAB-Baseline; logman delete LAB-Baseline
Unregister-ScheduledTask -TaskName 'LAB-PerfAlert-Forward' -TaskPath '\Lab\' -Confirm:$false
.\Enable-LabPowerShellLogging.ps1 -Disable
Remove-Item C:\PerfLogs\LAB-Baseline, C:\PSTranscripts -Recurse -Force
Get-InsightsCapability | Disable-InsightsCapability -Confirm:$false
Uninstall-WindowsFeature System-Insights
# DC01
Remove-GPO -Name 'SEC-PowerShell-Logging'
# WEC01
wecutil ds Academy-Health        # if you created it
```

**Option C — tear down.** Delete the VMs or the GNS3 project (`python3 tools/gns3_lab.py` / `tools/gns3_launcher.py`).
