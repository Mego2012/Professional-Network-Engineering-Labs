# Lab 06-01-01 — Azure DC Foundation: Static NIC IP, Caching-None Data Disk, No Public IP and VNet Custom DNS

**Scope:** Modern — Windows Server 2025 on Azure IaaS; maps to AZ-802 1.1.b.

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-01-01-azure-dc-foundation` |
| Track / Module | Windows Server — [06-01 Hybrid Identity](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | Microsoft Azure (learner subscription); optional local rehearsal on Hyper-V or VirtualBox |
| Requirements | Azure subscription (about USD 1–3 per 3-hour session), Az PowerShell or Cloud Shell, Windows Server 2025 Azure Edition image; not CML-Free compatible |
| Exam mapping | AZ-802 1.1.b — deploy and manage domain controllers in Azure |
| Validation status | Static review — not executed in Azure or on a hypervisor |

## 1. Objective

- Deploy a VM for a domain controller in Azure with **no public IP**, a **static private IP set on the NIC** and Windows left on **DHCP**.
- Attach a **data disk with host caching None** and place `NTDS.dit`, the transaction logs and `SYSVOL` on it.
- Promote the VM to a domain controller and configure the **Azure-provided resolver 168.63.129.16** as its DNS forwarder.
- Switch the **VNet DNS servers** from *Azure-provided* to *Custom* and prove that a member VM can only join after the change.
- Administer the DC without exposing RDP: **Azure Bastion Developer** or **Run Command**.

## 2. Scenario

Corp is moving its first line-of-business application to Azure. Before the application team arrives, the identity
team wants a reference build of a domain controller on an Azure VM: every platform setting that differs from
Hyper-V must be correct and documented, so that later DCs (Lab 06-01-02 extends the real forest) are built the same
way. This lab uses a self-contained practice forest `corp.example.com` that lives only in Azure.

## 3. Required Devices

| Device | Role | Image / SKU | Size | Qty |
|---|---|---|---|---|
| AZ-DC1 | Forest root DC, DNS, GC | Windows Server 2025 Datacenter: Azure Edition | Standard_B2s, OS disk Standard SSD, data disk 16 GiB Standard SSD caching None | 1 |
| AZ-APP1 | Member server (application stand-in) | Windows Server 2025 Datacenter: Azure Edition | Standard_B2s | 1 |
| vnet-corp-azure | VNet 10.50.0.0/16, two subnets, NSG on snet-identity | Azure Virtual Network (free) | — | 1 |
| Admin PC | Runs Az PowerShell, or use Azure Cloud Shell | PowerShell 7.4+ with Az modules | — | 1 |

**Cost drivers and limits.** Two B2s VMs (pay per running minute), their OS disks and one small data disk. Bastion
**Developer** SKU is free but available only in some regions and allows one connection at a time; if it is not
offered in your region use `Invoke-AzVMRunCommand` (Task 4) instead of RDP. Do not deploy Bastion Basic/Standard
for this lab (hourly charge). Deallocate the VMs between sessions; delete the resource group at the end.

**Local rehearsal (optional, free).** Build AZ-DC1 and AZ-APP1 on Hyper-V or VirtualBox with the same addresses, a
second virtual disk for F: and a private switch. The Azure-specific checks (NIC allocation, disk caching, VNet
DNS) then become discussion points only.

## 4. Topology

```mermaid
flowchart LR
    ADMIN["Admin PC / Cloud Shell<br/>Az PowerShell"] -- "ARM API (HTTPS)" --> ARM["Azure Resource Manager"]
    subgraph RG["rg-lab-azdc (tags Lab, Environment, AutoDelete)"]
        subgraph VNET["vnet-corp-azure 10.50.0.0/16 — DNS: Azure-provided → Custom 10.50.1.4"]
            subgraph SNID["snet-identity 10.50.1.0/24 — nsg-identity"]
                DC["AZ-DC1<br/>NIC static 10.50.1.4<br/>C: OS (ReadWrite) | F: data, caching None"]
            end
            subgraph SNAPP["snet-apps 10.50.2.0/24"]
                APP["AZ-APP1<br/>NIC static 10.50.2.4"]
            end
        end
    end
    ARM --> RG
    APP -- "DNS 53, Kerberos 88, LDAP 389, SMB 445, RPC" --> DC
    DC -- "forwarder" --> AZDNS["168.63.129.16<br/>Azure-provided DNS"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 (Azure NIC, Static) | Inside Windows | DNS client | Gateway |
|---|---|---|---|---|---|
| AZ-DC1 | Ethernet | 10.50.1.4/24 | DHCP | from VNet: Azure-provided → after Task 5: 10.50.1.4 (+127.0.0.1 added by promotion) | 10.50.1.1 (Azure) |
| AZ-APP1 | Ethernet | 10.50.2.4/24 | DHCP | from VNet: 10.50.1.4 after Task 5 | 10.50.2.1 (Azure) |
| Azure DNS | — | 168.63.129.16 | — | — | — |

Azure reserves the first four and the last address of every subnet (`.0`–`.3`, `.255`), so `.4` is the first usable address.

## 6. VLAN Table

Not applicable — Azure VNets have no 802.1Q VLANs. Segmentation is by subnet: `snet-identity` 10.50.1.0/24 (NSG
`nsg-identity`) and `snet-apps` 10.50.2.0/24. Routing between subnets is done by Azure system routes.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Deploy-LabAzureDc.ps1](scripts/Deploy-LabAzureDc.ps1) | Admin PC / Cloud Shell | Resource group, VNet, NSG, NICs with static IPs, VMs without public IPs, data disk caching None |
| [scripts/Install-LabAzureForest.ps1](scripts/Install-LabAzureForest.ps1) | AZ-DC1 | DHCP guard, F: data volume, `Install-ADDSForest` onto F:, post-promotion forwarder and checks |

