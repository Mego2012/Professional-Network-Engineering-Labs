# Lab 06-02-04 — Arc at Scale: Service Principal Onboarding, AMA and DCR by Policy, Custom Machine Configuration and Scheduled Patching

**Scope:** Modern — Windows Server 2025 (local VMs) managed from Azure; maps to AZ-802 2.2.a, 2.2.b, 2.2.c, 2.2.d.

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-02-04-arc-at-scale-policy-and-patching` |
| Track / Module | Windows Server — [06-02 Azure Arc and Hybrid Management](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 240 minutes |
| Platforms | Hyper-V or VirtualBox (two local VMs) + Microsoft Azure (learner subscription) |
| Requirements | Owner on a subscription, PowerShell 7.4 + Az + GuestConfiguration/PSDscResources, two Windows Server 2025 evaluation VMs; not CML-Free compatible |
| Exam mapping | AZ-802 2.2.a · 2.2.b · 2.2.c · 2.2.d |
| Validation status | Static review — not executed in Azure or on a hypervisor |

> **Cost drivers.** Log Analytics ingestion (small: errors/warnings only), Update Manager and Machine Configuration per
> Arc server per day, one Standard_LRS storage account holding a few KB. Delete `rg-lab-arc-scale` the same day.

## 1. Objective

- Onboard servers **non-interactively** with a service principal that holds only *Azure Connected Machine Onboarding* on one RG.
- Deploy **Azure Monitor Agent** with a **DeployIfNotExists** policy, a **remediation task** and a **data collection rule**.
- Author, test and assign a **custom Machine Configuration package** (`AuditAndSet`, `ApplyAndAutoCorrect`).
- Patch with a **maintenance configuration**: static assignment by script, **dynamic scope** by tag in the portal, history in Resource Graph.
- Diagnose four injected faults against measurable success criteria.

## 2. Scenario

After the proof of concept (Lab 06-02-01) Corp onboards its branch servers in waves. Requirements: no personal accounts in
onboarding scripts, monitoring and baseline enforcement applied automatically to every new server, and a predictable
Saturday-night patch window for wave 1.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| SRV-ARC01 | Arc server, `Role=File` | Windows Server 2025 Datacenter evaluation | 2 / 4 GB | 1 |
| SRV-ARC02 | Arc server, `Role=App` | Windows Server 2025 Datacenter evaluation | 2 / 4 GB | 1 |
| LAB-SW | NAT switch | Hyper-V internal + NAT / VirtualBox NAT Network | — | 1 |
| Admin PC | PowerShell 7.4, Az, GuestConfiguration | Your PC (Windows, for package build) | — | 1 |

If SRV-ARC01 is still onboarded from Lab 06-02-01, run `azcmagent disconnect` there first.

## 4. Topology

```mermaid
flowchart LR
    S1["SRV-ARC01 10.0.100.31<br/>Role=File, PatchGroup=Wave1"] --- SW["LAB-SW 10.0.100.0/24 NAT"]
    S2["SRV-ARC02 10.0.100.33<br/>Role=App, PatchGroup=Wave1"] --- SW
    SW -- "443 outbound" --> AZ
    subgraph AZ["rg-lab-arc-scale"]
        SP["sp-lab-arc-onboard<br/>Onboarding role (RG)"]
        POL["lab-ama-arc (DINE)<br/>lab-mc-smb1-off (DINE)"]
        DCR["dcr-lab-windows-events → law-lab-arc"]
        MC["mc-lab-wave1<br/>Sat 22:00, 3 h"]
    end
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| SRV-ARC01 | Ethernet | 10.0.100.31/24 | 10.0.100.1 | Resolver reachable through NAT |
| SRV-ARC02 | Ethernet | 10.0.100.33/24 | 10.0.100.1 | Resolver reachable through NAT |

## 6. VLAN Table

