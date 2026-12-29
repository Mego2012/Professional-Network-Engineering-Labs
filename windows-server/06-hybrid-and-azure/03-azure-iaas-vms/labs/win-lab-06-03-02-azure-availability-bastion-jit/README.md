# Lab 06-03-02 — Azure VM Availability and Secure Access: Availability Set vs Zone, Bastion Developer and Just-in-Time RDP

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-03-02-azure-availability-bastion-jit` |
| Track / Module | Windows Server — [06-03 Windows Server VMs in Azure](../../README.md) |
| Level | Fundamentals (lab.yaml `level: fundamentals`) — placement and access basics |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | Microsoft Azure (your own subscription, region with availability zones); PowerShell 7 workstation |
| Requirements | Azure subscription; Defender for Servers Plan 2 for JIT (trial, then per server-hour); Bastion Developer (free, limited regions) or Basic (hourly); three `Standard_B2s_v2` VMs while running; cloud lab (emulator topology is a diagram aid only) |
| Exam mapping | AZ-802 3.2.c availability sets and zones, 3.2.d JIT and Azure Bastion — confirm on learn.microsoft.com |
| Scope | Modern — Windows Server 2025 on Azure IaaS |
| Validation status | Static review — not deployed by the authors; outputs are representative |

## 1. Objective

- Create an **aligned availability set** with 2 fault domains and 5 update domains and read where Azure placed each VM.
- Deploy a **zonal** VM and match its public IP to the zone; find which zones offer a VM size.
- Prove that an existing VM cannot be moved into an availability set, and explain the SLA difference between the two designs.
- Connect over RDP through **Azure Bastion Developer** to VMs that have no public IP.
- Enable **just-in-time VM access** for RDP on a VM with a public IP, request a window for one source address, and watch the NSG change and revert.

## 2. Scenario

Corp Example's application tier runs on two VMs that must not fail together during a rack failure or Azure host
maintenance, but the application does not support zones yet. A new reporting server can be zonal. Auditors also
found RDP open to the Internet on several VMs. You must show the two placement options side by side, give
administrators RDP without public IPs where possible, and limit the one VM that still needs a public IP to approved,
time-boxed RDP.

## 3. Required Devices

| Item | Role | Product / SKU | Free option | Qty |
|---|---|---|---|---|
| Azure subscription | All resources | Free account / pay-as-you-go; a dedicated lab subscription is best because Defender plans are subscription-wide | Free credit | 1 |
| vm-app01, vm-app02 | Availability-set members | `Standard_B2s_v2`, Windows Server 2025 Datacenter (smalldisk Gen 2) | — | 2 |
| vm-ws03 | Zonal VM, JIT target | Same size, zone 1, Standard static public IP (zonal) | — | 1 |
| bas-lab-dev | Bastion | **Developer** SKU (free, shared, one session at a time, limited regions) | Yes | 1 |
| Defender for Servers | JIT | **Plan 2** (30-day trial on first enablement, then per server-hour) | Trial | 1 |
| ADMIN | Workstation | PowerShell 7 + Az (+ Az.Security), browser, `mstsc` or any RDP client | Yes | 1 |

**Cost drivers:** three VMs while running (deallocate when not working), three Standard SSD OS disks, one Standard
public IP (billed while it exists), Defender for Servers P2 after the trial. If Bastion Developer is not offered in
your region, deploy Basic instead (see Task 3) — it is billed per hour and needs a /26 `AzureBastionSubnet`.

## 4. Topology

```mermaid
flowchart TB
    ADMIN["ADMIN<br/>public egress 203.0.113.50 (example)"]
    subgraph RG["rg-lab-0603-02 — vnet-lab 10.20.0.0/16 / snet-servers 10.20.1.0/24"]
        subgraph AS["avset-app (Aligned, FD 2, UD 5)"]
            A1["vm-app01 10.20.1.11<br/>FD 0 / UD 0"]
            A2["vm-app02 10.20.1.12<br/>FD 1 / UD 1"]
        end
        subgraph Z1["Zone 1"]
            W3["vm-ws03 10.20.1.13<br/>pip-vm-ws03 (Standard, zone 1)<br/>nsg-vm-ws03 on NIC"]
        end
        BAS["bas-lab-dev<br/>Bastion Developer"]
    end
    ADMIN -- "HTTPS 443 (portal)" --> BAS
    BAS -- "RDP 3389 to private IPs" --> A1
    BAS --> A2
    ADMIN -. "RDP 3389 only during JIT window" .-> W3
