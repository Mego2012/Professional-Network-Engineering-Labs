# Lab 06-04-01 — Hybrid DNS and Addressing Basics: Address Plan, Private DNS Zone, DNS Private Resolver and Conditional Forwarders

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-04-01-hybrid-dns-private-resolver-basics` |
| Track / Module | Windows Server — [06-04 Hybrid Networking](../../README.md) |
| Level | Fundamentals (lab.yaml `level: fundamentals`) — the two-way hybrid DNS pattern from a clean start |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | Microsoft Azure (your subscription); PowerShell 7 workstation |
| Requirements | Azure subscription; Az modules incl. `Az.DnsResolver`, `Az.PrivateDns`; two `Standard_B2s_v2` VMs; DNS Private Resolver endpoints (hourly); cloud lab (emulator topology is a diagram aid only) |
| Exam mapping | AZ-802 4.1.d hybrid name resolution, 4.2.b hybrid IP addressing — confirm on learn.microsoft.com |
| Scope | Modern — Windows Server 2025 + Azure DNS |
| Validation status | Static review — not deployed by the authors; outputs are representative |

## 1. Objective

- Write a non-overlapping hybrid address plan and verify it against Azure's rules (reserved addresses, overlap refusal).
- Create a **private DNS zone** with **auto-registration** and see VM records appear.
- Build an **Azure DNS Private Resolver**: inbound endpoint, outbound endpoint, forwarding ruleset, VNet link.
- Configure a **conditional forwarder** on a Windows DNS server for the Azure private zone.
- Prove name resolution **on-premises → Azure** and **Azure → on-premises**, and explain why 168.63.129.16 is not the answer on-premises.

## 2. Scenario

Corp Example will connect its headquarters to Azure. Before the VPN contract is signed, the network team wants a
working model of the DNS design: Azure workloads get their names registered automatically in
`azure.corp.example.com`, headquarters servers resolve those names through their own DNS server, and Azure VMs
resolve `corp.example.com` through headquarters. You model headquarters as a peered VNet (`vnet-onprem`) whose DNS
server, DC01, behaves like an on-premises server: it is **not** linked to any Azure private zone.

## 3. Required Devices

| Item | Role | Product / SKU | Free option | Qty |
|---|---|---|---|---|
| vnet-onprem + DC01 | Simulated HQ, DNS for `corp.example.com` | `Standard_B2s_v2`, Windows Server 2025 Datacenter, DNS role | — | 1 |
| vnet-hub + vm-az01 | Azure workload | `Standard_B2s_v2`, Windows Server 2025 Datacenter | — | 1 |
| dnspr-hub | DNS Private Resolver | 1 inbound + 1 outbound endpoint, ruleset `rs-hub` | — | 1 |
| azure.corp.example.com | Private DNS zone | Azure Private DNS | Per-zone + per-query charges (small) | 1 |
| ADMIN | Workstation | PowerShell 7, Az modules, Bicep CLI | Free | 1 |

**Cost drivers:** VMs while running; each resolver endpoint is billed per hour (check the pricing page — this is the
main fixed cost of the lab); ruleset and zone are cheap. Delete the resource group when done.

## 4. Topology

```mermaid
flowchart LR
    subgraph ONP["vnet-onprem 10.0.0.0/16 (simulated HQ) — VNet DNS = 10.0.100.10"]
        DC["DC01 10.0.100.10<br/>zone corp.example.com<br/>CF azure.corp.example.com → 10.20.252.4"]
    end
    subgraph HUB["vnet-hub 10.20.0.0/16 — VNet DNS = Azure-provided"]
        VM["vm-az01 10.20.1.10<br/>auto-registered"]
        IN["in-hub 10.20.252.4<br/>snet-dns-in 10.20.252.0/28"]
        OUT["out-hub<br/>snet-dns-out 10.20.253.0/28"]
        RS["rs-hub: corp.example.com. → 10.0.100.10<br/>linked to vnet-hub"]
        PZ["Private zone azure.corp.example.com<br/>link-hub (registration)"]
    end
    ONP <== "VNet peering (stands in for S2S VPN)" ==> HUB
    DC -- "query vm-az01.azure.corp.example.com" --> IN
    IN --> PZ
    VM -- "query srv01.corp.example.com" --> RS
    RS --> OUT
    OUT -- "UDP/TCP 53" --> DC