Not applicable — one local NAT segment.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/New-LabArcOnboardingSp.ps1](scripts/New-LabArcOnboardingSp.ps1) | Admin PC | RG + least-privilege onboarding SP (secret shown once, expires) |
| [scripts/Connect-LabArcServerSp.ps1](scripts/Connect-LabArcServerSp.ps1) | Each server | Agent install + SP onboarding with tags |
| [scripts/New-LabArcMonitoring.ps1](scripts/New-LabArcMonitoring.ps1) | Admin PC | Workspace, DCR, AMA policy + remediation, DCR association, report |
| [scripts/dcr-lab-windows-events.json](scripts/dcr-lab-windows-events.json) | Admin PC | DCR definition (System errors/warnings, Application errors) |
| [scripts/New-LabMcPackage.ps1](scripts/New-LabMcPackage.ps1) | Admin PC | Build/test/publish custom Machine Configuration package |
| [scripts/New-LabPatchSchedule.ps1](scripts/New-LabPatchSchedule.ps1) | Admin PC | Maintenance configuration, assignment, history |

## 8. Implementation Steps

**Task 1 — Onboarding identity**

```powershell
.\New-LabArcOnboardingSp.ps1
```

Check in *Access control (IAM)* of the RG: the SP has **only** *Azure Connected Machine Onboarding* here and nothing at subscription scope.

**Task 2 — Onboard both servers**

```powershell
# SRV-ARC01
.\Connect-LabArcServerSp.ps1 -TenantId <tid> -SubscriptionId <sid> -Role File
# SRV-ARC02
.\Connect-LabArcServerSp.ps1 -TenantId <tid> -SubscriptionId <sid> -Role App
```

Try to use the SP for something else (`Connect-AzAccount -ServicePrincipal …; Get-AzVM`) — it can see nothing useful. That is the point.

**Task 3 — Monitoring by policy**

```powershell
.\New-LabArcMonitoring.ps1 -Step Workspace
.\New-LabArcMonitoring.ps1 -Step Policy
.\New-LabArcMonitoring.ps1 -Step Associate
.\New-LabArcMonitoring.ps1 -Step Report
```

After 10–20 minutes run in the workspace: `Heartbeat | summarize max(TimeGenerated) by Computer` and
`Event | where TimeGenerated > ago(1h) | summarize count() by Computer, EventLevelName`. On a server write a test error:
`eventcreate /T ERROR /ID 900 /L APPLICATION /SO LabTest /D "Lab 06-02-04 test"` (requires an elevated prompt).

**Task 4 — Custom Machine Configuration**

```powershell
.\New-LabMcPackage.ps1 -Step Build
.\New-LabMcPackage.ps1 -Step Test        # on the admin PC: reports the local SMB1 value
.\New-LabMcPackage.ps1 -Step Publish
```

On SRV-ARC02 set the value to the wrong state: `Set-ItemProperty HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters SMB1 1 -Type DWord`.
Within about 15 minutes of the assignment being active, `ApplyAndAutoCorrect` sets it back to 0; the portal shows the
guest assignment and `C:\ProgramData\GuestConfig\arc_policy_logs\gc_agent.log` records the run.

**Task 5 — Patching**

```powershell
.\New-LabPatchSchedule.ps1 -Step Create
.\New-LabPatchSchedule.ps1 -Step Assign
```

Then in the portal: *Azure Update Manager → Machines → select both → Update settings → Periodic assessment: Enable*; and
*Maintenance configurations → mc-lab-wave1 → Dynamic scopes → Add*: subscription, resource group `rg-lab-arc-scale`,
resource type *Arc-enabled servers*, tag `PatchGroup = Wave1`. Run *One-time update* (Install now, Critical/Security) on
SRV-ARC01 to have history before the window, then:

```powershell
.\New-LabPatchSchedule.ps1 -Step Report
```

**Task 6 — Fault injection (partner, while the learner is away)**

