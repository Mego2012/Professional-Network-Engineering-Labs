# Lab 06-06-02 — Azure Monitor Basics for Hybrid Servers: AMA, a Data Collection Rule with XPath, Heartbeat and CPU Alerts, VM Insights and Extension Checks

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-06-02-ama-dcr-alerts-and-vm-insights` |
| Track / Module | Windows Server — [06-06 Hybrid Security and Monitoring](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) |
| Difficulty | Beginner |
| Estimated time | 150 minutes |
| Platforms | Hyper-V, VirtualBox or VMware Workstation (2 VMs) + your own Azure subscription |
| Requirements | Azure subscription, Arc-enabled SRV01, Az PowerShell — section 3 |
| Exam mapping | AZ-802 7.1.f, 7.1.g, 7.1.h, 7.2.f (confirm on learn.microsoft.com) |
| Scope | Modern — Azure Monitor Agent, Log Analytics, Azure Arc |
| Validation status | Static review — not executed against a live subscription; outputs are representative |

> **Cost.** Log Analytics ingestion (this DCR collects errors only and four counters — typically well under 1 GB per
> month for two machines), one B2s VM (stop when idle), a few alert rules (log alerts bill per rule and evaluation
> frequency). Tagged `lab=win-lab-06-06-02`; section 14 deletes the resource group.

## 1. Objective

- Build the AMA data path: workspace → DCR (XPath + counters) → AMA extension → DCR association.
- Query `Heartbeat`, `Event` and `Perf` with KQL.
- Create a heartbeat **log search alert** and a CPU **metric alert** that notify through an **action group**.
- Enable **VM insights** and use the Performance view.
- Read extension status and logs on an Azure VM and an Arc-enabled server.

## 2. Scenario

Operations still RDPs into each server to look at Event Viewer. You prove, with one on-premises server and one Azure
VM, that Azure Monitor can collect the important events, show performance and page the on-call engineer.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| SRV01 | Arc-enabled server (resource group `rg-lab-arc`) | Windows Server 2025 evaluation + Connected Machine agent | 2 / 4 GB | 1 |
| AZURE | `rg-lab-06-06-02`: `law-lab-06-06`, `dcr-windows-basic`, `ag-lab-oncall`; VM-AZ01 (B2s, 10.6.1.4) | Azure | — | 1 |

**Requirements (lab.yaml `requirements`):**

- Azure subscription you own; cost drivers above.
- Windows Server 2025 evaluation (180-day, free) x2; SRV01 onboarded to Arc (lab 06-02-01); VM-AZ01 as in lab 06-06-01 task 1.
- Az PowerShell 12.x+ with Az.Monitor, Az.OperationalInsights, Az.ConnectedMachine.

## 4. Topology

```mermaid
flowchart LR
    SRV["SRV01 10.0.100.20<br/>Arc agent + AMA"] -->|"HTTPS 443"| LAW[("law-lab-06-06")]
    VM["VM-AZ01 10.6.1.4<br/>guest agent + AMA"] --> LAW
    DCR["dcr-windows-basic<br/>XPath errors + 4 counters"] -.->|"association"| SRV
    DCR -.->|"association"| VM
    LAW --> AL["Alerts: Heartbeat (log) · CPU (metric)"] --> AG["ag-lab-oncall (e-mail)"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS |
|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 127.0.0.1 |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.10 |
| VM-AZ01 | NIC | 10.6.1.4/24 | Azure-provided |

## 6. VLAN Table

Not applicable — one on-premises segment with NAT; Azure `vnet-lab` 10.6.0.0/16.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/New-LabMonitoring.ps1](scripts/New-LabMonitoring.ps1) | Admin workstation | Workspace, DCR, AMA on both machines, associations, action group; `-WhatIf` |
| [scripts/dcr-windows-basic.json](scripts/dcr-windows-basic.json) | (input) | DCR definition: XPath for System/Application errors, four counters |

## 8. Implementation Steps

### Task 1 — Test the XPath locally

On SRV01: `Get-WinEvent -LogName System -FilterXPath '*[System[(Level=1 or Level=2)]]' -MaxEvents 5`. The DCR uses
the same expression prefixed with the channel name (`System!...`).

### Task 2 — Build the data path

```powershell
Connect-AzAccount
.\New-LabMonitoring.ps1 -AlertEmail oncall@corp.example.com -WhatIf
.\New-LabMonitoring.ps1 -AlertEmail oncall@corp.example.com
```

After 10–15 minutes, in the workspace → *Logs*:

```kusto
Heartbeat | summarize LastSeen = max(TimeGenerated) by Computer, Category, OSType
Event | where TimeGenerated > ago(1h) | summarize count() by Computer, EventLog, EventLevelName
Perf | where CounterName == "% Processor Time" | summarize avg(CounterValue) by Computer, bin(TimeGenerated, 5m)
```

Generate one error event on SRV01 for testing: `eventcreate /T ERROR /ID 900 /L APPLICATION /SO LabTest /D "lab test"`.

