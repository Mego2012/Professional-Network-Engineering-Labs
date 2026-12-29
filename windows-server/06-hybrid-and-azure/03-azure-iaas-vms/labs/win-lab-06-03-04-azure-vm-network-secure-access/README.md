# Lab 06-03-04 — Azure VM Networking and Secure Access: Secondary NIC, ASGs, Accelerated Networking, NIC DNS, Bastion Standard and JIT

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-03-04-azure-vm-network-secure-access` |
| Track / Module | Windows Server — [06-03 Windows Server VMs in Azure](../../README.md) |
| Level | Intermediate (lab.yaml `level: intermediate`) — multi-tier network policy and private administration |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | Microsoft Azure; Windows 11 workstation with Az PowerShell and Azure CLI |
| Requirements | Azure subscription (Owner); Bastion Standard + public IP (hourly); Defender for Servers P2 (trial/per server-hour); `Standard_D2s_v5` + `Standard_B2s_v2`; an Entra test user; cloud lab (emulator topology is a diagram aid only) |
| Exam mapping | AZ-802 3.2.d JIT and Azure Bastion, 3.2.e VM network configuration — confirm on learn.microsoft.com |
| Scope | Modern — Windows Server 2025 on Azure IaaS |
| Validation status | Static review — not deployed by the authors; outputs are representative |

## 1. Objective

- Add a **secondary NIC** in another subnet to a VM (deallocation required), route a management prefix through it, and enable **accelerated networking**.
- Write NSG rules with **application security groups** instead of IP addresses and read **effective security rules**.
- Override the VNet DNS setting with **NIC-level DNS servers** and make the guest pick it up.
- Use **Azure Bastion Standard**: native-client RDP, a local tunnel for any client, IP-based connection and file upload.
- Combine **JIT with Bastion**: RDP to the app tier only from `AzureBastionSubnet`, only on request, requested by a user holding a **least-privilege custom role**.
- Solve four injected faults with an answer key and meet measurable success criteria.

## 2. Scenario

Corp Example's web server needs a separate management interface for its backup and monitoring agents, the app tier
must accept only port 8080 from web servers, and the security team wants no public IPs on servers, a single audited
entry point for administrators and "RDP to the app tier only with a ticket". Helpdesk staff must be able to request
that access without being able to change any firewall rule.

## 3. Required Devices

| Item | Role | Product / SKU | Free option | Qty |
|---|---|---|---|---|
| vm-web01 | Web tier, small DNS server | `Standard_D2s_v5` (2 NICs, accelerated networking), Windows Server 2025 | — | 1 |
| vm-app01 | App tier | `Standard_B2s_v2`, Windows Server 2025 | — | 1 |
| bas-lab | Bastion | **Standard** SKU, 2 scale units, `enableTunneling`, `enableIpConnect`, `enableFileCopy`, Standard public IP | — | 1 |
| Defender for Servers | JIT | Plan 2 | 30-day trial | 1 |
| Entra test user `helpdesk1` | JIT requester | Any user/group in your tenant | Free | 1 |
| ADMIN | Workstation | Windows 11, Az PowerShell, Azure CLI (`az extension add -n bastion`), `mstsc` | Free | 1 |

**Cost drivers:** the two VMs while running, Bastion Standard per hour (the largest item — delete it as soon as you
finish), Standard public IP, Defender P2 after the trial.

## 4. Topology

```mermaid
flowchart TB
    ADMIN["ADMIN (Windows 11)<br/>az network bastion rdp / tunnel"] -- "TLS 443" --> BAS
    subgraph RG["rg-lab-0603-04 — vnet-lab 10.20.0.0/16"]
        subgraph BS["AzureBastionSubnet 10.20.250.0/26"]
            BAS["bas-lab (Standard)<br/>tunneling, IP connect, file copy"]
        end
        subgraph WEB["snet-web 10.20.1.0/24 — nsg-snet-web"]
            W["vm-web01 (asg-web)<br/>nic-vm-web01 10.20.1.10<br/>DNS role: corp.example.com"]
            A["vm-app01 (asg-app)<br/>nic-vm-app01 10.20.1.20<br/>NIC DNS → 10.20.1.10"]
        end
        subgraph MG["snet-mgmt 10.20.4.0/24"]
            W2["vm-web01 second NIC<br/>nic-vm-web01-mgmt 10.20.4.10"]
        end
    end
    BAS -- "RDP 3389" --> W
    BAS -. "RDP 3389 only during JIT window" .-> A
    W -- "TCP 8080 (asg-web → asg-app)" --> A
