# Lab 06-01-02 — Extend an On-Premises Forest into Azure: Peering, Azure Site, Key Vault Promotion, FSMO Placement and Time

**Scope:** Modern — Windows Server 2025 on Azure IaaS; maps to AZ-802 1.1.b, 1.1.e and 1.2.b.

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-01-02-hq-to-azure-dc-extension` |
| Track / Module | Windows Server — [06-01 Hybrid Identity](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 240 minutes |
| Platforms | Microsoft Azure (learner subscription); optional real hybrid variant with a local Hyper-V/VirtualBox DC and VPN |
| Requirements | Azure subscription (about USD 2–4 per 4-hour session), Az PowerShell with Az.KeyVault, Lab 06-01-01; not CML-Free compatible |
| Exam mapping | AZ-802 1.1.b DCs in Azure · 1.1.e FSMO roles · 1.2.b AD DS sites |
| Validation status | Static review — not executed in Azure or on a hypervisor |

## 1. Objective

- Model an Azure VNet as an **AD DS site** with a subnet object and a **site link** to HQ, before the first Azure DC exists.
- Promote an additional DC in Azure **unattended**: secrets come from **Azure Key Vault** through the VM's **managed identity**, so no password appears in a script, template or command history.
- Reorder **VNet DNS** safely during and after promotion.
- Read the five **FSMO** role holders, decide their placement in a hybrid forest, and **transfer** the PDC emulator to Azure for an HQ maintenance window and back.
- Keep the **time hierarchy** correct when the PDC emulator moves: one reliable source, all other DCs on `NT5DS`, the VM IC provider disabled on DCs.
- Close a **domain-join ticket** caused by DNS server order.

## 2. Scenario

Corp's HQ datacenter hosts DC01, which holds every FSMO role. Application servers are moving to Azure and must
authenticate locally. The identity team extends `corp.example.com` with AZ-DC1 in Azure. Next month HQ has a
planned power shutdown of six hours; during that window the PDC emulator (password changes, lockouts, GPO
editing target, time root) must be served from Azure. To keep cost low, "HQ" is simulated by a second VNet that
is **peered** with the Azure VNet; the same steps apply unchanged over a site-to-site VPN.

## 3. Required Devices

| Device | Role | Image / SKU | Qty |
|---|---|---|---|
| DC01 | Simulated HQ DC/DNS/GC, all FSMO roles, site HQ | Windows Server 2025 Datacenter: Azure Edition, Standard_B2s, data disk caching None | 1 |
| AZ-DC1 | Azure DC/DNS/GC, site Azure-WEU, system-assigned managed identity | Same | 1 |
| AZ-APP1 | Member server in Azure | Standard_B2s | 1 |
| vnet-hq-sim / vnet-corp-azure | Peered VNets (10.0.0.0/16, 10.50.0.0/16) | Azure Virtual Network | 2 |
| kv-lab-azdc-&lt;suffix&gt; | Key Vault (RBAC model) with three secrets | Key Vault Standard | 1 |

**Cost drivers:** three B2s VMs, their disks, VNet peering traffic (charged per GB, negligible here) and Key Vault
operations (fractions of a cent). **Real hybrid variant:** replace DC01 by your on-premises lab DC and the peering by
a site-to-site VPN (module 06-04); the VPN gateway is billed per hour even when idle — delete it after the lab.

## 4. Topology

```mermaid
flowchart LR
    subgraph HQS["Site HQ — vnet-hq-sim 10.0.0.0/16"]
        DC01["DC01 10.0.100.10<br/>all FSMO roles<br/>PDC: external NTP"]
    end
    subgraph AZS["Site Azure-WEU — vnet-corp-azure 10.50.0.0/16"]
        AZDC["AZ-DC1 10.50.1.4<br/>snet-identity, F: caching None<br/>managed identity"]
        APP["AZ-APP1 10.50.2.4<br/>snet-apps"]
    end
    KV["Key Vault<br/>join-user, join-password, dsrm-password"]
    IMDS["IMDS 169.254.169.254"]
    DC01 <-- "VNet peering (stands in for VPN)<br/>site link HQ-Azure cost 100, 30 min" --> AZDC
    APP --> AZDC
    AZDC -- "token request" --> IMDS
    AZDC -- "HTTPS secrets (Key Vault Secrets User)" --> KV