```

## 5. IP Addressing Table

| Network / host | Prefix / IP | Usable | Purpose |
|---|---|---|---|
| HQ aggregate (vnet-onprem) | 10.0.0.0/16 | — | Never reused in Azure |
| snet-hq-servers | 10.0.100.0/24 | 10.0.100.4–254 in the simulation | DC01 10.0.100.10, SRV01 record 10.0.100.20 (no VM) |
| Azure region aggregate (vnet-hub) | 10.20.0.0/16 | — | — |
| snet-servers | 10.20.1.0/24 | 251 | vm-az01 10.20.1.10 |
| snet-dns-in | 10.20.252.0/28 | 11 | Inbound endpoint 10.20.252.4 (delegated) |
| snet-dns-out | 10.20.253.0/28 | 11 | Outbound endpoint (delegated) |
| Reserved for later | 10.20.255.0/27 `GatewaySubnet`, 10.20.250.0/26 `AzureBastionSubnet` | — | Lab 06-04-02, module 06-03 |

## 6. VLAN Table

Not applicable — HQ is simulated by a VNet; in the real HQ the servers live in VLAN 100 (`10.0.100.0/24`, see the
[addressing standard](../../../../../docs/conventions/ADDRESSING-STANDARD.md)).

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/main.bicep](scripts/main.bicep) | ARM | Both VNets (hub with delegated resolver subnets), peering, DC01 and vm-az01, private zone + registration link |
| [scripts/Set-LabOnPremDns.ps1](scripts/Set-LabOnPremDns.ps1) | DC01 (Run Command) | DNS role, zone `corp.example.com`, records, conditional forwarder |
| [scripts/New-LabPrivateResolver.ps1](scripts/New-LabPrivateResolver.ps1) | ADMIN | Resolver, inbound/outbound endpoints, ruleset, rule, VNet link |

## 8. Implementation Steps

```powershell
Connect-AzAccount; Set-AzContext -Subscription '<lab subscription>'
$rg = 'rg-lab-0604-01'; $loc = 'westeurope'
New-AzResourceGroup -Name $rg -Location $loc -Tag @{ lab = 'win-lab-06-04-01'; purpose = 'az-802-training' } | Out-Null
$pw = Read-Host -AsSecureString -Prompt 'labadmin password'
New-AzResourceGroupDeployment -ResourceGroupName $rg -TemplateFile .\scripts\main.bicep -adminPassword $pw
```

**Task 1 — Addressing rules (4.2.b).**

```powershell
$hub = Get-AzVirtualNetwork -ResourceGroupName $rg -Name vnet-hub
Test-AzPrivateIPAddressAvailability -VirtualNetwork $hub -IPAddress 10.20.1.3 | Format-List Available, AvailableIPAddresses
Test-AzPrivateIPAddressAvailability -VirtualNetwork $hub -IPAddress 10.20.1.10 | Format-List Available, AvailableIPAddresses
Get-AzVirtualNetworkUsageList -ResourceGroupName $rg -Name vnet-hub | Format-Table @{ n = 'Subnet'; e = { ($_.Id -split '/')[-1] } }, CurrentValue, Limit
```

`.3` is reserved by Azure, `.10` is used by vm-az01; each `/28` shows a limit of **11**. Now prove the overlap rule —
create a VNet that reuses HQ space and try to peer it:

```powershell
$bad = New-AzVirtualNetwork -ResourceGroupName $rg -Name vnet-overlap -Location $loc -AddressPrefix 10.0.100.0/24 -Tag @{ lab = 'win-lab-06-04-01' }
Add-AzVirtualNetworkPeering -Name peer-hub-to-overlap -VirtualNetwork $hub -RemoteVirtualNetworkId $bad.Id   # succeeds: no overlap with the hub
Add-AzVirtualNetworkPeering -Name peer-overlap-to-onprem -VirtualNetwork $bad -RemoteVirtualNetworkId (Get-AzVirtualNetwork -ResourceGroupName $rg -Name vnet-onprem).Id
```

The second peering is rejected because `10.0.100.0/24` overlaps `10.0.0.0/16`. Remove `vnet-overlap` and its peering
(`Remove-AzVirtualNetworkPeering -Name peer-hub-to-overlap -VirtualNetworkName vnet-hub -ResourceGroupName $rg -Force; Remove-AzVirtualNetwork -Name vnet-overlap -ResourceGroupName $rg -Force`).

**Task 2 — Effective routes.** `Get-AzEffectiveRouteTable -NetworkInterfaceName nic-vm-az01 -ResourceGroupName $rg | Format-Table Source, AddressPrefix, NextHopType`
shows `10.0.0.0/16` with next hop *VNetPeering* — in lab 06-04-02 the same prefix will come from the *VirtualNetworkGateway*.

**Task 3 — Auto-registration.**

```powershell
Get-AzPrivateDnsRecordSet -ResourceGroupName $rg -ZoneName azure.corp.example.com -RecordType A | Format-Table Name, @{ n = 'IP'; e = { $_.Records.Ipv4Address } }
Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName vm-az01 -CommandId RunPowerShellScript -ScriptString 'Resolve-DnsName vm-az01.azure.corp.example.com | ft Name, IPAddress'
```

The `vm-az01` A record exists because `link-hub` has registration enabled; DC01 is not registered (its VNet is not linked).

**Task 4 — On-premises DNS server (without the forwarder yet).**

```powershell
Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName DC01 -CommandId RunPowerShellScript -ScriptPath .\scripts\Set-LabOnPremDns.ps1 -Parameter @{ SkipForwarder = 'true' }
Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName DC01 -CommandId RunPowerShellScript -ScriptString 'Resolve-DnsName vm-az01.azure.corp.example.com -DnsOnly'
```

The query fails (NXDOMAIN from the Internet root): `azure.corp.example.com` is private. Forwarding to 168.63.129.16
would work in this simulation only because DC01 happens to run in Azure — a real HQ server cannot reach that address.

**Task 5 — Private Resolver.**

```powershell
.\scripts\New-LabPrivateResolver.ps1 -ResourceGroupName $rg -WhatIf
.\scripts\New-LabPrivateResolver.ps1 -ResourceGroupName $rg
```

**Task 6 — Conditional forwarder and tests both ways.**

```powershell
Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName DC01 -CommandId RunPowerShellScript -ScriptPath .\scripts\Set-LabOnPremDns.ps1 -Parameter @{ InboundEndpoint = '10.20.252.4' }
Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName DC01 -CommandId RunPowerShellScript -ScriptString 'Resolve-DnsName vm-az01.azure.corp.example.com | ft Name, IPAddress; Test-NetConnection 10.20.1.10 -Port 3389 | Select TcpTestSucceeded'
Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName vm-az01 -CommandId RunPowerShellScript -ScriptString 'Resolve-DnsName srv01.corp.example.com | ft Name, IPAddress; Resolve-DnsName intranet.corp.example.com | ft Name, IPAddress'
```

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Inbound endpoint | `Get-AzDnsResolverInboundEndpoint -DnsResolverName dnspr-hub -ResourceGroupName $rg` | `in-hub`, 10.20.252.4, Succeeded |
| Rule | `Get-AzDnsForwardingRulesetForwardingRule -ResourceGroupName $rg -DnsForwardingRulesetName rs-hub` | `corp.example.com.` → 10.0.100.10, Enabled |
| Ruleset link | `Get-AzDnsForwardingRulesetVirtualNetworkLink -DnsForwardingRulesetName rs-hub -ResourceGroupName $rg` | link-hub → vnet-hub |
| Zone records | Task 3 | `vm-az01` 10.20.1.10 |
| DC01 → Azure | Task 6 | `vm-az01.azure.corp.example.com` = 10.20.1.10 |
| Azure → HQ | Task 6 | `srv01.corp.example.com` = 10.0.100.20 |
| Address plan | Task 1 | /28 limit 11; overlapping peering rejected |

## 10. Expected Output

Representative output.

```text
PS> Get-AzVirtualNetworkUsageList -ResourceGroupName rg-lab-0604-01 -Name vnet-hub
Subnet        CurrentValue Limit
------        ------------ -----
snet-servers             1   251
snet-dns-in              1    11
snet-dns-out             1    11
```

```text
(DC01) PS> Resolve-DnsName vm-az01.azure.corp.example.com
Name                              Type   TTL   Section    IPAddress
----                              ----   ---   -------    ---------
vm-az01.azure.corp.example.com    A      10    Answer     10.20.1.10
```

```text
(vm-az01) PS> Resolve-DnsName srv01.corp.example.com
Name                    Type   TTL   Section    IPAddress
----                    ----   ---   -------    ---------
srv01.corp.example.com  A      3600  Answer     10.0.100.20
```

## 11. Troubleshooting Scenarios

**Fault A — DC01 forwards to 168.63.129.16 "because it works in Azure".**
*Explain:* in this simulation it would answer (DC01 is an Azure VM), but on a real HQ server the address is unreachable
and the private zone is not linked to HQ anyway. *Lesson:* always forward to the **inbound endpoint** (or DNS servers in the VNet).

**Fault B — Azure VM cannot resolve `corp.example.com` after a "tidy-up".**
- *Break it:* `Remove-AzDnsForwardingRulesetVirtualNetworkLink -DnsForwardingRulesetName rs-hub -ResourceGroupName $rg -Name link-hub`.
- *Symptoms:* `Resolve-DnsName srv01.corp.example.com` on vm-az01 → NXDOMAIN (answered by the public Internet).
- *Diagnose:* list ruleset links (section 9) — no link for vnet-hub.
- *Fix:* recreate the link (re-run the resolver script).

**Fault C — vm-az01 record missing from the zone.**
- *Break it:* delete the link and recreate it as resolution-only: `Remove-AzPrivateDnsVirtualNetworkLink -ResourceGroupName $rg -ZoneName azure.corp.example.com -Name link-hub`, then `New-AzPrivateDnsVirtualNetworkLink -ResourceGroupName $rg -ZoneName azure.corp.example.com -Name link-hub -VirtualNetworkId $hub.Id` (no `-EnableRegistration`).
- *Symptoms:* removing the link removed the auto-registered `vm-az01` record; vm-az01 still resolves the zone (resolution link) but has no record, so DC01 gets NXDOMAIN.
- *Diagnose:* `Get-AzPrivateDnsVirtualNetworkLink -ResourceGroupName $rg -ZoneName azure.corp.example.com | ft Name, RegistrationEnabled`.
- *Fix:* `Set-AzPrivateDnsVirtualNetworkLink … -IsRegistrationEnabled $true` and restart vm-az01 (or create a manual A record for VMs in non-registration VNets).

**Fault D — Resolver deployment fails.**
- *Cause:* the endpoint subnet is not delegated to `Microsoft.Network/dnsResolvers`, contains other resources, or is smaller than /28.
- *Fix:* use dedicated, delegated /28 (or larger) subnets — one endpoint per subnet.

## 12. Final Solution

- Address plan from section 5; overlap rejected as expected.
- `azure.corp.example.com` linked to vnet-hub with registration; `dnspr-hub` with `in-hub` 10.20.252.4 and `out-hub`; `rs-hub` rule `corp.example.com.` → 10.0.100.10 linked to vnet-hub — [New-LabPrivateResolver.ps1](scripts/New-LabPrivateResolver.ps1).
- DC01: zone `corp.example.com`, conditional forwarder `azure.corp.example.com` → 10.20.252.4 — [Set-LabOnPremDns.ps1](scripts/Set-LabOnPremDns.ps1).

## 13. Lessons Learned

- Hybrid DNS has two directions; design and test both.
- 168.63.129.16 is an Azure-only address; on-premises DNS forwards to an inbound endpoint.
- Rulesets work only for the VNets they are linked to; private zones answer only for linked VNets.
- Delegated /28 subnets, five reserved addresses per subnet and non-overlapping prefixes are planning facts, not details.
- Model the design cheaply with peering before paying for gateways; the DNS objects stay the same when the VPN arrives.

## 14. Cleanup and Reset

1. `Remove-AzResourceGroup -Name rg-lab-0604-01 -Force` — deletes VMs, disks, NICs, VNets, peering, resolver, ruleset and private zone.
2. Check: `Get-AzResource -TagName lab -TagValue win-lab-06-04-01` returns nothing (the private zone has no tag inheritance; confirm with `Get-AzPrivateDnsZone -ResourceGroupName rg-lab-0604-01` failing because the group is gone).
3. To repeat, run the deployment block at the start of section 8 again; both scripts are idempotent.
