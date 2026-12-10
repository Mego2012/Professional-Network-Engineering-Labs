# Lab 05-04-03 — Incident Investigation: Reconstruct a Windows Intrusion and a Performance Incident from Events

| Item | Value |
|---|---|
| Lab ID | `win-lab-05-04-03-incident-timeline-investigation` |
| Track / Module | Windows Server — [05-04 Auditing and Event Logs](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 + Windows 11 Enterprise evaluations; audit policy and WEF from Lab 05-04; not CML-Free compatible |
| Exam mapping | AZ-802 — 7.1.e manage event logs, 7.1.a Performance Monitor, 7.2.e troubleshoot performance issues |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Reconstruct a simulated intrusion — password spray, new privileged account, scheduled-task persistence, cleared log — as a **timeline** from DC, member-server and forwarded events.
- Prove the value of **Windows Event Forwarding**: recover evidence from WEC01 after the attacker cleared the local Security log.
- Investigate the resulting **performance incident** (sustained high CPU) with counters, process owner/parent/command line and link it back to the persistence mechanism.
- Contain, eradicate and document: disable the account, remove the task, preserve logs, write the incident report.

## 2. Scenario

Tuesday 14:00 at `corp.example.com`: users report that the reports application on SRV01 is "very slow", and
the SOC notices that the Security log of SRV01 was cleared at lunchtime. The instructor has replayed a small,
harmless attack. You are the incident responder: you must say what happened, when, from where, with which
account, whether it is still running, and what to fix — using only Windows built-in logs and tools.

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | AD DS, DNS, Security log source | Windows Server 2025/2022 Datacenter | 2 / 4 GB | 1 |
| SRV01 | Victim server, Security/PowerShell log source | Windows Server 2025/2022 Standard | 2 / 4 GB | 1 |
| WEC01 | Windows Event Collector, investigation host | Windows Server 2025/2022 Standard | 2 / 4 GB | 1 |
| CL01 | "Attacker" workstation inside the network | Windows 11 Enterprise 24H2 | 2 / 4 GB | 1 |
| LAB-SW | Isolated virtual switch | Hyper-V private virtual switch | — | 1 |

Prerequisites: Lab 05-04 (advanced audit policy incl. *Audit Other Object Access Events*, *Audit Process Creation*
with command line, and the WEF subscription forwarding the Security logs of DC01 and SRV01) and preferably
Lab 05-04-02 (PowerShell logging forwarded). Licences: Windows Server (180-day) and Windows 11 Enterprise (90-day)
evaluations. Not CML-Free compatible.

## 4. Topology

```mermaid
flowchart LR
    CL01["CL01 (Win 11)<br/>10.0.100.50/24<br/>spray source"] -- "Kerberos / NTLM attempts" --> DC01
    DC01["DC01<br/>10.0.100.10/24<br/>4625, 4771, 4720, 4728"] -- "Ethernet / port1" --- SW(("LAB-SW<br/>VLAN 100<br/>10.0.100.0/24"))
    SRV01["SRV01<br/>10.0.100.20/24<br/>4698, 4688, 4104, 1102"] -- "Ethernet / port2" --- SW
    WEC01["WEC01<br/>10.0.100.40/24<br/>ForwardedEvents"] -- "Ethernet / port3" --- SW
    CL01 -- "Ethernet / port4" --- SW
    DC01 -. WEF .-> WEC01
    SRV01 -. WEF .-> WEC01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 (reserved) | 127.0.0.1 | Domain controller |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10 | Victim server |
| WEC01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 | Collector |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.1 | 10.0.100.10 | Attacker workstation |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Members |
|---|---|---|---|---|
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 (reserved, no router) | All nodes, untagged |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Invoke-LabIncidentSimulation.ps1](scripts/Invoke-LabIncidentSimulation.ps1) | CL01 / DC01 (instructor) | Replays spray, admin account, CPU-burning task persistence, log clear (initial state) |
| [scripts/Get-LabIncidentTimeline.ps1](scripts/Get-LabIncidentTimeline.ps1) | WEC01 | Read-only normalised timeline (CSV/HTML) from local and forwarded logs |
| [scripts/Get-LabTopProcess.ps1](scripts/Get-LabTopProcess.ps1) | WEC01 | Read-only top CPU processes with owner, parent, command line and candidate tasks |

## 8. Implementation Steps

**Task 1 — Readiness check (learner, before the incident)**

```powershell
# DC01 and SRV01
auditpol /get /subcategory:"Logon","Account Lockout","User Account Management","Security Group Management","Other Object Access Events","Process Creation"
# WEC01
wecutil gr Academy-Security
Get-WinEvent -ListLog ForwardedEvents | Select-Object MaximumSizeInBytes, RecordCount
```

Fix any gap (Lab 05-04 section 8) — an investigation is only as good as the audit policy that was in place before it.
Checkpoint all VMs as `pre-05-04-03`.

**Task 2 — Incident replay (instructor)**

```powershell
# CL01 as a normal domain user
.\Invoke-LabIncidentSimulation.ps1 -Stage BruteForce -WhatIf
.\Invoke-LabIncidentSimulation.ps1 -Stage BruteForce
# DC01 as Domain Admin
.\Invoke-LabIncidentSimulation.ps1 -Stage Account, Persistence, ClearLog
```

**Task 3 — Triage the performance complaint (learner, WEC01)**

```powershell
Get-Counter -ComputerName SRV01 -Counter '\Processor(_Total)\% Processor Time', '\System\Processor Queue Length' -SampleInterval 2 -MaxSamples 5
.\Get-LabTopProcess.ps1 -ComputerName SRV01 | Format-List
```

On SRV01 confirm with *Resource Monitor* (`resmon.exe`, *CPU* tab, *Associated Handles/Modules*) and *Task Manager >
Details* (add *Command line*). Do **not** kill the process yet — note PID, owner, parent and command line first.

**Task 4 — Build the timeline (WEC01)**

```powershell
Get-WinEvent -ComputerName SRV01 -FilterHashtable @{ LogName = 'Security' } -MaxEvents 5 | Format-Table TimeCreated, Id
.\Get-LabIncidentTimeline.ps1 -Source 'WEC01|ForwardedEvents', 'DC01|Security', 'SRV01|Security', 'SRV01|Microsoft-Windows-PowerShell/Operational', 'SRV01|System' `
    -Start (Get-Date).AddHours(-6) -HtmlPath C:\Incident\timeline.html | Format-Table Time, Computer, Id, Category, Actor, Target -AutoSize
```

The SRV01 Security log begins with **1102** (cleared); the events before it exist only in *ForwardedEvents*.
Answer: first failed attempt, source IP/workstation, accounts targeted, lockouts (4740), who created `svc-update` (4720
*Subject*), when it became Domain Admin (4728), which account created the task (4698), the task's command (4698 XML /
4688 / 4104), and who cleared the log (1102 *Subject*).