Both support `-WhatIf`. The VM administrator credential is prompted with `Get-Credential`, the DSRM password with `Read-Host -AsSecureString`.

## 8. Implementation Steps

**Task 1 — Sign in and deploy the Azure resources (admin PC)**

```powershell
Connect-AzAccount
Set-AzContext -Subscription '<your-subscription-name-or-id>'
.\Deploy-LabAzureDc.ps1 -WhatIf
.\Deploy-LabAzureDc.ps1          # prompts for the local admin of both VMs
```

The script passes `-PrivateIpAddress` to `New-AzNetworkInterface`, which makes the NIC allocation **Static**, and
never creates a public IP. The data disk of AZ-DC1 is created with `-Caching None`.

**Task 2 — Audit the platform settings before touching Windows**

```powershell
$rg = 'rg-lab-azdc'
Get-AzNetworkInterface -ResourceGroupName $rg | ForEach-Object {
    [pscustomobject]@{ Nic = $_.Name; Ip = $_.IpConfigurations[0].PrivateIpAddress
        Allocation = $_.IpConfigurations[0].PrivateIpAllocationMethod; PublicIp = [bool]$_.IpConfigurations[0].PublicIpAddress }
}
(Get-AzVM -ResourceGroupName $rg -Name AZ-DC1).StorageProfile |
    Select-Object @{n='OsCaching';e={$_.OsDisk.Caching}}, @{n='DataCaching';e={$_.DataDisks.Caching}}
(Get-AzVirtualNetwork -ResourceGroupName $rg -Name vnet-corp-azure).DhcpOptions.DnsServers   # empty = Azure-provided
```

Expected: both NICs `Static`, `PublicIp False`, OS disk `ReadWrite`, data disk `None`, DNS servers empty.

**Task 3 — Connect without a public IP**

In the portal open AZ-DC1 → **Connect → Bastion** and use the Developer SKU if offered. Otherwise run commands
through the VM agent from the admin PC (no inbound port at all):

```powershell
Invoke-AzVMRunCommand -ResourceGroupName rg-lab-azdc -VMName AZ-DC1 -CommandId RunPowerShellScript `
    -ScriptString 'Get-NetIPConfiguration | Select InterfaceAlias, IPv4Address, DNSServer; Get-Disk | Select Number, PartitionStyle, Size'
