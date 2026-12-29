# Lab 06-02-06 — Hybrid Runbook Worker Operations: Extension-Based Worker on an Arc Server, Credential Assets, Webhooks and an Update Manager Pre-Event

**Scope:** Modern — Azure Automation with Windows Server 2025 on-premises (Arc); maps to AZ-802 2.2.e, 2.2.c, 2.2.d.

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-02-06-hybrid-runbook-worker-operations` |
| Track / Module | Windows Server — [06-02 Azure Arc and Hybrid Management](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 210 minutes |
| Platforms | Hyper-V or VirtualBox (DC01, SRV-ARC01) + Microsoft Azure (learner subscription) |
| Requirements | `aa-lab-ops` from Lab 06-02-03, SRV-ARC01 Arc-enabled and domain-joined with RSAT AD PowerShell, Az PowerShell; not CML-Free compatible |
| Exam mapping | AZ-802 2.2.e runbooks · 2.2.c extensions on non-Azure machines · 2.2.d Update Manager pre/post events |
| Validation status | Static review — not executed in Azure or on a hypervisor |

> **Cost drivers.** Automation job minutes, hybrid worker usage per Microsoft's current pricing, Arc management features
> left on from other labs. Expect a small amount for one day; clean up in section 14.

## 1. Objective

- Create a **hybrid worker group** and add an Arc server as an **extension-based** worker (`HybridWorkerForWindows`).
- Run a runbook **on the worker** (`-RunOn`) that touches local services and Active Directory, with a **credential asset** instead of a secret in code.
- Decide between running as **Local System** and with **hybrid worker credentials**.
- Expose the runbook through an **expiring webhook** and use it as an **Update Manager pre-event**.
- Diagnose four injected faults with measurable success criteria.

## 2. Scenario

Before every patch window the print spooler on the branch server must be restarted and the number of disabled accounts
logged. The tasks must run inside the LAN, be started by Azure (schedule, webhook or patch event), and never contain passwords.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC/DNS | Windows Server 2025 (Lab 02-01) | 2 / 4 GB | 1 |
| SRV-ARC01 | Hybrid worker, Arc-enabled, CORP member | Windows Server 2025 Datacenter evaluation | 2 / 4 GB | 1 |
| Azure | `aa-lab-ops` (rg-lab-automation), SRV-ARC01 (rg-lab-arc) | Learner subscription | — | 1 |

Account on DC01: `svc-aa-reader` (standard domain user, no admin rights). On SRV-ARC01: `Install-WindowsFeature RSAT-AD-PowerShell`.

## 4. Topology

```mermaid
flowchart LR
    subgraph Azure
        AA["aa-lab-ops<br/>runbook Restart-LabServiceOnWorker<br/>credential LabAdReader · webhook"]
        HWG["hwg-lab"]
        MC["Maintenance configuration<br/>pre-event → webhook"]
    end
    SRV["SRV-ARC01 10.0.100.31<br/>HybridWorkerForWindows"] -- "outbound 443: pulls jobs" --> AA
    AA --- HWG
    MC -. "Event Grid pre-event" .-> AA
    SRV -- "LDAP/Kerberos with LabAdReader" --> DC01["DC01 10.0.100.10"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| SRV-ARC01 | Ethernet | 10.0.100.31/24 | 10.0.100.1 (NAT) | 10.0.100.10 |

## 6. VLAN Table

Not applicable — single lab segment with NAT.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/New-LabHybridWorkerGroup.ps1](scripts/New-LabHybridWorkerGroup.ps1) | Admin PC | Credential asset, worker group, worker + extension, report |
| [scripts/Restart-LabServiceOnWorker.runbook.ps1](scripts/Restart-LabServiceOnWorker.runbook.ps1) | Hybrid worker | Runbook body (allow-listed service restart, AD count, webhook input) |
| [scripts/Publish-LabWorkerRunbook.ps1](scripts/Publish-LabWorkerRunbook.ps1) | Admin PC | Import/publish, run on worker or sandbox, create webhook |

## 8. Implementation Steps

**Task 1 — Credential asset and group**

```powershell
.\New-LabHybridWorkerGroup.ps1 -Step Group      # enter CORP\svc-aa-reader and its password
```

**Task 2 — Worker**

```powershell
.\New-LabHybridWorkerGroup.ps1 -Step Worker
.\New-LabHybridWorkerGroup.ps1 -Step Report
```

