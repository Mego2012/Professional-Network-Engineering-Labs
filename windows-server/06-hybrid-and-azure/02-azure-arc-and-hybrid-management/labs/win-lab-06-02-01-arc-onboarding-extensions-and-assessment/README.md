# Lab 06-02-01 — Azure Arc Onboarding: Connected Machine Agent, First Extension, Update Assessment and a Machine Configuration Audit

**Scope:** Modern — Windows Server 2025 (local VM) managed from Azure; maps to AZ-802 2.2.a, 2.2.b, 2.2.c, 2.2.d.

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-02-01-arc-onboarding-extensions-and-assessment` |
| Track / Module | Windows Server — [06-02 Azure Arc and Hybrid Management](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 150 minutes |
| Platforms | Hyper-V or VirtualBox (local VM) + Microsoft Azure (learner subscription) |
| Requirements | Azure subscription with Owner rights, Az PowerShell or Cloud Shell, one Windows Server 2025 evaluation VM with outbound Internet; not CML-Free compatible |
| Exam mapping | AZ-802 2.2.a Arc-enabled servers · 2.2.b device configuration · 2.2.c VM extensions · 2.2.d Update Manager |
| Validation status | Static review — not executed in Azure or on a hypervisor |

> **Cost.** The Arc resource itself is free. Azure Update Manager and Machine Configuration on Arc servers can be billed per
> server per day unless your licensing covers them; for one lab day on one server the cost is small. Delete the resource group
> in section 14 the same day. Arc must not be installed on an **Azure VM** — use a local VM.

## 1. Objective

- Register the Arc resource providers and onboard a local server with the **interactive** script (device-code sign-in).
- Identify the agent's three services (`himds`, `GCArcService`, `ExtensionService`), its log folder and the `azcmagent show/check/config` commands.
- Deploy a **Custom Script extension** from Azure and find its files on the server.
- Run an on-demand **update assessment** with Azure Update Manager and read missing updates.
- Assign a built-in **Machine Configuration audit** policy and read compliance and its *reasons*.

## 2. Scenario

Corp runs a branch file server that will never move to Azure. Management wants it inventoried, assessed for missing
updates and audited against a security baseline from the same Azure portal used for cloud VMs — without opening any
inbound port at the branch. You run a proof of concept on one lab VM.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| SRV-ARC01 | Server to onboard (workgroup is fine) | Windows Server 2025 Datacenter evaluation | 2 / 4 GB | 1 |
| LAB-SW | NAT switch with Internet access | Hyper-V internal switch + NAT / VirtualBox NAT Network | — | 1 |
| Admin PC | Az PowerShell or browser + Cloud Shell | Your own PC | — | 1 |
| Azure | Subscription, RG `rg-lab-arc` | Learner subscription | — | 1 |

## 4. Topology

```mermaid
flowchart LR
    SRV["SRV-ARC01 10.0.100.31<br/>himds · GCArcService · ExtensionService"] --- SW["LAB-SW 10.0.100.0/24<br/>NAT 10.0.100.1"]
    SW -- "outbound HTTPS 443 only" --> AZ["Azure<br/>rg-lab-arc: SRV-ARC01 (Microsoft.HybridCompute/machines)<br/>Policy · Update Manager"]
    ADM["Admin PC / Cloud Shell"] -- "Az PowerShell" --> AZ
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| SRV-ARC01 | Ethernet | 10.0.100.31/24 | 10.0.100.1 (NAT) | Host or public resolver reachable through NAT |
| Azure | Public endpoints | Microsoft-managed | — | — |

## 6. VLAN Table

Not applicable — one local NAT segment; Azure is reached through the host's Internet connection.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Initialize-LabArcSubscription.ps1](scripts/Initialize-LabArcSubscription.ps1) | Admin PC | Providers, tagged resource group, values for onboarding |
| [scripts/Install-LabArcAgent.ps1](scripts/Install-LabArcAgent.ps1) | SRV-ARC01 | Download/install agent, `azcmagent connect --use-device-code`, service check |
| [scripts/Invoke-LabArcFirstTasks.ps1](scripts/Invoke-LabArcFirstTasks.ps1) | Admin PC | `-Step Extension / Assess / Policy / Report` |

## 8. Implementation Steps

**Task 1 — Prepare Azure (admin PC)**

