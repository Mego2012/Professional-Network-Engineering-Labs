# Lab 06-04-03 — Hybrid DNS and IP Addressing Fault Hunt: Rulesets, Forwarders, VNet and Guest DNS, Overlap and Endpoint NSG

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-04-03-hybrid-dns-ip-fault-hunt` |
| Track / Module | Windows Server — [06-04 Hybrid Networking](../../README.md) |
| Level | Advanced (lab.yaml `level: advanced`) — layered multi-fault troubleshooting in both directions |
| Difficulty | Expert |
| Estimated time | 210 minutes |
| Platforms | Microsoft Azure; PowerShell 7 workstation and browser |
| Requirements | Azure subscription; baseline of lab 06-04-01; Network Watcher; two `Standard_B2s_v2` VMs and resolver endpoints (hourly); cloud lab (emulator topology is a diagram aid only) |
| Exam mapping | AZ-802 4.1.d, 4.2.b — confirm on learn.microsoft.com |
| Scope | Modern — Windows Server 2025 DNS + Azure DNS Private Resolver |
| Validation status | Static review — not deployed by the authors; outputs are representative |

## 1. Objective

- Restore hybrid name resolution in **both directions** after several simultaneous faults, proving each layer (address → route → filter → DNS) before moving on.
- Distinguish VNet-level DNS (Azure DHCP), NIC-level DNS and **guest-level** DNS settings, and repair the guest without network access.
- Identify an **overlapping address space** in a change request and re-address it.
- Find a **network security group** that silently drops DNS to the inbound endpoint.
- Read the state of a **forwarding ruleset** (links, rule state, targets) and of **conditional forwarders**.

## 2. Scenario

The hybrid DNS model from lab 06-04-01 went into a pilot. After a week of changes by three teams, help desk tickets
arrive: HQ cannot resolve Azure servers, Azure servers cannot resolve HQ names or even Internet names, and the app team
cannot get its new VNet connected to HQ. No change records exist. You are the escalation engineer.

## 3. Required Devices

| Item | Role | Product / SKU | Qty |
|---|---|---|---|
| Baseline of [lab 06-04-01](../win-lab-06-04-01-hybrid-dns-private-resolver-basics/README.md) | DC01, vm-az01, two VNets, peering, private zone, resolver, ruleset | As in that lab | 1 |
| vnet-app | New application VNet (fault 4) | Azure VNet | 1 |
| Network Watcher | IP flow verify, next hop | Free for these checks | 1 |

**Cost drivers:** as lab 06-04-01 (VMs and resolver endpoints per hour). Finish in one sitting or deallocate the VMs.

## 4. Topology

```mermaid
flowchart LR
    subgraph ONP["vnet-onprem 10.0.0.0/16 — VNet DNS 10.0.100.10"]
        DC["DC01 10.0.100.10<br/>CF azure.corp.example.com → ? (fault 2)"]
    end
    subgraph HUB["vnet-hub 10.20.0.0/16 — VNet DNS ? (fault 3)"]
        VM["vm-az01 10.20.1.10<br/>guest DNS ? (fault 5)"]
        IN["in-hub 10.20.252.4<br/>snet-dns-in NSG ? (fault 6)"]
        RS["rs-hub rule corp ? (fault 7)<br/>link to vnet-hub ? (fault 1)"]
    end
    APP["vnet-app 10.0.200.0/24 (fault 4)"]
    ONP <== peering ==> HUB
    APP <== peering ==> HUB
    DC --> IN
    VM --> RS
