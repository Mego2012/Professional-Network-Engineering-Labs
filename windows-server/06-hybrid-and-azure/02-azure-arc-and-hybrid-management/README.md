# Module 06-02 — Azure Arc and Hybrid Management: Windows Admin Center, OpenSSH, Remote Desktop, Arc, Machine Configuration, Extensions, Update Manager and Automation

**Scope:** Modern — Windows Server 2022/2025 managed from Microsoft Azure; AZ-802 domain 2.0 *Manage Windows Server
instances and workloads in a hybrid environment* (2.1.a, 2.1.c, 2.1.d and all of 2.2). PowerShell remoting and JEA
(2.1.b) are taught in [Module 01-02](../../01-fundamentals/02-powershell-administration/README.md). There is no legacy MCSA
equivalent for the Azure parts; Remote Desktop and OpenSSH existed in 70-740/741 only in passing.

> **Cost warning.** Labs in this module connect **local** Hyper-V/VirtualBox VMs to **your own** Azure subscription. Azure
> Arc's connected-machine resource is free; Azure Update Manager and Machine Configuration on Arc servers, Log Analytics
> ingestion and Automation job minutes can be billed unless covered by your licensing (Software Assurance / *Windows Server
> Management enabled by Azure Arc*, ESU or Defender for Servers Plan 2, according to Microsoft's current terms). Every lab
> lists its cost drivers, tags resources with `Lab=<lab-id>` and deletes its resource group in *14. Cleanup and Reset*. Check
> the [Azure pricing calculator](https://azure.microsoft.com/pricing/calculator/) before you start.

## Learning Objectives

After this module you can:

- Deploy Windows Admin Center (WAC) as a gateway and as an Azure portal extension on an Arc-enabled server, control who may use it (gateway groups, Azure RBAC *Windows Admin Center Administrator Login*), and fix the double hop with resource-based constrained delegation (2.1.a).
- Enable and harden the OpenSSH server on Windows Server 2025/2022: key authentication, `administrators_authorized_keys`, `AllowGroups`, default shell, PowerShell remoting over SSH, and SSH through Azure Arc without inbound ports (2.1.c).
- Enable and secure Remote Desktop: NLA, *Remote Desktop Users*, user rights, Restricted Admin and Remote Credential Guard, certificates, session limits, and access through RD Gateway or Azure Bastion (2.1.d).
- Onboard servers to **Azure Arc** interactively and at scale with a service principal, through a proxy or Private Link, and manage agent states and local agent security settings (2.2.a).
- Audit and enforce in-guest configuration with **Azure Machine Configuration** (built-in and custom packages, assignment types, remediation) (2.2.b).
- Deploy **VM extensions** on non-Azure machines (Azure Monitor Agent + DCR, Custom Script, Hybrid Worker, WAC), by hand and through Azure Policy, and restrict them locally with allow/block lists (2.2.c).
- Assess and patch servers with **Azure Update Manager**: periodic assessment, maintenance configurations, dynamic scopes, pre/post events, history in Azure Resource Graph (2.2.d).
- Create, test, publish, schedule and trigger **Azure Automation runbooks** in the cloud sandbox and on **extension-based Hybrid Runbook Workers**, authenticated with managed identities (2.2.e).

## Exam Mapping

| Track | Objective | Coverage in this module |
|---|---|---|
| **AZ-802** 2.1.a | Deploy and manage Windows Admin Center on-premises and in the Azure portal | §1 (on-premises gateway basics are in [Module 01-01](../../01-fundamentals/01-installation-and-deployment/README.md)) |
| **AZ-802** 2.1.c | Configure and manage remote Secure Shell (SSH) | §2 |
| **AZ-802** 2.1.d | Configure and manage remote desktop access | §3 |
| **AZ-802** 2.2.a | Implement Azure Arc–enabled Windows Server instances | §4 |
| **AZ-802** 2.2.b | Implement device configuration by using Azure Arc | §5 |
| **AZ-802** 2.2.c | Deploy Azure services with VM extensions on non-Azure machines | §6 |
| **AZ-802** 2.2.d | Manage updates by using Azure Update Manager | §7 |
| **AZ-802** 2.2.e | Create and run Azure Automation runbooks | §8 |
| Retired | Log Analytics agent (MMA), Automation Update Management, agent-based Hybrid Worker, Run As accounts | Mentioned only as "what replaced what" — not to be deployed |

Confirm the current skills outline on [Microsoft Learn](https://learn.microsoft.com/credentials/certifications/resources/study-guides/az-802).

## Key Concepts

```mermaid
flowchart LR
    subgraph ONP["On-premises / branch / other cloud"]
        S1["SRV-ARC01<br/>Connected Machine agent<br/>himds · GCArcService · ExtensionService"]
        S2["SRV-ARC02"]
        ADM["Admin PC<br/>ssh · mstsc · browser · Az PowerShell"]
    end
    subgraph AZ["Azure subscription"]
        ARM["Azure Resource Manager<br/>Microsoft.HybridCompute/machines"]
        POL["Azure Policy +<br/>Machine Configuration"]
        UM["Azure Update Manager<br/>maintenance configurations"]
        AA["Automation account<br/>runbooks · hybrid worker group"]
        LAW["Log Analytics workspace<br/>(AMA + DCR)"]
        HC["Hybrid connectivity<br/>(SSH / WAC over Arc)"]
    end
    S1 -- "outbound HTTPS 443 only" --> ARM
    S2 -- "outbound HTTPS 443 only" --> ARM
    ARM --> POL
    ARM --> UM
    ARM --> AA
    S1 -. "AMA data" .-> LAW
    ADM -- "az ssh arc / WAC in portal" --> HC
    HC -. "reverse tunnel, no inbound port" .-> S1
```

### 1. Windows Admin Center on-premises and in the Azure portal (2.1.a)

WAC is a browser-based console. The **gateway** (a web service) receives HTTPS from the browser and manages targets over
**WinRM/PowerShell remoting** (5985/5986) — no agent on the targets. If WinRM is blocked, WAC is blocked.

| Deployment | Where | Use |
|---|---|---|
| Local client | Administrator's Windows 11 PC | One administrator |
| Gateway server | Dedicated member server (not a DC — unsupported) | Team access; the usual enterprise choice |
| Managed server | On the server it manages | Single server or small cluster |
| HA gateway | Failover cluster | When WAC is business-critical |
| **Azure portal** | WAC installed as the `AdminCenter` **extension** on an Azure VM or Arc server | Manage from the resource page; for Arc no inbound port (hybrid connectivity) |

Two authorization layers: **who may reach the gateway** (*Gateway users* / *Gateway administrators* groups; local admins of
the gateway are always gateway admins), and **what the user may do on the target** (their own Kerberos identity, or WAC's
JEA-based roles *Administrators / Hyper-V Administrators / Readers*). The gateway is a second hop: configure
**resource-based constrained delegation** on each target so the gateway can use the user's ticket:

```powershell
Set-ADComputer -Identity SRV-ARC01 -PrincipalsAllowedToDelegateToAccount (Get-ADComputer WAC01)
```

In Azure, access is **Azure RBAC**: installing the extension needs Owner/Contributor (or the WAC login role on Arc); connecting
needs **Reader** plus **Windows Admin Center Administrator Login** on the resource. Managing the resource in Azure and logging
on to its OS are separate rights. Arc prerequisites (per current docs): Windows Server 2016+, ≥ 3 GB RAM, agent 1.13+, outbound
access to the WAC and hybrid-connectivity endpoints. Enabling WAC from the portal **replaces** a manually installed WAC on that
Arc server.

### 2. OpenSSH on Windows Server (2.1.c)

| Item | Windows Server 2019/2022 | Windows Server 2025 |
|---|---|---|
| Server component | Optional capability `OpenSSH.Server~~~~0.0.1.0` (`Add-WindowsCapability`) | **Installed, disabled**; enable with Server Manager → *Remote SSH Access* or `Set-Service sshd -StartupType Automatic; Start-Service sshd` |
| Who may connect | Everyone allowed by `sshd_config` | Members of the local **OpenSSH Users** group (plus `sshd_config` rules) |
| Firewall rule | `OpenSSH-Server-In-TCP` (TCP 22) created on install | Same — scope it to the management subnet |

Files: `C:\ProgramData\ssh\sshd_config`, host keys `C:\ProgramData\ssh\ssh_host_*_key`, user keys
`%USERPROFILE%\.ssh\authorized_keys`, and for **members of local Administrators** `C:\ProgramData\ssh\administrators_authorized_keys`
(the default `Match Group administrators` block). That file must be ACL'd **Administrators and SYSTEM only**, or sshd ignores it.

| `sshd_config` directive | Note |
|---|---|
| `PasswordAuthentication no` | Only after keys are proven to work |
| `AllowGroups corp\gg-ssh-admins` | Lower-case names, `domain\name` form; processing order DenyUsers → AllowUsers → DenyGroups → AllowGroups |
| `DenyGroups administrators` | Windows has no `PermitRootLogin` |
| `Subsystem powershell c:/progra~1/powershell/7/pwsh.exe -sshs -nologo` | PowerShell remoting over SSH; 8.3 path (no spaces) |

Default shell is `cmd.exe`; set `HKLM:\SOFTWARE\OpenSSH\DefaultShell` to `powershell.exe` or `pwsh.exe`. Authentication methods on
Windows: password and public key (GSSAPI optional) — **not** Microsoft Entra ID. Test a config with `sshd -t`, debug with
`sshd -d` (service stopped) or `ssh -vvv`, and read *Applications and Services Logs → OpenSSH → Operational*. JEA endpoints do
not apply to PowerShell remoting over SSH.

**SSH over Azure Arc** (`az ssh arc`, Azure CLI `ssh` extension, or Az.Ssh/Az.Ssh.ArcProxy) tunnels through the agent's outbound
connection: no inbound port 22 from outside. Prerequisites: resource provider `Microsoft.HybridConnectivity` registered, agent
1.31+, `sshd` running, the SSH port enabled on the machine's connectivity endpoint, and Owner/Contributor (or the documented
login role) on the machine. Windows targets use local or domain accounts with password or key; Entra ID login is Linux-only.
Block all inbound Arc connections on a machine with `azcmagent config set incomingconnections.enabled false`.

### 3. Remote Desktop (2.1.d)

RDP uses TCP 3389 (and UDP 3389 when available). *Remote Desktop for Administration* allows **two** concurrent remote
sessions without RDS licensing; more users need the RDS role and RD Licensing.

| Control | Where | Purpose |
|---|---|---|
| Enable | `fDenyTSConnections = 0` (`HKLM:\System\CurrentControlSet\Control\Terminal Server`) + firewall group *Remote Desktop*; or Server Manager, `sconfig`, GPO | Turn RDP on |
| **NLA** | `UserAuthentication = 1` under `…\WinStations\RDP-Tcp`, or GPO *Require user authentication … by using NLA* | Authenticate (CredSSP) before a session is created |
| Who may log on | User right *Allow log on through Remote Desktop Services* (Administrators, **Remote Desktop Users** on members); *Deny log on through…* wins | Least privilege: add support staff to Remote Desktop Users, not Administrators |
| **Restricted Admin** (`mstsc /restrictedAdmin`) | Enabled on the target (`DisableRestrictedAdmin = 0` under `HKLM:\System\CurrentControlSet\Control\Lsa`) | No credentials sent; network access as the computer account |
| **Remote Credential Guard** (`mstsc /remoteGuard`) | Same target setting; client GPO *Restrict delegation of credentials to remote servers* | Credentials stay on the client; Kerberos only, by name |
| Certificate | GPO *Server authentication certificate template* (AD CS) | Replace the self-signed certificate warning |
| Session limits | GPO *Session Time Limits* | Log off disconnected admin sessions |
| External access | **RD Gateway** (RDP in HTTPS 443, CAP/RAP, MFA), VPN; Azure VMs: **Bastion**, JIT | Never publish 3389 to the Internet |

Logs: *TerminalServices-RemoteConnectionManager/Operational* (1149 = network authentication succeeded),
*TerminalServices-LocalSessionManager/Operational* (logon/disconnect), Security 4624 logon type 10. `qwinsta` / `logoff`
manage sessions.

### 4. Azure Arc–enabled servers (2.2.a)

An Arc-enabled server is an ARM resource of type `Microsoft.HybridCompute/machines` with tags, RBAC, a **managed identity** and
child resources (extensions, guest assignments). The server stays where it is. The **Connected Machine agent** has three
services: `himds` (identity, heartbeat), `GCArcService` (machine configuration), `ExtensionService` (extensions); CLI `azcmagent`.

| Topic | Facts |
|---|---|
| Network | Outbound HTTPS 443 only; direct, through a proxy (`azcmagent config set proxy.url`), or **Private Link** (Arc Private Link Scope + private endpoint over VPN/ExpressRoute) |
| Onboarding | Portal script (interactive), **service principal** at scale (role *Azure Connected Machine Onboarding* on the target resource group), GPO/ConfigMgr/Ansible, WAC, **Azure Arc Setup** wizard in Windows Server 2022/2025 |
| Resource providers | `Microsoft.HybridCompute`, `Microsoft.GuestConfiguration`, `Microsoft.HybridConnectivity` (+ `Microsoft.AzureArcData` for SQL) |
| Roles | *Azure Connected Machine Onboarding* (onboard only), *Azure Connected Machine Resource Administrator* (manage) |
| States | Heartbeat about every 5 min; **Disconnected** after roughly 15–30 min without heartbeat; **Expired** after about 45 days offline (identity credentials) → disconnect and reconnect |
| Not for Azure VMs | Arc is not supported on Azure VMs (except documented test setups) — Azure VMs are already ARM resources |
| Windows Server benefits | Pay-as-you-go licensing for 2025, Hotpatch for 2025 Standard/Datacenter outside Azure, ESU for 2012/2012 R2, *Windows Server Management enabled by Azure Arc* for SA customers |

Never clone an onboarded server without disconnecting it first: two machines sharing one identity flap between states.

**Local agent security** (`azcmagent config set …`, only on the machine — Azure Owners cannot override it):
`extensions.allowlist`, `extensions.blocklist`, `extensions.enabled false`, `guestconfiguration.enabled false`,
`incomingconnections.enabled false`, `config.mode monitor` (Microsoft-managed allow list for monitoring/security only).

### 5. Device configuration with Azure Machine Configuration (2.2.b)

Azure Policy evaluates **resource properties**; **Machine Configuration** (formerly *Guest Configuration*) evaluates **settings
inside the OS** on Azure VMs and Arc servers (Arc: built into the agent, no extension). An assignment creates a child resource
`Microsoft.GuestConfiguration/guestConfigurationAssignments`; the agent downloads a **package** (zip with a DSC MOF and
resources), checks for assignments about every 5 minutes, re-evaluates about every 15 minutes, and reports compliance.

| Assignment type | Behaviour | Policy effect |
|---|---|---|
| `Audit` | Report only | AuditIfNotExists |
| `ApplyAndMonitor` | Apply once, then report drift | DeployIfNotExists |
| `ApplyAndAutoCorrect` | Apply and correct drift on every evaluation | DeployIfNotExists |

DeployIfNotExists needs a **managed identity** on the policy assignment and a **remediation task** for machines that existed
before the assignment. Custom packages: PowerShell 7, `PSDesiredStateConfiguration` 2.0.7, `GuestConfiguration` module →
`New-GuestConfigurationPackage` (`Audit` or `AuditAndSet`) → test locally (`Get-GuestConfigurationPackageComplianceStatus`,
`Start-GuestConfigurationPackageRemediation`) → upload to storage → `New-GuestConfigurationPolicy` → publish and assign.
Keep **one owner per setting**: a GPO and an AutoCorrect assignment fighting over the same value flip it forever. Logs on Arc:
`C:\ProgramData\GuestConfig\arc_policy_logs\gc_agent.log`.

### 6. VM extensions on non-Azure machines (2.2.c)

`ExtensionService` installs extensions (`Microsoft.HybridCompute/machines/extensions`) under `C:\Packages\Plugins\<Publisher.Type>\<version>`
with SYSTEM rights; logs in `C:\ProgramData\GuestConfig\extension_logs\`.

| Extension (publisher / type) | Service |
|---|---|
| `Microsoft.Azure.Monitor` / `AzureMonitorWindowsAgent` | Azure Monitor Agent — collects nothing until a **data collection rule (DCR)** is associated |
| `Microsoft.Compute` / `CustomScriptExtension` | Run a script once; secrets only in `protectedSettings` |
| `Microsoft.Azure.Automation.HybridWorker` / `HybridWorkerForWindows` | Extension-based Hybrid Runbook Worker |
| `Microsoft.AdminCenter` / `AdminCenter` | WAC in the Azure portal |
| `Microsoft.Azure.AzureDefenderForServers` / `MDE.Windows` | Defender for Endpoint (usually deployed by Defender for Cloud) |
| `Microsoft.Azure.Key.Vault` / `KeyVaultForWindows` | Certificate refresh from Key Vault |

Deploy from the portal, `New-AzConnectedMachineExtension`, `az connectedmachine extension create`, ARM/Bicep, or at scale with
**Azure Policy DeployIfNotExists** (+ remediation). `-EnableAutomaticUpgrade` lets Azure roll minor versions. The Log Analytics
agent (MMA) was retired in August 2024 — AMA + DCR replaces it. A local allow/block list blocks new installs but does not remove
an extension that is already installed; block Run Command (`Microsoft.CPlat.Core/RunCommandHandlerWindows`) too if the goal is
"no remote script execution".

### 7. Azure Update Manager (2.2.d)

A native Azure service for Azure VMs **and Arc servers**, Windows and Linux; no Log Analytics workspace or Automation account
(it replaced Automation Update Management, retired August 2024). It uses the update source configured on the server
(Windows Update, Microsoft Update or **WSUS** — only WSUS-approved updates install).

| Capability | Detail |
|---|---|
| Assessment | On demand (*Check for updates*, `Invoke-AzConnectedAssessMachinePatch`), or **periodic** (about every 24 h; enable at scale with Azure Policy) |
| One-time update | *Install now* outside any schedule |
| Scheduled patching | **Maintenance configuration** (scope `InGuestPatch`): start, time zone, duration, recurrence, classifications, KB include/exclude, reboot `IfRequired`/`Never`/`Always` |
| Targeting | Static assignment (`New-AzConfigurationAssignment`) or **dynamic scope** (subscription, RG, location, OS, tags) |
| Pre/post events | Event Grid → Automation runbook, Function or webhook before/after the window |
| History | **Azure Resource Graph**: assessments 7 days, installations 30 days |
| Azure VMs only | Patch orchestration must be **Customer Managed Schedules** for schedules to run (not needed for Arc) |
| Hotpatch | Windows Server 2025 (Arc: Standard/Datacenter with VBS; Azure: Azure Edition) — security updates without reboot in two of three months; quarterly baseline needs a reboot |

### 8. Azure Automation runbooks (2.2.e)

An **Automation account** holds runbooks, assets (variables, credentials, certificates, connections), schedules, modules
(per **runtime environment**) and hybrid worker groups.

| Item | Detail |
|---|---|
| Runbook types | PowerShell (5.1 / 7.x runtimes), Python 3, Graphical, PowerShell Workflow (legacy) |
| Lifecycle | Draft → **Test pane** → **Publish** → run; schedules and webhooks run the **published** version only |
| Start | Portal, `Start-AzAutomationRunbook`, **schedule**, **webhook** (URL shown once, expires), Azure Monitor action group, Update Manager pre/post event |
| Authentication | **Managed identity** of the account (`Connect-AzAccount -Identity`) with least-privilege RBAC; Run As accounts retired September 2023 |
| Secrets | Credential assets (`Get-AutomationPSCredential`), encrypted variables — never in the runbook text |
| Cloud sandbox | Azure-only reach; **fair share** stops a job after 3 hours |
| **Hybrid Runbook Worker** (extension-based) | Runs on your Azure VM or **Arc server**, reaches local resources, no 3-hour limit; runs as Local System unless *Hybrid worker credentials* are set; logs `C:\WindowsAzure\Logs\Plugins\Microsoft.Azure.Automation.HybridWorker.HybridWorkerForWindows`, event log *Microsoft-SMA/Operational*. The agent-based worker was retired August 2024 |
| Job states | Queued → Starting → Running → Completed / Failed / Stopped / Suspended; streams Output, Error, Warning, Verbose (only if enabled) |

## Configuration Reference

```powershell
# --- Arc onboarding at scale (on the server, after installing AzureConnectedMachineAgent.msi) ---
$sp = Get-Credential -Message 'Service principal: app ID as user name, secret as password'
& "$env:ProgramFiles\AzureConnectedMachineAgent\azcmagent.exe" connect --service-principal-id $sp.UserName `
    --service-principal-secret $sp.GetNetworkCredential().Password --tenant-id '00000000-0000-0000-0000-000000000000' `
    --subscription-id '00000000-0000-0000-0000-000000000000' --resource-group rg-lab-arc --location westeurope --tags 'Lab=win-lab-06-02,PatchGroup=Wave1'
azcmagent show; azcmagent check --location westeurope
azcmagent config set extensions.allowlist 'Microsoft.Azure.Monitor/AzureMonitorWindowsAgent,Microsoft.Azure.Automation.HybridWorker/HybridWorkerForWindows'

# --- Extension from Azure ---
New-AzConnectedMachineExtension -ResourceGroupName rg-lab-arc -MachineName SRV-ARC01 -Location westeurope `
    -Name AzureMonitorWindowsAgent -Publisher Microsoft.Azure.Monitor -ExtensionType AzureMonitorWindowsAgent -EnableAutomaticUpgrade

# --- Update Manager ---
Invoke-AzConnectedAssessMachinePatch -ResourceGroupName rg-lab-arc -Name SRV-ARC01
New-AzMaintenanceConfiguration -ResourceGroupName rg-lab-arc -Name mc-wave1 -Location westeurope -MaintenanceScope InGuestPatch `
    -StartDateTime '2027-01-09 22:00' -TimeZone 'W. Europe Standard Time' -Duration '03:00' -RecurEvery 'Week Saturday' `
    -InstallPatchRebootSetting IfRequired -WindowParameterClassificationToInclude 'Critical','Security' -ExtensionProperty @{ InGuestPatchMode = 'User' }

# --- Automation ---
Import-AzAutomationRunbook -ResourceGroupName rg-lab-arc -AutomationAccountName aa-lab-ops -Name Get-ArcInventory -Path .\Get-ArcInventory.ps1 -Type PowerShell
Publish-AzAutomationRunbook -ResourceGroupName rg-lab-arc -AutomationAccountName aa-lab-ops -Name Get-ArcInventory
Start-AzAutomationRunbook -ResourceGroupName rg-lab-arc -AutomationAccountName aa-lab-ops -Name Get-ArcInventory -RunOn hwg-lab
```

```powershell
# --- OpenSSH on Windows Server 2025 ---
Set-Service sshd -StartupType Automatic; Start-Service sshd
Set-NetFirewallRule -Name OpenSSH-Server-In-TCP -RemoteAddress 10.0.100.0/24
New-ItemProperty -Path HKLM:\SOFTWARE\OpenSSH -Name DefaultShell -Value 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe' -PropertyType String -Force
icacls.exe C:\ProgramData\ssh\administrators_authorized_keys /inheritance:r /grant 'Administrators:F' /grant 'SYSTEM:F'
sshd -t      # syntax check before Restart-Service sshd

# --- Remote Desktop with NLA, limited scope ---
Set-ItemProperty 'HKLM:\System\CurrentControlSet\Control\Terminal Server' -Name fDenyTSConnections -Value 0
Set-ItemProperty 'HKLM:\System\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp' -Name UserAuthentication -Value 1
Enable-NetFirewallRule -DisplayGroup 'Remote Desktop'
Get-NetFirewallRule -DisplayGroup 'Remote Desktop' | Set-NetFirewallRule -RemoteAddress 10.0.100.0/24
Add-LocalGroupMember -Group 'Remote Desktop Users' -Member 'CORP\GG-Server-Support'
```

```bash
# --- SSH through Azure Arc (Azure CLI) ---
az extension add --name ssh
az provider register --namespace Microsoft.HybridConnectivity
az ssh arc --resource-group rg-lab-arc --name SRV-ARC01 --local-user 'corp\\adm-ssh'
```

## Verification Commands

| Command | Look for |
|---|---|
| `azcmagent show` | `Agent Status: Connected`, recent heartbeat, three services running |
| `azcmagent check` | Every required endpoint reachable (or the Private Link variant) |
| `azcmagent config list` | Allow/block lists, `incomingconnections.enabled`, `config.mode` |
| `Get-AzConnectedMachine -ResourceGroupName <rg>` | Status, agent version, OS, tags |
| `Get-AzConnectedMachineExtension -ResourceGroupName <rg> -MachineName <m>` | `ProvisioningState Succeeded` |
| Azure Policy → Compliance; machine → *Machine Configuration* | Assignment state and *Reasons* |
| `Get-AzMaintenanceConfiguration`, Update Manager → History | Schedule and per-machine run result |
| Resource Graph `patchassessmentresources` / `patchinstallationresources` | Assessment (7 d) and installation (30 d) history |
| `Get-AzAutomationJob` / `Get-AzAutomationJobOutput -Stream Any` | Job state and streams |
| `Get-AzAutomationHybridRunbookWorker -HybridRunbookWorkerGroupName <g>` | Worker registered, last seen |
| `Get-Service sshd; Get-NetTCPConnection -LocalPort 22 -State Listen` | SSH listening |
| `ssh -v user@host` / `sshd -t` | Auth methods tried; config syntax |
| `Get-NetTCPConnection -LocalPort 3389 -State Listen; qwinsta` | RDP listening; sessions |
| `Get-WinEvent -LogName Microsoft-Windows-TerminalServices-RemoteConnectionManager/Operational -MaxEvents 5` | 1149 network authentication events |

## Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| `azcmagent connect` fails with authorization error | SP lacks *Azure Connected Machine Onboarding* on the RG, secret expired, providers not registered | `az role assignment list --assignee <appId>`; `az provider show -n Microsoft.HybridCompute` |
| Machine **Disconnected** | Proxy/firewall/TLS inspection blocks endpoints; `himds` stopped | `azcmagent check`; `azcmagent config set proxy.url`; `%ProgramData%\AzureConnectedMachineAgent\Log\himds.log` |
| Machine **Expired** | Offline about 45 days | `azcmagent disconnect` (or `--force-local-only` + delete resource), then reconnect |
| Two servers flip Connected/Disconnected, HTTP 429 | Cloned VM shares the identity | Disconnect the clone, reconnect with a new resource |
| Extension `Failed` / never installs | Local allow/block list, `extensions.enabled false`, missing endpoint of the service | `azcmagent config list`; `C:\ProgramData\GuestConfig\extension_logs` |
| AMA installed, no data | No DCR association | Associate a DCR; check `Heartbeat` table |
| Machine Configuration `Pending` for hours | `GCArcService` stopped, `guestconfiguration.enabled false`, package URL unreachable/expired SAS | `gc_agent.log`; test package locally |
| Existing servers stay non-compliant after a DINE assignment | No remediation task | Create a remediation task |
| Scheduled patching skipped on Azure VMs | Patch orchestration not Customer Managed Schedules | VM → Updates → Update settings |
| Update installed outside the window / reboots at random | Windows automatic updates still active | Disable AU via GPO where Update Manager owns patching |
| Runbook works in Test pane, schedule runs old logic | Not published | Publish |
| Job stuck **Queued** on a hybrid group | No healthy worker | Worker extension state, `Microsoft-SMA/Operational` log, agent connectivity |
| `Connect-AzAccount -Identity` fails in a runbook | Identity disabled or no role | Enable system-assigned identity; assign least-privilege role |
| SSH key ignored for an admin | Key in the user profile instead of `administrators_authorized_keys`, or loose ACL | `icacls`; `sshd -d` |
| `az ssh arc` fails | `Microsoft.HybridConnectivity` unregistered, agent < 1.31, port not enabled on the endpoint, `incomingconnections.enabled false` | `azcmagent show`, `azcmagent config list`, provider state |
| RDP *The connection was denied because the user account is not authorized* | Not in Remote Desktop Users, or *Deny log on through RDS* | `gpresult /h`, `whoami /groups` |
| RDP CredSSP/NLA errors | Client cannot reach a DC, or patch-level mismatch | Event logs; update both sides |
| WAC in portal: *can't connect* | Missing *Windows Admin Center Administrator Login* role, WAC extension failed, agent < 1.13, endpoints blocked | Role assignments on the resource; extension status; `azcmagent check` |

## Knowledge Check

**Q1.** Which inbound port must be opened on an on-premises server so the Azure Connected Machine agent can work?

<details><summary>Answer</summary>

None. The agent initiates all traffic outbound over HTTPS 443 (directly, through a proxy or through Private Link). SSH and WAC
over Arc also ride on outbound connections through the hybrid connectivity service.

</details>

**Q2.** You onboard 300 servers with a script deployed by GPO. Which identity and role do you use?

<details><summary>Answer</summary>

A dedicated service principal with only the **Azure Connected Machine Onboarding** role on the target resource group, with a
short-lived secret retrieved at run time — never a personal admin account or Contributor on the subscription.

</details>

**Q3.** AMA shows *Succeeded* on 40 Arc servers but the workspace has no events. What is missing?

<details><summary>Answer</summary>

A **data collection rule** associated with the machines. AMA collects nothing without a DCR.

</details>

**Q4.** A DeployIfNotExists Machine Configuration policy fixed new servers but the 50 existing ones are still non-compliant. Why?

<details><summary>Answer</summary>

DINE policies act automatically only on new or updated resources; existing resources need a **remediation task** (and the
assignment's managed identity needs the right role).

</details>

**Q5.** Arc servers in a maintenance configuration patched on schedule; Azure VMs in the same configuration did not. Why?

<details><summary>Answer</summary>

Azure VMs need patch orchestration **Customer Managed Schedules**; Arc servers do not have this requirement.

</details>

**Q6.** A runbook must restart a service on an on-premises file server. Where must it run and how is that set up today?

<details><summary>Answer</summary>

On an **extension-based Hybrid Runbook Worker**: add the Arc-enabled server to a hybrid worker group (installs
`HybridWorkerForWindows`) and start the runbook with *Run on: Hybrid Worker* (`-RunOn <group>`). The cloud sandbox cannot reach the LAN.

</details>

**Q7.** An administrator's public key is in `C:\Users\adm\.ssh\authorized_keys` but SSH still asks for a password. The account is a local admin. Why?

<details><summary>Answer</summary>

The default `Match Group administrators` block makes sshd read `C:\ProgramData\ssh\administrators_authorized_keys` for
administrators, and that file must be ACL'd to Administrators and SYSTEM only.

</details>

**Q8.** Which RDP option keeps your credentials off a possibly compromised server while still letting the session reach a file share as you?

<details><summary>Answer</summary>

**Remote Credential Guard** (`mstsc /remoteGuard`): Kerberos requests are redirected to the client. Restricted Admin also keeps
credentials off the server, but network access happens as the server's computer account.

</details>

**Q9.** Security fears that a subscription Owner could run arbitrary scripts on Tier-0 Arc servers. Which control cannot be overridden from Azure?

<details><summary>Answer</summary>

Local agent configuration on the server: `azcmagent config set extensions.allowlist …` (or blocklist / `config.mode monitor`),
blocking CustomScriptExtension and Run Command. Only a local administrator can change it.

</details>

**Q10.** You enable WAC from the Azure portal on an Arc server that already hosts a manually installed WAC gateway managing 20 servers. What happens?

<details><summary>Answer</summary>

The portal installation replaces the existing WAC on that machine, so its role as a gateway for the other servers is lost.
Use a separate gateway server, or accept the replacement deliberately.

</details>

**Q11.** A webhook URL for a runbook was lost a week after creation. Can you get it from the portal?

<details><summary>Answer</summary>

No. The URL is shown only at creation. Create a new webhook (with an expiry) and store the URL in a secret store immediately.

</details>

## Labs

| Lab | Level | Purpose |
|---|---|---|
| [win-lab-06-02-01-arc-onboarding-extensions-and-assessment](labs/win-lab-06-02-01-arc-onboarding-extensions-and-assessment/README.md) | 1 Fundamentals | Onboard a local Windows Server 2025 VM to Azure Arc, inspect the agent, deploy a Custom Script extension, run an Update Manager assessment and assign a built-in Machine Configuration audit |
| [win-lab-06-02-02-openssh-and-remote-desktop-basics](labs/win-lab-06-02-02-openssh-and-remote-desktop-basics/README.md) | 1 Fundamentals | Enable OpenSSH on Windows Server 2025 with key authentication, default shell and scoped firewall rule; enable RDP with NLA and Remote Desktop Users |
| [win-lab-06-02-03-first-automation-runbook](labs/win-lab-06-02-03-first-automation-runbook/README.md) | 1 Fundamentals | Automation account with a managed identity, a PowerShell 7 runbook through Test pane, Publish, schedule and job streams |
| [win-lab-06-02-04-arc-at-scale-policy-and-patching](labs/win-lab-06-02-04-arc-at-scale-policy-and-patching/README.md) | 2 Intermediate | Service-principal onboarding of two servers, AMA + DCR by Azure Policy with remediation, a custom Machine Configuration package (AuditAndSet) and scheduled patching with a dynamic scope |
| [win-lab-06-02-05-ssh-over-arc-and-rdp-hardening](labs/win-lab-06-02-05-ssh-over-arc-and-rdp-hardening/README.md) | 2 Intermediate | AllowGroups and key-only SSH, PowerShell remoting over SSH, `az ssh arc` without inbound ports, WAC in the Azure portal, RDP by GPO with NLA, Remote Credential Guard and session limits |
| [win-lab-06-02-06-hybrid-runbook-worker-operations](labs/win-lab-06-02-06-hybrid-runbook-worker-operations/README.md) | 2 Intermediate | Extension-based hybrid worker group on Arc servers, a runbook that manages local services and AD with credential assets, webhook with expiry and an Update Manager pre-event |
| [win-lab-06-02-07-arc-and-wac-management-fault-hunt](labs/win-lab-06-02-07-arc-and-wac-management-fault-hunt/README.md) | 3 Advanced | Multi-fault hunt: proxy-blocked agent, extension blocked by local allow list, Machine Configuration stuck, patch schedule that never runs and WAC-in-portal access denied |
| [win-lab-06-02-08-remote-access-fault-hunt](labs/win-lab-06-02-08-remote-access-fault-hunt/README.md) | 3 Advanced | SSH and RDP fault hunt: key ACLs, AllowGroups syntax, broken Subsystem line, DefaultShell, Arc incoming connections disabled, NLA/user-right/firewall faults |
| [win-lab-06-02-09-runbook-failure-investigation](labs/win-lab-06-02-09-runbook-failure-investigation/README.md) | 3 Advanced | Runbook failures: unpublished draft, missing RBAC for the identity, module missing in the runtime, worker offline, fair-share stop and an expired webhook behind a failed pre-event |

Previous: [Module 06-01 — Hybrid Identity](../01-hybrid-identity/README.md).

### References

- Windows Admin Center in the Azure portal (Arc): <https://learn.microsoft.com/windows-server/manage/windows-admin-center/azure/manage-arc-hybrid-machines>
- OpenSSH for Windows Server: <https://learn.microsoft.com/windows-server/administration/openssh/openssh_overview>
- SSH access to Arc-enabled servers: <https://learn.microsoft.com/azure/azure-arc/servers/ssh-arc-overview>
- Remote Credential Guard: <https://learn.microsoft.com/windows/security/identity-protection/remote-credential-guard>
- Azure Arc-enabled servers overview and agent: <https://learn.microsoft.com/azure/azure-arc/servers/overview>
- Agent security and local configuration: <https://learn.microsoft.com/azure/azure-arc/servers/security-extensions>
- Azure Machine Configuration: <https://learn.microsoft.com/azure/governance/machine-configuration/overview>
- Azure Update Manager: <https://learn.microsoft.com/azure/update-manager/overview>
- Hybrid Runbook Worker (extension-based): <https://learn.microsoft.com/azure/automation/extension-based-hybrid-runbook-worker-install>
- Arabic AZ-802 book, chapter 2: [02-hybrid-workloads.md](../../../books/ar/az-802/02-hybrid-workloads.md)

## ملخص بالعربية

تجمع هذه الوحدة أدوات إدارة خوادم Windows Server في البيئة الهجينة. يعمل Windows Admin Center من المتصفح عبر
Gateway تتصل بالخوادم بـ WinRM، ويحتاج تفويض RBCD لحل مشكلة القفزة الثانية، ويمكن تثبيته امتداداً على خادم Azure Arc
ليُفتح من بوابة Azure بدور "Windows Admin Center Administrator Login" دون فتح أي منفذ وارد. ويأتي OpenSSH مثبتاً
ومعطلاً في Windows Server 2025، ومفاتيح المسؤولين في الملف `administrators_authorized_keys` بصلاحيات Administrators
وSYSTEM فقط، ويمكن الوصول عبر `az ssh arc` دون كشف المنفذ 22. ويُؤمَّن RDP بـ NLA ومجموعة Remote Desktop Users ووضع
Remote Credential Guard، ولا يُنشر المنفذ 3389 على الإنترنت أبداً. أما Azure Arc فيجعل الخادم المحلي مورداً في Azure
باتصال صادر فقط على 443، ويُربط على نطاق واسع بكيان خدمة بدور Azure Connected Machine Onboarding، وتُقيَّد امتداداته محلياً
بقوائم السماح والمنع التي لا يتجاوزها حتى مالك الاشتراك. وتدقق Machine Configuration الإعدادات داخل نظام التشغيل وتصححها،
وتحتاج سياسات DeployIfNotExists هوية مُدارة ومهمة معالجة للأجهزة الموجودة. ويحتاج Azure Monitor Agent قاعدة جمع بيانات
DCR ليجمع شيئاً. ويقيّم Azure Update Manager التحديثات ويجدولها بإعدادات صيانة ونطاقات ديناميكية مع احترام WSUS، ويحفظ
السجل في Azure Resource Graph. وأخيراً تشغّل Azure Automation الكتيبات في Azure أو على عامل هجين مبني على الامتداد يصل
إلى الموارد المحلية، وتتصل بـ Azure بالهوية المُدارة، والنسخة المنشورة فقط هي التي تعمل في الجداول والـ Webhooks.
