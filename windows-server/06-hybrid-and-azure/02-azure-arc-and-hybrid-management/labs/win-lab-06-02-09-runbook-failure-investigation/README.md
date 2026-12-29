# Lab 06-02-09 — Runbook Failure Investigation: Identity RBAC, Missing Assets, Unpublished Fixes, Parameter Binding, Disabled Schedules and Offline Workers

**Scope:** Modern — Azure Automation (cloud sandbox and extension-based hybrid worker on an Arc server); maps to AZ-802 2.2.e.

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-02-09-runbook-failure-investigation` |
| Track / Module | Windows Server — [06-02 Azure Arc and Hybrid Management](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | Microsoft Azure (learner subscription) + Hyper-V or VirtualBox (SRV-ARC01 hybrid worker) |
| Requirements | `aa-lab-ops` with identity (Lab 06-02-03), `hwg-lab` with SRV-ARC01 (Lab 06-02-06), Az PowerShell, a partner; not CML-Free compatible |
| Exam mapping | AZ-802 2.2.e create and run Azure Automation runbooks |
| Validation status | Static review — not executed in Azure or on a hypervisor |

> **Cost.** About 30 short jobs plus two hourly schedules for a few hours — small. Disable the schedules as soon as you finish (section 14).

## 1. Objective

- Investigate failed, stopped and stuck jobs from **job history, exceptions and streams**, not by re-running blindly.
- Separate **authorization** (identity RBAC), **asset**, **publishing**, **parameter binding**, **scheduling** and **worker** faults.
- Know which identity a job uses: the **Automation account's** identity in the sandbox, the **machine's** identity on an Arc hybrid worker.
- Analyse a **fair-share** history (3-hour sandbox limit) and choose the right remedy.
- Restore the nightly report in both places and meet measurable success criteria.

## 2. Scenario

The governance report `Get-LabNightlyReport` ran every hour in the sandbox (`report-cloud`) and on the branch worker
(`report-hybrid`). After a handover to a new team, the dashboard shows red jobs, missing runs and one job that "never
finishes". The previous admin left a note: "fixed the typo, all good".

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| SRV-ARC01 | Hybrid worker in `hwg-lab`, Arc-enabled; Az.Accounts and Az.Resources installed for all users | Windows Server 2025 Datacenter evaluation | 2 / 4 GB | 1 |
| ADMIN-PC | Partner and learner scripts | Your PC or Windows 11 evaluation VM | — | 1 |
| Azure | `aa-lab-ops`, `rg-lab-automation` | Learner subscription | — | 1 |

Hybrid prerequisites: on SRV-ARC01 `Install-Module Az.Accounts, Az.Resources, Az.Monitor -Scope AllUsers`, and the **Arc
machine's** managed identity needs *Reader* on `rg-lab-automation`
(`New-AzRoleAssignment -ObjectId (Get-AzConnectedMachine -ResourceGroupName rg-lab-arc -Name SRV-ARC01).IdentityPrincipalId -RoleDefinitionName Reader -Scope <rg id>`),
because `Connect-AzAccount -Identity` on an Arc hybrid worker signs in as the machine, not as the Automation account.

## 4. Topology

```mermaid
flowchart LR
    ADM["ADMIN-PC 10.0.100.60<br/>Get-LabAutomationJobReport.ps1"] -- "Az PowerShell" --> AA
    subgraph Azure
        AA["aa-lab-ops<br/>Get-LabNightlyReport · ReportTagName<br/>report-cloud · report-hybrid"]
        SB["Cloud sandbox<br/>identity: Automation account"]
        RG["rg-lab-automation"]
    end
    AA --> SB --> RG
    SRV["SRV-ARC01 10.0.100.31<br/>hwg-lab worker<br/>identity: Arc machine"] -- "pulls jobs, 443" --> AA
    SRV --> RG
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| SRV-ARC01 | Ethernet | 10.0.100.31/24 | 10.0.100.1 (NAT) | 10.0.100.10 or host resolver |
| ADMIN-PC | Ethernet | 10.0.100.60/24 | 10.0.100.1 (NAT) | Host resolver |

## 6. VLAN Table

Not applicable — single lab segment with NAT.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Get-LabNightlyReport.runbook.ps1](scripts/Get-LabNightlyReport.runbook.ps1) | Sandbox / worker | Runbook body |
| [scripts/New-LabRunbookFaultBaseline.ps1](scripts/New-LabRunbookFaultBaseline.ps1) | Admin PC | Variable, publish, two schedules, baseline jobs |
| [scripts/Invoke-LabRunbookFaultInjection.ps1](scripts/Invoke-LabRunbookFaultInjection.ps1) | Admin PC (partner) | Faults F1, F2, F3, F5, F7 |
| [scripts/Get-LabAutomationJobReport.ps1](scripts/Get-LabAutomationJobReport.ps1) | Admin PC (learner) | Read-only report by section |

