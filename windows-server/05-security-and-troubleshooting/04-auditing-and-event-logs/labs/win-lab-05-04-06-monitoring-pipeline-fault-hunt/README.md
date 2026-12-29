# Lab 05-04-06 — Monitoring Pipeline Fault Hunt: Silent Data Collector Sets, Broken Counter Alerts, Disabled PLA Log, System Insights Gaps and WAC Reachability

| Item | Value |
|---|---|
| Lab ID | `win-lab-05-04-06-monitoring-pipeline-fault-hunt` |
| Track / Module | Windows Server — [05-04 Auditing and Event Logs](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — six injected faults, answer key, measurable criteria |
| Difficulty | Expert |
| Estimated time | 180 minutes |
| Platforms | Hyper-V, VMware Workstation or VirtualBox (3 VMs) |
| Requirements | End state of [lab 05-04-04](../win-lab-05-04-04-performance-baseline-and-wac-monitoring/README.md) — section 3 |
| Exam mapping | AZ-802 7.1.b, 7.1.c, 7.1.d (confirm on learn.microsoft.com) |
| Scope | Modern — Windows Server 2025, Windows Admin Center |
| Validation status | Static review — not executed on a hypervisor; outputs are representative |

## 1. Objective

- Test a monitoring pipeline end to end (collect → evaluate → act → record → view) instead of trusting configuration screens.
- Inspect DCS run conditions, alert thresholds and actions with `logman` and Performance Monitor.
- Restore System Insights capabilities and schedules and prove a fresh result.
- Restore WAC connectivity without opening WinRM to everybody.

### Success criteria (measurable)

| # | Criterion | Evidence |
|---|---|---|
| S1 | `Lab-Baseline` collects continuously: the current `.blg` covers ≥ 20 minutes | `relog <file> -q` (begin/end time) |
| S2 | A 5-minute CPU load produces at least one event 2031 within 2 minutes of the start | PLA/Operational log |
| S3 | `Get-InsightsCapability` shows all four capabilities enabled; schedules enabled; a result newer than the fix | `Get-InsightsCapabilityResult` timestamp |
| S4 | WAC connects to SRV01; WinRM HTTP allowed only from 10.0.100.30 and 10.0.100.51 (PAW) | WAC + `Get-NetFirewallAddressFilter` |
| S5 | Root-cause table for six faults | Notes |

## 2. Scenario

Last night SRV01 ran at 100 % CPU for an hour and nobody was alerted. In the morning the on-call engineer could not
open SRV01 in Windows Admin Center either. Everything "is configured" — find out why the pipeline is silent.

## 3. Required Devices

Same as lab 05-04-04: DC01 (10.0.100.10), SRV01 (10.0.100.20), MGMT01 (10.0.100.30, WAC).

**Requirements (lab.yaml `requirements`):**

- End state of lab 05-04-04 (`Lab-Baseline`, `Lab-CpuAlert`, System Insights on SRV01; WAC on MGMT01).
- Windows Server 2025 evaluation (180-day, free) x3.
- Hypervisor: Hyper-V, VMware Workstation or VirtualBox.

## 4. Topology

```mermaid
flowchart LR
    subgraph SRV01["SRV01 10.0.100.20"]
      C["Collect<br/>Lab-Baseline"] --> E["Evaluate<br/>Lab-CpuAlert"] --> A["Act<br/>event 2031"] --> R["Record<br/>PLA/Operational"]
      SI["System Insights"]
    end
    WAC["MGMT01 WAC 10.0.100.30"] -->|"WinRM 5985"| SRV01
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
| [scripts/Invoke-LabMonitoringFault.ps1](scripts/Invoke-LabMonitoringFault.ps1) | SRV01 | **Answer key** — six injections; `-WhatIf` |
| [../win-lab-05-04-04-performance-baseline-and-wac-monitoring/scripts/New-LabBaselineDcs.ps1](../win-lab-05-04-04-performance-baseline-and-wac-monitoring/scripts/New-LabBaselineDcs.ps1) | SRV01 | `-Load Cpu` as the synthetic test |

## 8. Implementation Steps

### Task 1 — Prove the healthy pipeline (before injection)

Run `New-LabBaselineDcs.ps1 -Load Cpu -Minutes 5` and record: time to first 2031 event, `.blg` growth, WAC Overview
showing the spike. This is your end-to-end test; you will repeat it after the fixes.

### Task 2 — Injection (partner)

`.\Invoke-LabMonitoringFault.ps1 -Fault F1,F2,F3,F4,F5,F6` on SRV01.

### Task 3 — Hunt, stage by stage

| Stage | Evidence |
|---|---|
| View (WAC) | WAC error for SRV01; from MGMT01 `Test-WSMan srv01` and `Test-NetConnection srv01 -Port 5985`; on SRV01 `Get-NetFirewallRule -Name WINRM-HTTP-In-TCP \| Get-NetFirewallAddressFilter` |
| Collect | `logman query Lab-Baseline` (look at *Duration*/*Run for*), size and time span of `.blg` files (`relog file.blg -q`) |
| Evaluate | `logman query Lab-CpuAlert` — threshold line; Performance Monitor *Alerts* tab |
| Act | Same query — *Event log: Off/On*; *Alert Action* tab |
| Record | `wevtutil gl Microsoft-Windows-Diagnosis-PLA/Operational` (`enabled: false`) |
| Forecast | `Get-InsightsCapability`; `Get-InsightsCapabilitySchedule -Name ...`; last result time |

### Task 4 — Fix, rerun the end-to-end test, document

Use `logman update counter Lab-Baseline -rf 00:00:00` (or delete/recreate) and restart; `logman update alert
Lab-CpuAlert -th ... -el`; `wevtutil sl ... /e:true`; `Enable-InsightsCapability`, `Enable-InsightsCapabilitySchedule`,
`Invoke-InsightsCapability`; `Set-NetFirewallRule -Name WINRM-HTTP-In-TCP -RemoteAddress 10.0.100.30, 10.0.100.51`.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| S1 | `relog C:\PerfLogs\Lab-Baseline*.blg -q` | Begin/end ≥ 20 min apart |
| S2 | `-Load Cpu` + `Get-WinEvent -LogName Microsoft-Windows-Diagnosis-PLA/Operational -FilterXPath '*[System[EventID=2031]]' -MaxEvents 1` | Event within 2 min |
| S3 | `Get-InsightsCapability`; `Get-InsightsCapabilityResult -Name 'CPU capacity forecasting'` | Enabled; recent timestamp |
| S4 | WAC; firewall address filter | Connected; two addresses only |

## 10. Expected Output

```text
PS> logman query Lab-CpuAlert          # during F2 + F3 (excerpt)
Name:                 Lab-CpuAlert
Status:               Running
Sample Interval:      15 second(s)
Thresholds:
    \Processor(_Total)\% Processor Time>850
Event Log:            Off

PS> wevtutil gl Microsoft-Windows-Diagnosis-PLA/Operational | Select-String enabled
enabled: false
```

## 11. Troubleshooting Scenarios

<details><summary>Answer key</summary>

| Fault | Stage | Root cause | Fix | Prevention |
|---|---|---|---|---|
| F1 | Collect | DCS stop condition: run 1 minute per start | Remove the duration (`-rf 00:00:00`) or use a schedule with restart | Check `.blg` time span weekly |
| F2 | Evaluate | Threshold 850 % can never be reached | Set `>85` | Store DCS definitions as XML templates (`logman export`) and diff |
| F3 | Act | Event-log action off — alert fires into nothing | `-el` | End-to-end synthetic test after each change |
| F4 | Record | PLA Operational channel disabled | `wevtutil sl ... /e:true` | Monitor channel state with WEF/WAC |
| F5 | Forecast | Capability disabled, schedule off | Enable both, run once | Report capability state with `Get-InsightsCapability` |
| F6 | View | WinRM inbound limited to a wrong address | Scope to WAC gateway + PAW | Manage the rule by GPO, document gateway IPs |

</details>

## 12. Final Solution

`Lab-Baseline` collects continuously, `Lab-CpuAlert` fires at 85 % and logs 2031 to an enabled PLA channel, System
Insights runs all capabilities on schedule, and WinRM is reachable from the WAC gateway and PAW only. The synthetic
CPU test passes end to end (S1–S5).

## 13. Lessons Learned

- Monitoring has stages; test them end to end with a synthetic event, not by reading settings.
- An alert without an action, or an action into a disabled log, is silence.
- Restricting management protocols is right — but keep the management hosts in the scope.

## 14. Cleanup and Reset

```powershell
logman stop Lab-Baseline; logman delete Lab-Baseline
logman stop Lab-CpuAlert; logman delete Lab-CpuAlert
wevtutil sl Microsoft-Windows-Diagnosis-PLA/Operational /e:true
Set-NetFirewallRule -Name WINRM-HTTP-In-TCP -RemoteAddress Any
```

Or revert SRV01 to its pre-lab checkpoint.