```

## 5. IP Addressing Table

| Resource | Interface | IPv4 | Notes |
|---|---|---|---|
| vnet-lab / snet-servers | — | 10.20.0.0/16 / 10.20.1.0/24 | `defaultOutboundAccess: true` (lab shortcut) |
| vm-app01 | nic-vm-app01 | 10.20.1.11 static | No public IP |
| vm-app02 | nic-vm-app02 | 10.20.1.12 static | No public IP |
| vm-ws03 | nic-vm-ws03 | 10.20.1.13 static + `pip-vm-ws03` | Public IP assigned by Azure (shown as 198.51.100.23 in outputs) |
| ADMIN | public egress | 203.0.113.50 (example) | Replace with your real egress address when requesting JIT |

## 6. VLAN Table

Not applicable — Azure VNets have no VLANs; one subnet and a NIC-level NSG are used.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/main.bicep](scripts/main.bicep) | ARM | VNet, `avset-app` + two VMs, zonal `vm-ws03` with zonal public IP and NIC NSG, Bastion Developer |
| [scripts/Deploy-LabAvailability.ps1](scripts/Deploy-LabAvailability.ps1) | ADMIN | Zone check for the size, tagged RG, deployment with a prompted password |
| [scripts/Set-LabJitPolicy.ps1](scripts/Set-LabJitPolicy.ps1) | ADMIN | JIT policy (3389, max 3 h) and JIT access requests |

## 8. Implementation Steps

```powershell
Connect-AzAccount; Set-AzContext -Subscription '<lab subscription>'
$rg = 'rg-lab-0603-02'; $loc = 'westeurope'
cd .\scripts
```

**Task 1 — Deploy.** The script refuses a zone that does not offer the size:

```powershell
.\Deploy-LabAvailability.ps1 -Location $loc -Zone 1 -WhatIf
.\Deploy-LabAvailability.ps1 -Location $loc -Zone 1
```

**Task 2 — Read the placement.**

```powershell
foreach ($n in 'vm-app01', 'vm-app02', 'vm-ws03') {
    $s = Get-AzVM -ResourceGroupName $rg -Name $n -Status
    $v = Get-AzVM -ResourceGroupName $rg -Name $n
    [pscustomobject]@{ VM = $n; FaultDomain = $s.PlatformFaultDomain; UpdateDomain = $s.PlatformUpdateDomain
        AvSet = ($v.AvailabilitySetReference.Id -split '/')[-1]; Zone = ($v.Zones -join ',') }
}
Get-AzAvailabilitySet -ResourceGroupName $rg -Name avset-app | Format-List Sku, PlatformFaultDomainCount, PlatformUpdateDomainCount, VirtualMachinesReferences
```

The two set members land in different fault *and* update domains. `vm-ws03` has a zone and no fault/update domain
from a set. Write down which failure each design survives: rack/host failure and planned maintenance (set) vs
loss of a datacenter (zones, once you have two or more VMs across zones).

**Task 3 — Bastion.** In the portal open `vm-app01` → **Connect** → **Bastion**, sign in as `labadmin` and open a
session. From that session test the private path: `Test-NetConnection 10.20.1.12 -Port 3389` (succeeds: VNet traffic is
allowed by default) and confirm there is no public IP on `vm-app01`: `Get-AzPublicIpAddress -ResourceGroupName $rg`.

If the deployment reported that the Developer SKU is not available in your region, add the Basic SKU instead:

```powershell
$vnet = Get-AzVirtualNetwork -ResourceGroupName $rg -Name vnet-lab
Add-AzVirtualNetworkSubnetConfig -VirtualNetwork $vnet -Name AzureBastionSubnet -AddressPrefix 10.20.250.0/26 | Set-AzVirtualNetwork | Out-Null
$pip = New-AzPublicIpAddress -ResourceGroupName $rg -Name pip-bas-lab -Location $loc -Sku Standard -AllocationMethod Static
New-AzBastion -ResourceGroupName $rg -Name bas-lab -PublicIpAddressRgName $rg -PublicIpAddressName pip-bas-lab `
    -VirtualNetworkRgName $rg -VirtualNetworkName vnet-lab -Sku Basic
```

