# Lab 06-06-04 — DCR Design and VM Insights Operations: Role-Based DCRs, XPath Cost Control, Policy Association, VM Insights for Arc and Four Tickets

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-06-04-dcr-design-and-vm-insights-operations` |
| Track / Module | Windows Server — [06-06 Hybrid Security and Monitoring](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — design, deploy at scale, then four tickets |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | Hyper-V, VirtualBox or VMware Workstation (3 VMs) + your own Azure subscription |
| Requirements | End state of [lab 06-06-02](../win-lab-06-06-02-ama-dcr-alerts-and-vm-insights/README.md); DC01 and SRV02 Arc-enabled — section 3 |
| Exam mapping | AZ-802 7.1.f, 7.1.h (confirm on learn.microsoft.com) |
| Scope | Modern — Azure Monitor Agent, DCRs, Azure Policy, VM insights |
| Validation status | Static review — not executed against a live subscription; outputs are representative |

> **Cost.** Log Analytics ingestion is the driver; the `Usage` table queries in task 4 measure it. Policy assignments
> and remediation are free. Tagged `lab=win-lab-06-06-04`.

## 1. Objective

- Design **role-based DCRs**: collect per role only the events and counters someone will query or alert on.
- Associate DCRs at scale with **Azure Policy** using tags, including remediation of existing machines.
- Measure ingestion per table and per computer and compare with the design estimate.
- Operate **VM insights** across Azure and Arc machines: performance comparison, workbook queries, Map prerequisites.

### Success criteria (measurable)

| # | Criterion | Evidence |
|---|---|---|
| S1 | DC01 sends Directory Service/DNS/DFSR events and the five Security IDs only — no other Security events | `Event` / `SecurityEvent` queries |
| S2 | SRV01 and SRV02 receive `dcr-role-fileserver` through policy (no manual association) | Policy compliance + `Get-AzDataCollectionRuleAssociation` |
| S3 | Daily ingestion for the lab ≤ your written estimate + 25 % | `Usage` query |
| S4 | Free space per volume (C: and D:) visible for every file server | `Perf` query by `InstanceName` |
| S5 | VM insights Performance view lists all four machines | Portal / `InsightsMetrics` |

## 2. Scenario

The single basic DCR from the pilot is now on every server. Directory teams miss DC events, file server teams miss
per-volume space data, and finance asks why the workspace bill doubled last week. You redesign collection by role.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| DC01 | DC, Arc-enabled, tag `role=dc` | Windows Server 2025 evaluation + Connected Machine agent | 1 |
| SRV01, SRV02 | File servers, Arc-enabled, tag `role=fileserver` (SRV02 newly onboarded) | Windows Server 2025 evaluation + Connected Machine agent | 2 |
| AZURE | Workspace from lab 06-06-02, new DCRs, policy assignments, VM-AZ01 | Azure | 1 |

**Requirements (lab.yaml `requirements`):**

- End state of lab 06-06-02; DC01 and SRV02 onboarded to Azure Arc in `rg-lab-arc`.
- Azure subscription you own; cost drivers above.
- Az PowerShell 12.x+ with Az.Monitor and Az.PolicyInsights.

## 4. Topology

```mermaid
flowchart LR
    DC["DC01 role=dc"] --> LAW[("law-lab-06-06")]
    F1["SRV01 role=fileserver"] --> LAW
    F2["SRV02 role=fileserver"] --> LAW
    POL["Azure Policy<br/>tag → DCR association"] -.-> DC
    POL -.-> F1
    POL -.-> F2
    D1["dcr-role-dc"] -.-> POL
    D2["dcr-role-fileserver"] -.-> POL
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS |
|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 127.0.0.1 |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.10 |
| SRV02 | Ethernet | 10.0.100.21/24 | 10.0.100.10 |
| VM-AZ01 | NIC | 10.6.1.4/24 | Azure-provided |

## 6. VLAN Table

Not applicable — one on-premises segment with NAT; Azure `vnet-lab` 10.6.0.0/16.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/New-LabRoleDcrs.ps1](scripts/New-LabRoleDcrs.ps1) | Admin workstation | Creates `dcr-role-dc` and `dcr-role-fileserver`; `-WhatIf` |

## 8. Implementation Steps

### Task 1 — Design on paper

For each role list: questions the team asks (*who locked out X?*, *is DFSR stuck?*, *which volume fills up?*), the
event/counter that answers it, and an estimate of events per day (count them locally with `Get-WinEvent -FilterXPath`
over the last 24 h). Multiply by roughly 1 KB per event for a first ingestion estimate.

### Task 2 — Create the DCRs

```powershell
.\New-LabRoleDcrs.ps1 -WhatIf
.\New-LabRoleDcrs.ps1
```

Read the generated JSON in `%TEMP%`. Note: Security events collected by a plain DCR land in the `Event` table; the
Microsoft Sentinel / Defender connectors route them to `SecurityEvent` — check which table you get.