```

**Task 4 — Promote AZ-DC1 onto the data disk**

Copy `Install-LabAzureForest.ps1` into the VM (Bastion clipboard or `Invoke-AzVMRunCommand -ScriptPath`). Because
the DSRM password is prompted, run the promotion interactively through Bastion:

```powershell
.\Install-LabAzureForest.ps1 -WhatIf
.\Install-LabAzureForest.ps1        # initializes F:, installs AD DS, promotes, reboots
# after the reboot, signed in as CORP\<admin>
.\Install-LabAzureForest.ps1 -PostPromotion
```

The script stops if Windows has a static IP: Azure DHCP always returns the NIC's address, and a static entry
inside the guest breaks connectivity after a resize, redeploy or host move.

**Task 5 — Prove that VNet DNS matters**

1. On AZ-APP1 (Bastion or Run Command) try to join before changing anything:
   ```powershell
   Resolve-DnsName _ldap._tcp.dc._msdcs.corp.example.com -Type SRV    # fails: Azure DNS has no _msdcs records
   ```
2. Point the VNet at the DC and renew the leases:
   ```powershell
   $vnet = Get-AzVirtualNetwork -ResourceGroupName rg-lab-azdc -Name vnet-corp-azure
   $vnet.DhcpOptions.DnsServers = [System.Collections.Generic.List[string]]@('10.50.1.4')
   $vnet | Set-AzVirtualNetwork
   Restart-AzVM -ResourceGroupName rg-lab-azdc -Name AZ-APP1      # or ipconfig /renew inside the VM
   ```
3. Join AZ-APP1:
   ```powershell
   Add-Computer -DomainName corp.example.com -Credential (Get-Credential CORP\Administrator) -Restart
   ```

**Task 6 — Register the Azure subnet in AD DS**

Even a single-site forest should map its subnets, so that the site design in Lab 06-01-02 starts clean:

```powershell
Get-ADReplicationSite -Filter * | Rename-ADObject -NewName 'Azure-WEU'    # renames Default-First-Site-Name
New-ADReplicationSubnet -Name '10.50.0.0/16' -Site 'Azure-WEU' -Location 'Azure West Europe'
```

## 9. Verification

| Command | What it proves |
|---|---|
| Task 2 script (`PrivateIpAllocationMethod`, `PublicIpAddress`) | Static NIC IPs, no public IPs |
| `(Get-AzVM -ResourceGroupName rg-lab-azdc -Name AZ-DC1).StorageProfile.DataDisks.Caching` | `None` on the NTDS disk |
| `.\Install-LabAzureForest.ps1 -PostPromotion` | Windows on DHCP, database on `F:\NTDS`, SYSVOL on `F:\SYSVOL`, forwarder 168.63.129.16 |
| `(Get-AzVirtualNetwork -ResourceGroupName rg-lab-azdc -Name vnet-corp-azure).DhcpOptions.DnsServers` | `10.50.1.4` |
| `nltest /dsgetdc:corp.example.com` on AZ-APP1 | Finds `AZ-DC1` in site `Azure-WEU` |
| `Get-ADComputer AZ-DC1 -Properties msDS-GenerationId` | VM-GenerationID exposed by Azure — restore safety (see module theory) |
| `dcdiag /test:dns /v` on AZ-DC1 | DNS registration and forwarders pass |

## 10. Expected Output

Representative output (names, dates and IDs will differ):

```text
Nic         Ip        Allocation PublicIp
---         --        ---------- --------
AZ-DC1-nic  10.50.1.4 Static        False
AZ-APP1-nic 10.50.2.4 Static        False

OsCaching DataCaching
--------- -----------
ReadWrite None