**Task 4 — Try to move vm-ws03 into the availability set.**

```powershell
$v = Get-AzVM -ResourceGroupName $rg -Name vm-ws03
$v.AvailabilitySetReference = New-Object Microsoft.Azure.Management.Compute.Models.SubResource((Get-AzAvailabilitySet -ResourceGroupName $rg -Name avset-app).Id)
Update-AzVM -ResourceGroupName $rg -VM $v
```

The request is rejected (the availability set of an existing VM cannot be changed, and a VM cannot be both zonal and in
a set). The documented path is to delete the VM *keeping its disks* and recreate it with the set — note it, do not do it.

**Task 5 — Enable Defender for Servers Plan 2 (subscription-wide).**

```powershell
Get-AzSecurityPricing -Name VirtualMachines | Format-List PricingTier, SubPlan, FreeTrialRemainingTime
Set-AzSecurityPricing -Name VirtualMachines -PricingTier Standard -SubPlan P2
```

**Task 6 — Observe the "before" state.** Add the kind of rule the auditors found, test it, then remove it:

```powershell
$nsg = Get-AzNetworkSecurityGroup -ResourceGroupName $rg -Name nsg-vm-ws03
$nsg | Add-AzNetworkSecurityRuleConfig -Name Legacy-RDP-Any -Priority 300 -Direction Inbound -Access Allow -Protocol Tcp `
    -SourceAddressPrefix Internet -SourcePortRange * -DestinationAddressPrefix * -DestinationPortRange 3389 | Set-AzNetworkSecurityGroup | Out-Null
mstsc /v:<public IP of vm-ws03>          # works from anywhere - this is the problem
$nsg = Get-AzNetworkSecurityGroup -ResourceGroupName $rg -Name nsg-vm-ws03
$nsg | Remove-AzNetworkSecurityRuleConfig -Name Legacy-RDP-Any | Set-AzNetworkSecurityGroup | Out-Null
```

**Task 7 — JIT policy and request.**

```powershell
.\Set-LabJitPolicy.ps1 -Mode Policy -AllowedSource '*'
Get-AzNetworkSecurityGroup -ResourceGroupName $rg -Name nsg-vm-ws03 | Select-Object -ExpandProperty SecurityRules |
    Format-Table Name, Priority, Access, SourceAddressPrefix, DestinationPortRange
