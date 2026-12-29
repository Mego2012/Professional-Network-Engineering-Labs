# Lab 06-04-02 — Windows Server RRAS Site-to-Site VPN to Azure with Hybrid DNS, Domain Join and Private Endpoint Resolution

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-04-02-rras-s2s-vpn-hybrid-dns` |
| Track / Module | Windows Server — [06-04 Hybrid Networking](../../README.md) |
| Level | Intermediate (lab.yaml `level: intermediate`) — real hybrid link with routing, DNS, AD and PaaS, plus injected faults |
| Difficulty | Advanced |
| Estimated time | 240 minutes (VPN gateway deployment 30–45 minutes) |
| Platforms | Hyper-V (on-premises VMs) + Microsoft Azure |
| Requirements | Windows Server 2025 evaluation ×3; public IPv4 or UDP 500/4500 forwarding to EDGE01; Azure subscription; VPN gateway `VpnGw1AZ` (hourly), resolver endpoints, one VM, storage account |
| Exam mapping | AZ-802 4.1.d hybrid name resolution, 4.2.b hybrid IP troubleshooting — confirm on learn.microsoft.com |
| Scope | Modern — Windows Server 2025 RRAS/AD DS + Azure VPN Gateway and DNS |
| Validation status | Static review — not executed by the authors; outputs are representative |

## 1. Objective

- Build an **IKEv2 site-to-site VPN** between Windows Server RRAS and an Azure route-based VPN gateway with a matching custom IPsec policy.
- Make routing work both ways: **local network gateway** prefixes in Azure, RRAS interface prefixes and the HQ default gateway on-premises; read **effective routes**.
- Wire hybrid DNS: conditional forwarders on an AD-integrated DNS server to the **Private Resolver inbound endpoint**, a forwarding ruleset to the DC.
- **Domain-join** an Azure VM over the tunnel, using DC locator records resolved through the ruleset.
- Resolve and reach a **storage private endpoint** from on-premises by its normal name.
- Diagnose four injected faults and meet measurable success criteria.

## 2. Scenario

Corp Example's headquarters is connecting to Azure. The budget does not include a hardware VPN appliance, so the
existing Windows Server edge (EDGE01) terminates the tunnel. Azure workloads must join `corp.example.com`, HQ servers
must reach Azure VMs by name, and the finance team's storage account must be reachable only through a private
endpoint — also from HQ.

## 3. Required Devices

| Device | Role | Platform / image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | AD DS forest root `corp.example.com`, DNS | Hyper-V VM, Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| SRV01 | Member server, test client | Hyper-V VM, Windows Server 2025 evaluation | 2 / 2 GB | 1 |
| EDGE01 | RRAS, NICs `LAN` and `WAN` | Hyper-V VM, Windows Server 2025 evaluation | 2 / 2 GB | 1 |
| LAB-HQ switch | HQ LAN | Hyper-V private switch (EDGE01 WAN on an external switch) | — | 1 |
| vgw-hub | Azure VPN gateway | `VpnGw1AZ`, route-based, zone-redundant Standard public IP | — | 1 |
| dnspr-hub | Private Resolver | inbound 10.20.252.4, outbound + ruleset | — | 1 |
| stlab… | Storage account | StorageV2 LRS, public network access **Disabled**, blob private endpoint | — | 1 |
| vm-az01 | Azure member server | `Standard_B2s_v2`, Windows Server 2025 Marketplace | — | 1 |

**Public address for EDGE01.** Azure must reach EDGE01 on UDP 500/4500. Either give the WAN NIC a public IP, or forward
those ports from your Internet router to EDGE01 (Azure handles NAT traversal); `hqPublicIp` is then your router's
public address. *Option B (no usable public IP):* build the "HQ" as an Azure VNet `10.0.0.0/16` in another region
with EDGE01 as a VM that has a Standard public IP, **IP forwarding** enabled on its NIC and a route table on the HQ
subnet sending `10.20.0.0/16` to EDGE01's LAN IP. Everything else is identical.

**Cost drivers:** the VPN gateway is billed hourly from creation (even when the tunnel is down) — deploy it last and
delete it first. Resolver endpoints are hourly; the VM, public IP, storage and egress are small.

## 4. Topology

```mermaid
flowchart LR
    subgraph HQ["HQ (Hyper-V) 10.0.0.0/16"]
        DC["DC01 10.0.100.10<br/>AD DS + DNS<br/>CF azure.corp.example.com, blob.core.windows.net → 10.20.252.4"]
        SRV["SRV01 10.0.100.20<br/>GW 10.0.100.1"]
        EDGE["EDGE01 RRAS<br/>LAN 10.0.100.1 / WAN 203.0.113.10<br/>AzureS2S: 10.20.0.0/16"]
    end
    subgraph AZ["vnet-hub 10.20.0.0/16 (rg-lab-0604-02)"]
        GW["vgw-hub VpnGw1AZ<br/>GatewaySubnet 10.20.255.0/27<br/>pip 198.51.100.30"]
        LNG["lng-hq: 203.0.113.10<br/>prefixes 10.0.0.0/16"]
        VM["vm-az01 10.20.1.10"]
        IN["in-hub 10.20.252.4"]
        OUT["out-hub → rs-hub<br/>corp.example.com. → 10.0.100.10"]
        PE["pe-stlab…-blob 10.20.2.4<br/>privatelink.blob.core.windows.net"]
    end
    DC --- EDGE
    SRV --- EDGE
    EDGE == "IKEv2, AES256/SHA256/DH14" ==> GW
    GW -.- LNG
    GW --- VM
    GW --- IN
    GW --- PE
