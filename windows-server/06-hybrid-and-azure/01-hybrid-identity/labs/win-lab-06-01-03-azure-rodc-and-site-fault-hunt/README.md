# Lab 06-01-03 — Azure Perimeter RODC with a Workload PRP, then a Multi-Fault Hunt

**Scope:** Modern — Windows Server 2025 on Azure IaaS; maps to AZ-802 1.1.b, 1.1.c, 1.1.d and 1.2.b.

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-01-03-azure-rodc-and-site-fault-hunt` |
| Track / Module | Windows Server — [06-01 Hybrid Identity](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Expert |
| Estimated time | 300 minutes (build 120, hunt 120, review 60) |
| Platforms | Microsoft Azure (learner subscription) on top of the Lab 06-01-02 environment |
| Requirements | Lab 06-01-02 resources, Azure subscription (about USD 3–5 per 5-hour session), Az PowerShell; not CML-Free compatible |
| Exam mapping | AZ-802 1.1.b DCs in Azure · 1.1.c deploy RODCs · 1.1.d account security on an RODC · 1.2.b sites |
| Validation status | Static review — not executed in Azure or on a hypervisor |

## 1. Objective

- Design an **Azure perimeter site** with its own subnet object whose prefix is **more specific** than the Azure-wide /16, and explain why longest match matters.
- Deploy a **staged RODC** in Azure with a **workload-only PRP** (a service account and a computer account) and a delegated administrator group.
- Join a perimeter server with **offline domain join** (`djoin.exe`) so that it never needs line of sight to a writable DC.
- **Prepopulate** the workload secrets and prove that the web workload survives loss of every writable DC.
- Find and fix **four simultaneous faults** using Azure evidence (effective NSG rules, disk caching) and AD evidence (site mapping, PRP results, replication status), against measurable success criteria.

## 2. Scenario

Corp publishes a partner portal (AZ-WEB1) in an Azure perimeter subnet. Security rules: the web tier may talk
only to a **read-only** DC in the same subnet; no writable DC is reachable from it; a stolen or compromised RODC
must expose only the portal's own secrets. A change last week was "tidy-up work" by three different people —
after it, the portal's app pool fails whenever the HQ link flaps and replication alerts fire. You are the
escalation engineer.

## 3. Required Devices

| Device | Role | Image / SKU | Qty |
|---|---|---|---|
| DC01, AZ-DC1 | Writable DCs (sites HQ and Azure-WEU) | From Lab 06-01-02 | 2 |
| AZ-RODC1 | RODC, read-only DNS, GC — site Azure-DMZ | Windows Server 2025 Azure Edition, Standard_B2s, 16 GiB data disk caching None | 1 |
| AZ-WEB1 | IIS web server, app pool identity `CORP\svc-web` | Windows Server 2025 Azure Edition, Standard_B2s | 1 |
| snet-perimeter + nsg-perimeter | 10.50.3.0/24 in vnet-corp-azure | Azure Virtual Network, NSG | 1 |

**Cost drivers:** five B2s VMs while the lab runs (two from Lab 06-01-02), disks, Run Command (free). Stop AZ-APP1 from
the previous lab if you do not need it. Delete the resource group at the end.

## 4. Topology

```mermaid
flowchart LR
    subgraph HQ["Site HQ — vnet-hq-sim"]
        DC01["DC01 10.0.100.10<br/>RWDC"]
    end
    subgraph AZ["vnet-corp-azure 10.50.0.0/16"]
        subgraph WEU["Site Azure-WEU — subnet object 10.50.0.0/16"]
            AZDC["AZ-DC1 10.50.1.4<br/>RWDC — snet-identity"]
        end
        subgraph DMZ["Site Azure-DMZ — subnet object 10.50.3.0/24 — snet-perimeter, nsg-perimeter"]
            RODC["AZ-RODC1 10.50.3.4<br/>RODC, RO-DNS, GC<br/>PRP allow: svc-web, AZ-WEB1$"]
            WEB["AZ-WEB1 10.50.3.10<br/>IIS, app pool CORP\\svc-web<br/>NIC DNS 10.50.3.4"]
        end
    end
    DC01 <-- "peering, link HQ-Azure" --> AZDC
    AZDC -- "inbound replication only<br/>link Azure-DMZ-Link cost 50, 15 min" --> RODC
    WEB -- "Kerberos/LDAP/DNS" --> RODC
    WEB -. "DENIED by nsg-perimeter (outbound)" .-> AZDC
