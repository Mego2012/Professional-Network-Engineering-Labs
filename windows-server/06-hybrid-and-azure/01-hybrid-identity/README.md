# Module 06-01 — Hybrid Identity: Domain Controllers in Azure and Microsoft Entra Integration

**Scope:** Modern — Windows Server 2022/2025 and Microsoft Azure; maps to AZ-802 (Windows Server Administrator Associate).
Entra Connect Sync / Cloud Sync sections are **Supplementary** (they were AZ-800 objectives and are no longer on AZ-802).

An Active Directory forest no longer stops at the datacenter wall. Workloads move to Azure virtual
networks, and they still need Kerberos, LDAP, Group Policy and DNS close to them. This module explains how
to run **AD DS domain controllers on Azure virtual machines** correctly — the platform rules that differ from
Hyper-V (IP assignment, disk caching, VNet DNS, time, backup, administrative access), how Azure fits into the
AD **site topology**, when a **read-only DC** belongs in Azure, and how this differs from the managed
**Microsoft Entra Domain Services**. It closes with the identity-synchronisation picture
(Microsoft Entra Connect Sync and Cloud Sync) that every hybrid administrator meets, labelled as supplementary.

## Learning Objectives

- Explain when to extend a forest into Azure with IaaS domain controllers and when to choose Microsoft Entra Domain Services instead.
- Deploy a domain controller VM in Azure with a **static private IP on the NIC**, DHCP inside Windows, no public IP, and NTDS/SYSVOL on a **data disk with host caching None**.
- Configure **VNet custom DNS** so that domain joins and DC location work, and order DNS servers safely during and after promotion.
- Model Azure as an **AD DS site** with its own subnets and site link, and explain the effect on DC location, replication schedule and egress cost.
- Decide between a writable DC and an **RODC in Azure**, and design its Password Replication Policy.
- Manage DCs in Azure: time hierarchy, VM-GenerationID and backup/restore safety, deallocation and tombstone lifetime, JIT/Bastion access.
- Retrieve credentials for unattended promotion from **Azure Key Vault** with a **managed identity** instead of scripts with passwords.
- Place and **transfer FSMO roles** in a hybrid forest, and move the **time root** together with the PDC emulator.
- Join perimeter servers with **offline domain join** and keep them independent of writable DCs.
- Troubleshoot Azure-hosted DCs: domain join failures, wrong-site authentication, blocked replication ports, caching mistakes.
- (Supplementary) Compare Microsoft Entra Connect Sync and Cloud Sync, and PHS, PTA and federation.

## Exam Mapping

| Track | Objective | Notes |
|---|---|---|
| **AZ-802** 1.1.b | Deploy and manage domain controllers in Azure | Core of this module |
| **AZ-802** 1.1.c / 1.1.d | Deploy RODCs; manage account security on an RODC | RODC in Azure — see also [Module 02-01](../../02-active-directory/01-adds-deployment/README.md) |
| **AZ-802** 1.1.e | Manage and troubleshoot FSMO roles | FSMO placement and PDC/time moves in a hybrid forest — see also [Module 02-04](../../02-active-directory/04-fsmo-and-replication/README.md) |
| **AZ-802** 1.2.b | Configure and manage AD DS sites | Azure as a site — see also [Module 02-04](../../02-active-directory/04-fsmo-and-replication/README.md) |
| Supplementary (AZ-800, retired 2026-09-30) | Implement and manage hybrid identities | Entra Connect Sync, Cloud Sync, sign-in methods; not on AZ-802 — confirm on learn.microsoft.com |

## Key Concepts

### 1. Why put domain controllers in Azure?

| Driver | Explanation |
|---|---|
| Latency and dependency | Workloads moved to Azure authenticate locally instead of across a VPN/ExpressRoute link for every Kerberos ticket and LDAP query |
| Resilience | Identity keeps working for Azure workloads if the datacenter or the hybrid link fails |
| Disaster recovery | An always-running DC in Azure is a live, replicating copy — better than replicating a DC VM with Azure Site Recovery |
| Migration | Lift-and-shift of domain-joined servers needs DCs in the target network |