```

## 5. IP Addressing Table

| Device / object | Interface | IPv4 | Gateway / DNS | Notes |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | GW 10.0.100.1, DNS 127.0.0.1 + itself | AD-integrated `corp.example.com` |
| SRV01 | Ethernet | 10.0.100.20/24 | GW 10.0.100.1, DNS 10.0.100.10 | — |
| EDGE01 | LAN | 10.0.100.1/24 | — | Router for HQ |
| EDGE01 | WAN | 203.0.113.10 (documentation value — use your real address or NAT) | Your ISP/lab gateway | UDP 500/4500 |
| vgw-hub | public IP | Azure-assigned (shown as 198.51.100.30) | — | Output `vpnGatewayPublicIp` |
| vm-az01 | nic-vm-az01 | 10.20.1.10 (Static on NIC) | Azure DHCP; DNS Azure-provided | Joined to the domain |
| in-hub | inbound endpoint | 10.20.252.4 | — | Target of HQ forwarders |
| Private endpoint | snet-pe | 10.20.2.4 (first free, check) | — | Blob sub-resource |
| GatewaySubnet | — | 10.20.255.0/27 | — | Exact name required |

## 6. VLAN Table

| VLAN | Subnet | Where | Notes |
|---|---|---|---|
| 100 (SERVERS) | 10.0.100.0/24 | HQ LAN (`LAB-HQ` switch; tag it if your host trunk carries VLANs) | DC01, SRV01, EDGE01 LAN |

Azure side: no VLANs (subnets only).

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/azure-hub.bicep](scripts/azure-hub.bicep) | ARM | VNet with GatewaySubnet/resolver/PE subnets, private zone `azure.corp.example.com` with auto-registration, VPN gateway, LNG, IKEv2 connection with IPsec policy, resolver + ruleset, storage + private endpoint + zone, vm-az01 |
| [scripts/Set-LabEdgeRras.ps1](scripts/Set-LabEdgeRras.ps1) | EDGE01 | RRAS S2S role, `AzureS2S` interface, custom IPsec policy, connect |
| [scripts/Set-LabHqDnsForwarders.ps1](scripts/Set-LabHqDnsForwarders.ps1) | DC01 | Forest-wide conditional forwarders to 10.20.252.4 |

## 8. Implementation Steps

**Task 1 — HQ baseline (Hyper-V).** DC01 is a domain controller for `corp.example.com` (see
[lab 02-01](../../../../02-active-directory/01-adds-deployment/labs/win-lab-02-01-first-domain-controller/README.md)),
SRV01 is joined, EDGE01 has `LAN` 10.0.100.1/24 and `WAN` on an external switch. On SRV01 and DC01 set the default
gateway to 10.0.100.1. Check: `Test-NetConnection 10.0.100.1` from SRV01.

**Task 2 — Azure side.** Choose a pre-shared key (32+ random characters) and keep it in your password manager; it is
prompted, never written to a file.

```powershell
Connect-AzAccount; Set-AzContext -Subscription '<lab subscription>'
$rg = 'rg-lab-0604-02'; $loc = 'westeurope'
New-AzResourceGroup -Name $rg -Location $loc -Tag @{ lab = 'win-lab-06-04-02'; purpose = 'az-802-training' } | Out-Null
$pw  = Read-Host -AsSecureString -Prompt 'labadmin password for vm-az01'
$psk = Read-Host -AsSecureString -Prompt 'Pre-shared key'
New-AzResourceGroupDeployment -ResourceGroupName $rg -TemplateFile .\scripts\azure-hub.bicep `
    -adminPassword $pw -sharedKey $psk -hqPublicIp '<your public IPv4>'
```