### Task 3 — Associate by policy

1. Tag the Arc machines: `Update-AzTag -ResourceId <id> -Tag @{ role = 'dc' } -Operation Merge` (and `fileserver`).
2. Assign the built-in policy that associates Windows machines with a DCR (search *"associated with a Data
   Collection Rule"* in the policy definitions) twice at `rg-lab-arc` scope — one per DCR — with a tag condition, or
   build a small custom policy with a `tags['role']` condition if the built-in has no tag filter.
3. Create remediation tasks for existing machines (`Start-AzPolicyRemediation`), wait, and check associations.
4. Remove the old `*-basic` associations from lab 06-06-02.

### Task 4 — Measure cost

```kusto
Usage
| where TimeGenerated > ago(1d) and IsBillable == true
| summarize GB = sum(Quantity) / 1024 by DataType
| order by GB desc

Event
| where TimeGenerated > ago(1d)
| summarize count() by Computer, EventLog, EventID
| order by count_ desc
```

### Task 5 — VM insights operations

Enable VM insights for DC01, SRV01 and SRV02 (same workspace). Compare *Available memory* and *Logical disk space
used %* across machines in the Performance view; save a workbook with:

```kusto
InsightsMetrics
| where Namespace == "LogicalDisk" and Name == "FreeSpacePercentage"
| extend Disk = tostring(parse_json(Tags)["vm.azm.ms/mountId"])
| summarize FreePct = avg(Val) by Computer, Disk, bin(TimeGenerated, 1h)
```

### Task 6 — Tickets (partner injects; answer key in section 11)

1. *"Workspace ingestion tripled since Tuesday."*
2. *"SRV02 has no file server data in the workspace."*
3. *"The Map tab in VM insights is empty for every server."*
4. *"The capacity report shows one free-space line per server instead of one per volume."*

## 9. Verification

| Check | Query / command | Expected |
|---|---|---|
| S1 | `Event \| where Computer startswith "DC01" and EventLog == "Security" \| summarize count() by EventID` | Only 4625, 4740, 4728, 4732, 4756 |
| S2 | Policy compliance; `Get-AzDataCollectionRuleAssociation -ResourceUri <SRV02 id>` | Compliant; `dcr-role-fileserver` |
| S3 | `Usage` query | Within estimate + 25 % |
| S4 | `Perf \| where CounterName == "% Free Space" \| summarize by Computer, InstanceName` | C:, D: per file server |
| S5 | VM insights Performance | Four machines |

## 10. Expected Output

```text
Usage | where TimeGenerated > ago(1d) and IsBillable == true | summarize GB = sum(Quantity) / 1024 by DataType
DataType        GB
--------        --
Perf            0.041
InsightsMetrics 0.036
Event           0.012
Heartbeat       0.003
```

## 11. Troubleshooting Scenarios

<details><summary>Answer key</summary>

| Ticket | Inject | Root cause | Fix |
|---|---|---|---|
| 1 | Add `Security!*` to `dcr-role-dc` (portal → DCR → Data sources) | Every Security event of every DC is collected | Return to the ID-filtered XPath; check `Usage` the next day |
| 2 | Remove the `role` tag from SRV02 (or never run remediation) | Policy only associates compliant-by-condition machines; existing ones need remediation | Tag, run remediation, check association |
| 3 | Nothing — Map needs the **Dependency agent** and *processes and dependencies* enabled | VM insights was enabled with performance only | Enable processes and dependencies (installs the Dependency agent) if the Map is required, or document that it is not used |
| 4 | Change counter specifier to `\LogicalDisk(_Total)\% Free Space` | `_Total` aggregates all volumes | Use `\LogicalDisk(*)\...` (or `InsightsMetrics` per mountId) |

</details>

## 12. Final Solution

Two role-based DCRs associated by tag-driven Azure Policy, old basic associations removed, ingestion measured and
within estimate, per-volume free space available, VM insights enabled for all hybrid servers with a saved workbook.

## 13. Lessons Learned

- Design DCRs from questions, not from "collect everything".
- Policy plus tags makes collection follow the server's role automatically — remediation handles existing machines.
- `Usage` is the first query when the bill moves.
- Counter instances matter: `_Total` hides the volume that is full.

## 14. Cleanup and Reset

```powershell
Get-AzPolicyAssignment -Scope (Get-AzResourceGroup rg-lab-arc).ResourceId | Where-Object { $_.Properties.DisplayName -like '*DCR*' } | Remove-AzPolicyAssignment
Remove-AzDataCollectionRule -ResourceGroupName rg-lab-06-06-02 -Name dcr-role-dc
Remove-AzDataCollectionRule -ResourceGroupName rg-lab-06-06-02 -Name dcr-role-fileserver
```

Or delete `rg-lab-06-06-02` entirely (lab 06-06-06 rebuilds what it needs).