```

## 5. IP Addressing Table

| Resource | Interface | IPv4 | DNS servers | Notes |
|---|---|---|---|---|
| vm-web01 | nic-vm-web01 (primary) | 10.20.1.10/24 static | VNet default (168.63.129.16) | Default gateway 10.20.1.1 |
| vm-web01 | nic-vm-web01-mgmt (secondary) | 10.20.4.10/24 static | — | No default gateway; static route 10.0.99.0/24 via 10.20.4.1 |
| vm-app01 | nic-vm-app01 | 10.20.1.20/24 static | **10.20.1.10** (NIC setting) | Overrides VNet DNS |
| bas-lab | AzureBastionSubnet | 10.20.250.4–.62 (platform) | — | Source of RDP sessions |
| On-premises mgmt (simulated prefix) | — | 10.0.99.0/24 | — | Only routed, never reached in this lab |

## 6. VLAN Table

Not applicable — no VLANs in Azure; tiers are separated by ASGs inside one subnet and by a separate management subnet.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/main.bicep](scripts/main.bicep) | ARM | ASGs, NSG (8080 web→app, Bastion RDP, deny VNet→app), 3 subnets, two VMs, Bastion Standard |
| [scripts/Add-LabSecondaryNic.ps1](scripts/Add-LabSecondaryNic.ps1) | ADMIN | Capability check, deallocate, secondary NIC, accelerated networking, start |
| [scripts/New-LabJitRequesterRole.ps1](scripts/New-LabJitRequesterRole.ps1) | ADMIN | Custom role *Lab JIT Requester* and assignment on the RG |

## 8. Implementation Steps

```powershell
Connect-AzAccount; Set-AzContext -Subscription '<lab subscription>'
$rg = 'rg-lab-0603-04'; $loc = 'westeurope'
New-AzResourceGroup -Name $rg -Location $loc -Tag @{ lab = 'win-lab-06-03-04'; purpose = 'az-802-training' } | Out-Null
$pw = Read-Host -AsSecureString -Prompt 'labadmin password'
New-AzResourceGroupDeployment -ResourceGroupName $rg -TemplateFile .\scripts\main.bicep -adminPassword $pw
```

**Task 1 — App on 8080 and the ASG rules.** Start a test listener on vm-app01 and test both directions:

```powershell
$listener = 'New-NetFirewallRule -DisplayName Lab8080 -Direction Inbound -Protocol TCP -LocalPort 8080 -Action Allow | Out-Null; ' +
            'Start-Process powershell -ArgumentList ''-NoProfile -Command $l=[Net.Sockets.TcpListener]::new([ipaddress]::Any,8080);$l.Start();Start-Sleep 7200'' -WindowStyle Hidden'
Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName vm-app01 -CommandId RunPowerShellScript -ScriptString $listener
Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName vm-web01 -CommandId RunPowerShellScript -ScriptString 'Test-NetConnection 10.20.1.20 -Port 8080 | Select TcpTestSucceeded'
Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName vm-web01 -CommandId RunPowerShellScript -ScriptString 'Test-NetConnection 10.20.1.20 -Port 3389 | Select TcpTestSucceeded'
Get-AzEffectiveNetworkSecurityGroup -NetworkInterfaceName nic-vm-app01 -ResourceGroupName $rg |
    Select-Object -ExpandProperty EffectiveSecurityRules | Where-Object Direction -eq Inbound |
    Format-Table Name, Priority, Access, DestinationPortRange