Wait for the deployment (the gateway takes the longest). Note the output `vpnGatewayPublicIp`.

**Task 3 — EDGE01 tunnel.**

```powershell
.\Set-LabEdgeRras.ps1 -AzureGatewayIp <vpnGatewayPublicIp> -WhatIf
.\Set-LabEdgeRras.ps1 -AzureGatewayIp <vpnGatewayPublicIp>
```

Check both ends:

```powershell
Get-VpnS2SInterface -Name AzureS2S | Format-List ConnectionState, IPv4Subnet           # EDGE01
Get-AzVirtualNetworkGatewayConnection -ResourceGroupName $rg -Name cn-hq | Format-List ConnectionStatus, EgressBytesTransferred, IngressBytesTransferred
```

**Task 4 — Routing both ways (4.2.b).**

```powershell
Get-AzEffectiveRouteTable -NetworkInterfaceName nic-vm-az01 -ResourceGroupName $rg | Format-Table Source, AddressPrefix, NextHopType, NextHopIpAddress
Find-NetRoute -RemoteIPAddress 10.20.1.10 | Select-Object -Last 1 | Format-List InterfaceAlias, NextHop     # on SRV01
Test-NetConnection 10.20.1.10 -Port 3389                                                                    # on SRV01
```

Azure shows `10.0.0.0/16` with next hop *VirtualNetworkGateway*; SRV01 sends to 10.0.100.1, and EDGE01's routing table
sends 10.20.0.0/16 into `AzureS2S`. Windows Firewall on vm-az01 allows RDP only if enabled — use 3389 as a reachability probe.

**Task 5 — HQ → Azure DNS.**

```powershell
.\Set-LabHqDnsForwarders.ps1 -InboundEndpoint 10.20.252.4                       # on DC01
Resolve-DnsName vm-az01.azure.corp.example.com                                 # on SRV01: auto-registered Azure name
$st = (Get-AzStorageAccount -ResourceGroupName $rg).StorageAccountName
"$st.blob.core.windows.net"                                                      # copy this name
Resolve-DnsName <copied name>                                                     # on SRV01
Test-NetConnection <copied name> -Port 443                                       # on SRV01
```

The answer is a CNAME to `<name>.privatelink.blob.core.windows.net` and an A record in 10.20.2.0/24; 443 succeeds
over the VPN although public network access is disabled on the account.

**Task 6 — Azure → HQ DNS and domain join.**

```powershell
Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName vm-az01 -CommandId RunPowerShellScript -ScriptString `
    'Resolve-DnsName -Type SRV _ldap._tcp.dc._msdcs.corp.example.com | ft Name, NameTarget, Port; Test-NetConnection dc01.corp.example.com -Port 389 | Select TcpTestSucceeded'
Set-AzVMADDomainExtension -ResourceGroupName $rg -VMName vm-az01 -Name joindomain -DomainName corp.example.com `
    -Credential (Get-Credential -Message 'CORP account allowed to join computers') -JoinOption 3 -Restart
```