```

## 5. IP Addressing Table

| Device | Interface | IPv4 (static on Azure NIC) | Windows | VNet DNS (before → after Task 6) | AD site |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | DHCP | 10.0.100.10 → 10.0.100.10, 10.50.1.4 | HQ |
| AZ-DC1 | Ethernet | 10.50.1.4/24 | DHCP | 10.0.100.10 → 10.50.1.4, 10.0.100.10 | Azure-WEU |
| AZ-APP1 | Ethernet | 10.50.2.4/24 | DHCP | 10.0.100.10 → 10.50.1.4, 10.0.100.10 | Azure-WEU |

AD subnet objects: `10.0.100.0/24` → HQ, `10.50.0.0/16` → Azure-WEU.

## 6. VLAN Table

Not applicable — Azure VNets have no 802.1Q VLANs. The two VNets are separate address spaces joined by peering;
each VNet has its own DNS server list (custom DNS), which is the setting that matters in this lab.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Deploy-LabHybridSim.ps1](scripts/Deploy-LabHybridSim.ps1) | Admin PC / Cloud Shell | VNets, peering, three VMs, Key Vault with secrets, managed identity role assignment |
| [../win-lab-06-01-01-azure-dc-foundation/scripts/Install-LabAzureForest.ps1](../win-lab-06-01-01-azure-dc-foundation/scripts/Install-LabAzureForest.ps1) | DC01 | Reused: F: data volume and forest creation |
| [scripts/Install-LabAzureDcFromKeyVault.ps1](scripts/Install-LabAzureDcFromKeyVault.ps1) | AZ-DC1 via Run Command | IMDS token → Key Vault secrets → promotion into site Azure-WEU |
| [scripts/Move-LabPdcRole.ps1](scripts/Move-LabPdcRole.ps1) | DC01 or a management host | FSMO report, PDC emulator transfer, time hierarchy on old and new PDC |

All scripts support `-WhatIf` and contain no secrets.

## 8. Implementation Steps

**Task 1 — Deploy the environment**

```powershell
Connect-AzAccount
.\Deploy-LabHybridSim.ps1 -WhatIf
.\Deploy-LabHybridSim.ps1       # note the vault name in the output
```

The join account (`CORP\Administrator`) does not exist yet; type the same local administrator credential you
gave the VMs — DC01's promotion turns that account into the domain Administrator.

**Task 2 — Create the forest on DC01 (simulated HQ)**

Through Bastion Developer on DC01 run the Lab 06-01-01 script, then rename the default site:

```powershell
.\Install-LabAzureForest.ps1          # promotes corp.example.com onto F:, reboots
.\Install-LabAzureForest.ps1 -PostPromotion
Get-ADReplicationSite -Filter * | Rename-ADObject -NewName HQ
New-ADReplicationSubnet -Name '10.0.100.0/24' -Site HQ -Location 'HQ datacenter'
```

**Task 3 — Read the FSMO baseline**

```powershell
netdom query fsmo
Get-ADDomain | Select-Object PDCEmulator, RIDMaster, InfrastructureMaster
Get-ADForest | Select-Object SchemaMaster, DomainNamingMaster
```

All five roles sit on DC01. Write down the placement decision for the end state: keep all roles at HQ (largest
user population, change control) and use AZ-DC1 only as a temporary PDC during HQ maintenance.

**Task 4 — Prepare the Azure site before the DC exists (DC01)**

```powershell
New-ADReplicationSite -Name Azure-WEU
New-ADReplicationSubnet -Name '10.50.0.0/16' -Site Azure-WEU -Location 'Azure West Europe'
New-ADReplicationSiteLink -Name HQ-Azure -SitesIncluded HQ, Azure-WEU -Cost 100 -ReplicationFrequencyInMinutes 30 -InterSiteTransportProtocol IP
Get-ADReplicationSiteLink -Filter * | Select-Object Name, Cost, ReplicationFrequencyInMinutes, SitesIncluded
```

Creating the site first means AZ-DC1 lands in the right site at promotion and Azure clients never fall back to HQ.
Leave `DEFAULTIPSITELINK` in place but remove HQ from it if you want the new link to be the only path.

**Task 5 — Unattended promotion with Key Vault (admin PC)**

```powershell
$vault = 'kv-lab-azdc-abcde'     # from Task 1 output
Invoke-AzVMRunCommand -ResourceGroupName rg-lab-azdc-hybrid -VMName AZ-DC1 -CommandId RunPowerShellScript `
    -ScriptPath .\Install-LabAzureDcFromKeyVault.ps1 -Parameter @{ VaultName = $vault }
```