```

## 5. IP Addressing Table

| Device | Interface | IPv4 (static on Azure NIC) | DNS | AD site |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | VNet: 10.0.100.10, 10.50.1.4 | HQ |
| AZ-DC1 | Ethernet | 10.50.1.4/24 | VNet: 10.50.1.4, 10.0.100.10 | Azure-WEU |
| AZ-RODC1 | Ethernet | 10.50.3.4/24 | VNet: 10.50.1.4, 10.0.100.10 (promotion) | Azure-DMZ |
| AZ-WEB1 | Ethernet | 10.50.3.10/24 | **NIC override: 10.50.3.4 only** | Azure-DMZ |

AD subnet objects: `10.0.100.0/24` → HQ · `10.50.0.0/16` → Azure-WEU · `10.50.3.0/24` → Azure-DMZ (longest match wins for 10.50.3.x).

## 6. VLAN Table

Not applicable — no 802.1Q. Segmentation is by Azure subnet plus NSG: `snet-perimeter` 10.50.3.0/24 with
`nsg-perimeter`, whose outbound rule `Deny-Web-To-RWDC` blocks AZ-WEB1 from both writable DCs.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Deploy-LabAzurePerimeter.ps1](scripts/Deploy-LabAzurePerimeter.ps1) | Admin PC | snet-perimeter, nsg-perimeter, AZ-RODC1 and AZ-WEB1 (NIC DNS override) |
| [scripts/New-LabAzureRodcStaging.ps1](scripts/New-LabAzureRodcStaging.ps1) | DC01 | Site Azure-DMZ, subnet, link, PRP and admin groups, svc-web, staged RODC, djoin blob |
| [scripts/Invoke-LabRodcFaultHunt.ps1](scripts/Invoke-LabRodcFaultHunt.ps1) | Admin PC | Injects or restores faults F1–F4 through ARM and Run Command (read it only after the hunt) |

## 8. Implementation Steps

**Part A — Build (Tasks 1–6)**

**Task 1 — Perimeter network and VMs**

```powershell
.\Deploy-LabAzurePerimeter.ps1 -WhatIf
.\Deploy-LabAzurePerimeter.ps1
```

**Task 2 — AD design and staging (DC01, as Domain Admin)**

```powershell
.\New-LabAzureRodcStaging.ps1 -WhatIf
.\New-LabAzureRodcStaging.ps1
Add-ADGroupMember GG-AZ-RODC-Admins -Members (New-ADUser rodcop -Path 'OU=Perimeter,DC=corp,DC=example,DC=com' -AccountPassword (Read-Host -AsSecureString 'rodcop password') -Enabled $true -PassThru)
```

**Task 3 — Attach the RODC as the delegated operator (AZ-RODC1 through Bastion)**

```powershell
$raw = Get-Disk | Where-Object PartitionStyle -eq 'RAW'
$raw | Initialize-Disk -PartitionStyle GPT -PassThru | New-Partition -DriveLetter F -UseMaximumSize | Format-Volume -FileSystem NTFS -NewFileSystemLabel ADDS
Install-WindowsFeature AD-Domain-Services -IncludeManagementTools
Install-ADDSDomainController -DomainName corp.example.com -UseExistingAccount -Credential (Get-Credential CORP\rodcop) `
    -DatabasePath F:\NTDS -LogPath F:\NTDS -SysvolPath F:\SYSVOL -SafeModeAdministratorPassword (Read-Host -AsSecureString 'DSRM')
```

`rodcop` is not a Domain Admin; it can complete the promotion because its group is the account's `managedBy`.

**Task 4 — Offline domain join of AZ-WEB1**

Copy `C:\Lab\AZ-WEB1.djoin` from DC01 to AZ-WEB1 (Bastion clipboard/file transfer), then on AZ-WEB1:

```powershell
djoin.exe /requestODJ /loadfile C:\Lab\AZ-WEB1.djoin /windowspath $env:SystemRoot /localos
Remove-Item C:\Lab\AZ-WEB1.djoin; Restart-Computer
```