After the restart, `Get-ADComputer vm-az01` on DC01 shows the account. Create an AD site *Azure-WestEurope* with
subnet 10.20.0.0/16 if you want clients in Azure to prefer an Azure DC later (see [06-01](../../../01-hybrid-identity/README.md)).

## 9. Verification

**Success criteria:**

| # | Criterion | Measure |
|---|---|---|
| 1 | Tunnel connected on both ends, bytes increasing | `Get-VpnS2SInterface`, `Get-AzVirtualNetworkGatewayConnection` |
| 2 | vm-az01 effective routes contain 10.0.0.0/16 → VirtualNetworkGateway; SRV01 reaches 10.20.1.10:3389 | Task 4 |
| 3 | SRV01 resolves `<storage>.blob.core.windows.net` to 10.20.2.x and connects on 443 | Task 5 |
| 4 | vm-az01 resolves `_ldap._tcp.dc._msdcs.corp.example.com` → dc01, port 389 reachable | Task 6 |
| 5 | vm-az01 is a domain member | `Get-ADComputer vm-az01`, `(Get-CimInstance Win32_ComputerSystem).Domain` |
| 6 | No `privatelink` zone exists on DC01; forwarders are forest-wide | `Get-DnsServerZone` |

## 10. Expected Output

Representative output.

```text
(EDGE01) PS> Get-VpnS2SInterface -Name AzureS2S | Format-List ConnectionState, IPv4Subnet
ConnectionState : Connected
IPv4Subnet      : {10.20.0.0/16:100}
```

```text
PS> Get-AzEffectiveRouteTable -NetworkInterfaceName nic-vm-az01 -ResourceGroupName rg-lab-0604-02 | ft Source, AddressPrefix, NextHopType, NextHopIpAddress
Source                AddressPrefix   NextHopType            NextHopIpAddress
------                -------------   -----------            ----------------
Default               {10.20.0.0/16}  VnetLocal              {}
VirtualNetworkGateway {10.0.0.0/16}   VirtualNetworkGateway  {10.20.255.4, 10.20.255.5}
Default               {0.0.0.0/0}     Internet               {}
```

```text
(SRV01) PS> Resolve-DnsName stlab4k2v7q3xyz.blob.core.windows.net
Name                                            Type   TTL  Section  NameHost / IPAddress
----                                            ----   ---  -------  --------------------
stlab4k2v7q3xyz.blob.core.windows.net           CNAME  60   Answer   stlab4k2v7q3xyz.privatelink.blob.core.windows.net
stlab4k2v7q3xyz.privatelink.blob.core.windows.net A    10   Answer   10.20.2.4
```

## 11. Troubleshooting Scenarios

Inject one fault at a time; write symptom → evidence → cause → fix before opening the key.

**Fault 1 — Tunnel "Connected" but Azure cannot reach HQ.**
Inject: `$l = Get-AzLocalNetworkGateway -ResourceGroupName $rg -Name lng-hq; Set-AzLocalNetworkGateway -LocalNetworkGateway $l -AddressPrefix @('10.0.50.0/24')`.

<details><summary>Answer key</summary>

Effective routes on nic-vm-az01 show only 10.0.50.0/24 via the gateway; replies to HQ (10.0.100.0/24) follow the default route, so TCP sessions from HQ fail and Azure-initiated traffic never reaches HQ. Restore `10.0.0.0/16`. On-premises, the equivalent check is the `-IPv4Subnet` list of the RRAS interface.

</details>

**Fault 2 — HQ reaches vm-az01 but conditional forwarders time out.**
Inject on EDGE01: `Set-VpnS2SInterface -Name AzureS2S -IPv4Subnet @('10.20.1.0/24:100')`.

<details><summary>Answer key</summary>

`Resolve-DnsName vm-az01.azure.corp.example.com -Server 10.20.252.4` times out; `Find-NetRoute -RemoteIPAddress 10.20.252.4` on EDGE01 points to the WAN default route, not `AzureS2S`. Add 10.20.0.0/16 (or at least 10.20.252.0/28 and 10.20.2.0/24) back to the interface. Lesson: forwarders depend on routing to the resolver subnet, not only to the workload subnet.

