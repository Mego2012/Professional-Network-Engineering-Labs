# Lab 06-06-06 — Azure Monitoring Fault Hunt: DCR Association, Wrong Channel, Wrong Workspace, Alert Window, Silent Action Group and VM Insights Gaps

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-06-06-azure-monitoring-fault-hunt` |
| Track / Module | Windows Server — [06-06 Hybrid Security and Monitoring](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — six injected faults, answer key, measurable criteria |
| Difficulty | Expert |
| Estimated time | 180 minutes |
| Platforms | Hyper-V, VirtualBox or VMware Workstation (2 VMs) + your own Azure subscription |
| Requirements | End state of [lab 06-06-02](../win-lab-06-06-02-ama-dcr-alerts-and-vm-insights/README.md) — section 3 |
| Exam mapping | AZ-802 7.1.f, 7.1.g, 7.1.h (confirm on learn.microsoft.com) |
| Scope | Modern — Azure Monitor Agent, DCRs, alerts, VM insights |
| Validation status | Static review — not executed against a live subscription; outputs are representative |

> **Cost.** Log Analytics ingestion in two workspaces, one B2s VM, alert rules. Tagged where created; section 14
> deletes `rg-lab-06-06-02`.

## 1. Objective

- Test an Azure Monitor pipeline end to end: **source → agent → DCR (what) → destination (where) → query → alert → action**.
- Find faults in DCR associations, XPath channels and destinations from evidence, not by re-reading settings.
- Debug alert rules with their history and by running the query manually; test action groups.
- Restore VM insights data for a hybrid server.

### Success criteria (measurable)

| # | Criterion | Evidence |
|---|---|---|
| S1 | A synthetic Application error (`eventcreate ... /ID 901`) from SRV01 **and** VM-AZ01 appears in `law-lab-06-06` within 10 min | KQL |
| S2 | `law-lab-other` receives no new rows after the fix | KQL against the other workspace |
| S3 | Stopping AMA on SRV01 for 15 min fires the heartbeat alert within 15 min and an e-mail arrives | Alert history + mailbox |
| S4 | Action group test notification succeeds | *Test action group* result |
| S5 | `InsightsMetrics` rows for SRV01 in the last 15 min; VM insights shows SRV01 as monitored | KQL / portal |
| S6 | Root-cause table with pipeline stage per fault | Notes |

## 2. Scenario

SRV01 was unreachable for two hours last night and no alert reached the on-call engineer. The monitoring dashboard
shows gaps for both servers. Several people "optimised" the setup during a cost review.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| DC01 | DC, DNS | Windows Server 2025 evaluation | 1 |
| SRV01 | Arc-enabled server with AMA | Windows Server 2025 evaluation + Connected Machine agent | 1 |
| AZURE | `rg-lab-06-06-02` (workspaces, DCRs, alerts, action group), VM-AZ01 | Azure | 1 |

**Requirements (lab.yaml `requirements`):**

- End state of lab 06-06-02 (workspace, `dcr-windows-basic`, heartbeat and CPU alerts, `ag-lab-oncall`, VM insights on SRV01 and VM-AZ01).
- Azure subscription you own; cost drivers above.
- Windows Server 2025 evaluation (180-day, free) x2; Az PowerShell 12.x+ with Az.Monitor.

## 4. Topology

```mermaid
flowchart LR
    SRV["SRV01 · AMA"] --> DCR["dcr-windows-basic"]
    VM["VM-AZ01 · AMA"] --> DCR
    DCR --> LAW[("law-lab-06-06")]
    DCR -. "wrong destination?" .-> OTHER[("law-lab-other")]
    LAW --> AL["Heartbeat alert"] --> AG["ag-lab-oncall"]
    SRV --> VMI["MSVMI DCR → InsightsMetrics"]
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
| [scripts/Invoke-LabAzMonitorFault.ps1](scripts/Invoke-LabAzMonitorFault.ps1) | Partner workstation | **Answer key** — F1/F3/F6 by Az PowerShell, F2/F4/F5 printed portal steps; `-WhatIf` |
| [../win-lab-06-06-02-ama-dcr-alerts-and-vm-insights/scripts/dcr-windows-basic.json](../win-lab-06-06-02-ama-dcr-alerts-and-vm-insights/scripts/dcr-windows-basic.json) | (reference) | Known-good DCR definition |

## 8. Implementation Steps

### Task 1 — End-to-end test before injection

On SRV01 and VM-AZ01: `eventcreate /T ERROR /ID 901 /L APPLICATION /SO LabTest /D "pipeline test"`. Measure the
time until `Event | where EventID == 901` shows both. Test the action group (*Test action group* in the portal).