.\Set-LabJitPolicy.ps1 -Mode Request -SourceAddress '<your public egress IP>' -Hours 1
mstsc /v:<public IP of vm-ws03>          # works only from your address, only for the window
```

Look at the Activity Log entry for the request (`Get-AzActivityLog -ResourceGroupName $rg -StartTime (Get-Date).AddHours(-1) | Where OperationName -like '*jitNetworkAccessPolicies*'`).
After the window the allow rule is removed; an RDP session that was already open is not cut.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Set layout | `Get-AzAvailabilitySet -ResourceGroupName $rg -Name avset-app` | Sku `Aligned`, FD 2, UD 5, two VM references |
| Domains | Task 2 loop | vm-app01 and vm-app02 in different FD and UD |
| Zone | `(Get-AzVM -ResourceGroupName $rg -Name vm-ws03).Zones` | `1` |
| Public IPs | `Get-AzPublicIpAddress -ResourceGroupName $rg \| ft Name, Sku, Zones` | Only `pip-vm-ws03` (plus `pip-bas-lab` if you used Basic) |
| Bastion | `Get-AzBastion -ResourceGroupName $rg \| ft Name, @{n='Sku';e={$_.Sku.Name}}` | Developer (or Basic) |
| JIT deny | NSG rules after Task 7 policy | `SecurityCenter-JITRule-...` deny on 3389 |
| JIT allow | NSG rules during a request | Allow 3389 from your IP with a lower priority number than the deny |
| Defender | `Get-AzSecurityPricing -Name VirtualMachines` | Standard / P2 |

## 10. Expected Output

Representative output.

```text
VM       FaultDomain UpdateDomain AvSet     Zone
--       ----------- ------------ -----     ----
vm-app01           0            0 AVSET-APP
vm-app02           1            1 AVSET-APP
vm-ws03                                     1
```

```text
Name                                            Priority Access SourceAddressPrefix DestinationPortRange
----                                            -------- ------ ------------------- --------------------
SecurityCenter-JITRule-1817482923-9A1E5B1C...       100  Allow  203.0.113.50        3389
SecurityCenter-JITRule--1405733914-0C3F2B9D...      1000 Deny   *                   3389
```

The exact rule names and priorities are generated by Defender for Cloud and will differ.

## 11. Troubleshooting Scenarios

**Fault A — JIT "enabled" but RDP open to everyone**

- *Break it:* re-add `Legacy-RDP-Any` (priority 300) from Task 6 after JIT is configured.
- *Symptoms:* RDP works from any address without a request.
- *Diagnose:* `Get-AzEffectiveNetworkSecurityGroup -NetworkInterfaceName nic-vm-ws03 -ResourceGroupName $rg` — the allow at 300 is evaluated before JIT's deny (priority 1000 in the example).
- *Root cause:* JIT does not delete pre-existing rules; they keep their priority.
- *Fix:* remove the legacy rule; review all NSGs for direct management-port rules.

**Fault B — VM listed as "Unsupported" for JIT**

- *Break it:* `Set-AzNetworkInterface` on `nic-vm-ws03` with `NetworkSecurityGroup = $null` (and no subnet NSG).
- *Symptoms:* JIT policy creation fails or the VM appears under *Unsupported* in Defender for Cloud.
- *Fix:* associate an NSG with the NIC or subnet again, then re-run `Set-LabJitPolicy.ps1 -Mode Policy`.

**Fault C — Zonal deployment fails**

- *Break it:* deploy with a zone that does not offer `Standard_B2s_v2` in your region (or with `-SkipZoneCheck`-style edits to the template).
- *Symptoms:* `SkuNotAvailable` / zonal allocation errors; a Basic public IP would also fail for a zonal VM.
- *Fix:* use `Get-AzComputeResourceSku` (the deploy script does this) and Standard public IPs only.

**Fault D — Bastion connection refused**

- *Symptoms:* Bastion Developer says another session is active, or the portal does not offer Bastion in your region.
- *Cause:* Developer is single-session and regional; Basic needs `AzureBastionSubnet` /26+ and a Standard static IP.
- *Fix:* close the other session or deploy Basic as in Task 3.

## 12. Final Solution

- `avset-app` (Aligned, FD 2, UD 5) with `vm-app01`/`vm-app02` at 10.20.1.11/.12, no public IPs, reached through `bas-lab-dev` — [main.bicep](scripts/main.bicep).
- `vm-ws03` in zone 1 with zonal Standard public IP and `nsg-vm-ws03`, JIT policy 3389 max 3 h, access by request only — [Set-LabJitPolicy.ps1](scripts/Set-LabJitPolicy.ps1).
- Defender for Servers P2 enabled for the lab only.

## 13. Lessons Learned

- Placement (availability set or zone) is decided at creation; changing it means recreating the VM.
- Availability sets protect within one datacenter; zones protect against losing one; a VM cannot be in both.
- Zonal VMs need zone-compatible dependencies (Standard public IP, ZRS/zonal disks, Standard load balancer).
- Bastion removes public IPs from VMs; the Developer SKU is free for single-session lab use.
- JIT shortens exposure but only works when nothing else in the NSG already allows the port.
- Defender plans are subscription-wide and billable — enable them deliberately and record who did it.

## 14. Cleanup and Reset

1. Return Defender for Servers to the free tier if this subscription does not need it:
   `Set-AzSecurityPricing -Name VirtualMachines -PricingTier Free`.
2. Delete all lab resources (VMs, disks, NICs, public IP, NSG, Bastion, availability set, JIT policy):
   `Remove-AzResourceGroup -Name rg-lab-0603-02 -Force`.
3. Confirm nothing tagged remains: `Get-AzResource -TagName lab -TagValue win-lab-06-03-02`.
4. To repeat, run Task 1 again.