## 8. Implementation Steps

**Task 1 — Baseline**

```powershell
.\New-LabRunbookFaultBaseline.ps1
# wait ~5 minutes, then
.\Get-LabAutomationJobReport.ps1 -Section Jobs | Format-Table -AutoSize -Wrap
```

Both baseline jobs must be *Completed* — one `RunOn Azure`, one `hwg-lab`. Save the output of every section
(`-Section Schedules/Assets/Identity/Runbooks/Workers`) to files as the known-good state.

**Task 2 — Injection (partner)**

```powershell
.\Invoke-LabRunbookFaultInjection.ps1 -Fault F1, F2, F3, F5, F7
```

Then F6 by hand: pause or shut down SRV-ARC01. Start two manual jobs (`Start-AzAutomationRunbook … -Parameters @{Days=7}` once
without and once with `-RunOn hwg-lab`) so there is history, and wait for at least one scheduled run of `report-hybrid`.

**Task 3 — Investigate.** Use only read-only commands until you have a written hypothesis per symptom:

```powershell
.\Get-LabAutomationJobReport.ps1 -Section Jobs      | Format-Table -AutoSize -Wrap
.\Get-LabAutomationJobReport.ps1 -Section Schedules | Format-Table -AutoSize
.\Get-LabAutomationJobReport.ps1 -Section Assets
.\Get-LabAutomationJobReport.ps1 -Section Identity
.\Get-LabAutomationJobReport.ps1 -Section Runbooks
.\Get-LabAutomationJobReport.ps1 -Section Workers
Get-AzAutomationJobOutput -ResourceGroupName rg-lab-automation -AutomationAccountName aa-lab-ops -Id <jobId> -Stream Any |
    Get-AzAutomationJobOutputRecord | Select-Object -ExpandProperty Value
```

In the portal compare *Runbooks → Get-LabNightlyReport → View* (published) with *Edit* (draft).

**Task 4 — Fair-share analysis (paper fault F4).** A colleague moved a heavy inventory runbook to the sandbox. Its history:

| Job | Status | Start | End | Note in the job |
|---|---|---|---|---|
| a1 | Running | 01:00 | — | Output reached item 4 100 of 9 000 |
| a1 | (restarted) | about 04:00 | — | Output starts again at item 1 |
| a1 | (restarted) | about 07:00 | — | Output starts again at item 1 |
| a1 | Failed/Stopped | about 10:00 | about 10:00 | Exception mentions the job being stopped after repeated evictions |

Explain what happened and propose two fixes (answer key in section 11). Do not reproduce it — it takes over nine hours.

**Task 5 — Fix and verify.** Repair every fault, re-run both manual jobs, wait for one scheduled run of each schedule.

**Measurable success criteria**

| # | Criterion | Evidence |
|---|---|---|
| S1 | Manual jobs in the sandbox and on `hwg-lab` *Completed* with the report object | Jobs section + output |
| S2 | `report-cloud` and `report-hybrid` each produce a *Completed* job after the fix | Jobs section, `Created` times |
| S3 | Published runbook equals the source file (no misspelled cmdlet); runbook state *Published*, no pending draft | Portal *View*, Runbooks section |
| S4 | Account identity has *Reader* on `rg-lab-automation` only; Arc machine identity likewise | Identity section, `Get-AzRoleAssignment` |
| S5 | Schedule links carry `Days=7` (integer) | Schedules section |
| S6 | Written F4 analysis with two remedies | Notes |

## 9. Verification

| Command | Expected after fixes |
|---|---|
| `-Section Runbooks` | `Get-LabNightlyReport Published` |
| `-Section Assets` | `ReportTagName` present, not encrypted |
| `-Section Schedules` | Both enabled; links with `Days=7`; `report-hybrid` RunOn `hwg-lab` |
| `-Section Workers` | SRV-ARC01 `LastSeenDateTime` within minutes |
| `-Section Jobs` | Newest jobs *Completed* |

## 10. Expected Output

Representative `-Section Jobs` during the investigation (abridged):

```text
Runbook              Status    RunOn   Created          Params        Exception
-------              ------    -----   -------          ------        ---------
Get-LabNightlyReport Failed    Azure   04/01/2027 15:02 Days=7        The term 'Get-AzResoruce' is not recognized ...
Get-LabNightlyReport Queued    hwg-lab 04/01/2027 15:01 Days=7
Get-LabNightlyReport Failed    hwg-lab 04/01/2027 15:00 Days=all      Cannot process argument transformation on parameter 'Days' ...
```

After fixing F3 the cloud job fails differently — that is expected, because F1 and F2 were hiding behind it:
first `Get-AutomationVariable` (asset not found), then the authorization error from `Get-AzResource`. Fix in that order;
each fix uncovers the next layer. Exact error texts vary by module version.