```

## 5. IP Addressing Table

| Network / host | Intended | Notes |
|---|---|---|
| vnet-onprem / DC01 | 10.0.0.0/16 / 10.0.100.10 | VNet DNS 10.0.100.10 |
| vnet-hub / vm-az01 | 10.20.0.0/16 / 10.20.1.10 | VNet DNS **Azure-provided** (default) |
| Inbound endpoint | 10.20.252.4 | snet-dns-in 10.20.252.0/28 |
| Outbound endpoint | snet-dns-out 10.20.253.0/28 | Source of forwarded queries to DC01 |
| vnet-app (requested) | must not overlap 10.0.0.0/16 or 10.20.0.0/16 | Corrected to 10.21.0.0/24 in the answer key |

## 6. VLAN Table

Not applicable — VNets only; the simulated HQ server VLAN is 100 (10.0.100.0/24).

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [lab 06-04-01 scripts/main.bicep](../win-lab-06-04-01-hybrid-dns-private-resolver-basics/scripts/main.bicep) | ARM | Baseline |
| [lab 06-04-01 scripts/New-LabPrivateResolver.ps1](../win-lab-06-04-01-hybrid-dns-private-resolver-basics/scripts/New-LabPrivateResolver.ps1) | ADMIN | Resolver baseline |
| [lab 06-04-01 scripts/Set-LabOnPremDns.ps1](../win-lab-06-04-01-hybrid-dns-private-resolver-basics/scripts/Set-LabOnPremDns.ps1) | DC01 | DNS baseline |
| [scripts/Invoke-LabHybridFaults.ps1](scripts/Invoke-LabHybridFaults.ps1) | ADMIN | Injects faults 1–7 (do not read before solving) |

## 8. Implementation Steps

**Task 1 — Baseline.** Run lab 06-04-01's deployment block and Tasks 3–6 against `rg-lab-0604-03` (change `$rg` and `-ResourceGroupName`).
Record the *healthy* results of these four probes — you will compare against them:

```powershell
$rg = 'rg-lab-0604-03'; $loc = 'westeurope'
$probeHq = 'Resolve-DnsName vm-az01.azure.corp.example.com -DnsOnly | ft Name, IPAddress'
$probeAz = 'Resolve-DnsName srv01.corp.example.com -DnsOnly | ft Name, IPAddress; Resolve-DnsName www.microsoft.com -DnsOnly -Type A | Select -First 1 Name, Type'
Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName DC01   -CommandId RunPowerShellScript -ScriptString $probeHq
Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName vm-az01 -CommandId RunPowerShellScript -ScriptString $probeAz
```

**Task 2 — Inject.** `.\scripts\Invoke-LabHybridFaults.ps1 -Fault All`, wait 5 minutes, then `Restart-AzVM -ResourceGroupName $rg -Name vm-az01`.

**Task 3 — Tickets.**

| # | Ticket |
|---|---|
| T1 | "HQ servers can't resolve anything in azure.corp.example.com." |
| T2 | "vm-az01 can't resolve anything at all — not even microsoft.com." |
| T3 | "After you fixed T2, vm-az01 still can't resolve srv01.corp.example.com." |
| T4 | "The app team's new VNet (vnet-app) must reach HQ. Peering to HQ fails." |

Work layer by layer. Useful commands:

```powershell
# Azure objects
Get-AzVirtualNetwork -ResourceGroupName $rg | Select-Object Name, @{ n = 'Prefixes'; e = { $_.AddressSpace.AddressPrefixes -join ',' } }, @{ n = 'DNS'; e = { $_.DhcpOptions.DnsServers -join ',' } }
Get-AzDnsForwardingRulesetVirtualNetworkLink -DnsForwardingRulesetName rs-hub -ResourceGroupName $rg
Get-AzDnsForwardingRulesetForwardingRule -DnsForwardingRulesetName rs-hub -ResourceGroupName $rg | ft Name, DomainName, ForwardingRuleState
Get-AzVirtualNetworkSubnetConfig -VirtualNetwork (Get-AzVirtualNetwork -ResourceGroupName $rg -Name vnet-hub) | ft Name, AddressPrefix, @{ n = 'NSG'; e = { ($_.NetworkSecurityGroup.Id -split '/')[-1] } }
$nw = Get-AzNetworkWatcher -Location $loc
# In-guest (Run Command or serial console)
'Get-DnsClientServerAddress -AddressFamily IPv4 | ft InterfaceAlias, ServerAddresses; Get-DnsServerZone | ? ZoneType -eq Forwarder | ft ZoneName, MasterServers'
'Resolve-DnsName vm-az01.azure.corp.example.com -Server 10.20.252.4 -DnsOnly; Test-NetConnection 10.20.252.4 -Port 53'
```

IP flow verify does not apply to the resolver's endpoint (it is not a VM NIC); reason from the subnet's NSG rules
and from a TCP 53 test instead.

## 9. Verification

**Success criteria** (all must match the healthy baseline):

| # | Criterion | Measure |
|---|---|---|
| 1 | DC01 resolves `vm-az01.azure.corp.example.com` → 10.20.1.10 | `$probeHq` |
| 2 | vm-az01 resolves `srv01.corp.example.com` → 10.0.100.20 and Internet names | `$probeAz` |
| 3 | vm-az01's guest DNS comes from DHCP (168.63.129.16) | `Get-DnsClientServerAddress`; `Get-NetIPInterface` Dhcp Enabled |
| 4 | vnet-hub DNS setting is Azure-provided (empty list) | `Get-AzVirtualNetwork` |
| 5 | `Test-NetConnection 10.20.252.4 -Port 53` from DC01 succeeds; no NSG on snet-dns-in denies HQ | Run Command; subnet config |
| 6 | rs-hub linked to vnet-hub; rule `corp` Enabled | Ruleset commands |
| 7 | vnet-app re-addressed to a non-overlapping prefix (for example 10.21.0.0/24) and recorded in the address plan | `Get-AzVirtualNetwork -Name vnet-app` |

## 10. Expected Output

Representative output while faults are active.

```text
(vm-az01) PS> Get-DnsClientServerAddress -AddressFamily IPv4 | ft InterfaceAlias, ServerAddresses
InterfaceAlias ServerAddresses
-------------- ---------------
Ethernet       {10.0.100.99}
```

```text
(DC01) PS> Test-NetConnection 10.20.252.4 -Port 53
WARNING: TCP connect to (10.20.252.4 : 53) failed
TcpTestSucceeded : False
```

```text
PS> Add-AzVirtualNetworkPeering -Name peer-app-to-onprem -VirtualNetwork $app -RemoteVirtualNetworkId $onprem.Id
Add-AzVirtualNetworkPeering: ... address space 10.0.200.0/24 of virtual network vnet-app overlaps with address space 10.0.0.0/16 of virtual network vnet-onprem ...
```

## 11. Troubleshooting Scenarios

Answer key — open only after you have written your own analysis.

<details><summary>Fault 1 — ruleset link deleted (T3)</summary>

`Get-AzDnsForwardingRulesetVirtualNetworkLink` returns nothing for vnet-hub, so vm-az01's queries for `corp.example.com` go to the public Internet (NXDOMAIN). Recreate `link-hub` (re-run `New-LabPrivateResolver.ps1`, which is idempotent).

</details>

<details><summary>Fault 2 — conditional forwarder points to 10.20.252.5 (T1)</summary>

`Get-DnsServerZone azure.corp.example.com` on DC01 shows MasterServers 10.20.252.5 — not the inbound endpoint (10.20.252.4, see `Get-AzDnsResolverInboundEndpoint`). Fix: `Set-DnsServerConditionalForwarderZone -Name azure.corp.example.com -MasterServers 10.20.252.4; Clear-DnsServerCache`.

</details>

<details><summary>Fault 3 — vnet-hub DNS servers set to 10.20.252.5 (T2)</summary>

`Get-AzVirtualNetwork vnet-hub` shows a custom DNS server that does not exist, so Azure DHCP hands it to every VM in the VNet after renewal/restart → no resolution at all. Fix: clear the list (Azure-provided DNS): `$hub.DhcpOptions.DnsServers = $null; $hub | Set-AzVirtualNetwork`, then restart or `ipconfig /renew` in the VMs. (Pointing VMs at the inbound endpoint would also work, but is not the design here.)

</details>

<details><summary>Fault 5 — static DNS inside vm-az01 (T2 continued)</summary>

After fault 3 is fixed, vm-az01 still uses 10.0.100.99: the guest has a static DNS server, which overrides DHCP-supplied servers. Run Command may still work (the agent uses 168.63.129.16 directly), otherwise use the serial console: `Set-DnsClientServerAddress -InterfaceAlias Ethernet -ResetServerAddresses`; delete the task `schtasks /Delete /TN LabNetFault5 /F`. Azure guests take DNS from Azure DHCP; configure DNS on the VNet or NIC only.

</details>

<details><summary>Fault 6 — NSG on snet-dns-in denies 10.0.0.0/16 (T1 continued)</summary>

After fault 2 is fixed DC01 still times out; `Test-NetConnection 10.20.252.4 -Port 53` fails while vm-az01 can query the endpoint. `snet-dns-in` has `nsg-snet-dns-in` with *Deny-OnPrem-All* at priority 100. Fix: remove the association (or allow UDP/TCP 53 from the HQ prefixes above the deny).

</details>

<details><summary>Fault 7 — forwarding rule disabled (T3 continued)</summary>

After fault 1 is fixed, `corp` shows `ForwardingRuleState Disabled`, so the ruleset ignores the domain. `Update-AzDnsForwardingRulesetForwardingRule … -ForwardingRuleState Enabled -TargetDnsServer <existing targets>`.

</details>

<details><summary>Fault 4 — vnet-app overlaps HQ (T4)</summary>

`10.0.200.0/24` lies inside HQ's `10.0.0.0/16`; peering to vnet-onprem is rejected, and over a real VPN the overlap would break routing to HQ's 10.0.200.x. Remove vnet-app's peerings, change its address space and subnet to a reserved Azure block (for example `10.21.0.0/24`; the subnet must be empty to change it), re-create the peering and update IPAM. Note that hub-and-spoke transit from vnet-app to HQ also needs gateway transit or an NVA in the hub — peering is not transitive.

</details>

## 12. Final Solution

State identical to the healthy baseline of [lab 06-04-01](../win-lab-06-04-01-hybrid-dns-private-resolver-basics/README.md):
forwarder `azure.corp.example.com` → 10.20.252.4 on DC01, vnet-hub with Azure-provided DNS, vm-az01 guest DNS from DHCP,
no NSG blocking snet-dns-in, `rs-hub` linked with rule `corp` enabled, and vnet-app re-addressed to 10.21.0.0/24.

## 13. Lessons Learned

- Hybrid DNS faults stack: fixing one layer often reveals the next; keep the healthy probes and re-run them after every fix.
- Three places define what DNS server a VM uses — VNet, NIC and the guest — and only the first two belong to Azure admins.
- A forwarder is only as good as its target IP, the route to it and every NSG on the way.
- Ruleset links and rule state are as important as the rules themselves; check them first when only Azure → HQ fails.
- Overlap checks belong in the change process (IPAM), not in post-incident review.

## 14. Cleanup and Reset

1. `Remove-AzResourceGroup -Name rg-lab-0604-03 -Force` (VMs, VNets incl. vnet-app, NSG, resolver, ruleset, private zone).
2. Verify with `Get-AzResource -TagName lab -TagValue win-lab-06-04-01` and `-TagValue win-lab-06-04-03` (the baseline uses the 06-04-01 tag).
3. To repeat, redeploy the baseline (Task 1) and run the fault script again.
