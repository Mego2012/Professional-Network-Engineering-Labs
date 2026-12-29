# Lab 06-06-01 — Defender for Servers and Entra Password Protection Basics: Plan 1 for Arc and Azure VMs, MDE Verification, EICAR Alert, Password Protection in Audit Mode

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-06-01-defender-for-servers-and-password-protection` |
| Track / Module | Windows Server — [06-06 Hybrid Security and Monitoring](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) |
| Difficulty | Beginner |
| Estimated time | 150 minutes |
| Platforms | Hyper-V, VirtualBox or VMware Workstation (3 VMs) + your own Azure subscription and Entra tenant |
| Requirements | Azure subscription, Entra ID P1 (trial), Windows Server 2025 evaluation x3 — section 3 |
| Exam mapping | AZ-802 6.1.h, 6.2.b (confirm on learn.microsoft.com) |
| Scope | Modern — Windows Server 2025, Defender for Cloud, Microsoft Entra ID |
| Validation status | Static review — not executed against a live subscription; outputs are representative |

> **Cost.** Defender for Servers Plan 1 is billed per server-hour after the 30-day trial; one B2s VM (stop it when
> not in use); Entra ID P1 trial (30 days). Resources are tagged `lab=win-lab-06-06-01`; section 14 deletes the
> resource group and sets the plan back to *Free*.

## 1. Objective

- Enable Defender for Servers Plan 1 and confirm coverage for an Azure VM and an Arc-enabled server.
- Verify Defender for Endpoint (MDE) on the servers and trigger a harmless alert with the **EICAR** test file.
- Deploy Microsoft Entra Password Protection: proxy, forest registration, DC agent, tenant settings in **Audit** mode.
- Read DC agent events to see which passwords *would* have been rejected.

## 2. Scenario

The CISO wants two quick wins: endpoint protection reporting for all servers, Azure and on-premises, and evidence of
how many staff choose weak passwords before enforcing a banned list. You run the pilot.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS `corp.example.com`, DC agent | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| PROXY01 | Password Protection proxy | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| SRV01 | Arc-enabled member server | Windows Server 2025 evaluation + Connected Machine agent | 2 / 4 GB | 1 |
| AZURE | `rg-lab-06-06-01`: VM-AZ01 (B2s) in `vnet-lab` 10.6.0.0/16 (`snet-servers` 10.6.1.0/24) | Azure | — | 1 |

**Requirements (lab.yaml `requirements`):**

- Azure subscription you own; cost drivers above.
- Microsoft Entra tenant with Entra ID P1 (trial) and a Global Administrator (or Security Administrator for the password settings).
- Windows Server 2025 evaluation (180-day, free) x3; SRV01 onboarded to Azure Arc as in [lab 06-02-01](../../../02-azure-arc-and-hybrid-management/labs/win-lab-06-02-01-arc-onboarding-extensions-and-assessment/README.md).
- Entra Password Protection proxy and DC agent installers (free) in `C:\Install`; Az PowerShell 12.x+.

## 4. Topology

```mermaid
flowchart LR
    subgraph ONP["On-premises 10.0.100.0/24"]
      DC["DC01 10.0.100.10<br/>DC agent"] -->|"RPC"| PX["PROXY01 10.0.100.25<br/>proxy"]
      SRV["SRV01 10.0.100.20<br/>Arc · MDE"]
    end
    PX -->|"HTTPS 443"| ENTRA["Microsoft Entra ID<br/>banned lists · Audit mode"]
    SRV -->|"HTTPS 443"| MDC["Defender for Cloud<br/>Servers Plan 1"]
    VM["VM-AZ01 10.6.1.4"] --> MDC
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS |
|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 127.0.0.1 |
| PROXY01 | Ethernet | 10.0.100.25/24 | 10.0.100.10 |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.10 |
| VM-AZ01 | NIC (Azure) | 10.6.1.4/24 | Azure-provided |

## 6. VLAN Table

Not applicable — one on-premises segment with NAT; Azure side uses `vnet-lab` 10.6.0.0/16.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Install-LabPasswordProtection.ps1](scripts/Install-LabPasswordProtection.ps1) | PROXY01 (`-Part Proxy`), DC01 (`-Part DcAgent`, `-Part Status`) | Install, register, health; `-WhatIf` |

## 8. Implementation Steps

### Task 1 — Defender for Servers Plan 1

```powershell
Connect-AzAccount
New-AzResourceGroup rg-lab-06-06-01 -Location westeurope -Tag @{ lab = 'win-lab-06-06-01' }
$cred = Get-Credential -Message 'Local admin for VM-AZ01'
New-AzVM -ResourceGroupName rg-lab-06-06-01 -Name VM-AZ01 -Location westeurope -Image Win2025Datacenter -Size Standard_B2s `
  -VirtualNetworkName vnet-lab -AddressPrefix 10.6.0.0/16 -SubnetName snet-servers -SubnetAddressPrefix 10.6.1.0/24 `
  -Credential $cred
# the simplified parameter set also creates a public IP and an NSG allowing RDP: remove the RDP rule and use Run Command or Bastion
Set-AzSecurityPricing -Name VirtualMachines -PricingTier Standard -SubPlan P1
Get-AzSecurityPricing -Name VirtualMachines | Select-Object Name, PricingTier, SubPlan, FreeTrialRemainingTime
```

Wait 30–60 minutes, then in Defender for Cloud → *Inventory* filter on the two machines. Check that the
**MDE.Windows** extension appears on VM-AZ01 (*Extensions + applications*) and on SRV01 (Arc → *Extensions*).