**IaaS DC vs Microsoft Entra Domain Services (Entra DS)**

| | DC on an Azure VM | Microsoft Entra Domain Services |
|---|---|---|
| Forest | **Your** forest, extended | Separate managed domain, **not** part of your forest |
| Admin rights | Domain/Enterprise Admins as usual | No Domain Admins; `AAD DC Administrators` group with limited rights |
| Identity source | AD replication | One-way sync from Microsoft Entra ID |
| Patching, backup, DC promotion | Your job | Microsoft's job |
| Schema extensions, trusts, custom GPO scope | Full control | Limited (no schema extensions; limited GPO; forest trusts with restrictions) |
| Typical use | Extend the enterprise forest | Legacy LDAP/Kerberos apps in the cloud with no DC management |

### 2. Platform rules for a DC VM

```mermaid
flowchart LR
    subgraph VNET["vnet-corp-azure 10.50.0.0/16 — DNS servers: Custom 10.50.1.4, 10.50.1.5"]
        subgraph SNID["snet-identity 10.50.1.0/24 — NSG: AD ports only from known ranges"]
            DC1["AZ-DC1 — Zone 1<br/>NIC static 10.50.1.4<br/>OS disk: C: (ReadWrite cache)<br/>Data disk: F: cache None -> NTDS, SYSVOL"]
            DC2["AZ-DC2 — Zone 2<br/>NIC static 10.50.1.5"]
        end
        subgraph SNAPP["snet-apps 10.50.2.0/24"]
            APP["AZ-APP1<br/>DHCP from Azure: DNS = 10.50.1.4, 10.50.1.5"]
        end
        BAS["Azure Bastion / JIT<br/>no public IP on DCs"]
    end
    APP -->|"Kerberos 88, LDAP 389, DNS 53"| DC1
    BAS -.->|"RDP over private IP"| DC1
```

| Item | Rule | Why |
|---|---|---|
| IP address | Set the NIC's private IP allocation to **Static** in Azure; leave Windows on **DHCP** | Azure's DHCP always hands out the NIC's IP; a static IP typed inside Windows breaks after redeploy/resize/move |
| Public IP | **None**; administer via Azure Bastion, VPN or JIT access from Defender for Cloud | DCs are Tier 0; RDP/LDAP must never be Internet-facing |
| NSG | Allow AD ports (53, 88, 135, 389/636, 445, 464, 3268/3269, 49152–65535 RPC dynamic, 123 UDP) only from known address ranges | Protect, but don't break replication |
| Disks | NTDS.dit, logs and SYSVOL on a **data disk with host caching = None** (`-DatabasePath`, `-LogPath`, `-SysvolPath`) | AD DS needs write-through to durable storage; the OS disk uses ReadWrite caching by default |
| VNet DNS | VNet **DNS servers = Custom**: the DC IPs (on-premises DC first until the Azure DC is promoted) | Members get DNS by Azure DHCP; Azure-provided DNS (168.63.129.16) has no `_msdcs` records |
| DC DNS forwarders | Azure-provided DNS `168.63.129.16` (or an Azure DNS Private Resolver) as forwarder | Resolve Azure private zones and Internet names |
| Availability | ≥ 2 DCs in different **availability zones** (or an availability set) | Survive a zone failure or host maintenance |
| Time | DCs follow the **domain hierarchy** (`NT5DS`) up to the PDC emulator; only the forest-root PDC uses an external source | Do not let each Azure DC follow the Hyper-V host clock independently |
| Images | Never Sysprep or capture a DC image; build from a marketplace image and promote | Duplicate SIDs/invocation IDs |

**VM-GenerationID.** Azure (like Hyper-V 2012+) exposes the VM-GenerationID counter. A DC stores it in
`msDS-GenerationId` on its computer object; when it changes (VM restored from a snapshot/backup), the DC
resets its **invocation ID** and discards its RID pool, which prevents **USN rollback**. Restoring a DC VM
with Azure Backup is therefore *supported*, but a healthy partner to replicate from is still the best recovery.