```

8080 succeeds (priority 200), 3389 from vm-web01 fails (it is not from the Bastion subnet; `Deny-VNet-To-App` at 4000
catches it before the default `AllowVnetInBound` at 65000).

**Task 2 — Secondary NIC and accelerated networking.**

```powershell
.\scripts\Add-LabSecondaryNic.ps1 -WhatIf
.\scripts\Add-LabSecondaryNic.ps1
$inGuest = 'Get-NetAdapter | Sort-Object Name | Format-Table Name, InterfaceDescription, Status, MacAddress; ' +
           'Get-NetIPConfiguration | Format-Table InterfaceAlias, IPv4Address, IPv4DefaultGateway'
Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName vm-web01 -CommandId RunPowerShellScript -ScriptString $inGuest
```

With accelerated networking each synthetic adapter is paired with a **Mellanox virtual function** adapter (same MAC);
the IP stays on the synthetic (Hyper-V) adapter. Only the primary NIC has a default gateway. Route the management
prefix through the second NIC:

```powershell
$route = '$if = (Get-NetIPAddress -IPAddress 10.20.4.10).InterfaceIndex; ' +
         'New-NetRoute -DestinationPrefix 10.0.99.0/24 -InterfaceIndex $if -NextHop 10.20.4.1 -PolicyStore PersistentStore | Out-Null; ' +
         'Find-NetRoute -RemoteIPAddress 10.0.99.5 | Select-Object -Last 1 | Format-List InterfaceAlias, NextHop'
Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName vm-web01 -CommandId RunPowerShellScript -ScriptString $route
```

**Task 3 — NIC-level DNS.** Make vm-web01 a DNS server for `corp.example.com` and point only vm-app01's NIC at it:

```powershell
$dns = 'Install-WindowsFeature DNS -IncludeManagementTools | Out-Null; ' +
       'Add-DnsServerPrimaryZone -Name corp.example.com -ZoneFile corp.example.com.dns; ' +
       'Add-DnsServerResourceRecordA -ZoneName corp.example.com -Name web01 -IPv4Address 10.20.1.10; ' +
       'Set-DnsServerForwarder -IPAddress 168.63.129.16; ' +
       'New-NetFirewallRule -DisplayName LabDNS -Direction Inbound -Protocol UDP -LocalPort 53 -Action Allow | Out-Null'
Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName vm-web01 -CommandId RunPowerShellScript -ScriptString $dns
$nic = Get-AzNetworkInterface -ResourceGroupName $rg -Name nic-vm-app01
$nic.DnsSettings.DnsServers.Clear(); $nic.DnsSettings.DnsServers.Add('10.20.1.10')
Set-AzNetworkInterface -NetworkInterface $nic | Out-Null
Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName vm-app01 -CommandId RunPowerShellScript -ScriptString `
    'ipconfig /renew | Out-Null; (Get-DnsClientServerAddress -AddressFamily IPv4 | Where InterfaceAlias -like "Ethernet*").ServerAddresses; Resolve-DnsName web01.corp.example.com -Type A | ft Name, IPAddress'
```

The NSG allows the DNS query because `asg-app` is the *destination* of the deny rule, not the source. vm-web01 still
uses the VNet default (168.63.129.16) — compare `Get-DnsClientServerAddress` on both VMs.

**Task 4 — Bastion Standard native client, tunnel and file copy (on ADMIN).**

```powershell
az login
az extension add --name bastion --upgrade
$web = az vm show -g $rg -n vm-web01 --query id -o tsv
az network bastion rdp --name bas-lab --resource-group $rg --target-resource-id $web            # opens mstsc through Bastion
az network bastion tunnel --name bas-lab --resource-group $rg --target-resource-id $web --resource-port 3389 --port 55001
#   second window:  mstsc /v:127.0.0.1:55001    (works with any RDP client, also for file copy by drive redirection)
az network bastion rdp --name bas-lab --resource-group $rg --target-ip-address 10.20.1.10       # IP-based connection
```

In the portal session (*Connect → Bastion*) upload a small text file with the file-transfer pane (native client) and find it on vm-web01.

**Task 5 — JIT on vm-app01 through Bastion only.** First narrow the permanent Bastion rule to the web tier, otherwise it
would keep priority over JIT's deny:

```powershell
$nsg = Get-AzNetworkSecurityGroup -ResourceGroupName $rg -Name nsg-snet-web
Set-AzNetworkSecurityRuleConfig -NetworkSecurityGroup $nsg -Name Allow-Bastion-RDP -Priority 300 -Direction Inbound -Access Allow `
    -Protocol Tcp -SourceAddressPrefix 10.20.250.0/26 -SourcePortRange * -DestinationApplicationSecurityGroup (Get-AzApplicationSecurityGroup -ResourceGroupName $rg -Name asg-web) `
    -DestinationPortRange 3389 | Set-AzNetworkSecurityGroup | Out-Null
Set-AzSecurityPricing -Name VirtualMachines -PricingTier Standard -SubPlan P2
$app = Get-AzVM -ResourceGroupName $rg -Name vm-app01
$policy = @(@{ id = $app.Id; ports = @(@{ number = 3389; protocol = 'TCP'; allowedSourceAddressPrefix = @('10.20.250.0/26'); maxRequestAccessDuration = 'PT2H' }) })
Set-AzJitNetworkAccessPolicy -Kind Basic -Location $loc -Name default -ResourceGroupName $rg -VirtualMachine $policy | Out-Null
```

Bastion → vm-app01 now fails. Create the requester role, sign in as `helpdesk1` (private browser window or
`Connect-AzAccount` as that user) and request access for the Bastion subnet:

```powershell
.\scripts\New-LabJitRequesterRole.ps1 -AssigneeObjectId (Get-AzADUser -UserPrincipalName helpdesk1@<your tenant>).Id
# as helpdesk1:
$req = @(@{ id = $app.Id; ports = @(@{ number = 3389; endTimeUtc = (Get-Date).ToUniversalTime().AddHours(1).ToString('o'); allowedSourceAddressPrefix = @('10.20.250.0/26') }) })
Start-AzJitNetworkAccessPolicy -ResourceId "/subscriptions/$((Get-AzContext).Subscription.Id)/resourceGroups/$rg/providers/Microsoft.Security/locations/$loc/jitNetworkAccessPolicies/default" -VirtualMachine $req
```

Bastion → vm-app01 works for the window. As `helpdesk1`, try `Remove-AzNetworkSecurityRuleConfig` on the NSG — it is denied (authorization failed).

## 9. Verification

**Success criteria:**

| # | Criterion | Measure |
|---|---|---|
| 1 | web → app 8080 succeeds; web → app 3389 fails | Task 1 `TcpTestSucceeded` True / False |
| 2 | vm-web01 has two NICs, both with accelerated networking, only primary with a gateway; route 10.0.99.0/24 via 10.20.4.1 | `Get-AzNetworkInterface` table; `Find-NetRoute` |
| 3 | vm-app01 uses DNS 10.20.1.10 and resolves `web01.corp.example.com` → 10.20.1.10; vm-web01 still uses VNet DNS | Task 3 output |
| 4 | RDP to vm-web01 through `az network bastion rdp`, a tunnel on 127.0.0.1:55001 and by IP | Successful sessions |
| 5 | Bastion → vm-app01 works only during a JIT window requested by `helpdesk1`; `helpdesk1` cannot edit the NSG | Session test before/during/after; authorization error |
| 6 | No VM has a public IP | `Get-AzPublicIpAddress -ResourceGroupName $rg` → only `pip-bas-lab` |

## 10. Expected Output

Representative output.

```text
Name                             Priority Access DestinationPortRange
----                             -------- ------ --------------------
UserRule_Allow-Web-To-App-8080        200 Allow  8080-8080
UserRule_Allow-Bastion-RDP            300 Allow  3389-3389
UserRule_Deny-VNet-To-App            4000 Deny   0-65535
defaultSecurityRules_AllowVnetInBound 65000 Allow 0-65535
```

```text
Name                    InterfaceDescription                                Status MacAddress
----                    --------------------                                ------ ----------
Ethernet                Microsoft Hyper-V Network Adapter                   Up     60-45-BD-11-22-33
Ethernet 2              Microsoft Hyper-V Network Adapter #2                Up     60-45-BD-44-55-66
Ethernet 3              Mellanox ConnectX-5 Virtual Adapter                 Up     60-45-BD-11-22-33
Ethernet 4              Mellanox ConnectX-5 Virtual Adapter #2              Up     60-45-BD-44-55-66
```

The virtual-function adapter model depends on the host hardware (ConnectX-4 Lx, ConnectX-5, MANA on newer hosts).

## 11. Troubleshooting Scenarios