| # | Injected fault |
|---|---|
| F1 | Role assignment of `sp-lab-arc-onboard` moved to another, empty RG; SRV-ARC02 disconnected (`azcmagent disconnect`) and must be re-onboarded |
| F2 | DCR association removed from SRV-ARC01 (`Remove-AzDataCollectionRuleAssociation`) |
| F3 | SRV-ARC02 re-onboarded **after** the remediation tasks finished (no new remediation started), AMA removed from it |
| F4 | Tag on SRV-ARC01 changed to `PatchGroup = Wave-1` and its static assignment deleted |

**Measurable success criteria**

| # | Criterion | Evidence |
|---|---|---|
| S1 | Both machines *Connected* in `rg-lab-arc-scale` with tags `Role` and `PatchGroup=Wave1` | `Get-AzConnectedMachine -ResourceGroupName rg-lab-arc-scale \| select Name,Status,Tag` |
| S2 | AMA *Succeeded* and one DCR association on each machine | `New-LabArcMonitoring.ps1 -Step Report` |
| S3 | Test event from each server visible in `Event` within 15 minutes | KQL query |
| S4 | `lab-mc-smb1-off` Compliant on both; manual drift corrected within 30 minutes | Policy compliance, registry value |
| S5 | Both machines in scope of `mc-lab-wave1` (static or dynamic) | Maintenance configuration → *Machines* |
| S6 | SP still has no role outside the RG | `Get-AzRoleAssignment -ServicePrincipalName <appId>` |

## 9. Verification

| Command | Expected |
|---|---|
| `azcmagent show` on each server | Connected, `rg-lab-arc-scale` |
| `Get-AzPolicyState -ResourceGroupName rg-lab-arc-scale \| group PolicyAssignmentName, ComplianceState` | Both assignments Compliant for both machines |
| `Get-AzPolicyRemediation -ResourceGroupName rg-lab-arc-scale` | Remediations *Succeeded*, deployments for each machine |
| `Get-AzConfigurationAssignment -ResourceGroupName rg-lab-arc-scale -ProviderName Microsoft.HybridCompute -ResourceType machines -ResourceName SRV-ARC01` | `mc-lab-wave1` |
| `New-LabPatchSchedule.ps1 -Step Report` | One-time run *Succeeded* |

## 10. Expected Output

Representative `New-LabArcMonitoring.ps1 -Step Report` after Task 3:

```text
Machine   Status    AMA        DcrAssociations
-------   ------    ---        ---------------
SRV-ARC01 Connected Succeeded  1
SRV-ARC02 Connected Succeeded  1
```

Representative `New-LabMcPackage.ps1 -Step Test` on an admin PC where SMB1 is not set:

```text
complianceStatus resourceId                     Reasons
---------------- ----------                     -------
           False [Registry]Smb1ServerOff        <phrase describing the missing value>
```

Representative Resource Graph report:

```text
machine   status    start                 installed failed by
-------   ------    -----                 --------- ------ --
SRV-ARC01 Succeeded 2027-01-04T11:02:10Z  3         0      User
```

## 11. Troubleshooting Scenarios

Answer key for Task 6 — open after your own diagnosis.

<details><summary>F1 — SRV-ARC02 cannot re-onboard</summary>

- *Evidence:* `azcmagent connect` fails with an authorization error naming `Microsoft.HybridCompute/machines/write`; `Get-AzRoleAssignment -ServicePrincipalName <appId>` shows the role on another RG.
- *Fix:* assign *Azure Connected Machine Onboarding* on `rg-lab-arc-scale` again (and remove the wrong one); reconnect. If the secret expired meanwhile, add a new one (`New-AzADSpCredential`).

</details>

<details><summary>F2 — No events from SRV-ARC01, AMA healthy</summary>

- *Evidence:* AMA *Succeeded*, `Heartbeat` present, `Event` empty for SRV-ARC01; `DcrAssociations 0`.
- *Root cause:* AMA collects only what an associated DCR asks for (heartbeat is the exception).
- *Fix:* `New-LabArcMonitoring.ps1 -Step Associate`. Long-term: assign the built-in DCR-association policy as well.

</details>

<details><summary>F3 — SRV-ARC02 non-compliant for AMA and SMB1 forever</summary>