```powershell
Connect-AzAccount
Install-Module Az.ConnectedMachine -Scope CurrentUser   # if missing
.\Initialize-LabArcSubscription.ps1 -WhatIf
.\Initialize-LabArcSubscription.ps1                      # note TenantId and SubscriptionId
```

**Task 2 — Onboard SRV-ARC01 (elevated PowerShell on the VM)**

Take a checkpoint first. Then:

```powershell
.\Install-LabArcAgent.ps1 -TenantId <tenant-id> -SubscriptionId <subscription-id>
# Open https://microsoft.com/devicelogin on any browser and enter the code shown
```

Alternative (portal): *Azure Arc → Machines → Add/Create → Add a single server → Generate script*; the generated
script does the same download/install/connect. Windows Server 2025 also offers the **Azure Arc Setup** wizard (tray icon).

**Task 3 — Inspect the agent**

```powershell
azcmagent show                    # Agent Status, resource ID, last heartbeat, dependent services
azcmagent check --location westeurope
azcmagent config list
Get-Service himds, GCArcService, ExtensionService
Get-ChildItem "$env:ProgramData\AzureConnectedMachineAgent\Log"
Invoke-RestMethod -Headers @{Metadata='true'} -Uri 'http://localhost:40342/metadata/instance?api-version=2020-06-01' -ErrorAction SilentlyContinue
```

The local endpoint on port 40342 is the Arc equivalent of the Azure IMDS; a token request requires a challenge file
readable only by administrators (`Hybrid agent extension applications` group) — that is how the machine's **managed identity** is protected.

In the portal open *Azure Arc → Machines → SRV-ARC01*: tags, OS, agent version, *Properties → Resource ID*, *Identity* (system-assigned, always on).

**Task 4 — First extension (admin PC)**

```powershell
.\Invoke-LabArcFirstTasks.ps1 -Step Extension
```

On SRV-ARC01: `Get-Content C:\ArcLab\hello.txt`, look at `C:\Packages\Plugins\Microsoft.Compute.CustomScriptExtension\`
and `C:\ProgramData\GuestConfig\extension_logs\`.

**Task 5 — Update assessment**

```powershell
.\Invoke-LabArcFirstTasks.ps1 -Step Assess
```

Portal: *Azure Update Manager → Machines*: SRV-ARC01, *Update status*, missing updates by classification. Note the
*Periodic assessment* column (off) — you will switch it on at scale in Lab 06-02-04.

**Task 6 — Machine Configuration audit**

```powershell
.\Invoke-LabArcFirstTasks.ps1 -Step Policy
Start-AzPolicyComplianceScan -ResourceGroupName rg-lab-arc -AsJob
```

After the scan: *Policy → Compliance → LAB audit…* → SRV-ARC01 → *Details → Last evaluated resource → Reasons*; or on
the server `Get-Content C:\ProgramData\GuestConfig\arc_policy_logs\gc_agent.log -Tail 40`.

**Task 7 — Report**

```powershell
.\Invoke-LabArcFirstTasks.ps1 -Step Report
```

## 9. Verification

| Check | Expected |
|---|---|
| `azcmagent show` | *Agent Status: Connected*; resource group `rg-lab-arc` |
| `Get-AzConnectedMachine -ResourceGroupName rg-lab-arc` | `Status Connected`, OS Windows Server 2025 |
| `Get-AzConnectedMachineExtension … -MachineName SRV-ARC01` | `CustomScriptExtension Succeeded` |
| `C:\ArcLab\hello.txt` | Exists with a timestamp |
| Update Manager → SRV-ARC01 | Last assessment time today, list of updates (possibly empty on a patched VM) |
| Policy compliance | SRV-ARC01 *Compliant* or *Non-compliant* with reasons (not *Not started*) |

## 10. Expected Output

Representative `azcmagent show` (abridged; field names vary slightly by agent version):

```text
Resource Name                 : SRV-ARC01
Resource Group Name           : rg-lab-arc
Resource Namespace            : Microsoft.HybridCompute
Resource Id                   : /subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-lab-arc/providers/Microsoft.HybridCompute/machines/SRV-ARC01
Tenant ID                     : 00000000-0000-0000-0000-000000000000
Agent Status                  : Connected
Agent Last Heartbeat          : 2027-01-04T10:15:02Z
Dependent Service Status
  Agent Service (himds)                : running
  GC Service (gcarcservice)            : running
  Extension Service (extensionservice) : running
```

Representative report (`-Step Report`):

```text
Name      Status    AgentVersion OSName  OSVersion
----      ------    ------------ ------  ---------
SRV-ARC01 Connected 1.xx.xxxxx   windows 10.0.26100.xxxx