### Task 2 — Injection (partner)

`.\Invoke-LabAzMonitorFault.ps1 -Fault F1,F2,F3,F4,F5,F6` and the printed portal steps.

### Task 3 — Hunt along the pipeline

| Stage | Evidence |
|---|---|
| Agent | `Heartbeat \| summarize max(TimeGenerated) by Computer` (both workspaces); `azcmagent extension list` |
| What (DCR) | `Get-AzDataCollectionRuleAssociation -ResourceUri <id>` per machine; DCR JSON view in the portal (`dataSources`, XPath channel names); test each XPath locally with `Get-WinEvent -LogName <channel> -FilterXPath` |
| Where (destination) | DCR `destinations`; `union withsource=T Event, Heartbeat \| summarize count() by T, Computer` in **both** workspaces |
| Query/alert | Alert rule *History*; run the rule's KQL manually; compare condition window with frequency and ingestion delay |
| Action | Action group receivers; *Test action group* |
| VM insights | Associations named `MSVMI-*`; `InsightsMetrics \| summarize max(TimeGenerated) by Computer` |

### Task 4 — Fix, rerun the end-to-end test, document S6

## 9. Verification

| Check | Query / action | Expected |
|---|---|---|
| S1 | `Event \| where EventID == 901 \| project TimeGenerated, Computer` | Both machines within 10 min |
| S2 | Same in `law-lab-other` after the fix time | No new rows |
| S3 | Stop `AzureMonitorAgent` on SRV01 15 min | Alert fired + e-mail |
| S4 | Test action group | Success |
| S5 | `InsightsMetrics \| where Computer startswith "SRV01" \| summarize max(TimeGenerated)` | < 15 min ago |

## 10. Expected Output

```text
Heartbeat | summarize LastSeen = max(TimeGenerated) by Computer          // in law-lab-other during F3
Computer  LastSeen
--------  --------
VM-AZ01   2026-12-29T14:21:07Z

PS> Get-AzDataCollectionRuleAssociation -ResourceUri $arc.Id | Select Name, DataCollectionRuleId   # during F1 + F6
(no output)
```

## 11. Troubleshooting Scenarios

<details><summary>Answer key</summary>

| Fault | Stage | Root cause | Fix |
|---|---|---|---|
| F1 | What | SRV01 lost its association to `dcr-windows-basic` → AMA collects nothing from it (only heartbeat if another DCR remains) | `New-AzDataCollectionRuleAssociation` |
| F2 | What | XPath channel `Applications` does not exist → Application errors never collected | Correct the channel name; test XPath locally first |
| F3 | Where | DCR destination switched to `law-lab-other` → data arrives, but in the wrong workspace; alerts and dashboards on `law-lab-06-06` see nothing | Restore the destination; delete `law-lab-other` |
| F4 | Alert | Condition `LastSeen < ago(24h)` can only fire after a day of silence | Restore `ago(10m)`; keep lookback ≥ frequency and allow for ingestion delay |
| F5 | Action | Action group exists but has no receivers → alerts fire silently | Re-add the e-mail receiver (and a second channel); test |
| F6 | VM insights | `MSVMI-*` association removed → no `InsightsMetrics`, SRV01 shown as not monitored | Re-enable VM insights for SRV01 or re-create the association |

</details>

## 12. Final Solution

SRV01 and VM-AZ01 send events and counters through the correct DCR to `law-lab-06-06`; VM insights data flows for
SRV01; the heartbeat alert fires within 15 minutes and `ag-lab-oncall` delivers e-mail. `law-lab-other` is deleted.
S1–S6 met.

## 13. Lessons Learned

- Every stage can fail silently; synthetic events are the only honest test.
- "Data is missing" may mean "data is somewhere else" — check destinations.
- An alert is only as good as its window and its action group.
- VM insights depends on its own DCR association, separate from your operational DCRs.

## 14. Cleanup and Reset

```powershell
Remove-AzOperationalInsightsWorkspace -ResourceGroupName rg-lab-06-06-02 -Name law-lab-other -Force -ErrorAction SilentlyContinue
Get-AzConnectedMachineExtension -ResourceGroupName rg-lab-arc -MachineName SRV01 -Name AzureMonitorWindowsAgent | Remove-AzConnectedMachineExtension
Remove-AzResourceGroup rg-lab-06-06-02 -Force
```

Delete VM-AZ01's resource group and any `MSVMI-*` DCR left in another resource group.