**Deallocation.** Stopping (deallocating) a DC VM saves money; the static NIC IP guarantees the same address
on restart. A DC that stays offline longer than the **tombstone lifetime** (180 days by default in forests
created on 2003 SP1 or later) must not be brought back — it would reintroduce deleted objects (lingering objects).

### 3. Azure as an AD DS site

Treat every Azure region/VNet that hosts DCs as an **AD site** with:

- a **subnet object** for each VNet prefix (`10.50.0.0/16` → `Azure-WEU`), so clients find the closest DC through site-specific SRV records;
- a **site link** to the on-premises hub with a cost and interval (e.g. cost 100, 30 min) — inter-site replication is compressed and scheduled, which reduces **egress** traffic (charged when leaving Azure);
- **no** subnet object left uncovered: unmapped clients log Netlogon 5807 events and may authenticate against any DC across the link.

```mermaid
flowchart LR
    HQ["Site HQ<br/>10.0.100.0/24<br/>DC01"] ---|"site link HQ-Azure<br/>cost 100, 30 min"| AZ["Site Azure-WEU<br/>10.50.0.0/16<br/>AZ-DC1 (RWDC), AZ-RODC1"]
```

### 4. Read-only DC in Azure

An RODC in Azure is a good answer when the Azure footprint is considered **less trusted** (a perimeter VNet,
a partner-managed subscription, workloads exposed to the Internet). The RODC holds no secrets except those
allowed by its **Password Replication Policy (PRP)**, replicates **inbound only**, has its own `krbtgt_<n>`
account and can delegate local administration (`-DelegatedAdministratorAccountName`) without Domain Admin rights.

Design rules: put the application's **service accounts and computer accounts** in the RODC's allowed group so
they keep authenticating if the hybrid link fails; keep privileged groups in the deny list (deny wins);
**prepopulate** passwords; remember that an RODC **cannot** serve writes (password changes, DNS dynamic updates
are referred to a writable DC). Applications that write to AD or need a writable DC (many LDAP apps, some
Exchange/SQL scenarios) need an RWDC.

### 5. Unattended promotion without passwords in scripts

In Azure you rarely sit at the console. Options to run promotion commands inside the VM:

| Method | How | Credential handling |
|---|---|---|
| Azure Bastion / JIT RDP | Interactive session | `Read-Host -AsSecureString`, `Get-Credential` |
| **Run Command** (`az vm run-command invoke`) | Pushes a script through the VM agent; no inbound port | The script fetches secrets itself |
| Custom Script Extension / DSC | Template-driven | `protectedSettings` or Key Vault |

The pattern used in the labs: the VM gets a **system-assigned managed identity** with the
**Key Vault Secrets User** role on one vault; the script requests a token from the Instance Metadata Service
(`http://169.254.169.254/metadata/identity/oauth2/token?resource=https://vault.azure.net`) and reads the DSRM and
join secrets at run time. Nothing secret is written to the script, the command line history or the template.

### 6. FSMO placement and time in a hybrid forest

| Role | Scope | Hybrid placement guidance |
|---|---|---|
| Schema master, Domain naming master | Forest | Forest root DC in the main datacenter; touched only during schema/domain changes |
| PDC emulator | Domain | Where most users and the change process live (urgent password replication, lockout processing, GPO editing default, **time root** for the forest root domain) |
| RID master | Domain | Same DC as the PDC emulator (both are domain-wide and lightly loaded) |
| Infrastructure master | Domain | Irrelevant if every DC is a GC (common today); otherwise a non-GC DC |

Rules for Azure: keep the roles where the administrative centre of gravity is; **transfer** (`Move-ADDirectoryServerOperationMasterRole`)
the PDC emulator to an Azure DC only for planned events (datacenter shutdown, migration); **seize** (`-Force`) only
when the holder will never return, and then never bring that DC back. When the PDC emulator of the forest root moves,
the time root moves with it: configure the new holder with an external peer list and `/reliable:yes`, set the old
holder to `/syncfromflags:domhier`, and make sure no DC follows the VM IC (host) time provider.

