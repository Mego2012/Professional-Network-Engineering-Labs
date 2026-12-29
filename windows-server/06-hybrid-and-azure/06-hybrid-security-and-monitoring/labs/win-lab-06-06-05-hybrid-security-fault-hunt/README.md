# Lab 06-06-05 — Hybrid Security Fault Hunt: Password Protection Proxy and Agents, Tenant Setting, Arc Extension Policy, Wire Server Block and Defender Coverage

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-06-05-hybrid-security-fault-hunt` |
| Track / Module | Windows Server — [06-06 Hybrid Security and Monitoring](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — six injected faults, answer key, measurable criteria |
| Difficulty | Expert |
| Estimated time | 180 minutes |
| Platforms | Hyper-V, VirtualBox or VMware Workstation (4 VMs) + your own Azure subscription and Entra tenant |
| Requirements | End state of [lab 06-06-03](../win-lab-06-06-03-hybrid-security-rollout-tickets/README.md) — section 3 |
| Exam mapping | AZ-802 6.1.h, 6.2.b, 7.2.f (confirm on learn.microsoft.com) |
| Scope | Modern — Entra Password Protection, Defender for Cloud, Azure Arc, Azure VM guest agent |
| Validation status | Static review — not executed against a live subscription; outputs are representative |

> **Cost.** Defender for Servers per server-hour, one B2s VM. Tagged `lab=win-lab-06-06-05` where created; section 14
> returns plans to Free and deletes the resource groups.

## 1. Objective

- Trace a security control end to end: **policy source → transport → enforcement point → evidence**.
- Troubleshoot Password Protection with health tests, events and the summary report.
- Troubleshoot extension delivery on Arc (local agent configuration) and on Azure VMs (guest agent and wire server).
- Verify Defender for Servers coverage per resource, not only per subscription.

### Success criteria (measurable)

| # | Criterion | Evidence |
|---|---|---|
| S1 | `Test-AzureADPasswordProtectionDCAgentHealth -TestAll` passes on DC01 and DC02 | Output |
| S2 | A banned-term password is rejected on both DCs | Test + DC agent events |
| S3 | `azcmagent config list` shows `extensions.enabled true`; MDE.Windows and AMA *Succeeded* on SRV01 | Output / portal |
| S4 | VM-AZ01 guest agent *Ready*; all extensions *Succeeded* | `Get-AzVM -Status`, extension status |
| S5 | VM-AZ01 and SRV01 covered by Defender for Servers | Inventory / pricing at resource scope |
| S6 | Root-cause table with the layer of each fault | Notes |

## 2. Scenario

A security review found weak passwords accepted on one DC, one server missing endpoint protection and an Azure VM
showing *Agent not ready*. The hardening team, the identity team and a contractor all changed things last week.

## 3. Required Devices

Same as lab 06-06-03: DC01, DC02, PROXY01 (proxy with static RPC port 50001), SRV01 (Arc), VM-AZ01.

**Requirements (lab.yaml `requirements`):**

- End state of lab 06-06-03 (Password Protection enforced on DC01 and DC02, Defender for Servers P1, SRV01 Arc-enabled, VM-AZ01).
- Azure subscription you own and Entra tenant; the partner needs Global Administrator for F3.
- Windows Server 2025 evaluation (180-day, free) x4.

## 4. Topology

```mermaid
flowchart LR
    subgraph ONP["On-premises 10.0.100.0/24"]
      DC1["DC01 agent"] -->|"RPC 135 + 50001"| PX["PROXY01"]
      DC2["DC02 agent"] --> PX
      S1["SRV01 Arc agent"]
    end
    PX -->|"443"| ENTRA["Entra ID tenant setting"]
    S1 -->|"443"| ARC["Azure Arc / Defender for Cloud"]
    VM["VM-AZ01 guest agent"] -->|"168.63.129.16"| WS["Azure wire server"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS |
|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 127.0.0.1, 10.0.100.11 |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.10, 127.0.0.1 |
| PROXY01 | Ethernet | 10.0.100.25/24 | 10.0.100.10 |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.10 |
| VM-AZ01 | NIC | 10.6.1.4/24 | Azure-provided |

## 6. VLAN Table

Not applicable — one on-premises segment with NAT; Azure `vnet-lab` 10.6.0.0/16.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Invoke-LabHybridSecurityFault.ps1](scripts/Invoke-LabHybridSecurityFault.ps1) | PROXY01 (remoting to DC02, SRV01); cloud steps printed | **Answer key** — six injections; `-WhatIf` |

## 8. Implementation Steps

### Task 1 — Healthy baseline

Record: `Get-AzureADPasswordProtectionProxy`, `Get-AzureADPasswordProtectionDCAgent`, health tests on both DCs,
`azcmagent config list` and `azcmagent extension list` on SRV01, `Get-AzVM -Name VM-AZ01 -Status` (VM agent status),
Defender inventory for both machines.

### Task 2 — Injection (partner)

`.\Invoke-LabHybridSecurityFault.ps1 -Fault F1,F2,F3,F4,F5,F6` on PROXY01 and the printed portal/VM steps. Then
remove MDE.Windows from SRV01 and restart VM-AZ01 so that both need extension delivery.