Delete the blob on DC01 too — it contains the computer account's initial password.

**Task 5 — Prepopulate and run the workload**

```powershell
# DC01
Get-ADDomainControllerPasswordReplicationPolicy -Identity AZ-RODC1 -Allowed
Sync-ADObject -Object (Get-ADUser svc-web).DistinguishedName -Source AZ-DC1 -Destination AZ-RODC1 -PasswordOnly
Sync-ADObject -Object (Get-ADComputer AZ-WEB1).DistinguishedName -Source AZ-DC1 -Destination AZ-RODC1 -PasswordOnly
Get-ADDomainControllerPasswordReplicationPolicyUsage -Identity AZ-RODC1 -RevealedAccounts | Select-Object Name
```

On AZ-WEB1 install IIS and run the default site under `CORP\svc-web`:

```powershell
Install-WindowsFeature Web-Server -IncludeManagementTools
Import-Module WebAdministration
$c = Get-Credential CORP\svc-web
Set-ItemProperty IIS:\AppPools\DefaultAppPool -Name processModel -Value @{ userName = $c.UserName; password = $c.GetNetworkCredential().Password; identityType = 3 }
Restart-WebAppPool DefaultAppPool; Invoke-WebRequest http://localhost -UseBasicParsing | Select-Object StatusCode
```

**Task 6 — Prove independence from writable DCs**

Stop both RWDCs (`Stop-AzVM … -Name DC01`, `-Name AZ-DC1`), restart AZ-WEB1 and `Restart-WebAppPool DefaultAppPool`.
The computer starts its secure channel and the app pool logs on with cached secrets. Start both DCs again.

**Part B — Fault hunt (Tasks 7–9)**

**Task 7 — Inject:** `.\Invoke-LabRodcFaultHunt.ps1` (an instructor or a second learner runs it; do not read it).

**Task 8 — Hunt.** Ticket text: *"Portal app pool stops after every HQ link flap; replication alert on AZ-RODC1;
audit flagged the RODC build."* Collect evidence in this order and record each finding:

```powershell
# AZ-WEB1
nltest /dsgetsite; nltest /dsgetdc:corp.example.com /force; klist purge; Get-WinEvent -LogName System -MaxEvents 30 | ? Id -in 5719,3210,5805
# DC01 / AZ-DC1
Get-ADReplicationSubnet -Filter * | Select Name, Site
repadmin /showrepl AZ-RODC1; repadmin /replsummary
Get-ADDomainControllerPasswordReplicationPolicyUsage -Identity AZ-RODC1 -RevealedAccounts | Select Name
Get-ADPrincipalGroupMembership svc-web | Select Name
# Admin PC
Get-AzEffectiveNetworkSecurityGroup -ResourceGroupName rg-lab-azdc-hybrid -NetworkInterfaceName AZ-RODC1-nic |
    Select -Expand EffectiveSecurityRules | ? Access -eq Deny | Select Name, Direction, DestinationPortRange, SourceAddressPrefix
(Get-AzVM -ResourceGroupName rg-lab-azdc-hybrid -Name AZ-RODC1).StorageProfile.DataDisks | Select Lun, Caching
```

**Task 9 — Fix and prove.** Apply the minimum change per fault, then meet every success criterion below.

**Measurable success criteria**

| # | Criterion | Evidence |
|---|---|---|
| S1 | AZ-WEB1 resolves to site Azure-DMZ and DC AZ-RODC1 | `nltest /dsgetsite` = `Azure-DMZ`; `/dsgetdc` = `\\AZ-RODC1…` |
| S2 | Zero replication failures for AZ-RODC1 | `repadmin /replsummary` fails column 0 for AZ-RODC1 |
| S3 | svc-web and AZ-WEB1$ revealed; no privileged account revealed | `…PolicyUsage -RevealedAccounts` |
| S4 | svc-web is in no group of the PRP deny list | `Get-ADPrincipalGroupMembership svc-web` |
| S5 | NTDS data disk caching `None` | `StorageProfile.DataDisks.Caching` |
| S6 | Portal answers 200 with both RWDCs stopped | `Invoke-WebRequest http://localhost` after Task 6 repeated |