</details>

**Fault 3 — Tunnel never comes up after a key rotation.**
Inject: re-run `Set-LabEdgeRras.ps1` and type a different pre-shared key.

<details><summary>Answer key</summary>

`ConnectionState Disconnected` on EDGE01 with IKE authentication failures in the RemoteAccess/System event logs; `ConnectionStatus NotConnected` in Azure; no data counters. Set the same key on both ends (`Set-AzVirtualNetworkGatewayConnectionSharedKey` in Azure or the RRAS interface). Also compare IPsec parameters if keys match: a policy mismatch produces negotiation (not authentication) failures.

</details>

**Fault 4 — Storage name resolves to a wrong private IP on HQ.**
Inject on DC01: `Add-DnsServerPrimaryZone -Name privatelink.blob.core.windows.net -ReplicationScope Forest; Add-DnsServerResourceRecordA -ZoneName privatelink.blob.core.windows.net -Name <storage name> -IPv4Address 10.20.2.99`.

<details><summary>Answer key</summary>

SRV01 gets 10.20.2.99; Azure VMs get the right address. The local `privatelink` zone on DC01 answers the CNAME target authoritatively, so the forwarder for `blob.core.windows.net` is bypassed for that step. Delete the local zone; keep only the forwarder. Hand-made `privatelink` zones drift whenever endpoints change.

</details>

## 12. Final Solution

- Azure: [azure-hub.bicep](scripts/azure-hub.bicep) — `vgw-hub` (VpnGw1AZ), `lng-hq` 10.0.0.0/16, `cn-hq` IKEv2 + IPsec policy AES256/SHA256/DH14/no PFS/27000 s, `azure.corp.example.com` (registration link), `dnspr-hub` (in 10.20.252.4), `rs-hub` corp.example.com. → 10.0.100.10 linked to vnet-hub, storage with blob private endpoint and `privatelink.blob.core.windows.net` linked to vnet-hub, vm-az01 joined to the domain.
- EDGE01: `AzureS2S` IKEv2 PSK, 10.20.0.0/16 metric 100, custom policy, persistent — [Set-LabEdgeRras.ps1](scripts/Set-LabEdgeRras.ps1).
- DC01: forest-wide forwarders `azure.corp.example.com` and `blob.core.windows.net` → 10.20.252.4 — [Set-LabHqDnsForwarders.ps1](scripts/Set-LabHqDnsForwarders.ps1).

## 13. Lessons Learned

- A connected tunnel proves IKE, not routing: check LNG prefixes, RRAS interface prefixes and host gateways separately.
- Set the IPsec policy explicitly on both ends; mismatches are easier to diagnose when both sides are written down.
- Hybrid DNS rides on routing: the resolver subnets must be inside the tunnel's prefixes.
- Forward the public service zone for private endpoints; never maintain `privatelink` zones by hand on-premises.
- Domain join from Azure only needs working DNS (DC locator SRV records) and AD ports over the tunnel — the VNet can keep Azure-provided DNS when a ruleset forwards the AD domain.

## 14. Cleanup and Reset

1. **First** delete the Azure resources (the gateway bills hourly): `Remove-AzResourceGroup -Name rg-lab-0604-02 -Force` (takes 15–30 minutes because of the gateway).
2. On DC01 remove the computer account `vm-az01` (`Remove-ADComputer vm-az01`) and the forwarders (`Remove-DnsServerZone azure.corp.example.com -Force; Remove-DnsServerZone blob.core.windows.net -Force`), and any local `privatelink` zone from fault 4.
3. On EDGE01: `Disconnect-VpnS2SInterface -Name AzureS2S -Force; Remove-VpnS2SInterface -Name AzureS2S -Force`; optionally `Uninstall-RemoteAccess -VpnType VpnS2S`.
4. Remove the port forwarding of UDP 500/4500 on your Internet router.
5. Or revert DC01, SRV01 and EDGE01 to their *Baseline* checkpoints and delete the resource group.