### Task 2 — Verify MDE and raise a test alert

On SRV01 and on VM-AZ01 (through Bastion or Run Command):

```powershell
Get-Service Sense | Select-Object Status, StartType
Get-MpComputerStatus | Select-Object AMRunningMode, RealTimeProtectionEnabled, AntivirusSignatureLastUpdated
```

Create the industry-standard **EICAR** test file (harmless by design) in `C:\Temp\eicar.com` using the string from the
EICAR website, or run the Defender for Endpoint detection test command from the Defender portal onboarding page.
Defender AV quarantines it; within minutes Defender for Cloud → *Security alerts* (and the Defender portal) shows an
alert for the machine. Never use real malware.

### Task 3 — Password Protection proxy and forest registration

```powershell
# PROXY01
.\Install-LabPasswordProtection.ps1 -Part Proxy -AdminUpn admin@corp.example.com -StaticRpcPort 50001 -WhatIf
.\Install-LabPasswordProtection.ps1 -Part Proxy -AdminUpn admin@corp.example.com -StaticRpcPort 50001
```

Registration opens an interactive sign-in. The proxy creates a service connection point in AD so DC agents find it.

### Task 4 — Tenant setting and DC agent

1. Entra admin center → *Protection* → *Authentication methods* → *Password protection*: custom banned list
   **on** with terms `corp`, `example`, `winter`, `summer`; *Enable password protection on Windows Server Active
   Directory* = **Yes**; *Mode* = **Audit**.
2. DC01: `.\Install-LabPasswordProtection.ps1 -Part DcAgent`, then restart DC01.
3. `.\Install-LabPasswordProtection.ps1 -Part Status` — agent and proxy listed with heartbeat; `PasswordPolicyDateUTC` set.

### Task 5 — Audit evidence

Reset three test users' passwords (`Set-ADAccountPassword -Reset`, use `Read-Host -AsSecureString`): one with a
banned term plus decoration (for example a word from your list followed by year and `!`), one common global-list
style password with substitutions, one long passphrase. All three succeed (audit), but the DC agent Admin log shows
*would have been rejected* events for the first two.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Plan | `Get-AzSecurityPricing -Name VirtualMachines` | Standard, P1 |
| Coverage | Defender for Cloud inventory | Both machines covered by Defender for Servers |
| MDE | `Get-Service Sense` | Running |
| Test alert | Security alerts | EICAR-related alert for each machine |
| Password Protection | `-Part Status` | Proxy + DC agent with recent heartbeat, health tests pass |
| Audit | DC agent Admin log | Two *would have been rejected*, one accepted |

## 10. Expected Output

```text
PS> Get-AzSecurityPricing -Name VirtualMachines | Select Name, PricingTier, SubPlan
Name            PricingTier SubPlan
----            ----------- -------
VirtualMachines Standard    P1

PS> Get-AzureADPasswordProtectionDCAgent | Select ServerFQDN, PasswordPolicyDateUTC, HeartbeatUTC
ServerFQDN             PasswordPolicyDateUTC  HeartbeatUTC
----------             ---------------------  ------------
DC01.corp.example.com  12/29/2026 10:05:11 AM 12/29/2026 10:31:40 AM

PS> Get-WinEvent -LogName Microsoft-AzureADPasswordProtection-DCAgent/Admin -MaxEvents 3 | Select Id, Message
   Id Message
   -- -------
10025 The reset password for the specified user would have been rejected because it did not satisfy the current
      Azure password policy (audit-only mode) ...
```

(Event text is representative; read your own events.)

## 11. Troubleshooting Scenarios

| Symptom | Cause | Fix |
|---|---|---|
| Machine not covered after 1 h | Plan enabled on another subscription; Arc agent disconnected | Check plan scope; `azcmagent show` |
| MDE.Windows extension *Failed* | Outbound endpoints blocked, older OS onboarding method | Extension logs (module section 6); allow Defender endpoints |
| `Register-AzureADPasswordProtectionForest` fails | Account lacks rights, or proxy cannot reach Entra | Global Administrator; proxy outbound 443 |
| DC agent never gets a policy | DC cannot reach proxy RPC port | `Test-NetConnection proxy01 -Port 50001` and 135 |
| No audit events | DC not rebooted, or the reset ran against another DC without the agent | Reboot; `-Server DC01` |

## 12. Final Solution

Defender for Servers Plan 1 covers VM-AZ01 and SRV01 with MDE running and a test alert recorded. Password Protection
runs in Audit mode with a custom banned list, a registered proxy and a DC agent on DC01; audit events show which
passwords would fail.

## 13. Lessons Learned

- Defender for Servers covers Azure and Arc machines the same way — Arc is the bridge for on-premises.
- Prove detection only with test artefacts such as EICAR.
- Password Protection DCs stay offline from the Internet; the proxy is the only cloud path.
- Audit first: the events are the business case for enforcement.

## 14. Cleanup and Reset

```powershell
Set-AzSecurityPricing -Name VirtualMachines -PricingTier Free
Remove-AzResourceGroup rg-lab-06-06-01 -Force
```

Keep Password Protection for lab 06-06-03, or uninstall the DC agent (Programs and Features, reboot DC01), uninstall
the proxy on PROXY01 and set the tenant setting *Enable password protection on Windows Server Active Directory* to
*No*. Remove the Arc extension MDE.Windows only if you also offboard the device in the Defender portal.