On SRV-ARC01: `Get-Service HybridWorkerService` (name may differ by extension version — check `Get-Service *hybrid*`),
`C:\Packages\Plugins\Microsoft.Azure.Automation.HybridWorker.HybridWorkerForWindows\`, logs in
`C:\WindowsAzure\Logs\Plugins\Microsoft.Azure.Automation.HybridWorker.HybridWorkerForWindows\` and event log
*Applications and Services Logs → Microsoft-SMA → Operational*.

**Task 3 — Run on the worker vs in the sandbox**

```powershell
.\Publish-LabWorkerRunbook.ps1 -Step Publish
.\Publish-LabWorkerRunbook.ps1 -Step Run                     # on hwg-lab: Completed, Worker SRV-ARC01, identity NT AUTHORITY\SYSTEM
.\Publish-LabWorkerRunbook.ps1 -Step Run -RunOn ''           # sandbox: Failed - no ActiveDirectory module / no local service
.\Publish-LabWorkerRunbook.ps1 -Step Run -ServiceName BITS   # Failed by design: not in the allow list
```

The worker runs jobs as **Local System** unless *Hybrid worker credentials* are set on the group (portal: *Hybrid worker
groups → hwg-lab → Settings*). The runbook uses its own credential asset only for AD, which is the least-privilege pattern.

**Task 4 — Webhook**

```powershell
.\Publish-LabWorkerRunbook.ps1 -Step Webhook
$uri = Read-Host 'Paste the webhook URI'      # held only in this session
Invoke-RestMethod -Method Post -Uri $uri -Body (@{ ServiceName = 'W32Time' } | ConvertTo-Json) -ContentType 'application/json'
```

The response contains a `JobIds` array; check that job — the output shows *Started by webhook* in Verbose and the W32Time restart.

**Task 5 — Update Manager pre-event**

Portal: *Azure Update Manager → Maintenance configurations →* your configuration from Lab 06-02-04 (or create a small one
for SRV-ARC01) → **Events → + Event Subscription**: event type *Pre Maintenance Event*, endpoint type **Webhook** (paste the URI) or
**Automation runbook** where offered. Trigger a test by scheduling the window 15–20 minutes ahead (pre-events need lead time —
check the documented minimum). Verify the job ran before the patch run started.

**Task 6 — Fault injection (partner)**

| # | Injected fault |
|---|---|
| F1 | Credential asset `LabAdReader` updated with a wrong password |
| F2 | Webhook disabled (`Set-AzAutomationWebhook -Name wh-restart-service -IsEnabled $false …`) |
| F3 | `HybridWorkerExtension` removed from SRV-ARC01 (worker record left in the group) |
| F4 | Runbook edited (allow list now only `W32Time`) and saved as draft, **not published**; learner is asked why Spooler is still accepted |

**Measurable success criteria**

| # | Criterion | Evidence |
|---|---|---|
| S1 | Job on `hwg-lab` *Completed*, output shows SRV-ARC01, Spooler *Running* and an AD count | Job output |
| S2 | Same runbook in the sandbox fails with a clear reason | Job exception |
| S3 | Webhook POST creates a job within 1 minute; webhook expiry ≤ 7 days | `Get-AzAutomationWebhook` |
| S4 | Pre-event job finishes before the patch run of the window | Job times vs Update Manager history |
| S5 | No secret in runbook text or scripts; AD read uses `svc-aa-reader` | Code review, DC01 security log 4624 for svc-aa-reader |

## 9. Verification

| Command | Expected |
|---|---|
| `.\New-LabHybridWorkerGroup.ps1 -Step Report` | Worker listed, `LastSeenDateTime` recent, extension *Succeeded* |
| `Get-AzAutomationJob -ResourceGroupName rg-lab-automation -AutomationAccountName aa-lab-ops -RunbookName Restart-LabServiceOnWorker` | Jobs with `HybridWorker` = `hwg-lab` |
| `Get-AzAutomationWebhook … -Name wh-restart-service` | `IsEnabled True`, `ExpiryTime` within 7 days |
| `Get-WinEvent -LogName Microsoft-SMA/Operational -MaxEvents 10` (SRV-ARC01) | Job start/finish events |

## 10. Expected Output

Representative `-Step Run` on the worker:

```text
JobId                                Status    HybridWorker StartTime            EndTime
-----                                ------    ------------ ---------            -------
5e6f7a8b-0000-0000-0000-000000000000 Completed hwg-lab      04/01/2027 14:02:31  04/01/2027 14:02:52

