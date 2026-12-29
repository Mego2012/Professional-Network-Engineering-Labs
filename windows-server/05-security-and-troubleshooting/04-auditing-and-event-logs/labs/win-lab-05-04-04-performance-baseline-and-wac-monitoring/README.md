# Lab 05-04-04 — Performance Baseline and Monitoring: Data Collector Sets with logman, Counter Alerts, WAC Performance Monitor, System Insights and Guided Triage

| Item | Value |
|---|---|
| Lab ID | `win-lab-05-04-04-performance-baseline-and-wac-monitoring` |
| Track / Module | Windows Server — [05-04 Auditing and Event Logs](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) |
| Difficulty | Beginner |
| Estimated time | 150 minutes |
| Platforms | Hyper-V, VMware Workstation or VirtualBox (3 VMs) |
| Requirements | Windows Server 2025 evaluation x3, Windows Admin Center, diskspd — section 3 |
| Exam mapping | AZ-802 7.1.a, 7.1.b, 7.1.c, 7.1.d, 7.2.e, 7.2.h (confirm on learn.microsoft.com) |
| Scope | Modern — Windows Server 2025, Windows Admin Center |
| Validation status | Static review — not executed on a hypervisor; outputs are representative |

## 1. Objective

- Create a counter **data collector set** and a **performance counter alert** with `logman`, and read them in Performance Monitor.
- Build a **Windows Admin Center** Performance Monitor workspace for two servers and use the Events, Processes and Storage tools.
- Enable **System Insights**, run a forecast and read the result.
- Follow a guided triage for CPU, memory, disk and storage symptoms.

## 2. Scenario

SRV01 will host a new application. Before go-live, operations wants a baseline, a simple CPU alert, a WAC view for
the on-call team and capacity forecasts — and a one-page triage routine for the first incidents.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | AD DS, DNS | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| SRV01 | Monitored server, 20 GB data disk E: | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| MGMT01 | Windows Admin Center gateway | Windows Server 2025 evaluation | 2 / 4 GB | 1 |

**Requirements (lab.yaml `requirements`):**

- Windows Server 2025 evaluation (180-day, free) x3.
- Windows Admin Center (free) on MGMT01; diskspd (free) copied to `C:\Tools` on SRV01.
- Hypervisor: Hyper-V, VMware Workstation or VirtualBox; SRV01 with a 20 GB data disk formatted as E:.

## 4. Topology

```mermaid
flowchart LR
    ADM["Admin browser"] -->|"HTTPS 443"| WAC["MGMT01 10.0.100.30<br/>Windows Admin Center"]
    WAC -->|"WinRM 5985"| S1["SRV01 10.0.100.20<br/>DCS · alert · System Insights"]
    WAC -->|"WinRM 5985"| DC["DC01 10.0.100.10"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS |
|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 127.0.0.1 |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.10 |
| MGMT01 | Ethernet | 10.0.100.30/24 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — one untagged segment.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/New-LabBaselineDcs.ps1](scripts/New-LabBaselineDcs.ps1) | SRV01 | Creates `Lab-Baseline` and `Lab-CpuAlert`; `-Load Cpu\|Memory\|Disk` generates bounded load; `-WhatIf` |

## 8. Implementation Steps

### Task 1 — Data collector set and alert (7.1.a, 7.1.b)

```powershell
.\New-LabBaselineDcs.ps1 -WhatIf
.\New-LabBaselineDcs.ps1
logman query Lab-Baseline
```

Open `perfmon.msc` → *Data Collector Sets > User Defined*: inspect both sets. For `Lab-CpuAlert` open *Properties >
Alert Action* and confirm *Log an entry in the application event log*. Let the baseline run for at least 30 minutes
of normal activity, then `logman stop Lab-Baseline` and open the `.blg` in Performance Monitor (*View log data*).

```powershell
relog C:\PerfLogs\Lab-Baseline_000001.blg -f csv -o C:\PerfLogs\baseline.csv
logman start Lab-Baseline
```

### Task 2 — Windows Admin Center (7.1.c)

1. Install WAC on MGMT01, browse to `https://mgmt01.corp.example.com`, add SRV01 and DC01.
2. SRV01 → *Performance Monitor* → *Blank workspace*: add `% Processor Time`, `Available MBytes`, `Avg. Disk sec/Transfer`
   for SRV01 **and** DC01 in one graph; save the workspace as *Lab-OnCall*.
3. Use *Events* (filter *System*, level *Error*), *Processes* (sort by CPU) and *Storage* (volumes and free space).
4. Note what WAC does **not** do on its own: send alerts. Read the *Monitoring alerts* / Azure Monitor entry and
   write one sentence on what it would onboard (agent, workspace, alert rules — see module 06-06).

### Task 3 — System Insights (7.1.d)