**Fault 1 — "Adding the NIC failed".** Inject: run the NIC-attach part of the script without `Stop-AzVM`.

<details><summary>Answer key</summary>

Azure rejects NIC changes on a running VM. Deallocate first; also confirm `MaxNetworkInterfaces` for the size (the script checks it).

</details>

**Fault 2 — Web tier can no longer reach the app on 8080.** Inject: `Set-AzNetworkSecurityRuleConfig … -Name Deny-VNet-To-App -Priority 150 …` (keep the other settings).

<details><summary>Answer key</summary>

Effective rules show the deny (150) before the allow (200); first match wins. Return the deny to 4000. Check with `Test-AzNetworkWatcherIPFlow -Direction Inbound -Protocol TCP -RemoteIPAddress 10.20.1.10 -RemotePort 50000 -LocalIPAddress 10.20.1.20 -LocalPort 8080 -TargetVirtualMachineId $app.Id -NetworkWatcher (Get-AzNetworkWatcher -Location $loc)` — it names the matching rule.

</details>

**Fault 3 — `az network bastion rdp` fails with a message that native client is not enabled / tunneling is not supported.** Inject: `Set-AzBastion` with `-EnableTunneling $false` (or deploy the Basic SKU).

<details><summary>Answer key</summary>

Native client, tunneling, IP connect and file copy need **Standard or Premium** with the feature flags on. Re-enable `EnableTunneling`. Downgrading SKU is not possible; Basic → Standard upgrade is.

</details>

**Fault 4 — vm-app01 still resolves through Azure DNS after the NIC change.** Inject: change the NIC DNS and skip `ipconfig /renew`.

<details><summary>Answer key</summary>

The guest learns DNS servers from Azure DHCP; it applies the new value at lease renewal or reboot. `ipconfig /renew` (or restart). If the NIC value is empty the VNet value applies; NIC wins when set.

</details>

## 12. Final Solution

- NSG `nsg-snet-web`: 200 allow asg-web → asg-app 8080; 300 allow 10.20.250.0/26 → asg-web 3389; 4000 deny VNet → asg-app; JIT rules for vm-app01 (3389 from 10.20.250.0/26, max 2 h) — [main.bicep](scripts/main.bicep).
- vm-web01: two NICs (10.20.1.10 primary, 10.20.4.10 mgmt), accelerated networking, route 10.0.99.0/24 via 10.20.4.1, DNS role with `corp.example.com` — [Add-LabSecondaryNic.ps1](scripts/Add-LabSecondaryNic.ps1).
- vm-app01: NIC DNS 10.20.1.10; reached only through Bastion + JIT; role *Lab JIT Requester* for helpdesk — [New-LabJitRequesterRole.ps1](scripts/New-LabJitRequesterRole.ps1).
- Bastion Standard with tunneling, IP connect and file copy.

## 13. Lessons Learned

- NIC topology changes and accelerated networking toggles need a deallocated VM; check size capabilities first.
- Secondary NICs have no default gateway; add explicit routes in Windows for what should leave through them.
- ASGs keep NSG rules readable and stable when IPs change; effective rules and IP flow verify explain every decision.
- DNS servers can be set per VNet or per NIC; the NIC setting wins, and guests apply changes on DHCP renewal.
- Bastion Standard turns any workstation into a secure RDP client without public IPs; JIT can then restrict even the Bastion path.
- A permanent allow rule for the same port defeats JIT — scope permanent rules before enabling JIT.
- Least-privilege custom roles let helpdesk request access without touching network policy.

## 14. Cleanup and Reset

1. Remove the role assignment and custom role (they live outside the resource group's lifetime for the definition):
   `Get-AzRoleAssignment -RoleDefinitionName 'Lab JIT Requester' | Remove-AzRoleAssignment`; `Remove-AzRoleDefinition -Name 'Lab JIT Requester' -Force`.
2. Return Defender for Servers to Free if not needed: `Set-AzSecurityPricing -Name VirtualMachines -PricingTier Free`.
3. Delete all resources: `Remove-AzResourceGroup -Name rg-lab-0603-04 -Force` (Bastion deletion takes several minutes).
4. Verify: `Get-AzResource -TagName lab -TagValue win-lab-06-03-04` returns nothing.