## 11. Troubleshooting Scenarios

Answer key — use after Task 5.

<details><summary>F3 — "fixed the typo, all good"</summary>

- *Evidence:* published version contains `Get-AzResoruce`; the draft is correct; Test pane succeeds, schedules fail.
- *Fix:* Publish the draft. Process: every change is tested in the Test pane and then published — or deployed from source control.

</details>

<details><summary>F2 — Variable asset missing</summary>

- *Evidence:* Error stream at `Get-AutomationVariable`; Assets section has no `ReportTagName`.
- *Fix:* `New-AzAutomationVariable -Name ReportTagName -Value Owner -Encrypted $false`. Consider a default in code (`if (-not $tag) { $tag = 'Owner' }`) for non-critical settings.

</details>

<details><summary>F1 — Authorization failure in the sandbox only</summary>

- *Evidence:* sandbox job fails at `Get-AzResource` with an authorization error; the hybrid job (once the worker runs) succeeds — different identity.
- *Root cause:* the account identity lost Reader; the hybrid worker uses the Arc machine's identity, which still has it.
- *Fix:* `New-AzRoleAssignment -ObjectId <account principalId> -RoleDefinitionName Reader -Scope <rg id>`.

</details>

<details><summary>F5 — No cloud runs at all</summary>

- *Evidence:* no `report-cloud` jobs after the injection time; schedule `IsEnabled False`.
- *Fix:* `Set-AzAutomationSchedule … -Name report-cloud -IsEnabled $true`. Also check expiry and time zone on schedules that "silently stop".

</details>

<details><summary>F6 — Hybrid jobs stay Queued</summary>

- *Evidence:* status Queued; worker `LastSeenDateTime` old; SRV-ARC01 off/paused (Arc shows *Disconnected* after a while).
- *Fix:* bring the worker back; for resilience put at least two workers in the group.

</details>

<details><summary>F7 — Parameter binding failure</summary>

- *Evidence:* job fails before the first line runs; exception about converting `all` to `Int32`; schedule link parameters `Days=all`.
- *Fix:* unregister and register the link with `@{ Days = 7 }`; validate parameters with types and `ValidateRange` (as the runbook does) so bad input fails fast and clearly.

</details>

<details><summary>F4 — Fair share (analysis)</summary>

- *Explanation:* the cloud sandbox unloads jobs that run longer than 3 hours (fair share). A PowerShell runbook without checkpoints restarts from the beginning, so it never finishes and is finally stopped/failed after repeated evictions (see the current documentation for the exact retry behaviour).
- *Remedies:* run it on a **hybrid worker** (no fair-share limit), and/or split the work into smaller child jobs (for example per resource group, started in parallel or in batches) that each finish well within 3 hours.

</details>

## 12. Final Solution

`Get-LabNightlyReport` is published from the correct source, reads `ReportTagName`, authenticates as the account identity in
the sandbox and as the Arc machine identity on `hwg-lab` (both Reader on the RG), and runs hourly from two enabled schedules
with `Days=7`; the worker is online. Long-running inventory work is moved to the hybrid worker or split into child jobs.

## 13. Lessons Learned

- Read the exception and the first Error record before touching anything; faults stack, and fixing one reveals the next.
- Draft ≠ published; Test pane success proves nothing about schedules.
- The identity depends on where the job runs.
- Typed, validated parameters turn bad schedule data into an immediate, clear failure.
- Sandbox jobs have a 3-hour fair-share limit; hybrid workers do not, but need patching, modules and monitoring like any server.

> **ملاحظة:** على العامل الهجين المبني على Arc يتم الدخول بهوية الجهاز نفسه، لا بهوية حساب Automation؛ امنح كلتيهما الصلاحية المناسبة.

### References

- Troubleshoot runbook issues: <https://learn.microsoft.com/azure/automation/troubleshoot/runbooks>
- Runbook execution in Azure Automation (fair share, sandboxes): <https://learn.microsoft.com/azure/automation/automation-runbook-execution>
- Use managed identities on Hybrid Runbook Workers: <https://learn.microsoft.com/azure/automation/automation-hrw-run-runbooks>

## 14. Cleanup and Reset

1. Disable or delete the schedules: `Remove-AzAutomationSchedule … -Name report-cloud -Force`, same for `report-hybrid`.
2. Remove the runbook and variable if not needed: `Remove-AzAutomationRunbook … -Name Get-LabNightlyReport -Force`, `Remove-AzAutomationVariable … -Name ReportTagName`.
3. Remove the Reader assignment of the Arc machine identity on `rg-lab-automation`.
4. End of the series: `Remove-AzResourceGroup rg-lab-automation -Force`, `azcmagent disconnect` on SRV-ARC01, `Remove-AzResourceGroup rg-lab-arc -Force`; or revert SRV-ARC01 to its pre-lab checkpoint after the Azure cleanup.