### Task 3 — Hunt by layer

| Layer | Evidence |
|---|---|
| Policy source (tenant) | Entra admin center → Password protection settings; DC agent events about policy state |
| Transport (proxy) | `Test-AzureADPasswordProtectionDCAgentHealth -TestAll`; `Test-NetConnection proxy01 -Port 50001`; `Get-NetFirewallRule` on PROXY01 |
| Enforcement (DC agent) | `Get-Service AzureADPasswordProtectionDCAgent` on each DC; `Get-AzureADPasswordProtectionSummaryReport` per DC |
| Arc extension delivery | `azcmagent config list`; `azcmagent show`; `C:\ProgramData\AzureConnectedMachineAgent\Log\` |
| Azure VM extension delivery | `Get-AzVM -Status` (*VM Agent* status); in the VM `C:\WindowsAzure\Logs\WaAppAgent.log`; `Test-NetConnection 168.63.129.16 -Port 80`; `Get-NetFirewallRule -Direction Outbound -Action Block` |
| Coverage | Defender for Cloud inventory; resource-scope pricing (`Invoke-AzRestMethod -Method GET` on the VM's pricings) |

### Task 4 — Fix, prove S1–S5, write S6

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| S1 | Health tests on DC01/DC02 | All passed |
| S2 | Banned-term reset with `-Server DC01` / `-Server DC02` | Rejected on both |
| S3 | `azcmagent config list`; extension list | enabled; Succeeded |
| S4 | `Get-AzVM -Name VM-AZ01 -Status` | VM Agent *Ready*; extensions *Provisioning succeeded* |
| S5 | Inventory | Both covered |

## 10. Expected Output

```text
PS> Test-AzureADPasswordProtectionDCAgentHealth -TestAll          # DC01 during F1 (excerpt)
DiagnoseName                         Result AdditionalInfo
------------                         ------ --------------
ProxyRpcEndpointCheck                Failed RPC endpoint 50001 on PROXY01 not reachable ...
VerifyAzureConnectivityViaSpecificProxy Failed ...

PS> & "$env:ProgramW6432\AzureConnectedMachineAgent\azcmagent.exe" config list   # SRV01 during F4 (excerpt)
extensions.enabled : false

PS> (Get-AzVM -ResourceGroupName rg-lab-06-06-03 -Name VM-AZ01 -Status).VMAgent.Statuses   # during F5
Code                        Level   DisplayStatus Message
----                        -----   ------------- -------
ProvisioningState/Unavailable Warning Not Ready   VM status blob is found but not yet populated ...
```

(Diagnostic names and messages are representative.)

## 11. Troubleshooting Scenarios

<details><summary>Answer key</summary>

| Fault | Layer | Root cause | Fix | Prevention |
|---|---|---|---|---|
| F1 | Transport | Proxy static RPC port blocked by a "hardening" rule | Remove the block, restore the allow rule for DC subnets | Firewall changes by GPO with documented exceptions |
| F2 | Enforcement | DC agent service disabled on DC02 — that DC no longer evaluates passwords against the banned lists | `Set-Service -StartupType Automatic; Start-Service`; verify summary report | Monitor agent heartbeat (`Get-AzureADPasswordProtectionDCAgent`) |
| F3 | Policy source | On-premises protection disabled in the tenant — agents download a policy that does not enforce | Set *Yes* and Mode *Enforced*; wait for policy refresh | Privileged role reviews; audit log alert on the setting |
| F4 | Arc delivery | `extensions.enabled=false` blocks every extension (MDE, AMA) | `azcmagent config set extensions.enabled true`; redeploy | Report agent config across servers (`azcmagent config list` via script/Machine Configuration) |
| F5 | Azure VM delivery | Wire server blocked — guest agent *Not Ready*, extensions stuck | Remove the outbound block (via Run Command if possible, else Serial Console/Bastion) | Never block 168.63.129.16; baseline excludes it |
| F6 | Coverage | Resource-level pricing Free on VM-AZ01 | Remove the override / set Standard | Tag- and environment-based plan decisions documented |

</details>

## 12. Final Solution

All six faults reverted; both DCs evaluate passwords with the enforced cloud policy through a reachable proxy; SRV01
and VM-AZ01 receive extensions and are covered by Defender for Servers. S1–S6 met.

## 13. Lessons Learned

- Each hybrid control has a policy source, a transport and an enforcement point — test all three.
- Local agent configuration can silently override cloud intent.
- The Azure wire server is infrastructure, not a threat — blocking it breaks management.
- Coverage is per resource; subscription-level views can hide exceptions.

## 14. Cleanup and Reset

```powershell
Remove-NetFirewallRule -Name LAB-Hardening-Block -ErrorAction SilentlyContinue        # PROXY01
Set-AzSecurityPricing -Name VirtualMachines -PricingTier Free
Remove-AzResourceGroup rg-lab-06-06-03 -Force
```

Uninstall Password Protection (DC agents with a reboot, proxy) and disable on-premises protection in the tenant if
the lab environment is finished; offboard SRV01 from Arc (`azcmagent disconnect`) if no longer needed.