Inside the VM the script asks IMDS for a token (`resource=https://vault.azure.net`), reads three secrets and calls
`Install-ADDSDomainController -SiteName Azure-WEU` with NTDS/SYSVOL on F:. The Run Command output contains no
secret. Wait for the automatic restart (5–10 minutes).

**Task 6 — Reorder VNet DNS after promotion**

```powershell
$az = Get-AzVirtualNetwork -ResourceGroupName rg-lab-azdc-hybrid -Name vnet-corp-azure
$az.DhcpOptions.DnsServers = [System.Collections.Generic.List[string]]@('10.50.1.4', '10.0.100.10'); $az | Set-AzVirtualNetwork
$hq = Get-AzVirtualNetwork -ResourceGroupName rg-lab-azdc-hybrid -Name vnet-hq-sim
$hq.DhcpOptions.DnsServers = [System.Collections.Generic.List[string]]@('10.0.100.10', '10.50.1.4'); $hq | Set-AzVirtualNetwork
```

Each VNet prefers its local DC and falls back to the other site. VMs pick up the change at the next lease renewal
or restart. On AZ-DC1 set the forwarder: `Set-DnsServerForwarder -IPAddress 168.63.129.16`.

**Task 7 — Build the time hierarchy and move the PDC emulator to Azure (maintenance window)**

```powershell
# On DC01 (or any host with RSAT AD), as Domain Admin
.\Move-LabPdcRole.ps1 -TargetDc AZ-DC1 -WhatIf
.\Move-LabPdcRole.ps1 -TargetDc AZ-DC1
```

The script transfers the role gracefully, makes AZ-DC1 the reliable time source with an external peer list, disables
the VM IC time provider so the DC does not follow the host clock, and sets DC01 to follow the domain hierarchy.
Then simulate the HQ outage: `Stop-AzVM -ResourceGroupName rg-lab-azdc-hybrid -Name DC01 -Force`. From AZ-APP1, change
a test user's password and lock out another test account — both work because the PDC emulator is reachable in Azure.

**Task 8 — Move the role back after maintenance**

```powershell
Start-AzVM -ResourceGroupName rg-lab-azdc-hybrid -Name DC01
# wait until repadmin /replsummary is clean, then
.\Move-LabPdcRole.ps1 -TargetDc DC01
```

Transfer only after inbound replication on DC01 has caught up; otherwise the role holder starts with stale data.

**Task 9 — Join ticket: "AZ-APP1 cannot join the domain"**

Join AZ-APP1 now (`Add-Computer -DomainName corp.example.com -Credential (Get-Credential CORP\Administrator) -Restart`). If
it fails, follow Fault A in section 11 before continuing.

## 9. Verification

