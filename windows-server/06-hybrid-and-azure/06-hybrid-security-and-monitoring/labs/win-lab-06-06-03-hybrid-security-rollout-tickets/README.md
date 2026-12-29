# Lab 06-06-03 — Hybrid Security Rollout: Password Protection to Enforced, Defender for Servers Scope and Recommendations, Four Tickets Including a Blocked MDE Extension

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-06-03-hybrid-security-rollout-tickets` |
| Track / Module | Windows Server — [06-06 Hybrid Security and Monitoring](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — rollout, then four tickets |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | Hyper-V, VirtualBox or VMware Workstation (4 VMs) + your own Azure subscription and Entra tenant |
| Requirements | End state of [lab 06-06-01](../win-lab-06-06-01-defender-for-servers-and-password-protection/README.md), DC02 — section 3 |
| Exam mapping | AZ-802 6.1.h, 6.2.b, 7.2.f (confirm on learn.microsoft.com) |
| Scope | Modern — Defender for Cloud, Microsoft Entra Password Protection, Azure Arc |
| Validation status | Static review — not executed against a live subscription; outputs are representative |

> **Cost.** Defender for Servers per server-hour (after the trial), two B2s VMs (stop when idle). Tagged
> `lab=win-lab-06-06-03`; section 14 deletes the resource group and resets plans.

## 1. Objective

- Decide, with audit evidence, when to switch Password Protection to **Enforced**, and make sure every DC runs the agent.
- Scope Defender for Servers per machine (production vs development) and choose Plan 1 or Plan 2 with a written reason.
- Work Defender for Cloud recommendations into an action list.
- Close four tickets with measurable evidence.

### Success criteria (measurable)

| # | Criterion | Evidence |
|---|---|---|
| S1 | Tenant mode **Enforced**; both DCs listed by `Get-AzureADPasswordProtectionDCAgent` with heartbeat < 1 h | Portal + output |
| S2 | A banned-term password is rejected on DC01 **and** DC02 (events 10016/10017 representative IDs) | Test + events |
| S3 | MDE.Windows extension *Succeeded* on SRV01; `Sense` running; SRV01 *Healthy* in Defender inventory | Status |
| S4 | VM-DEV01 not covered by Defender for Servers; VM-AZ01 and SRV01 covered | Inventory / pricing |
| S5 | Top 5 recommendations listed with owner and decision (fix, exempt with reason) | Notes |

## 2. Scenario

The audit period showed 14 % of password changes would have been rejected. Management approved enforcement and a
proper Defender for Servers rollout. During the week four tickets arrive.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| DC01, DC02 | DCs (DC02 has no DC agent at start) | Windows Server 2025 evaluation | 2 |
| PROXY01 | Password Protection proxy | Windows Server 2025 evaluation | 1 |
| SRV01 | Arc-enabled server | Windows Server 2025 evaluation + Connected Machine agent | 1 |
| AZURE | `rg-lab-06-06-03`: VM-AZ01 (production), VM-DEV01 (development, B2s), Defender for Cloud | Azure | 1 |

**Requirements (lab.yaml `requirements`):**

- End state of lab 06-06-01 (Defender for Servers P1, Password Protection in audit mode on DC01).
- DC02 (Windows Server 2025 evaluation) promoted without the DC agent; Entra ID P1 trial still active.
- Azure subscription you own; cost drivers above.

## 4. Topology

```mermaid
flowchart LR
    subgraph ONP["On-premises 10.0.100.0/24"]
      DC1["DC01 .10 agent"] --> PX["PROXY01 .25"]
      DC2["DC02 .11 no agent?"]
      S1["SRV01 .20 Arc"]
    end
    PX --> ENTRA["Entra ID · Enforced"]
    S1 --> MDC["Defender for Cloud"]
    PROD["VM-AZ01 prod"] --> MDC
    DEV["VM-DEV01 dev"] -.->|"should be excluded"| MDC
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS |
|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 127.0.0.1, 10.0.100.11 |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.10, 127.0.0.1 |
| PROXY01 | Ethernet | 10.0.100.25/24 | 10.0.100.10 |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.10 |
| VM-AZ01 / VM-DEV01 | NIC | 10.6.1.4 / 10.6.1.5 | Azure-provided |

## 6. VLAN Table

Not applicable — one on-premises segment with NAT; Azure `vnet-lab` 10.6.0.0/16.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Invoke-LabSecurityTicket.ps1](scripts/Invoke-LabSecurityTicket.ps1) | SRV01 | **Answer key** helper: `-Inject T3`, `-Status`, `-Undo`; `-WhatIf` |
| [../win-lab-06-06-01-defender-for-servers-and-password-protection/scripts/Install-LabPasswordProtection.ps1](../win-lab-06-06-01-defender-for-servers-and-password-protection/scripts/Install-LabPasswordProtection.ps1) | DC02, DC01 | DC agent install and status |

## 8. Implementation Steps

### Task 1 — Audit review and enforcement