**Task 5 — Contain and eradicate (DC01, SRV01)**

```powershell
# preserve evidence first
New-Item C:\Incident -ItemType Directory -Force | Out-Null
wevtutil epl ForwardedEvents C:\Incident\WEC01-Forwarded.evtx          # on WEC01
Export-ScheduledTask -TaskName UpdateCheck -TaskPath '\Microsoft\Windows\' -CimSession SRV01 | Set-Content C:\Incident\UpdateCheck.xml
# contain
Disable-ADAccount -Identity svc-update
Remove-ADGroupMember -Identity 'Domain Admins' -Members svc-update -Confirm:$false
Invoke-Command -ComputerName SRV01 -ScriptBlock {
    Stop-ScheduledTask -TaskName UpdateCheck -TaskPath '\Microsoft\Windows\'
    Unregister-ScheduledTask -TaskName UpdateCheck -TaskPath '\Microsoft\Windows\' -Confirm:$false
}
Stop-Process -Id <PID from Task 3> -Force          # on SRV01, after recording the evidence
```

Reset the passwords of the sprayed accounts that were locked or might be guessed, and check `krbtgt`/admin password
policy with the identity team (in a real compromise of a Domain Admin, follow Microsoft's AD forest recovery and
compromise guidance).

**Task 6 — Incident report** — one page: summary, timeline table (from the CSV), impact (CPU on SRV01, privileged
account created), root cause (weak passwords + no lockout alerting on spray), evidence locations, containment actions,
and improvements (alert on 4728 to Domain Admins, 1102, 4698 in `\Microsoft\Windows\`; FGPP and lockout from Lab 05-02-02;
Tier 0 controls from Lab 05-01-02).

## 9. Verification

| Command | Run on | What it proves |
|---|---|---|
| `Get-ADUser svc-update -Properties Enabled, MemberOf` | DC01 | Disabled, not in Domain Admins |
| `Get-ScheduledTask -TaskPath '\Microsoft\Windows\' -TaskName UpdateCheck` | SRV01 | Not found |
| `.\Get-LabTopProcess.ps1 -ComputerName SRV01` | WEC01 | No `powershell` process near 100 % CPU |
| `Get-Counter '\Processor(_Total)\% Processor Time' -ComputerName SRV01` | WEC01 | Back to baseline |
| `Import-Csv C:\Incident\timeline.csv \| Group-Object Category` | WEC01 | Timeline has spray, 4720, 4728, 4698, 1102 rows |
| `Test-Path C:\Incident\WEC01-Forwarded.evtx` | WEC01 | Evidence preserved before cleanup |

## 10. Expected Output

Representative output (values will differ):

```text
PS C:\Labs> .\Get-LabIncidentTimeline.ps1 -Source 'WEC01|ForwardedEvents','DC01|Security','SRV01|Security' -Start (Get-Date).AddHours(-6) |
>> Format-Table Time, Computer, Id, Category, Actor, Target -AutoSize

Time                Computer              Id   Category                 Actor            Target
----                --------              --   --------                 -----            ------
12/10/2026 12:01:03 DC01.corp.example.com 4771 Kerberos pre-auth failed                  alice
12/10/2026 12:01:04 DC01.corp.example.com 4771 Kerberos pre-auth failed                  bob
12/10/2026 12:01:09 DC01.corp.example.com 4740 Account locked out       CORP\DC01$       adm0-alice
12/10/2026 12:06:40 DC01.corp.example.com 4720 User created             CORP\adm0-bob    svc-update
12/10/2026 12:06:41 DC01.corp.example.com 4728 Added to global group    CORP\adm0-bob    Domain Admins
12/10/2026 12:07:15 SRV01.corp.example... 4698 Scheduled task created   CORP\adm0-bob    \Microsoft\Windows\UpdateCheck
12/10/2026 12:07:16 SRV01.corp.example... 4688 Process created          SRV01$           
12/10/2026 12:08:20 SRV01.corp.example... 1102 Security log cleared     CORP\adm0-bob    
```

```text
PS C:\Labs> .\Get-LabTopProcess.ps1 -ComputerName SRV01 | Select-Object -First 1 | Format-List

ComputerName   : SRV01
Process        : powershell
ProcessId      : 4412
CpuPercent     : 49.6
WorkingSetMB   : 71
Owner          : NT AUTHORITY\SYSTEM
Parent         : svchost.exe (1288)
CommandLine    : "powershell.exe" -NoProfile -WindowStyle Hidden -Command "$x=0; while ($true) { $x = ($x + 1) % 1000003 }"
CandidateTasks : \Microsoft\Windows\UpdateCheck
```

`CpuPercent` ≈ 100 / number of logical processors: a single-threaded loop saturates one core, which is why the
total CPU may look "only" 50 % on a 2-vCPU VM while the Processor Queue Length rises.

## 11. Troubleshooting Scenarios

**Fault A — Pre-clear events are gone everywhere**

- *Symptoms:* SRV01 Security log starts with 1102 and ForwardedEvents has nothing from SRV01 before it.
- *Diagnose:* `wecutil gr Academy-Security` (SRV01 *Inactive* / last heartbeat old); SRV01 `Microsoft-Windows-Forwarding/Operational` events; `Get-WinEvent -ListLog ForwardedEvents` (log full and overwriting?).
- *Root cause:* forwarding was broken or the collector log too small before the incident — evidence cannot be recreated.
- *Fix (for the future):* monitor subscription health, size ForwardedEvents generously, archive it; use DC01 evidence (4624/4625 by source workstation) to partly bridge the gap.

**Fault B — No 4698 or 4688 events**

- *Break it:* `auditpol /set /subcategory:"Other Object Access Events" /success:disable` on SRV01 before the replay.
- *Symptoms:* the task exists but nothing in the timeline says who created it.
- *Diagnose:* `auditpol /get /subcategory:"Other Object Access Events"`; the task's *Author* and *Date* in its XML and `Microsoft-Windows-TaskScheduler/Operational` event 106 (task registered) remain as secondary evidence (if that log is enabled).
- *Fix:* restore the audit GPO; enable `Microsoft-Windows-TaskScheduler/Operational` (`wevtutil sl Microsoft-Windows-TaskScheduler/Operational /e:true`).

**Fault C — Remote counters or CIM fail from WEC01**

- *Symptoms:* `Get-Counter -ComputerName SRV01` → *Unable to connect to the specified computer*; `Get-LabTopProcess.ps1` errors.
- *Diagnose:* `Test-NetConnection SRV01 -Port 5985`; `Get-NetFirewallRule -DisplayGroup 'Performance Logs and Alerts','Remote Event Log Management' | Format-Table DisplayName, Enabled`; `Get-Service RemoteRegistry -ComputerName SRV01` (remote counters use Remote Registry).
- *Fix:* enable the firewall rule groups and start Remote Registry on SRV01, or run the script locally via `Invoke-Command`.

**Fault D — Killing the process does not help**

- *Symptoms:* CPU drops, then returns after a reboot.
- *Root cause:* the persistence (startup task) was not removed.
- *Fix:* always remove the persistence mechanism found in the timeline (4698/7045/Run keys), then the process.

## 12. Final Solution

The timeline shows a password spray from CL01 (4771/4625, one lockout), creation of `svc-update` and its addition to
Domain Admins by a compromised admin session, a SYSTEM startup task `\Microsoft\Windows\UpdateCheck` on SRV01 running a
CPU-burning PowerShell loop (the "slow application"), and the Security log clear (1102). Evidence before the clear came
from WEC01's ForwardedEvents. The account is disabled and removed from Domain Admins, the task and process are gone, CPU is
back to baseline, logs are exported to `C:\Incident`, and the report lists detection improvements.
Scripts: [Invoke-LabIncidentSimulation.ps1](scripts/Invoke-LabIncidentSimulation.ps1) ·
[Get-LabIncidentTimeline.ps1](scripts/Get-LabIncidentTimeline.ps1) · [Get-LabTopProcess.ps1](scripts/Get-LabTopProcess.ps1).

## 13. Lessons Learned

- Central forwarding turns 1102 from "evidence destroyed" into "attacker detected".
- The *Subject* fields of 4720/4728/4698/1102 name the acting account — follow it back to its logon (4624) and source.
- Performance incidents can be security incidents: always capture owner, parent and command line before killing a process.
- Remove persistence before symptoms; otherwise the incident returns at the next reboot.
- Alert on a few high-value IDs (4728/4732/4756 to privileged groups, 1102, 4698, 7045, 4740 bursts) rather than collecting everything and reading nothing.

> **ملاحظة:** سجّل معرّف العملية ومالكها والعملية الأم وسطر الأوامر قبل إنهائها، ثم أزل آلية الاستمرارية (المهمة المجدولة) أولًا.

## 14. Cleanup and Reset

**Option A — revert checkpoints (recommended).** Restore `pre-05-04-03` on DC01, SRV01, WEC01 and CL01 together; this also
unlocks the sprayed accounts and removes `svc-update`.

**Option B — remove what the simulation created.**

```powershell
# DC01
Remove-ADUser -Identity svc-update -Confirm:$false
'alice', 'bob', 'adm0-alice' | ForEach-Object { Unlock-ADAccount -Identity $_ }
# SRV01
Get-ScheduledTask -TaskPath '\Microsoft\Windows\' -TaskName UpdateCheck -ErrorAction SilentlyContinue |
    Unregister-ScheduledTask -Confirm:$false
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object CommandLine -like '*1000003*' |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
# WEC01 - keep or delete the evidence folder
Remove-Item C:\Incident -Recurse -Force
```

**Option C — tear down.** Delete the VMs or the GNS3 project (`python3 tools/gns3_lab.py` / `tools/gns3_launcher.py`).