| Command | What it proves |
|---|---|
| `Get-ADDomainController -Filter * \| Select Name, Site, IsGlobalCatalog` | DC01 in HQ, AZ-DC1 in Azure-WEU, both GC |
| `repadmin /replsummary` and `repadmin /showrepl AZ-DC1` | Inter-site replication over HQ-Azure without errors |
| `nltest /dsgetsite` and `nltest /dsgetdc:corp.example.com` on AZ-APP1 | Client in Azure-WEU uses AZ-DC1 |
| `netdom query fsmo` after Task 7 and Task 8 | PDC on AZ-DC1 during the window, back on DC01 afterwards |
| `w32tm /query /source` and `w32tm /monitor /domain:corp.example.com` | One reliable source (current PDC); other DC follows it |
| `Get-ItemProperty HKLM:\SYSTEM\CurrentControlSet\Services\W32Time\TimeProviders\VMICTimeProvider` on DCs | `Enabled 0` |
| `Get-AzRoleAssignment -Scope <vault-id>` | AZ-DC1's identity holds only *Key Vault Secrets User* on the vault |

## 10. Expected Output

Representative output (values will differ):

```text
PS C:\> netdom query fsmo
Schema master               DC01.corp.example.com
Domain naming master        DC01.corp.example.com
PDC                         AZ-DC1.corp.example.com
RID pool manager            DC01.corp.example.com
Infrastructure master       DC01.corp.example.com
The command completed successfully.

PS C:\> w32tm /monitor /domain:corp.example.com
AZ-DC1.corp.example.com *** PDC ***[10.50.1.4:123]:
    ICMP: 1ms delay
    NTP: +0.0000000s offset from AZ-DC1.corp.example.com
        RefID: time.windows.com [...]
DC01.corp.example.com[10.0.100.10:123]:
    ICMP: 2ms delay
    NTP: +0.0012744s offset from AZ-DC1.corp.example.com
        RefID: AZ-DC1.corp.example.com [10.50.1.4]

PS C:\> nltest /dsgetsite
Azure-WEU
The command completed successfully
```

## 11. Troubleshooting Scenarios

**Fault A — AZ-APP1 cannot join: DNS order after the HQ outage**

- *Break it:* leave vnet-corp-azure DNS as `10.0.100.10` only (skip Task 6) and stop DC01.
- *Symptoms:* `Add-Computer` reports that no DC could be contacted, although AZ-DC1 is healthy.
- *Diagnose:* `ipconfig /all` on AZ-APP1 shows only 10.0.100.10; `Test-NetConnection 10.0.100.10 -Port 53` fails.
- *Root cause:* Azure clients still depend on the HQ DNS server; the local DC is not in the VNet DNS list.
- *Fix:* Task 6 (local DC first, remote second), then `ipconfig /renew` or restart.

**Fault B — Run Command promotion fails with HTTP 403 from Key Vault**

- *Break it:* remove the role assignment: `Remove-AzRoleAssignment -ObjectId <AZ-DC1 principal> -RoleDefinitionName 'Key Vault Secrets User' -Scope <vault-id>`.
- *Symptoms:* Run Command output shows `Forbidden` / `does not have secrets get permission`; no promotion.
- *Diagnose:* `Get-AzRoleAssignment -ObjectId <principal>`; `(Get-AzKeyVault -VaultName <v>).EnableRbacAuthorization` is `True`, so access policies are ignored.
- *Root cause:* in the RBAC model only role assignments grant data-plane access to secrets.
- *Fix:* re-assign *Key Vault Secrets User* on the vault scope; wait a minute for propagation; rerun.

**Fault C — Time drift after the PDC move**