```powershell
Add-WindowsFeature System-Insights -IncludeManagementTools
Get-InsightsCapability | Select-Object Name, Enabled
Invoke-InsightsCapability -Name 'Volume consumption forecasting' -Confirm:$false
Get-InsightsCapabilityResult -Name 'Volume consumption forecasting'
Get-InsightsCapabilitySchedule -Name 'CPU capacity forecasting'
```

On a fresh lab server the status is usually *None* (not enough history) — record it and check again at the end of the
module. Install the System Insights extension in WAC and open the same capability there.

### Task 4 — Guided triage (7.2.e, 7.2.h)

Run each load for 5 minutes and answer the four questions: *which resource? which counter proves it? which process?
what is normal (baseline)?*

| Load | Start | Expected evidence |
|---|---|---|
| CPU | `.\New-LabBaselineDcs.ps1 -Load Cpu` | `% Processor Time` > 85 %, queue length rising; event **2031** in *Microsoft-Windows-Diagnosis-PLA/Operational*; WAC Processes shows `powershell.exe` jobs |
| Memory | `-Load Memory` | `Available MBytes` falling, `Committed Bytes` rising; Resource Monitor *Memory* tab; the process with growing *Private Bytes* |
| Disk | `-Load Disk` | `Avg. Disk sec/Write` and queue length on E: high; Resource Monitor *Disk* tab shows `diskspd.exe` |
| Storage | `fsutil file createnew E:\fill.bin 17179869184` | `% Free Space` on E: < 15 %; WAC Storage; `Get-Volume E`; System Insights forecast changes after the next run |

```powershell
Get-WinEvent -LogName Microsoft-Windows-Diagnosis-PLA/Operational -MaxEvents 5 | Where-Object Id -eq 2031 | Format-List TimeCreated, Message
Get-Counter '\Process(*)\% Processor Time' -SampleInterval 2 -MaxSamples 3 | Select-Object -Expand CounterSamples | Sort-Object CookedValue -Desc | Select-Object -First 5 InstanceName, CookedValue
```

Delete `E:\fill.bin` afterwards.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| DCS | `logman query Lab-Baseline` | Status Running, output in `C:\PerfLogs` |
| Alert | `logman query Lab-CpuAlert`; PLA log | Running; 2031 during CPU load |
| WAC | Workspace *Lab-OnCall* | Counters from two servers |
| System Insights | `Get-InsightsCapabilityResult` | A status (None/Ok/Warning) with timestamp |
| Triage | Notes | Four loads mapped to counter + process |

## 10. Expected Output

```text
PS> logman query
Data Collector Set                      Type                          Status
-------------------------------------------------------------------------------
Lab-Baseline                            Counter                       Running
Lab-CpuAlert                            Alert                         Running

PS> Get-WinEvent -LogName Microsoft-Windows-Diagnosis-PLA/Operational -MaxEvents 1 | Format-List Id, Message
Id      : 2031
Message : Performance counter \Processor(_Total)\% Processor Time has tripped its alert threshold. The counter value
          of 97.41 is over the limit value of 85.000000. 85.000000 is the alert threshold value.
```

## 11. Troubleshooting Scenarios

| Symptom | Cause | Fix |
|---|---|---|
| `logman create` fails *Data Collector Set already exists* | Re-run | `logman delete Lab-Baseline` or use `-ow` where supported |
| No 2031 event | Alert not started, threshold not reached long enough, or event action unchecked | `logman query Lab-CpuAlert`; verify *Alert Action* |
| WAC cannot connect to SRV01 | WinRM not reachable or Kerberos delegation for the gateway | `Test-WSMan srv01`; use *Manage as* with explicit credentials |
| System Insights *None* | Not enough history | Expected on new servers |
| Disk counters show `_Total` only | Instance wildcard missing | Use `\LogicalDisk(*)\...` |

## 12. Final Solution

SRV01 runs `Lab-Baseline` (15 s, circular 512 MB) and `Lab-CpuAlert` (> 85 %, event 2031); MGMT01 provides the
*Lab-OnCall* WAC workspace; System Insights capabilities are enabled with default schedules; the triage notes map
each load to its counter and process.

## 13. Lessons Learned

- A baseline turns "slow" into a measurable deviation.
- Counter alerts are cheap local alerting — forward their events to be seen.
- WAC is a viewer and management tool; alert rules live in Azure Monitor or on the server.
- Forecasts need history; enable System Insights early.

## 14. Cleanup and Reset

```powershell
logman stop Lab-Baseline; logman delete Lab-Baseline
logman stop Lab-CpuAlert; logman delete Lab-CpuAlert
Get-Job LabCpu* -ErrorAction SilentlyContinue | Remove-Job -Force
Remove-Item E:\fill.bin, E:\load.dat -ErrorAction SilentlyContinue
Remove-WindowsFeature System-Insights
```

Uninstall Windows Admin Center from MGMT01 or revert the VMs to their pre-lab checkpoints. Keep the baseline if you
continue with lab 05-04-05.
