# Lab 06-02-03 — First Azure Automation Runbook: Managed Identity, Test Pane, Publish, Schedule, Parameters and Job Streams

**Scope:** Modern — Azure Automation; maps to AZ-802 2.2.e.

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-02-03-first-automation-runbook` |
| Track / Module | Windows Server — [06-02 Azure Arc and Hybrid Management](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 90 minutes |
| Platforms | Microsoft Azure (learner subscription); optional admin VM on Hyper-V or VirtualBox |
| Requirements | Azure subscription with Owner on the lab RG, Az PowerShell or Cloud Shell; not CML-Free compatible |
| Exam mapping | AZ-802 2.2.e create and run Azure Automation runbooks |
| Validation status | Static review — not executed in Azure |

> **Cost.** Automation job minutes beyond the monthly free allowance are billed; this lab uses a few minutes. The two
> network security groups are free. Delete the resource group in section 14.

## 1. Objective

- Create an **Automation account** with a **system-assigned managed identity** and give it the **least privilege** it needs.
- Write a parameterised PowerShell runbook that authenticates with `Connect-AzAccount -Identity`.
- Use the **Test pane**, then **Publish**, and prove that schedules and `Start-AzAutomationRunbook` run the **published** version.
- Pass **parameters**, link a **schedule**, and read the **Output, Warning, Error and Verbose** streams.

## 2. Scenario

FinOps wants a daily list of resources without an `Owner` tag. Nobody should run it by hand, and it must not use a
stored password or a Run As account (retired in September 2023).

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| ADMIN-PC | Runs Az PowerShell | Your PC, a Windows 11 evaluation VM or Cloud Shell | — | 1 |
| Azure | `rg-lab-automation`: `aa-lab-ops`, `nsg-tagged`, `nsg-untagged` | Learner subscription | — | 1 |

## 4. Topology

```mermaid
flowchart LR
    ADM["ADMIN-PC / Cloud Shell"] -- "Az PowerShell" --> AA["aa-lab-ops<br/>system-assigned identity"]
    AA -- "runbook job in cloud sandbox" --> ARM["Azure Resource Manager"]
    AA -. "Reader on rg-lab-automation only" .-> RG["rg-lab-automation<br/>nsg-tagged (Owner=netops) · nsg-untagged"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| ADMIN-PC | Ethernet | DHCP from host NAT | Host | Host |
| Azure services | Public endpoints | Microsoft-managed | — | — |

## 6. VLAN Table

Not applicable — no lab network; Azure is reached over the Internet.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/New-LabAutomationAccount.ps1](scripts/New-LabAutomationAccount.ps1) | Admin PC | RG, account + identity, Reader role, sample resources |
| [scripts/Get-LabTagReport.runbook.ps1](scripts/Get-LabTagReport.runbook.ps1) | Azure sandbox | Runbook body |
| [scripts/Start-LabRunbookDemo.ps1](scripts/Start-LabRunbookDemo.ps1) | Admin PC | `-Step Import / Publish / Run / Schedule` |

## 8. Implementation Steps

**Task 1 — Account and identity**

```powershell
Connect-AzAccount
.\New-LabAutomationAccount.ps1 -WhatIf
.\New-LabAutomationAccount.ps1
```

Portal: *aa-lab-ops → Account Settings → Identity* (system-assigned **On**) → *Azure role assignments* (Reader on the RG only).

**Task 2 — Read the runbook.** Open [Get-LabTagReport.runbook.ps1](scripts/Get-LabTagReport.runbook.ps1): parameters with
defaults, `Disable-AzContextAutosave -Scope Process`, `Connect-AzAccount -Identity`, objects to Output, a Warning and Verbose lines.

**Task 3 — Import and test**

```powershell
.\Start-LabRunbookDemo.ps1 -Step Import
```

Portal: *Runbooks → Get-LabTagReport → Edit → Test pane* → enter `TagName = Owner` → **Start**. Only `nsg-untagged` is listed — the Automation account
carries the `Owner` tag from Task 1 and `nsg-tagged` has `Owner=netops`. The Test pane runs the **draft**.

**Task 4 — Draft vs published**

1. Try `.\Start-LabRunbookDemo.ps1 -Step Run` **before** publishing → it fails (there is no published version yet).
2. `.\Start-LabRunbookDemo.ps1 -Step Publish`, then `-Step Run` → *Completed*, output lists `nsg-untagged`.
3. Edit the draft in the portal (add `Write-Output 'draft change'`), save but **do not publish**, run `-Step Run` again → the line is absent. Publish → it appears.

**Task 5 — Parameters and streams**

```powershell
.\Start-LabRunbookDemo.ps1 -Step Run -TagName CostCenter   # every resource lacks it → three objects
.\Start-LabRunbookDemo.ps1 -Step Run -TagName Lab          # all carry it except the two NSGs
```