- *Break it:* after Task 7 re-enable the VM IC provider on AZ-DC1 (`Set-ItemProperty …\VMICTimeProvider -Name Enabled -Value 1; Restart-Service w32time`).
- *Symptoms:* `w32tm /query /source` on AZ-DC1 shows `VM IC Time Synchronization Provider`; DC01's offset jumps; Kerberos errors appear if skew exceeds 5 minutes.
- *Diagnose:* `w32tm /query /configuration` lists `VMICTimeProvider Enabled: 1`; `w32tm /monitor` shows a different RefID.
- *Root cause:* the PDC emulator follows the host clock instead of the configured external source.
- *Fix:* disable the provider again and resync (`.\Move-LabPdcRole.ps1` logic).

**Fault D — Role transfer refused**

- *Break it:* run `.\Move-LabPdcRole.ps1 -TargetDc DC01` while DC01 is still deallocated.
- *Symptoms:* `Move-ADDirectoryServerOperationMasterRole` fails: *The directory service is unavailable*.
- *Root cause:* a transfer needs both holders online. Seizure (`-Force`) is only for a holder that will never return.
- *Fix:* start DC01, wait for replication, transfer again. Never seize a role from a DC you intend to bring back.

## 12. Final Solution

Site HQ (10.0.100.0/24, DC01) and site Azure-WEU (10.50.0.0/16, AZ-DC1) are joined by site link HQ-Azure (cost 100,
30 min). AZ-DC1 was promoted unattended with secrets from Key Vault through its managed identity. Each VNet lists
its local DC first. All FSMO roles are on DC01 in steady state; the PDC emulator can be transferred to AZ-DC1 and
back with the time hierarchy following it. Scripts: [Deploy-LabHybridSim.ps1](scripts/Deploy-LabHybridSim.ps1) ·
[Install-LabAzureDcFromKeyVault.ps1](scripts/Install-LabAzureDcFromKeyVault.ps1) · [Move-LabPdcRole.ps1](scripts/Move-LabPdcRole.ps1).

## 13. Lessons Learned

- Create the site, subnet and site link **before** promoting the first DC in a new location.
- Managed identity + Key Vault removes passwords from automation; the identity needs one narrow data-plane role.
- FSMO roles are *transferred* for planned work and *seized* only for permanent loss; the PDC emulator is the one users notice.
- The time root follows the PDC emulator of the forest root domain; every other DC follows the hierarchy.
- VNet DNS order is part of site design: local DC first, remote DC second.

> **ملاحظة:** نقل دور PDC Emulator يعني نقل مصدر الوقت أيضاً؛ اضبط w32tm على المالك الجديد والقديم في الخطوة نفسها.

### References

- Transfer or seize FSMO roles: <https://learn.microsoft.com/troubleshoot/windows-server/active-directory/transfer-or-seize-operation-master-roles-in-ad-ds>
- Time synchronization for Windows VMs in Azure: <https://learn.microsoft.com/azure/virtual-machines/windows/time-sync>
- Managed identity to access Key Vault: <https://learn.microsoft.com/entra/identity/managed-identities-azure-resources/tutorial-windows-vm-access-nonaad>
- Key Vault RBAC roles: <https://learn.microsoft.com/azure/key-vault/general/rbac-guide>
- New-ADReplicationSiteLink: <https://learn.microsoft.com/powershell/module/activedirectory/new-adreplicationsitelink>

## 14. Cleanup and Reset

1. Delete the resource group and purge the soft-deleted vault (otherwise the name stays reserved for the retention period):
   ```powershell
   Remove-AzResourceGroup -Name rg-lab-azdc-hybrid -Force
   Remove-AzKeyVault -VaultName <vault-name> -Location westeurope -InRemovedState -Force
   ```
2. Confirm: `Get-AzResource -TagName Lab -TagValue win-lab-06-01-02` returns nothing.
3. Real hybrid variant: demote AZ-DC1 first (`Uninstall-ADDSDomainController`), then remove site Azure-WEU, its subnet and the HQ-Azure link from your on-premises forest, delete the VPN gateway and connection, and make sure every FSMO role is back on an on-premises DC (`netdom query fsmo`).