```mermaid
flowchart TD
    NTP["External NTP peers"] --> PDC["Forest root PDC emulator<br/>/reliable:yes"]
    PDC --> DC["Other DCs of the forest root<br/>NT5DS (domhier)"]
    DC --> MEM["Members and clients<br/>NT5DS"]
    PDC --> CHILD["PDC emulators of child domains"]
    HOST["Hyper-V / Azure host clock<br/>VMICTimeProvider"] -. "disabled on DCs" .-x PDC
```

**Offline domain join** (`djoin /provision` on a DC, `djoin /requestODJ` on the server) joins a perimeter server
without line of sight to a writable DC; combined with an RODC whose PRP allows that computer account, the server
never talks to a writable DC. The blob contains the computer's password and must be handled as a secret.

### 7. Hybrid identity synchronisation (Supplementary — not on AZ-802)

| | Microsoft Entra Connect Sync | Microsoft Entra Cloud Sync |
|---|---|---|
| Engine | Full application on a member server (SQL LocalDB by default) | Lightweight provisioning agent; configuration in the cloud |
| High availability | One active server + a **staging-mode** server | Several active agents |
| Disconnected forests (M&A) | The server must reach every forest | Agent per forest — well suited |
| Advanced rules | Custom sync rules, device writeback, etc. | Common scenarios; check the comparison table |
| Management | Wizard, Synchronization Service Manager, `ADSync` module | Microsoft Entra admin center |

Sign-in methods: **Password hash synchronisation** (a hash of the hash is synced; simplest and most resilient),
**pass-through authentication** (on-premises agents validate passwords; outbound connections only) and
**federation** (AD FS; most complex). Seamless SSO creates the `AZUREADSSOACC` computer account. Both
sync servers and AD FS are **Tier 0** assets, like DCs. Detailed coverage: the
[Arabic AZ-802 book, legacy part L1.8](../../../books/ar/az-802/L1-legacy-windows-server-topics.md).

## Configuration Reference

```bash
# Azure CLI — DC VM: no public IP, static private IP, data disk with caching None
az vm create --resource-group rg-lab-azdc --name AZ-DC1 \
  --image MicrosoftWindowsServer:WindowsServer:2025-datacenter-azure-edition:latest \
  --size Standard_B2s --zone 1 --vnet-name vnet-corp-azure --subnet snet-identity \
  --private-ip-address 10.50.1.4 --public-ip-address "" --nsg "" \
  --data-disk-sizes-gb 16 --data-disk-caching None --admin-username azadmin   # password prompted

# Static allocation on the NIC (az vm create with --private-ip-address already sets Static)
az network nic ip-config show -g rg-lab-azdc --nic-name AZ-DC1VMNic -n ipconfigAZ-DC1 --query privateIPAllocationMethod

# VNet DNS = custom (on-premises DC first during promotion, Azure DCs first afterwards)
az network vnet update -g rg-lab-azdc -n vnet-corp-azure --dns-servers 10.50.1.4 10.50.1.5

# Disk caching of the data disk (LUN 0)
az vm show -g rg-lab-azdc -n AZ-DC1 --query "storageProfile.dataDisks[].{lun:lun,caching:caching}"
```

```powershell
# AD site for Azure (on any writable DC)
New-ADReplicationSite -Name Azure-WEU
New-ADReplicationSubnet -Name 10.50.0.0/16 -Site Azure-WEU -Location 'Azure West Europe'
New-ADReplicationSiteLink -Name HQ-Azure -SitesIncluded HQ, Azure-WEU -Cost 100 -ReplicationFrequencyInMinutes 30 -InterSiteTransportProtocol IP

# Inside the VM: data disk, then promotion onto F:
Get-Disk | Where-Object PartitionStyle -eq 'RAW' | Initialize-Disk -PartitionStyle GPT -PassThru |
    New-Partition -DriveLetter F -UseMaximumSize | Format-Volume -FileSystem NTFS -NewFileSystemLabel ADDS
Install-ADDSDomainController -DomainName corp.example.com -SiteName Azure-WEU -InstallDns `
    -DatabasePath F:\NTDS -LogPath F:\NTDS -SysvolPath F:\SYSVOL `
    -Credential (Get-Credential CORP\Administrator) -SafeModeAdministratorPassword (Read-Host -AsSecureString 'DSRM')

# RODC account staged for Azure with a dedicated PRP group
Add-ADDSReadOnlyDomainControllerAccount -DomainControllerAccountName AZ-RODC1 -DomainName corp.example.com `
    -SiteName Azure-WEU -AllowPasswordReplicationAccountName GG-AZ-RODC-Allowed -DelegatedAdministratorAccountName GG-AZ-RODC-Admins