Type    Summary
----    -------
Output  Worker: SRV-ARC01  Identity: NT AUTHORITY\SYSTEM
Output  @{Service=Spooler; Status=Running; RestartedAt=2027-01-04T14:02:45}
Output  Disabled user accounts under OU=Corp: 2
```

Representative sandbox run (`-RunOn ''`): `Status Failed`, exception about the `ActiveDirectory` module or service not found
(wording varies).

## 11. Troubleshooting Scenarios

Answer key for Task 6.

<details><summary>F1 — AD part fails, service restart works</summary>

- *Evidence:* Error stream from `Get-ADUser` (authentication failure); DC01 Security log 4625 for svc-aa-reader from SRV-ARC01.
- *Fix:* `Set-AzAutomationCredential` with the correct password. Rotate it through the asset, never in the runbook.

</details>

<details><summary>F2 — Webhook POST returns an error, no job</summary>

- *Evidence:* HTTP 4xx from the webhook endpoint (a disabled or expired webhook does not create a job); `IsEnabled False`.
- *Fix:* enable it, or create a new webhook if expired; update the pre-event subscription with the new URI.

</details>

<details><summary>F3 — Jobs stay Queued</summary>

- *Evidence:* `Status Queued` until the script stops waiting; worker `LastSeenDateTime` getting old; no extension on SRV-ARC01.
- *Root cause:* no healthy worker in the group pulls the job.
- *Fix:* re-run `-Step Worker` (or remove the stale worker record, then add again); check Arc connectivity first (`azcmagent show`).

</details>

<details><summary>F4 — Edited runbook "ignored"</summary>

- *Evidence:* portal shows *Edit* status with a draft; jobs still accept Spooler.
- *Root cause:* jobs started by API, schedule, webhook and pre-event run the **published** version.
- *Fix:* publish (after a Test-pane run on the hybrid group).

</details>

## 12. Final Solution

`hwg-lab` contains SRV-ARC01 via `HybridWorkerForWindows`; `Restart-LabServiceOnWorker` is published, runs on the worker,
restarts only allow-listed services and reads AD with the `LabAdReader` credential asset; `wh-restart-service` (≤ 7 days)
starts it on the worker and serves as the pre-maintenance event of the patch schedule.

## 13. Lessons Learned

- Cloud sandbox for Azure-only tasks, hybrid worker for anything in the LAN; the agent-based worker is retired — use the extension.
- Local System is powerful: constrain what the runbook accepts (allow lists) and use dedicated credential assets for other systems.
- Webhook URIs are bearer secrets: short expiry, stored in a vault, rotated by re-creation.
- Pre/post events turn patching into an orchestrated change (drain, stop services, notify) instead of a blind reboot.

> **ملاحظة:** العامل الهجين يشغّل المهام كـ Local System افتراضياً؛ قيّد مدخلات الكتيب واستخدم Credential asset بأقل صلاحية.

### References

- Deploy an extension-based Hybrid Runbook Worker: <https://learn.microsoft.com/azure/automation/extension-based-hybrid-runbook-worker-install>
- Run runbooks on a Hybrid Runbook Worker: <https://learn.microsoft.com/azure/automation/automation-hrw-run-runbooks>
- Start a runbook from a webhook: <https://learn.microsoft.com/azure/automation/automation-webhooks>
- Pre and post events in Azure Update Manager: <https://learn.microsoft.com/azure/update-manager/pre-post-scripts-overview>

## 14. Cleanup and Reset

1. Azure: remove the event subscription from the maintenance configuration; `Remove-AzAutomationWebhook … -Name wh-restart-service`.
2. `Remove-AzConnectedMachineExtension -ResourceGroupName rg-lab-arc -MachineName SRV-ARC01 -Name HybridWorkerExtension`; remove the worker record and the group (`Remove-AzAutomationHybridRunbookWorker`, `Remove-AzAutomationHybridRunbookWorkerGroup`).
3. `Remove-AzAutomationCredential … -Name LabAdReader`; DC01: disable or remove `svc-aa-reader`.
4. If finished with Automation and Arc: `Remove-AzResourceGroup rg-lab-automation -Force`, `azcmagent disconnect` on SRV-ARC01, `Remove-AzResourceGroup rg-lab-arc -Force`. Or revert the VMs to pre-lab checkpoints after the Azure cleanup.