- *Evidence:* both assignments list SRV-ARC02 *NonCompliant*; no deployment for it in the remediation history.
- *Root cause:* DeployIfNotExists acts automatically only when a resource is created or updated **and** the evaluation catches it; a resource that became non-compliant afterwards needs a remediation task.
- *Fix:* `Start-AzPolicyRemediation` for both assignments (a re-onboarded machine is a new resource and is usually caught by the next evaluation — a manual remediation guarantees it).

</details>

<details><summary>F4 — SRV-ARC01 skipped by the schedule</summary>

- *Evidence:* maintenance configuration → *Machines* lists only SRV-ARC02; tag shows `Wave-1`.
- *Root cause:* dynamic scope filters on the tag value; the static assignment that would still have covered it was removed.
- *Fix:* correct the tag (`Update-AzTag -ResourceId <id> -Tag @{PatchGroup='Wave1'} -Operation Merge`); optionally re-run `-Step Assign`. Agree on a tag schema and enforce it with a *Require a tag and its value* policy.

</details>

## 12. Final Solution

Both servers are onboarded by `sp-lab-arc-onboard` (RG-scoped onboarding role, 1-day secret) with tags; AMA arrives by policy
and remediation and sends DCR-selected events to `law-lab-arc`; the custom package `LabSmb1Off` keeps SMBv1 disabled with
ApplyAndAutoCorrect; `mc-lab-wave1` patches every `PatchGroup=Wave1` Arc server on Saturdays 22:00 with history in Resource
Graph. Scripts in [scripts/](scripts/New-LabArcOnboardingSp.ps1).

## 13. Lessons Learned

- At scale, onboard with a short-lived, RG-scoped service principal; personal admin accounts do not belong in deployment scripts.
- DeployIfNotExists needs an identity with the definition's roles and a remediation task for existing resources.
- AMA without a DCR is silent; DCR associations are separate resources.
- Custom Machine Configuration: build → test locally → publish → assign → remediate; one owner per setting.
- Dynamic scopes make patch groups follow tags — so tag hygiene becomes patch hygiene.

> **ملاحظة:** سياسات DeployIfNotExists لا تصلح الأجهزة الموجودة مسبقاً تلقائياً؛ يلزم Remediation task وهوية مُدارة بالأدوار الصحيحة.

### References

- Connect hybrid machines at scale (service principal): <https://learn.microsoft.com/azure/azure-arc/servers/onboard-service-principal>
- Azure Monitor Agent and data collection rules: <https://learn.microsoft.com/azure/azure-monitor/agents/azure-monitor-agent-overview>
- Create custom Machine Configuration packages: <https://learn.microsoft.com/azure/governance/machine-configuration/how-to/develop-custom-package/overview>
- Remediate non-compliant resources: <https://learn.microsoft.com/azure/governance/policy/how-to/remediate-resources>
- Schedule recurring updates with maintenance configurations: <https://learn.microsoft.com/azure/update-manager/scheduled-patching>

## 14. Cleanup and Reset

1. Admin PC: `Remove-AzPolicyAssignment -Name lab-ama-arc -Scope <rg id>`; `Remove-AzPolicyAssignment -Name lab-mc-smb1-off -Scope <rg id>`; `Remove-AzPolicyDefinition -Name lab-mc-smb1-off -Force`.
2. Each server: `azcmagent disconnect` (with your own sign-in), then uninstall the agent and delete `C:\Packages`.
3. Admin PC: `Remove-AzResourceGroup -Name rg-lab-arc-scale -Force` (workspace, DCR, storage, maintenance configuration, any leftover machine resources).
4. `Remove-AzADServicePrincipal -DisplayName sp-lab-arc-onboard` and `Remove-AzADApplication -DisplayName sp-lab-arc-onboard`; remove orphaned role assignments (*Identity not found*) on the subscription.
5. Delete `$env:TEMP\LabSmb1Off` on the admin PC. Or revert the server VMs to their pre-lab checkpoints after steps 1–4.