```

## Verification Commands

| Command | Look for |
|---|---|
| `az vm show -g <rg> -n AZ-DC1 --query storageProfile.dataDisks[].caching` | `None` for the NTDS disk |
| `az network vnet show -g <rg> -n <vnet> --query dhcpOptions.dnsServers` | DC IPs, not empty (empty = Azure-provided DNS) |
| `Get-NetIPConfiguration` (inside the VM) | `DHCP Enabled`, IP equals the NIC's static Azure IP |
| `Get-ADDomainController AZ-DC1 \| Select Site, IsGlobalCatalog, IsReadOnly` | Site `Azure-WEU` |
| `Get-ItemProperty HKLM:\SYSTEM\CurrentControlSet\Services\NTDS\Parameters` | `DSA Database file` on `F:\NTDS` |
| `nltest /dsgetsite` and `nltest /dsgetdc:corp.example.com` on an Azure member | Site `Azure-WEU`, DC `AZ-DC1` |
| `repadmin /showrepl AZ-DC1`, `repadmin /replsummary` | No failures; inter-site partner via the site link |
| `w32tm /query /source` on AZ-DC1 | A domain DC (e.g. `DC01.corp.example.com`), not `VM IC Time Synchronization Provider` |
| `Get-ADComputer AZ-DC1 -Properties msDS-GenerationId` | Value present: VM-GenerationID is exposed |

## Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Domain join of an Azure VM fails: *domain could not be contacted* | VNet DNS still Azure-provided, or VM not renewed after change | `ipconfig /all`; set VNet custom DNS; `ipconfig /renew` or restart the VM |
| DC loses connectivity after resize/redeploy | Static IP configured inside Windows | Return Windows to DHCP; static allocation on the NIC |
| Azure clients authenticate against HQ DCs | Subnet object missing or mapped to wrong site | `nltest /dsgetsite`; netlogon.log `NO_CLIENT_SITE`; fix `New-ADReplicationSubnet` |
| `repadmin` error 1722 *RPC server unavailable* between HQ and Azure | NSG/firewall blocks RPC dynamic ports or 135 | `Test-NetConnection -Port 135`; NSG effective rules `az network nic list-effective-nsg` |
| Event 1539/2095 or database warnings after host maintenance | NTDS on a disk with write caching | Move to a caching-None data disk (`ntdsutil files move`) or rebuild the DC |
| Kerberos errors (KRB_AP_ERR_SKEW) on Azure DC | DC uses VM IC time provider | `w32tm /config /syncfromflags:domhier /update`; disable VMICTimeProvider for DCs |
| Branch/app accounts cannot log on through Azure RODC when link down | Not in PRP allowed group, member of a denied group, or not cached | `Get-ADDomainControllerPasswordReplicationPolicyUsage -RevealedAccounts`; `Get-ADPrincipalGroupMembership`; prepopulate |
| Perimeter clients report the Azure-wide site | The perimeter /24 subnet object is missing, so the /16 matches | `nltest /dsgetsite`; recreate the more specific subnet |
| PDC transfer to Azure fails | Current holder offline or replication behind | Start the holder, `repadmin /replsummary`, transfer; seize only for permanent loss |

## Knowledge Check

**Q1.** Where do you configure the static IP of a DC that runs on an Azure VM?

<details><summary>Answer</summary>

On the Azure NIC IP configuration (private IP allocation **Static**). Inside Windows the adapter stays on DHCP; Azure's DHCP always delivers the NIC's address.

</details>

**Q2.** Why must NTDS.dit and SYSVOL go on a data disk with host caching None?

<details><summary>Answer</summary>

AD DS relies on writes reaching durable storage (write-through). Host write caching (the OS disk default is ReadWrite) can acknowledge writes that are not yet persisted, risking database corruption after a host event.

</details>

**Q3.** New Azure VMs cannot join `corp.example.com` although AZ-DC1 is healthy. What is the most likely VNet setting at fault?

<details><summary>Answer</summary>

The VNet DNS servers are still **Default (Azure-provided)**, so clients cannot resolve `_ldap._tcp.dc._msdcs.corp.example.com`. Set custom DNS servers to the DC IPs and renew the clients' leases.

</details>

**Q4.** Name two benefits of modelling the Azure VNet as its own AD site.

<details><summary>Answer</summary>

Clients in Azure find Azure DCs through site-specific SRV records (local authentication), and replication between HQ and Azure becomes scheduled, compressed inter-site replication, reducing traffic and egress cost.

</details>

**Q5.** A team needs LDAP and Kerberos for a legacy app in Azure and refuses to patch DCs. Which service fits, and what do they lose?

<details><summary>Answer</summary>

Microsoft Entra Domain Services. They lose Domain/Enterprise Admin rights, schema extensions and the fact that it is their own forest — it is a separate managed domain synchronised one-way from Entra ID.

</details>

**Q6.** Why is restoring a DC VM from Azure Backup safe from USN rollback?

<details><summary>Answer</summary>

Azure exposes VM-GenerationID. When the restored DC sees a different value than the one in `msDS-GenerationId`, it resets its invocation ID and discards the RID pool, so partners treat it as a new replica and no USN rollback occurs.

</details>

**Q7.** When would you place an RODC rather than a writable DC in Azure, and which accounts belong in its allowed PRP group?

<details><summary>Answer</summary>

When the Azure network is less trusted (perimeter VNet, Internet-facing workloads, partner-run subscription). The allowed group should contain the application's service accounts, computer accounts and the users that must authenticate there; privileged groups stay denied.

</details>

**Q8.** How can a promotion script running through Run Command obtain the DSRM password without it appearing in the script?

<details><summary>Answer</summary>

Store it as a Key Vault secret, give the VM a system-assigned managed identity with **Key Vault Secrets User** on that vault, and let the script request a token from IMDS and read the secret at run time.

</details>

**Q9.** (Supplementary) Your company acquires another company with a separate, unconnected forest. Which sync tool fits better and why?

<details><summary>Answer</summary>

Microsoft Entra Cloud Sync: a lightweight agent can be installed in each disconnected forest, whereas Connect Sync requires one server that can reach all forests.

</details>

**Q10.** What happens if you power on an Azure DC that was deallocated for longer than the tombstone lifetime?

<details><summary>Answer</summary>

It may reintroduce objects deleted elsewhere (lingering objects) and replication with strict consistency stops. Such a DC must not be reconnected; remove it with metadata cleanup and promote a new one.

</details>

**Q11.** HQ will be powered off for a day. Which FSMO role do you move to the Azure DC, with which cmdlet, and what else must change?

<details><summary>Answer</summary>

The PDC emulator (and usually the RID master with it), transferred with `Move-ADDirectoryServerOperationMasterRole -Identity AZ-DC1 -OperationMasterRole PDCEmulator,RIDMaster`. Because the forest-root PDC emulator is the time root, configure the Azure DC as the reliable source with external peers and set the HQ DC to follow the domain hierarchy; move both back after maintenance.

</details>

## Labs

| Lab | Level | Purpose |
|---|---|---|
| [win-lab-06-01-01-azure-dc-foundation](labs/win-lab-06-01-01-azure-dc-foundation/README.md) | 1 Fundamentals | Build a DC VM in Azure the supported way (static NIC IP, data disk with caching None, no public IP, VNet custom DNS), promote it and join a member through VNet DNS |
| [win-lab-06-01-02-hq-to-azure-dc-extension](labs/win-lab-06-01-02-hq-to-azure-dc-extension/README.md) | 2 Intermediate | Extend a simulated on-premises forest into Azure: peering, Azure AD site/subnet/site link, unattended promotion with Key Vault and a managed identity, FSMO placement with a PDC emulator transfer and back, time hierarchy, and a domain-join ticket |
| [win-lab-06-01-03-azure-rodc-and-site-fault-hunt](labs/win-lab-06-01-03-azure-rodc-and-site-fault-hunt/README.md) | 3 Advanced | Staged RODC in an Azure perimeter site with a workload PRP and offline domain join, then a multi-fault hunt: wrong subnet mapping, blocked RPC ports, a PRP-denied service account and a disk-caching audit |

Previous: [Module 05-05 — Backup and Disaster Recovery](../../05-security-and-troubleshooting/05-backup-and-disaster-recovery/README.md) · Next: [Module 06-02 — Azure Arc and Hybrid Management](../02-azure-arc-and-hybrid-management/README.md).

### References

- Deploy AD DS in an Azure virtual network: <https://learn.microsoft.com/azure/architecture/example-scenario/identity/adds-extend-domain>
- Safe virtualisation of AD DS (VM-GenerationID): <https://learn.microsoft.com/windows-server/identity/ad-ds/get-started/virtual-dc/virtualized-domain-controller-architecture>
- Azure VM disk caching: <https://learn.microsoft.com/azure/virtual-machines/premium-storage-performance#disk-caching>
- Name resolution for Azure VMs (custom DNS): <https://learn.microsoft.com/azure/virtual-network/virtual-networks-name-resolution-for-vms-and-role-instances>
- Microsoft Entra Domain Services overview: <https://learn.microsoft.com/entra/identity/domain-services/overview>
- Key Vault access from a VM with a managed identity: <https://learn.microsoft.com/entra/identity/managed-identities-azure-resources/tutorial-windows-vm-access-nonaad>
- Microsoft Entra Cloud Sync vs Connect Sync: <https://learn.microsoft.com/entra/identity/hybrid/cloud-sync/what-is-cloud-sync>
- Arabic AZ-802 book, topic 1.1.b: [01-ad-ds.md](../../../books/ar/az-802/01-ad-ds.md)

## ملخص بالعربية

وحدة التحكم بالمجال في Azure هي DC عادية تماماً في غابتك، لكنها تعمل على منصة مختلفة، فتتغير قواعد
الشبكة والأقراص والتوقيت والوصول الإداري. العنوان الثابت يُضبط على بطاقة الشبكة في Azure (Static) ويبقى
Windows على DHCP، ولا يُعطى الجهاز عنواناً عاماً، ويتم الوصول عبر Azure Bastion أو VPN أو JIT. تُوضع قاعدة
`NTDS.dit` وسجلاتها و`SYSVOL` على قرص بيانات منفصل إعداد التخزين المؤقت فيه **None** لأن AD يحتاج كتابة
مضمونة. ويُضبط DNS للشبكة الافتراضية على Custom بعناوين الـ DCs حتى تنجح عمليات الانضمام، وتُستخدم خدمة
DNS الخاصة بـ Azure (168.63.129.16) محوِّلاً فقط. نعامل الشبكة في Azure موقعاً مستقلاً في AD بشبكة فرعية
ورابط موقع، ليجد العملاء أقرب DC ويُجدول النسخ ويقل حجم الحركة الخارجة المدفوعة. ويدعم Azure معرّف
VM-GenerationID فتكون استعادة DC من النسخ الاحتياطي آمنة من تراجع USN، لكن DC متوقفة أطول من عمر الشاهد
لا تعود إلى الشبكة. وعندما تكون بيئة Azure أقل ثقة نضع فيها RODC بسياسة تخزين كلمات مرور تسمح بحسابات
التطبيق فقط. وللترقية دون كتابة كلمات مرور في السكربتات نخزن الأسرار في Key Vault ونقرأها بهوية مُدارة.
أما Entra Domain Services فهي مجال مُدار منفصل وليست امتداداً لغابتك، وأما Entra Connect Sync وCloud Sync
فمادة تكميلية خرجت من AZ-802 وبقيت مهمة في العمل اليومي.