Name                  Publisher        MachineExtensionType  ProvisioningState
----                  ---------        --------------------  -----------------
CustomScriptExtension Microsoft.Compute CustomScriptExtension Succeeded

PolicyAssignmentName      ComplianceState
--------------------      ---------------
lab-mc-baseline-audit     NonCompliant
```

A fresh evaluation VM is usually **non-compliant** with a full security baseline; the point is to read the reasons, not to fix them all.

## 11. Troubleshooting Scenarios

**Fault A — `azcmagent connect` fails: provider not registered**

- *Break it:* run Task 2 in a second subscription where `Microsoft.HybridCompute` is not registered (or unregister it in a sandbox).
- *Symptoms:* connect stops with an authorization/registration error; no resource in the portal.
- *Fix:* `Register-AzResourceProvider -ProviderNamespace Microsoft.HybridCompute` (and GuestConfiguration), wait for *Registered*, connect again.

**Fault B — Agent shows Disconnected**

- *Break it:* on the host, disconnect the VM's NAT (or block outbound 443 with `New-NetFirewallRule -Direction Outbound -RemotePort 443 -Protocol TCP -Action Block -DisplayName LAB-Block443`).
- *Symptoms:* after 15–30 minutes the portal shows *Disconnected*; `azcmagent check` lists unreachable endpoints.
- *Fix:* remove the block (`Remove-NetFirewallRule -DisplayName LAB-Block443`); the status returns to Connected after the next heartbeat.

**Fault C — Policy shows *Not started* for hours**

- *Break it:* `Stop-Service GCArcService; Set-Service GCArcService -StartupType Disabled`.
- *Symptoms:* no compliance result; `gc_agent.log` has no new lines.
- *Fix:* `Set-Service GCArcService -StartupType Automatic; Start-Service GCArcService`, then trigger a compliance scan.

## 12. Final Solution

SRV-ARC01 is an Arc-enabled server in `rg-lab-arc` (tags `Lab`, `Environment`), Connected, with the CustomScriptExtension
installed, an update assessment from today and a Machine Configuration audit assignment that reports compliance with
reasons. Scripts: [Initialize-LabArcSubscription.ps1](scripts/Initialize-LabArcSubscription.ps1) ·
[Install-LabArcAgent.ps1](scripts/Install-LabArcAgent.ps1) · [Invoke-LabArcFirstTasks.ps1](scripts/Invoke-LabArcFirstTasks.ps1).

## 13. Lessons Learned

- Arc adds a cloud identity and control plane to a server that stays where it is; the network requirement is outbound 443 only.
- The resource has a system-assigned managed identity protected locally by the agent.
- Extensions run as SYSTEM: whoever can write extensions in Azure can run code on the server (Lab 06-02-04/07 restrict this).
- Update Manager needs no workspace; Machine Configuration on Arc needs no extension — both are part of the agent.
- Audit first, enforce later.

> **ملاحظة:** لا يحتاج Azure Arc أي منفذ وارد؛ كل الاتصال صادر على 443. ولا تثبّت الـ Agent على VM في Azure.

### References

- Connect hybrid machines with the portal script: <https://learn.microsoft.com/azure/azure-arc/servers/onboard-portal>
- Azure Connected Machine agent overview: <https://learn.microsoft.com/azure/azure-arc/servers/agent-overview>
- Azure Update Manager overview: <https://learn.microsoft.com/azure/update-manager/overview>
- Azure Machine Configuration overview: <https://learn.microsoft.com/azure/governance/machine-configuration/overview>

## 14. Cleanup and Reset

1. Admin PC: `Remove-AzPolicyAssignment -Name lab-mc-baseline-audit -Scope (Get-AzResourceGroup rg-lab-arc).ResourceId`.
2. SRV-ARC01: `azcmagent disconnect` (sign in when asked) — removes the Azure resource and the local identity; then uninstall *Azure Connected Machine Agent* from *Apps* (or `msiexec /x` with the product code) and delete `C:\ArcLab` and `C:\Packages`.
3. Admin PC: `Remove-AzResourceGroup -Name rg-lab-arc -Force` (deletes any leftover machine resource and extensions).
4. Or revert SRV-ARC01 to the checkpoint taken before Task 2 **after** step 3 — a reverted VM that still has an Azure resource would otherwise reappear as a stale, disconnected machine.