### Task 3 — Alerts

1. **Log search alert** (portal → workspace → *Alerts* → *Create*): query
   `Heartbeat | summarize LastSeen = max(TimeGenerated) by Computer | where LastSeen < ago(10m)`; measure *Table rows*,
   split by `Computer`, threshold > 0, frequency 5 min, lookback 15 min, severity 1, action group `ag-lab-oncall`.
2. **Metric alert** on VM-AZ01: *Percentage CPU* > 85 average over 5 min, severity 2, same action group.
3. Test: stop the `AzureMonitorAgent` service on SRV01 for 15 minutes → heartbeat alert and e-mail; start it again
   → alert resolves. Run a CPU load on VM-AZ01 (lab 05-04-04 script `-Load Cpu`) → metric alert.

### Task 4 — VM insights

Portal → *Monitor* → *Insights* → *Virtual Machines* → *Not monitored* → enable for VM-AZ01 and SRV01 with the
existing workspace (AMA; leave *processes and dependencies* off unless you want the Map). The portal creates a
`MSVMI-...` DCR. After 15 minutes open the *Performance* tab and compare the two machines;
`InsightsMetrics | summarize count() by Computer, Namespace`.

### Task 5 — Extension status (7.2.f)

```powershell
Get-AzVMExtension -ResourceGroupName <vm rg> -VMName VM-AZ01 -Status | Select-Object Name, ProvisioningState, TypeHandlerVersion
Get-AzConnectedMachineExtension -ResourceGroupName rg-lab-arc -MachineName SRV01 | Select-Object Name, ProvisioningState, TypeHandlerVersion
```

On SRV01: `azcmagent show`, `azcmagent extension list`, `azcmagent config list`, and open
`C:\ProgramData\GuestConfig\extension_logs\Microsoft.Azure.Monitor.AzureMonitorWindowsAgent\`. On VM-AZ01 open
`C:\WindowsAzure\Logs\Plugins\Microsoft.Azure.Monitor.AzureMonitorWindowsAgent\`. Note where each machine type keeps its logs.

## 9. Verification

| Check | Evidence | Expected |
|---|---|---|
| Data path | `Heartbeat` query | Both computers, last seen < 2 min |
| Events | `Event` query | LabTest event 900 from SRV01; only error/critical events |
| Counters | `Perf` | Four counters per machine |
| Alerts | Alert history + e-mail | Heartbeat alert fired and resolved; CPU alert fired |
| VM insights | Performance tab, `InsightsMetrics` | Both machines |
| Extensions | Status commands | AMA *Succeeded* on both |

## 10. Expected Output

```text
Heartbeat | summarize LastSeen = max(TimeGenerated) by Computer, Category
Computer                Category              LastSeen
--------                --------              --------
SRV01.corp.example.com  Azure Monitor Agent   2026-12-29T11:02:41Z
VM-AZ01                 Azure Monitor Agent   2026-12-29T11:02:55Z

PS> azcmagent extension list
NAME                       VERSION     STATE
AzureMonitorWindowsAgent   1.x.x.x     Enabled
```

## 11. Troubleshooting Scenarios

| Symptom | Cause | Fix |
|---|---|---|
| Heartbeat present, no `Event` rows | XPath matches nothing or no association for this DCR | Test XPath locally; `Get-AzDataCollectionRuleAssociation` |
| No heartbeat from SRV01 | AMA not installed/failed, Arc agent disconnected, outbound blocked | `azcmagent show`; extension logs; `azcmagent check` |
| Heartbeat alert fires for VM-AZ01 when it is deallocated | Expected — stopped VMs send no heartbeat | Alert processing rule for maintenance or exclude |
| No e-mail | Action group e-mail not confirmed/opted out, or no action group on the rule | Test action group; check rule actions |
| VM insights shows no data for SRV01 | `MSVMI-` DCR not associated to the Arc machine | Re-enable; check associations |

## 12. Final Solution

Both machines send heartbeats, error events and four counters through AMA and `dcr-windows-basic`; VM insights is
enabled; heartbeat (log) and CPU (metric) alerts notify `ag-lab-oncall`; extension status and log locations are
documented for both machine types.

## 13. Lessons Learned

- AMA without a DCR association collects nothing — the association is the switch.
- XPath filters are the main cost control.
- Metric alerts are fast for platform metrics; log alerts cover anything you can query, including missing heartbeats.
- Azure VMs and Arc servers use different agents and log paths for extensions.

## 14. Cleanup and Reset

```powershell
Get-AzConnectedMachineExtension -ResourceGroupName rg-lab-arc -MachineName SRV01 -Name AzureMonitorWindowsAgent | Remove-AzConnectedMachineExtension
Remove-AzResourceGroup rg-lab-06-06-02 -Force      # workspace, DCRs, action group, alert rules
```

Delete the `MSVMI-...` DCR if it was created in another resource group, and VM-AZ01's resource group if you are not
continuing with lab 06-06-04.