```powershell
Get-WinEvent -LogName Microsoft-AzureADPasswordProtection-DCAgent/Admin |
  Group-Object Id | Select-Object Name, Count
Get-AzureADPasswordProtectionSummaryReport -DomainController DC01
```

Write a short decision note (number of would-be rejections, communication to users, helpdesk script). Then set the
tenant *Mode* to **Enforced**.

### Task 2 — Defender for Servers scope

1. Create VM-DEV01 (B2s) in `rg-lab-06-06-03` with tag `env=dev`.
2. Decide plan per environment. Plan 1 can be set per resource; exclude VM-DEV01, for example with
   `Invoke-AzRestMethod -Method PUT -Path "<VM-DEV01 id>/providers/Microsoft.Security/pricings/virtualMachines?api-version=2024-01-01" -Payload '{"properties":{"pricingTier":"Free"}}'`
   (check the current API version and whether per-resource settings are supported for your plan).
3. Write one paragraph: would you choose Plan 2 for production (JIT, FIM, agentless scanning) and why.

### Task 3 — Recommendations

Defender for Cloud → *Recommendations*, filter by the three machines. Pick the top five by risk; for each record
owner, action (fix, exempt with reason, or accept) and due date. Fix one end to end (for example *System updates
should be installed* via Azure Update Manager, or an endpoint protection health item).

### Task 4 — Tickets (partner injects; answer key in section 11)

1. *"User `fin.u03` cannot change their password; the error says it does not meet requirements although it has 14 characters, upper/lower case and digits."*
2. *"Security tested a password containing 'Winter' on the branch DC and it was accepted."*
3. *"SRV01 shows 'Endpoint protection should be installed' since yesterday."* — partner: `.\Invoke-LabSecurityTicket.ps1 -Inject T3` on SRV01, then removes MDE.Windows from SRV01 in the portal.
4. *"Finance sees Defender for Servers charges for VM-DEV01."* — partner reverts your task 2 exclusion.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| S1 | `Get-AzureADPasswordProtectionDCAgent` | DC01 and DC02 |
| S2 | Password reset with a banned term against `-Server DC01` and `-Server DC02` | Rejected on both; events present |
| S3 | `.\Invoke-LabSecurityTicket.ps1 -Status`; portal | Extension Succeeded, Sense running |
| S4 | Inventory / pricing at resource scope | VM-DEV01 Free |
| S5 | Notes | Five recommendations with decisions |

## 10. Expected Output

```text
PS> Get-AzureADPasswordProtectionSummaryReport -DomainController DC01
DomainController                : DC01
PasswordChangesValidated        : 41
PasswordSetsValidated           : 12
PasswordChangesRejected         : 0
PasswordSetsRejected            : 0
PasswordChangeAuditOnlyFailures : 6
PasswordSetAuditOnlyFailures    : 2
PasswordChangeErrors            : 0
PasswordSetErrors               : 0

PS> & "$env:ProgramW6432\AzureConnectedMachineAgent\azcmagent.exe" config list     # during T3 (excerpt)
extensions.blocklist : [Microsoft.Azure.AzureDefenderForServers/MDE.Windows]
```

## 11. Troubleshooting Scenarios

<details><summary>Answer key</summary>

| Ticket | Root cause | Fix |
|---|---|---|
| 1 | Working as designed: the password contains a banned term (fuzzy match) — Enforced mode rejects it after the normal policy passed | Explain to the user/helpdesk, suggest a passphrase; event shows the rejection |
| 2 | DC02 has no DC agent (or was not rebooted after install) — a DC without the agent accepts any password that meets domain policy | Install the agent on DC02 and reboot; verify with `Get-AzureADPasswordProtectionDCAgent` |
| 3 | Local Arc **block list** prevents MDE.Windows; Defender cannot redeploy it | `azcmagent config clear extensions.blocklist` (`-Undo`); Defender redeploys, or re-add the extension; check extension logs |
| 4 | Resource-level exclusion removed → VM-DEV01 inherits the subscription plan | Re-apply the per-resource setting, or move dev VMs to a subscription with a different plan; document the decision |

</details>

## 12. Final Solution

Password Protection enforced with agents on both DCs; Defender for Servers covers production (VM-AZ01, SRV01) and
excludes VM-DEV01; SRV01's MDE deployment works again; the recommendation list has owners and dates. S1–S5 met.

## 13. Lessons Learned

- Enforcement is only as complete as the DC agent coverage.
- Rejected-by-policy tickets need a helpdesk script, not a policy change.
- Local Arc agent settings can override cloud intent for extensions.
- Plan scope is a cost and risk decision — write it down per environment.

## 14. Cleanup and Reset

```powershell
.\Invoke-LabSecurityTicket.ps1 -Undo                    # SRV01
Set-AzSecurityPricing -Name VirtualMachines -PricingTier Free
Remove-AzResourceGroup rg-lab-06-06-03 -Force
```

Set the Entra *Mode* back to Audit (or disable on-premises protection) if you do not continue with lab 06-06-05;
uninstall the DC agents and reboot to remove the password filter completely.