PS C:\Lab> .\Install-LabAzureForest.ps1 -PostPromotion
DhcpEnabled : Enabled
DsaDatabase : F:\NTDS\ntds.dit
SysvolPath  : F:\SYSVOL\sysvol
Forwarders  : 168.63.129.16
TimeSource  : Local CMOS Clock
```

`TimeSource` on a single-DC forest root shows the local clock or the VM IC provider until you configure an
external NTP source; Lab 06-01-02 builds the correct domain time hierarchy.

## 11. Troubleshooting Scenarios

**Fault A — "An Active Directory Domain Controller for the domain could not be contacted"**

- *Break it:* set the VNet DNS back to Azure-provided (`$vnet.DhcpOptions.DnsServers = $null; $vnet | Set-AzVirtualNetwork`), restart AZ-APP1, remove it from the domain and try to join again.
- *Symptoms:* join fails; `Resolve-DnsName _ldap._tcp.dc._msdcs.corp.example.com -Type SRV` returns *DNS name does not exist*.
- *Diagnose:* `ipconfig /all` on AZ-APP1 shows DNS server 168.63.129.16; VNet `DnsServers` is empty.
- *Root cause:* Azure-provided DNS knows nothing about the AD-integrated zone.
- *Fix:* set VNet custom DNS 10.50.1.4, restart or renew the member, join again.

**Fault B — DC unreachable after a resize**

- *Break it:* inside AZ-DC1 configure a static IP with a typo in the mask (`New-NetIPAddress -IPAddress 10.50.1.4 -PrefixLength 16 …`), then resize the VM to Standard_B2ms and back.
- *Symptoms:* Bastion still works through the platform but AZ-APP1 cannot reach the DC; replication and logons fail; boot diagnostics show the VM running.
- *Diagnose:* `Invoke-AzVMRunCommand … 'Get-NetIPConfiguration'` shows a manual address; `Get-NetIPInterface` shows `Dhcp Disabled`.
- *Root cause:* the guest's static configuration no longer matches what the Azure fabric expects; Azure's DHCP must be the source of truth.
- *Fix:* `Set-NetIPInterface -InterfaceAlias Ethernet -Dhcp Enabled; Set-DnsClientServerAddress -InterfaceAlias Ethernet -ResetServerAddresses` (via Run Command), keep the static allocation on the NIC. Use **Reset network** in the portal if Run Command cannot reach the guest.

**Fault C — Database on a cached disk (design review finding)**

- *Break it:* in a review copy, change the data disk to ReadWrite: `$vm = Get-AzVM -ResourceGroupName rg-lab-azdc -Name AZ-DC1; Set-AzVMDataDisk -VM $vm -Lun 0 -Caching ReadWrite | Update-AzVM`.
- *Symptoms:* none immediately — that is the danger; the risk appears only after a host failure (lost acknowledged writes).
- *Diagnose:* the Task 2 audit shows `DataCaching ReadWrite`.
- *Root cause:* host write caching can acknowledge writes that are not yet durable; AD DS expects write-through.
- *Fix:* set caching back to `None` (`Set-AzVMDataDisk -Caching None | Update-AzVM`; changing caching can briefly detach the disk, so do it in a maintenance window or with the DC stopped).

## 12. Final Solution

AZ-DC1 (10.50.1.4, static on the NIC, DHCP in Windows, no public IP) holds `corp.example.com` with NTDS and SYSVOL
on F: (data disk, caching None) and forwards to 168.63.129.16. The VNet hands out 10.50.1.4 as DNS server, so
AZ-APP1 joined the domain through standard DHCP. Administration happens through Bastion Developer or Run Command.
Scripts: [Deploy-LabAzureDc.ps1](scripts/Deploy-LabAzureDc.ps1) · [Install-LabAzureForest.ps1](scripts/Install-LabAzureForest.ps1).

## 13. Lessons Learned

- In Azure the NIC is the source of truth for the IP address: static allocation there, DHCP inside Windows.
- A DC has no business with a public IP; Bastion Developer, JIT or Run Command give access without one.
- Put NTDS, logs and SYSVOL on a data disk with caching None — decide this at promotion time; moving later needs `ntdsutil files move` or a rebuild.
- The VNet DNS setting is what makes domain join work; Azure-provided DNS is only the DC's forwarder.
- Tag every lab resource and keep it in one resource group: cleanup is then one command.

> **ملاحظة:** لا تكتب العنوان الثابت داخل Windows في Azure؛ اضبطه Static على بطاقة الشبكة في Azure واترك Windows على DHCP.

### References

- Deploy AD DS in an Azure virtual network: <https://learn.microsoft.com/azure/architecture/example-scenario/identity/adds-extend-domain>
- Name resolution for Azure VMs: <https://learn.microsoft.com/azure/virtual-network/virtual-networks-name-resolution-for-vms-and-role-instances>
- Azure Bastion SKUs (Developer): <https://learn.microsoft.com/azure/bastion/configuration-settings>
- Run Command on Windows VMs: <https://learn.microsoft.com/azure/virtual-machines/windows/run-command>

## 14. Cleanup and Reset

1. Delete everything the lab created in Azure (one command, because everything is in one resource group):
   ```powershell
   Remove-AzResourceGroup -Name rg-lab-azdc -Force
   ```
2. Confirm nothing tagged with the lab remains: `Get-AzResource -TagName Lab -TagValue win-lab-06-01-01`.
3. If you only pause, deallocate instead: `'AZ-APP1','AZ-DC1' | ForEach-Object { Stop-AzVM -ResourceGroupName rg-lab-azdc -Name $_ -Force }` (do not leave a DC deallocated longer than the tombstone lifetime if it belongs to a real forest).
4. Local rehearsal: revert both VMs to their pre-lab checkpoints or delete them.
