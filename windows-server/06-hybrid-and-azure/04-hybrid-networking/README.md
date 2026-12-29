# Module 06-04 — Hybrid Networking: Address Planning, Site-to-Site Connectivity, Hybrid DNS and IP Troubleshooting

**Scope:** Modern — Windows Server 2022/2025 with Microsoft Azure virtual networking; AZ-802 objectives
4.1.d *Configure DNS name resolution in a hybrid environment* and 4.2.b *Troubleshoot IP addressing in hybrid
environments*. On-premises DNS and DHCP theory stays in [03-01 DNS Server](../../03-network-services/01-dns-server/README.md)
and [03-02 DHCP and IPAM](../../03-network-services/02-dhcp-and-ipam/README.md); this module adds what changes when
the network extends into Azure. No legacy MCSA equivalent.

> **Cost warning.** The labs create Azure resources in **your own subscription**: VMs, DNS Private Resolver endpoints
> and, in the intermediate lab, a VPN gateway — the most expensive item, billed per hour from creation until deletion
> and slow to deploy (30–45 minutes). Every lab tags resources with `lab=<lab-id>` and deletes its resource groups in
> *14. Cleanup and Reset*. Check the [Azure pricing calculator](https://azure.microsoft.com/pricing/calculator/).

## Learning Objectives

- Plan non-overlapping address space for on-premises sites and Azure VNets, size Azure subnets with the five reserved addresses in mind, and name the special subnets (`GatewaySubnet`, `AzureBastionSubnet`, delegated resolver subnets).
- Explain the hybrid connectivity options (site-to-site VPN, point-to-site VPN, ExpressRoute, peering) and which routes each one adds; read effective routes.
- Configure a **Windows Server RRAS** site-to-site IKEv2 tunnel to an Azure VPN gateway, including the local network gateway prefixes and a matching IPsec policy.
- Describe the Azure DNS building blocks — Azure-provided DNS (168.63.129.16), private DNS zones and VNet links, auto-registration, custom VNet/NIC DNS, **Azure DNS Private Resolver** inbound/outbound endpoints and forwarding rulesets.
- Implement hybrid name resolution in both directions with conditional forwarders on Windows DNS and forwarding rules in Azure, including private endpoint (`privatelink`) names.
- Troubleshoot hybrid IP problems: APIPA, duplicates, wrong gateway/DNS options, guest static IPs in Azure, overlapping prefixes, missing routes, NSG blocks — with `Test-NetConnection`, `Resolve-DnsName`, effective routes and Network Watcher.

## Exam Mapping

| Track | Objective | Coverage in this module |
|---|---|---|
| **AZ-802** 4.1.d | Configure DNS name resolution in a hybrid environment | Private zones, Private Resolver, rulesets, conditional forwarders, private endpoints, DC-based design |
| **AZ-802** 4.2.b | Troubleshoot IP addressing in hybrid environments | Address planning, reserved addresses, overlap, gateway prefixes, effective routes, guest IP rules, APIPA/duplicates |
| Related AZ-802 | 4.1.a–4.1.c, 4.1.e–4.1.f, 4.2.a, 4.2.c–4.2.e | On-premises DNS/DHCP in [03-01](../../03-network-services/01-dns-server/README.md) and [03-02](../../03-network-services/02-dhcp-and-ipam/README.md); Azure VM NIC settings in [06-03](../03-azure-iaas-vms/README.md) |
| Legacy (70-741, retired 2021-01-31) | Networking with Windows Server 2016 | On-premises parts only; Azure topics are new |

Confirm current objective wording on the official AZ-802 exam page.

## Key Concepts

### 1. Address planning for a hybrid network

The single most expensive mistake in hybrid networking is **overlapping address space**. Routers — RRAS, the
Azure VPN gateway, a firewall — choose a path by destination prefix; if `10.0.0.0/16` exists on both sides, one side
becomes unreachable. VNet peering refuses overlapping VNets outright, and a VPN can only bridge overlaps with NAT,
which the Azure VPN gateway supports on some SKUs as an exception rather than a design.

| Rule | Example in this module |
|---|---|
| Reserve a summarised block per location | On-premises HQ `10.0.0.0/16`; Azure region `10.20.0.0/16` |
| Keep Azure out of every on-premises range, including VPN client pools and lab networks | P2S pool `172.16.201.0/24` |
| Size subnets for growth and for the 5 Azure-reserved addresses (.0 network, .1 gateway, .2/.3 Azure DNS mapping, last = broadcast) | /24 → 251 usable, /27 → 27, /28 → 11, /29 → 3 (minimum) |
| Give special subnets exact names and minimum sizes | `GatewaySubnet` (/27 recommended), `AzureBastionSubnet` (/26), Private Resolver inbound/outbound (/28 min, delegated to `Microsoft.Network/dnsResolvers`, one endpoint per subnet) |
| Record everything in IPAM | Windows Server IPAM or an Azure IPAM tool; Azure Virtual Network Manager IP address pools |

**Azure-side addressing rules** (detail in [06-03](../03-azure-iaas-vms/README.md)): the NIC owns the IP (Dynamic or
Static), the guest receives it from Azure DHCP, and static IPs typed inside Windows break connectivity because the
platform only forwards traffic for the address bound to the NIC. Azure does not support broadcast or gratuitous ARP,
so floating-IP clusters need a load balancer.

### 2. Hybrid connectivity options

| Option | Transport | Typical use | Routes learned in Azure |
|---|---|---|---|
| **Site-to-site VPN** | IPsec/IKE over the Internet to a VPN gateway in `GatewaySubnet` | Branches, labs, backup to ExpressRoute | Static prefixes from the **local network gateway**, or BGP |
| **Point-to-site VPN** | SSTP/IKEv2/OpenVPN from single clients | Administrators, small teams | Client address pool |
| **ExpressRoute** | Private circuit via a provider | Production, predictable latency | BGP from the customer edge |
| **VNet peering** | Microsoft backbone between VNets | Hub-and-spoke inside Azure | Peered address spaces (non-overlapping only) |
| **Azure Virtual WAN** | Managed hub | Many sites/regions | Managed |

```mermaid
flowchart LR
    subgraph ONP["On-premises HQ 10.0.0.0/16"]
        SRV["SRV01 10.0.100.20<br/>GW 10.0.100.1"]
        DC["DC01 10.0.100.10<br/>AD DS + DNS"]
        EDGE["EDGE01 (RRAS)<br/>LAN 10.0.100.1<br/>WAN 203.0.113.10"]
    end
    subgraph AZ["Azure vnet-hub 10.20.0.0/16"]
        GW["vgw-hub (VpnGw1AZ)<br/>GatewaySubnet 10.20.255.0/27"]
        VM["vm-az01 10.20.1.10"]
        IN["Resolver inbound 10.20.252.4"]
        OUT["Resolver outbound<br/>snet-dns-out 10.20.253.0/28"]
    end
    SRV --> EDGE
    EDGE == "IKEv2 S2S<br/>local network gateway: 10.0.0.0/16" ==> GW
    GW --> VM
```

A **local network gateway** (LNG) is Azure's description of the on-premises VPN device: its public IP (or FQDN) and
the on-premises prefixes. If a prefix is missing from the LNG, Azure has no route back to it even though the tunnel is
up. On the Windows side, RRAS adds the Azure prefixes to its routing table through the demand-dial interface, and
on-premises hosts reach Azure only if their default gateway (or a static route) points at RRAS.

**Reading the routing state** — Azure: `Get-AzEffectiveRouteTable` on a NIC lists *Default* system routes, *VNet
peering*, *Virtual network gateway* routes and user-defined routes; Network Watcher **next hop** answers "where does
this packet go?". Windows: `Get-NetRoute`, `Find-NetRoute -RemoteIPAddress`, `Get-VpnS2SInterface`, and
`Get-RemoteAccessRoutingDomain`/`netsh routing ip show` on RRAS.

### 3. Azure DNS building blocks

| Component | What it does | Key facts |
|---|---|---|
| **Azure-provided DNS** | Recursive resolver at **168.63.129.16** in every VNet | Resolves Internet names, VM hostnames in the VNet and **private zones linked to the VNet**; reachable only from inside Azure |
| **Private DNS zone** | Azure-hosted zone visible only to linked VNets | **Virtual network link** per VNet; optional **auto-registration** (a VNet can have only one registration zone); global resource |
| **Custom DNS servers** (VNet or NIC) | What Azure DHCP gives the VMs | NIC setting overrides VNet; change needs DHCP renewal/restart; typical value: DCs |
| **DNS Private Resolver** | Managed resolver inside a VNet | **Inbound endpoint**: a private IP that on-premises DNS can forward to; **outbound endpoint** + **forwarding ruleset**: sends chosen domains to other DNS servers; each endpoint in its own delegated subnet |
| **Forwarding ruleset** | Domain → target DNS servers | Linked to one or more VNets (same region); rule domain names are fully qualified (trailing dot); rules can be disabled; the most specific matching rule wins |
| **Private endpoint DNS** | Private IP for a PaaS resource | Public name `acct.blob.core.windows.net` CNAMEs to `acct.privatelink.blob.core.windows.net`, answered by a `privatelink.*` private zone with an A record |

### 4. Two hybrid DNS designs

```mermaid
flowchart TB
    subgraph ONP["On-premises"]
        C["Client / SRV01"] --> D["DC01 DNS 10.0.100.10<br/>zone corp.example.com (AD)<br/>conditional forwarders:<br/>azure.corp.example.com → 10.20.252.4<br/>blob.core.windows.net → 10.20.252.4"]
    end
    subgraph AZ["Azure vnet-hub"]
        IN["Inbound endpoint<br/>10.20.252.4"] --> AP["Azure DNS 168.63.129.16<br/>+ linked private zones:<br/>azure.corp.example.com<br/>privatelink.blob.core.windows.net"]
        VM["vm-az01 (VNet DNS = Azure-provided)"] --> AP
        AP -- "ruleset match corp.example.com." --> OUT["Outbound endpoint"]
    end
    D -- "UDP/TCP 53 over S2S" --> IN
    OUT -- "UDP/TCP 53 over S2S" --> D
```

**Design A — Private Resolver (no DNS servers to manage in Azure).** VNets keep Azure-provided DNS. A ruleset linked
to the VNets forwards `corp.example.com.` to the on-premises DCs through the outbound endpoint. On-premises DNS has
conditional forwarders for Azure private names and for the **public service zones** of private endpoints
(`blob.core.windows.net`, `file.core.windows.net`, …) pointing at the inbound endpoint — so the CNAME chain is
followed in Azure and ends at the private IP. Do not create `privatelink.*` zones on-premises with hand-made records
except as a temporary workaround.

**Design B — Domain controllers in Azure.** DCs run in the VNet and the VNet's custom DNS points at them. They host the
AD-integrated zone and forward everything else to 168.63.129.16 (which knows the linked private zones). On-premises
DNS forwards Azure-specific zones to those DCs. Join Azure VMs to the domain only after the VNet DNS points at a DC
(or at a resolver that can reach one).

Pitfalls common to both: a **forwarding loop** (on-premises forwards `corp.example.com` to Azure while Azure's ruleset
forwards it back), a ruleset that is not linked to the VNet the VM is in, the inbound endpoint not reachable over
the tunnel (NSG, missing route, LNG prefixes), and caches — `Clear-DnsServerCache`, `Clear-DnsClientCache`.

### 5. Troubleshooting IP addressing in hybrid environments

| Symptom | Typical cause | Evidence |
|---|---|---|
| Client has 169.254.x.x (APIPA) | No DHCP server reached: relay missing, scope exhausted/deactivated, server not authorized, wrong VLAN | `Get-NetIPAddress`, `ipconfig /all`, DHCP audit log, `Get-DhcpServerv4ScopeStatistics` |
| "Duplicate address" / IP in `Duplicate` state | Static IP inside a scope without exclusion, two DHCP servers on one range | Event ID 4199 (Tcpip), `Get-NetIPAddress \| ? AddressState -eq Duplicate`, ARP table |
| Local subnet OK, nothing beyond | Wrong default gateway (option 003) or mask | `Get-NetIPConfiguration`, `Find-NetRoute` |
| Internal names fail, Internet names work | Wrong DNS option 006 or static DNS | `Get-DnsClientServerAddress`, `Resolve-DnsName -Server` |
| Azure VM unreachable after "fixing" its IP | Static IP/DNS typed inside the guest | Serial console; NIC vs guest IP |
| Tunnel up, some on-premises subnets unreachable from Azure | Prefix missing from LNG (or BGP not advertising it) | Effective routes on the Azure NIC |
| On-premises host cannot reach Azure, others can | Host's gateway is not RRAS / no static route; Windows Firewall | `Find-NetRoute -RemoteIPAddress 10.20.1.10`, `tracert` |
| Peering refuses to connect, or VPN routes ignored | Overlapping address spaces | Address spaces of both VNets/LNG; IPAM |
| Inbound endpoint times out from on-premises | NSG on the endpoint subnet, route missing, wrong IP in conditional forwarder | `Test-NetConnection 10.20.252.4 -Port 53`, `Resolve-DnsName -Server 10.20.252.4` |

Diagnostic order: **addressing → routing → filtering → name resolution**. Prove each layer with one command before
moving up (IP/mask/gateway; route both ways; NSG/firewall; DNS).

## Configuration Reference

```powershell
# --- Azure: private zone with auto-registration and resolver (Az.PrivateDns, Az.DnsResolver) ---
New-AzPrivateDnsZone -ResourceGroupName rg-lab-0604 -Name azure.corp.example.com
New-AzPrivateDnsVirtualNetworkLink -ResourceGroupName rg-lab-0604 -ZoneName azure.corp.example.com `
    -Name link-hub -VirtualNetworkId $hub.Id -EnableRegistration
$in  = New-AzDnsResolverIPConfigurationObject -PrivateIPAllocationMethod Static -PrivateIPAddress 10.20.252.4 -SubnetId $snetIn.Id
New-AzDnsResolver -Name dnspr-hub -ResourceGroupName rg-lab-0604 -Location westeurope -VirtualNetworkId $hub.Id
New-AzDnsResolverInboundEndpoint -DnsResolverName dnspr-hub -Name in-hub -ResourceGroupName rg-lab-0604 -Location westeurope -IpConfiguration $in
$out = New-AzDnsResolverOutboundEndpoint -DnsResolverName dnspr-hub -Name out-hub -ResourceGroupName rg-lab-0604 -Location westeurope -SubnetId $snetOut.Id
$rs  = New-AzDnsForwardingRuleset -Name rs-hub -ResourceGroupName rg-lab-0604 -Location westeurope -DnsResolverOutboundEndpoint @{ id = $out.Id }
$t   = New-AzDnsResolverTargetDnsServerObject -IPAddress 10.0.100.10 -Port 53
New-AzDnsForwardingRulesetForwardingRule -ResourceGroupName rg-lab-0604 -DnsForwardingRulesetName rs-hub `
    -Name corp -DomainName 'corp.example.com.' -ForwardingRuleState Enabled -TargetDnsServer $t
New-AzDnsForwardingRulesetVirtualNetworkLink -DnsForwardingRulesetName rs-hub -ResourceGroupName rg-lab-0604 `
    -VirtualNetworkLinkName link-hub -VirtualNetworkId $hub.Id

# --- On-premises Windows DNS (DC01): forward Azure names to the inbound endpoint ---
Add-DnsServerConditionalForwarderZone -Name azure.corp.example.com -MasterServers 10.20.252.4 -ReplicationScope Forest
Add-DnsServerConditionalForwarderZone -Name blob.core.windows.net  -MasterServers 10.20.252.4 -ReplicationScope Forest

# --- On-premises RRAS (EDGE01): IKEv2 site-to-site to the Azure VPN gateway ---
Install-WindowsFeature RemoteAccess, Routing -IncludeManagementTools
Install-RemoteAccess -VpnType VpnS2S
$psk = Read-Host -AsSecureString -Prompt 'Pre-shared key (same as the Azure connection)'
Add-VpnS2SInterface -Name AzureS2S -Destination 198.51.100.30 -Protocol IKEv2 -AuthenticationMethod PSKOnly `
    -SharedSecret ([System.Net.NetworkCredential]::new('', $psk).Password) -IPv4Subnet @('10.20.0.0/16:100') -Persistent
Connect-VpnS2SInterface -Name AzureS2S
```

```bash
# Azure CLI equivalents for checks
az network nic show-effective-route-table -g rg-lab-0604 -n nic-vm-az01 -o table
az network vnet check-ip-address -g rg-lab-0604 -n vnet-hub --ip-address 10.20.1.10
az network vpn-connection show -g rg-lab-0604 -n cn-hq --query connectionStatus
az dns-resolver forwarding-rule list -g rg-lab-0604 --ruleset-name rs-hub -o table
```

## Verification Commands

| Command | Look for |
|---|---|
| `Resolve-DnsName vm-az01.azure.corp.example.com -Server 10.0.100.10` (on-premises) | A record 10.20.1.10 via DC01 → inbound endpoint |
| `Resolve-DnsName dc01.corp.example.com` (on vm-az01) | 10.0.100.10 via ruleset |
| `Resolve-DnsName <acct>.blob.core.windows.net` (both sides) | CNAME to `privatelink`, A = private endpoint IP |
| `Get-AzPrivateDnsRecordSet -ZoneName azure.corp.example.com -ResourceGroupName <rg> -RecordType A` | Auto-registered VM records |
| `Get-AzDnsForwardingRulesetVirtualNetworkLink -DnsForwardingRulesetName rs-hub -ResourceGroupName <rg>` | Ruleset linked to the right VNets |
| `Get-AzEffectiveRouteTable -NetworkInterfaceName nic-vm-az01 -ResourceGroupName <rg>` | 10.0.0.0/16 next hop *VirtualNetworkGateway* (or peering) |
| `Get-AzVirtualNetworkGatewayConnection -Name cn-hq -ResourceGroupName <rg>` | `ConnectionStatus Connected`, bytes in/out |
| `Get-VpnS2SInterface` (EDGE01) | `ConnectionState Connected` |
| `Test-NetConnection 10.20.252.4 -Port 53` / `Find-NetRoute -RemoteIPAddress 10.20.1.10` (on-premises) | TCP 53 reachable; route through EDGE01 |

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| On-premises cannot resolve Azure private names | Forwarder to 168.63.129.16 (unreachable from on-premises), wrong inbound IP, NSG on inbound subnet | Forward to the inbound endpoint IP; allow UDP/TCP 53 |
| Azure VMs cannot resolve `corp.example.com` | Ruleset not linked to the VM's VNet; rule disabled; target unreachable over VPN | Link ruleset; enable rule; check routes/NSG |
| Private endpoint resolves to public IP on-premises | No forwarder for the public service zone, or a stale local `privatelink` zone | Conditional forwarder `blob.core.windows.net` → inbound endpoint |
| VM missing from the private zone | Link without registration, or VNet already registers into another zone | Enable registration on the right link |
| Resolution loops / SERVFAIL | Both sides forward the same domain to each other | Single authoritative source per domain |
| Tunnel connected, no traffic to one subnet | LNG prefix missing or RRAS `-IPv4Subnet` missing Azure prefix | Update LNG/RRAS prefixes |
| Peering creation fails | Overlapping address space | Re-address one VNet |
| Azure VM loses network after IP change in guest | Guest static IP | Restore DHCP via serial console |

## Knowledge Check

**Q1.** Why can on-premises DNS servers not forward to 168.63.129.16 over a site-to-site VPN?

<details><summary>Answer</summary>

168.63.129.16 is a platform virtual IP reachable only from inside Azure hosts; it is not routed over VPN or ExpressRoute. Forward to a Private Resolver inbound endpoint or to DNS servers (for example DCs) running in the VNet.

</details>

**Q2.** Which two Private Resolver objects make Azure VMs resolve `corp.example.com` through on-premises DCs?

<details><summary>Answer</summary>

An outbound endpoint and a DNS forwarding ruleset (rule `corp.example.com.` → DC IPs) **linked** to the VMs' VNet.

</details>

**Q3.** On-premises users must reach a storage account through its private endpoint by its normal name. Which conditional forwarder do you create?

<details><summary>Answer</summary>

`blob.core.windows.net` (the public service zone) → inbound endpoint IP. Azure DNS follows the CNAME to `privatelink.blob.core.windows.net` and answers from the linked private zone.

</details>

**Q4.** How many usable IPv4 addresses does an Azure /28 subnet offer, and why?

<details><summary>Answer</summary>

11: 16 minus 5 reserved (network, gateway .1, two Azure DNS addresses .2 and .3, broadcast).

</details>

**Q5.** The S2S tunnel is connected, Azure reaches 10.0.100.0/24 but not 10.0.50.0/24 at the same site. First thing to check?

<details><summary>Answer</summary>

The local network gateway address prefixes (or BGP advertisements): if 10.0.50.0/24 is not covered, Azure has no route to it. Then the on-premises routing back to Azure.

</details>

**Q6.** Two VNets, `10.20.0.0/16` and `10.20.128.0/17`, must be peered. What happens?

<details><summary>Answer</summary>

Peering fails because the address spaces overlap. One VNet must be re-addressed.

</details>

**Q7.** A VM is in a VNet that has a private zone link with auto-registration. You add a second zone link with registration for the same VNet. Result?

<details><summary>Answer</summary>

Not allowed — a VNet can be a registration network for only one private zone. Additional links must be resolution-only.

</details>

**Q8.** A Windows client shows 169.254.10.20. Name three causes.

<details><summary>Answer</summary>

No DHCP server reachable (missing relay/IP helper, wrong VLAN), scope exhausted or deactivated, DHCP server not authorized in AD or service stopped, DHCP guard/firewall dropping offers.

</details>

**Q9.** Which Network Watcher tool tells you whether an Azure VM sends traffic for 10.0.100.10 to the VPN gateway?

<details><summary>Answer</summary>

Next hop (or the NIC's effective routes).

</details>

## Labs

| Lab | Level | Objectives | Purpose |
|---|---|---|---|
| [win-lab-06-04-01-hybrid-dns-private-resolver-basics](labs/win-lab-06-04-01-hybrid-dns-private-resolver-basics/README.md) | Fundamentals | 4.1.d, 4.2.b | Address plan, reserved addresses, overlap test, private zone with auto-registration, Private Resolver inbound/outbound, conditional forwarder and ruleset with a simulated on-premises VNet |
| [win-lab-06-04-02-rras-s2s-vpn-hybrid-dns](labs/win-lab-06-04-02-rras-s2s-vpn-hybrid-dns/README.md) | Intermediate | 4.1.d, 4.2.b | Windows RRAS IKEv2 site-to-site to an Azure VPN gateway, LNG prefixes and routes, domain join over VPN, private endpoint DNS from on-premises, faults with answer key |
| [win-lab-06-04-03-hybrid-dns-ip-fault-hunt](labs/win-lab-06-04-03-hybrid-dns-ip-fault-hunt/README.md) | Advanced | 4.1.d, 4.2.b | Seven injected hybrid DNS and addressing faults (ruleset link, forwarder IP, registration, overlap, guest IP/DNS, NSG on endpoint subnet, disabled rule) |

### References

- Microsoft Learn — Azure DNS Private Resolver overview: <https://learn.microsoft.com/azure/dns/dns-private-resolver-overview>
- Microsoft Learn — Resolve Azure and on-premises domains: <https://learn.microsoft.com/azure/dns/private-resolver-hybrid-dns>
- Microsoft Learn — Private endpoint DNS configuration: <https://learn.microsoft.com/azure/private-link/private-endpoint-dns>
- Microsoft Learn — Azure private DNS zones and auto-registration: <https://learn.microsoft.com/azure/dns/private-dns-autoregistration>
- Microsoft Learn — What is IP address 168.63.129.16: <https://learn.microsoft.com/azure/virtual-network/what-is-ip-address-168-63-129-16>
- Microsoft Learn — Site-to-site VPN connections and local network gateways: <https://learn.microsoft.com/azure/vpn-gateway/tutorial-site-to-site-portal>
- Microsoft Learn — VpnClient/RemoteAccess `Add-VpnS2SInterface`: <https://learn.microsoft.com/powershell/module/remoteaccess/add-vpns2sinterface>
- Microsoft Learn — Azure virtual network FAQ (reserved addresses): <https://learn.microsoft.com/azure/virtual-network/virtual-networks-faq>

## ملخص بالعربية

الشبكة الهجينة تربط المقر بشبكات Azure الافتراضية، وأهم قرار فيها **تخطيط العناوين** دون تداخل: كتلة للمقر (مثل `10.0.0.0/16`) وكتلة منفصلة لـ Azure (مثل `10.20.0.0/16`)، مع تذكر أن Azure يحجز **5 عناوين** في كل شبكة فرعية، وأن للشبكات الخاصة أسماء وأحجاماً محددة (`GatewaySubnet` و`AzureBastionSubnet` وشبكات Private Resolver المفوضة بحجم /28 على الأقل). الاتصال يتم عبر **Site-to-Site VPN** (مثلاً RRAS في Windows Server إلى VPN gateway في Azure) أو ExpressRoute أو Peering، و**Local network gateway** يجب أن يحتوي كل شبكات المقر وإلا لن يعرف Azure طريق العودة. في DNS: عنوان **168.63.129.16** لا يُصل إليه من المقر، لذلك نستخدم **Azure DNS Private Resolver**: نقطة **Inbound** يعيد إليها DNS المحلي الاستعلامات بـ **Conditional forwarder** (لأسماء Azure الخاصة ولنطاقات الخدمات العامة مثل `blob.core.windows.net` كي تُحل Private endpoints إلى عناوين خاصة)، ونقطة **Outbound** مع **Forwarding ruleset** مرتبطة بالشبكة الافتراضية ترسل `corp.example.com` إلى وحدات التحكم المحلية. البديل وضع وحدات تحكم في Azure وجعل DNS الشبكة يشير إليها. ولاستكشاف أعطال العناوين نتبع الترتيب: العنوان، ثم التوجيه (Effective routes وNext hop وFind-NetRoute)، ثم التصفية (NSG وFirewall)، ثم DNS، مع الانتباه إلى APIPA والعناوين المكررة والعناوين الثابتة داخل أجهزة Azure.