## 9. Verification

| Command | What it proves |
|---|---|
| `Get-ADDomainController AZ-RODC1 \| Select IsReadOnly, Site, IsGlobalCatalog` | RODC in Azure-DMZ, GC |
| `Get-ADDomainControllerPasswordReplicationPolicy -Identity AZ-RODC1 -Allowed / -Denied` | Allow list = GG-AZ-DMZ-Allowed (+ default allow group); deny list intact |
| `repadmin /showrepl AZ-RODC1` | Inbound partners only, last attempts successful |
| `Get-AzEffectiveNetworkSecurityGroup … AZ-WEB1-nic` | `Deny-Web-To-RWDC` active; web tier cannot reach RWDCs |
| `nltest /sc_query:corp.example.com` on AZ-WEB1 | Secure channel to `\\AZ-RODC1` |
| Success criteria S1–S6 | The fault hunt is closed |

## 10. Expected Output

Representative output after the fix:

```text
PS C:\> nltest /dsgetdc:corp.example.com /force
           DC: \\AZ-RODC1.corp.example.com
      Address: \\10.50.3.4
     Dom Name: corp.example.com
  Dc Site Name: Azure-DMZ
Our Site Name: Azure-DMZ
        Flags: GC DS LDAP KDC TIMESERV CLOSE_SITE FULL_SECRET ...
The command completed successfully

PS C:\> Get-ADDomainControllerPasswordReplicationPolicyUsage -Identity AZ-RODC1 -RevealedAccounts | Select Name
Name
----
AZ-RODC1
krbtgt_23045
svc-web
AZ-WEB1
```

The flag list lacks `WRITABLE`: the client found a read-only DC. During the hunt (before the fix) `repadmin /showrepl
AZ-RODC1` shows `Last error: 1722 (0x6ba): The RPC server is unavailable` for its inbound partners.

## 11. Troubleshooting Scenarios

Answer key — open only after Task 9.

<details><summary>F1 — Perimeter clients land in site Azure-WEU</summary>

- *Symptoms:* `nltest /dsgetsite` on AZ-WEB1 returns `Azure-WEU`; logons are slow or fail because the site's DC (AZ-DC1) is blocked by `Deny-Web-To-RWDC`; Netlogon events on AZ-WEB1.
- *Evidence:* `Get-ADReplicationSubnet -Filter *` lists only `10.0.100.0/24` and `10.50.0.0/16`.
- *Root cause:* the specific `/24` subnet object was deleted in the "tidy-up"; the `/16` now matches 10.50.3.x.
- *Fix:* `New-ADReplicationSubnet -Name 10.50.3.0/24 -Site Azure-DMZ`; on AZ-WEB1 `nltest /dsgetsite` after `klist purge` and a Netlogon restart.

</details>

<details><summary>F2 — RPC dynamic ports blocked to the RODC</summary>

- *Symptoms:* `repadmin /showrepl AZ-RODC1` error 1722; port 135 works (`Test-NetConnection 10.50.3.4 -Port 135` from AZ-DC1) but replication fails.
- *Evidence:* effective rules on `AZ-RODC1-nic` show `Deny-RPC-Dynamic-To-RODC` (priority 105, 49152–65535) above the allow at 110.
- *Root cause:* NSG rules are evaluated by priority; the deny shadows the AD allow rule. Port 135 alone is not enough — RPC endpoint mapper hands out a dynamic port.
- *Fix:* delete the rule (`Remove-AzNetworkSecurityRuleConfig` + `Set-AzNetworkSecurityGroup`); `repadmin /replicate AZ-RODC1 AZ-DC1 DC=corp,DC=example,DC=com`.

</details>

<details><summary>F3 — svc-web cannot be cached: deny wins</summary>

- *Symptoms:* the app pool fails when RWDCs are down; Event 5021 (WAS) on AZ-WEB1; `svc-web` missing from revealed accounts; `Sync-ADObject -PasswordOnly` fails.
- *Evidence:* `Get-ADPrincipalGroupMembership svc-web` includes **Backup Operators**, which is on the RODC deny list (`msDS-NeverRevealGroup`).
- *Root cause:* someone "fixed" a backup job by giving the service account Backup Operators rights; deny always beats allow in the PRP.
- *Fix:* remove svc-web from Backup Operators (grant the backup right to a dedicated account instead), prepopulate again, recycle the app pool.