In the portal open a job → *All Logs*: Output, Warning, Verbose (verbose appears because the runbook has *Log verbose records* on).

**Task 6 — Schedule**

```powershell
.\Start-LabRunbookDemo.ps1 -Step Schedule
Get-AzAutomationScheduledRunbook -ResourceGroupName rg-lab-automation -AutomationAccountName aa-lab-ops
```

Wait for the first run (15 minutes) and check *Jobs* — the job shows *Ran As: Schedule* and the parameters.

## 9. Verification

| Check | Expected |
|---|---|
| `(Get-AzAutomationAccount -ResourceGroupName rg-lab-automation -Name aa-lab-ops).Identity.PrincipalId` | A GUID |
| `Get-AzRoleAssignment -ObjectId <that id>` | Reader on `/subscriptions/…/resourceGroups/rg-lab-automation` only |
| `Get-AzAutomationRunbook … -Name Get-LabTagReport` | `State Published`, `LogVerbose True` |
| `Get-AzAutomationJob … -RunbookName Get-LabTagReport` | Completed jobs from manual start and schedule |
| Output of `-TagName Owner` | One object: `nsg-untagged` |

## 10. Expected Output

Representative `-Step Run -TagName Owner`:

```text
JobId                                Status    StartTime             EndTime               Exception
-----                                ------    ---------             -------               ---------
1b2c3d4e-0000-0000-0000-000000000000 Completed 04/01/2027 10:20:11   04/01/2027 10:20:49

Stream  Value
------  -----
Verbose Connected as managed identity; checking 'rg-lab-automation' for tag 'Owner'.
Output  Name : nsg-untagged  Type : Microsoft.Network/networkSecurityGroups  MissingTag : Owner
Verbose Checked 3 resources, 1 without 'Owner'.
```

## 11. Troubleshooting Scenarios

**Fault A — Job fails at `Get-AzResource`**

- *Break it:* `Remove-AzRoleAssignment -ObjectId <principalId> -RoleDefinitionName Reader -Scope <rg id>`.
- *Symptoms:* job *Failed*; Error stream shows an authorization failure for `Microsoft.Resources/subscriptions/resourceGroups/resources/read` (wording varies).
- *Fix:* restore Reader on the RG — not Contributor on the subscription.

**Fault B — `Connect-AzAccount -Identity` fails**

- *Break it:* portal → *Identity* → system-assigned **Off** (confirm).
- *Symptoms:* the first line fails: no managed identity available.
- *Fix:* turn the identity back on. It is a **new** principal — the old role assignment is orphaned; assign Reader again.

**Fault C — The schedule "ignores" a fix**

- *Break it:* fix a bug in the draft, test it successfully, forget to publish.
- *Symptoms:* scheduled jobs still show the old behaviour.
- *Fix:* Publish; schedules and webhooks always run the published version.

## 12. Final Solution

`aa-lab-ops` has a system-assigned identity with Reader on `rg-lab-automation`; runbook `Get-LabTagReport` is published with
verbose logging, starts with parameters and runs daily through `daily-tag-report`. Scripts:
[New-LabAutomationAccount.ps1](scripts/New-LabAutomationAccount.ps1) · [Get-LabTagReport.runbook.ps1](scripts/Get-LabTagReport.runbook.ps1) ·
[Start-LabRunbookDemo.ps1](scripts/Start-LabRunbookDemo.ps1).

## 13. Lessons Learned

- Managed identity + least-privilege RBAC replaces Run As accounts and stored secrets.
- Test pane = draft; everything else = published.
- Parameters make one runbook reusable; schedules and webhooks pass their own parameter values.
- Streams: Output for data, Warning/Error for problems, Verbose for diagnostics (only when enabled).
- Turning an identity off and on creates a new principal — role assignments must be redone.

> **ملاحظة:** نافذة الاختبار تشغّل المسودة، أما الجداول والـ Webhooks فتشغّل النسخة المنشورة فقط.

### References

- Azure Automation runbook types: <https://learn.microsoft.com/azure/automation/automation-runbook-types>
- Use a system-assigned managed identity for an Automation account: <https://learn.microsoft.com/azure/automation/enable-managed-identity-for-automation>
- Runbook output and messages: <https://learn.microsoft.com/azure/automation/automation-runbook-output-and-messages>

## 14. Cleanup and Reset

1. `Remove-AzResourceGroup -Name rg-lab-automation -Force` — deletes the account, runbook, schedule, jobs and NSGs; the system-assigned identity and its role assignment are removed with the account (check *Access control* for an *Identity not found* leftover and delete it).
2. Keep the account instead if you continue with Lab 06-02-06; then only `Remove-AzAutomationSchedule -ResourceGroupName rg-lab-automation -AutomationAccountName aa-lab-ops -Name daily-tag-report -Force`.