</details>

<details><summary>F4 — NTDS disk with write caching</summary>

- *Symptoms:* none at run time — found by the build audit.
- *Evidence:* `StorageProfile.DataDisks[0].Caching` = `ReadWrite`.
- *Root cause:* the disk setting changed after the build; host write cache risks losing acknowledged AD writes after a host failure.
- *Fix:* `Set-AzVMDataDisk -Lun 0 -Caching None | Update-AzVM` in a maintenance window (the disk is briefly detached); `dcdiag /s:AZ-RODC1 /test:services` afterwards.

</details>

## 12. Final Solution

Site Azure-DMZ owns 10.50.3.0/24 (more specific than Azure-WEU's /16) and is linked to Azure-WEU (cost 50, 15 min).
AZ-RODC1 is a staged RODC/GC/read-only DNS server attached by a delegated non-admin operator; its PRP allows only
`GG-AZ-DMZ-Allowed` (svc-web, AZ-WEB1$), both prepopulated. AZ-WEB1 joined offline, uses the RODC as its only DNS
server and DC, and keeps serving with all writable DCs stopped. After the hunt: subnet restored, NSG deny removed,
svc-web out of Backup Operators, disk caching None. Scripts: [Deploy-LabAzurePerimeter.ps1](scripts/Deploy-LabAzurePerimeter.ps1) ·
[New-LabAzureRodcStaging.ps1](scripts/New-LabAzureRodcStaging.ps1) · [Invoke-LabRodcFaultHunt.ps1](scripts/Invoke-LabRodcFaultHunt.ps1).

## 13. Lessons Learned

- Subnet objects use longest-prefix match: a perimeter /24 must exist inside the Azure /16 or perimeter clients join the wrong site.
- An RODC's PRP is only as good as the group memberships behind it: one privileged group membership silently disables caching.
- Offline domain join lets a perimeter server join without a writable DC — treat the blob as a secret.
- NSG troubleshooting starts with **effective** rules on the NIC, not the rule list you remember.
- Build audits (disk caching, public IPs, NIC allocation) catch faults that have no symptoms until the worst day.

> **ملاحظة:** في سياسة PRP يتغلب المنع دائماً؛ إضافة حساب الخدمة إلى Backup Operators تمنع تخزين كلمة مروره على RODC دون أي رسالة واضحة.

### References

- Password Replication Policy usage cmdlet: <https://learn.microsoft.com/powershell/module/activedirectory/get-addomaincontrollerpasswordreplicationpolicyusage>
- djoin command reference: <https://learn.microsoft.com/windows-server/administration/windows-commands/djoin>
- NSG effective rules and priorities: <https://learn.microsoft.com/azure/virtual-network/network-security-group-how-it-works>
- Sync-ADObject: <https://learn.microsoft.com/powershell/module/activedirectory/sync-adobject>

## 14. Cleanup and Reset

1. Remove the faults if the hunt was not finished: `.\Invoke-LabRodcFaultHunt.ps1 -Restore`.
2. To keep Lab 06-01-02 and remove only this lab: demote AZ-RODC1 (`Uninstall-ADDSDomainController -LocalAdministratorPassword (Read-Host -AsSecureString)` as Domain Admin) or delete its account on DC01 and choose to reset revealed passwords; then
   ```powershell
   'AZ-RODC1','AZ-WEB1' | ForEach-Object { Remove-AzVM -ResourceGroupName rg-lab-azdc-hybrid -Name $_ -Force }
   Get-AzResource -ResourceGroupName rg-lab-azdc-hybrid -TagName Lab -TagValue win-lab-06-01-03 | Remove-AzResource -Force
   ```
   (remove the subnet from the VNet before deleting nsg-perimeter), and on DC01 delete OU Perimeter, site Azure-DMZ, its subnet and `Azure-DMZ-Link`.
3. To remove everything: `Remove-AzResourceGroup -Name rg-lab-azdc-hybrid -Force` and purge the Key Vault (Lab 06-01-02 cleanup).
