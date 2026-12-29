# Module 02-01 — Active Directory Domain Services Deployment

**Scope:** Modern — Windows Server 2022/2025; maps to AZ-802 (Windows Server Administrator Associate). Legacy MCSA mapping: 70-742 (Identity with Windows Server 2016 — retired 2021-01-31).

Active Directory Domain Services (AD DS) is the identity backbone of almost every
Windows network: authentication (Kerberos/NTLM), authorisation (groups), policy
(Group Policy) and service location (DNS SRV records). This module explains the
logical and physical structure of AD and how to deploy it correctly with
PowerShell — the first forest, additional DCs, read-only DCs and global catalogs.

## Learning Objectives

- Describe the AD logical structure (forest, tree, domain, OU) and physical structure (DCs, sites, subnets) and the directory partitions each DC holds.
- Choose forest and domain functional levels, including the new Windows Server 2025 level, and explain what raising them enables.
- Prepare a server for promotion (static IP, name, DNS client, time) and promote it with `Install-ADDSForest` and `Install-ADDSDomainController`.
- Deploy a Read-Only Domain Controller (RODC), including staged installation and a Password Replication Policy.
- Decide where to place global catalog servers and explain the infrastructure master/GC interaction.
- Verify a new deployment with `dcdiag`, `repadmin`, `Get-ADDomainController` and DNS SRV queries, and demote a DC cleanly.
- Explain how on-premises AD connects to Microsoft Entra ID (hybrid identity) and which pieces are legacy.

## Exam Mapping

| Track | Objective area | Notes |
|---|---|---|
| **Modern — AZ-802** | *Deploy and manage AD DS in on-premises and cloud environments* — deploy and manage AD DS domain controllers; configure and manage multi-site, multi-domain and multi-forest environments; manage hybrid identities (Microsoft Entra Connect / Cloud Sync) | AZ-802 replaced AZ-800/AZ-801 on 2026-09-30; wording follows the AZ-800 outline it absorbed — **confirm on learn.microsoft.com**. |
| **Legacy — MCSA 70-742** (retired 2021-01-31) | *Install and configure AD DS* — install and configure domain controllers (forest/domain install, upgrade, RODC, IFM, GC, DC cloning) | `dcpromo.exe` and `adprep` run manually are legacy (2008 R2 era); `Install-ADDS*` runs adprep automatically. |

> **Hybrid naming update:** Azure AD → **Microsoft Entra ID**; Azure AD Connect →
> **Microsoft Entra Connect Sync**; Azure AD Connect cloud provisioning →
> **Microsoft Entra Cloud Sync**. AD FS still exists but Microsoft recommends
> password hash sync or pass-through authentication for new deployments.

## Key Concepts

### 1. Logical structure

| Component | Definition | Boundary of |
|---|---|---|
| **Forest** | One or more domain trees sharing a schema, configuration partition and global catalog; the first domain is the *forest root* | **Security** boundary, schema, configuration |
| **Tree** | Domains sharing a contiguous DNS namespace (`corp.example.com`, `emea.corp.example.com`) | Namespace |
| **Domain** | Partition of the directory with its own DCs, password policy (default), and administrators | Replication of the domain partition, administration |
| **OU** | Container inside a domain for delegation and GPO linking | Delegation, Group Policy ([Module 02-02](../02-ous-users-and-groups/README.md)) |

The domain is **not** a security boundary: an administrator of any domain in a
forest can ultimately compromise the whole forest. If two business units must be
isolated, use separate forests and trusts
([Module 02-05](../05-trusts-and-dns-integration/README.md)).

### 2. Directory partitions (naming contexts)

| Partition | DN (lab) | Replicated to |
|---|---|---|
| Schema | `CN=Schema,CN=Configuration,DC=corp,DC=example,DC=com` | Every DC in the forest |
| Configuration | `CN=Configuration,DC=corp,DC=example,DC=com` | Every DC in the forest (sites, services, partitions) |
| Domain | `DC=corp,DC=example,DC=com` | Every DC of that domain (full writable copy; RODC read-only) |
| Application: DomainDnsZones | `DC=DomainDnsZones,DC=corp,DC=example,DC=com` | DCs running DNS in the domain |
| Application: ForestDnsZones | `DC=ForestDnsZones,DC=corp,DC=example,DC=com` | DCs running DNS in the forest (`_msdcs` zone) |
| Global catalog (partial attribute set) | read-only partial replica of every other domain | GC servers |

### 3. Functional levels

Functional levels determine which features are available; they do **not** have to
match the OS version of the DCs, but every DC must run at least that OS.

| Level (`-ForestMode`/`-DomainMode` value) | Minimum DC OS | Notable features enabled |
|---|---|---|
| Windows Server 2008 R2 (`Win2008R2`) | 2008 R2 | AD Recycle Bin (forest), managed service accounts |
| Windows Server 2012 (`Win2012`) | 2012 | KDC support for claims/compound auth (Dynamic Access Control), gMSA requires 2012 DCs for KDS |
| Windows Server 2012 R2 (`Win2012R2`) | 2012 R2 | Protected Users group protections on DCs, authentication policies and silos |
| Windows Server 2016 (`WinThreshold`) | 2016 | Privileged Access Management (time-bound group membership, forest level), automatic NTLM secret rolling for smart-card-only users |
| **Windows Server 2025** (`Win2025`) | **2025** | Optional 32k database page size (forest-wide opt-in, irreversible), improved scalability; requires all DCs on 2025 |

There is no 2019 or 2022 functional level. New forests built on 2022 use
`WinThreshold` (2016). Since Windows Server 2025 the minimum level for a **new**
forest is 2016, and 2008/2008 R2 levels cannot be used for new DCs. Raising a
level is one-way (except some downgrades down to 2008 R2 before Recycle Bin is
enabled) — raise with `Set-ADForestMode` / `Set-ADDomainMode` after all old DCs
are gone.

### 4. Domain controller roles and placement

```mermaid
flowchart TB
    subgraph HQ["Site HQ — 10.0.100.0/24"]
        DC01["DC01<br/>RWDC, GC, DNS<br/>all 5 FSMO roles"]
        DC02["DC02<br/>RWDC, GC, DNS"]
    end
    subgraph BR1["Site BR1 — 10.1.100.0/24 (weak physical security)"]
        RODC1["BR1-RODC1<br/>RODC, GC, DNS (read-only zones)<br/>caches only BR1 staff passwords"]
    end
    DC01 <-->|"intra-site RPC replication<br/>change notification ~15 s"| DC02
    DC02 -->|"inbound-only replication<br/>site link HQ-BR1"| RODC1
```

- **Global catalog (GC)**: holds a partial replica of every object in the forest; required for logons (universal group membership expansion, UPN logons) and Exchange. In a **single-domain forest, make every DC a GC** — there is no downside. In multi-domain forests, GCs everywhere is also current guidance, which also removes the infrastructure master placement issue.
- **Universal Group Membership Caching** (site setting) is an alternative for a site without a GC.
- **RODC**: holds a read-only copy of the domain partition, no secrets by default, one-way replication, read-only DNS zones (clients get referred to a writable DC for updates), and *administrator role separation* (a local admin of the RODC who is not a domain admin). Controlled by the **Password Replication Policy**: `Allowed RODC Password Replication Group` / `Denied RODC Password Replication Group` plus per-RODC `msDS-RevealOnDemandGroup` / `msDS-NeverRevealGroup`.
- **Staged RODC**: a Domain Admin pre-creates the RODC account (`Add-ADDSReadOnlyDomainControllerAccount`), delegating the installation to a branch technician who attaches the server with `Install-ADDSDomainController -UseExistingAccount`.

### 5. Promotion workflow

```mermaid
sequenceDiagram
    participant S as New server
    participant DNS as DNS (existing DC)
    participant DC as Source DC
    S->>S: Static IP, name, time zone, patches
    S->>S: Install-WindowsFeature AD-Domain-Services -IncludeManagementTools
    S->>S: Test-ADDSDomainControllerInstallation (prereqs)
    S->>DNS: Locate DC via _ldap._tcp.dc._msdcs.corp.example.com
    S->>DC: Authenticate with Domain Admin credential
    DC-->>S: Schema, Configuration, Domain replicas (or IFM media)
    S->>S: Register SRV / A records (Netlogon), create NTDS Settings, start SYSVOL DFSR
    S->>S: Reboot as domain controller
```

Pre-promotion checklist:

1. **Static IP** and a final **computer name** (renaming a DC later is possible with `netdom computername` but awkward).
2. **DNS client** points at an existing AD DNS server (for an additional DC) or at itself/loopback after the first DC is promoted. **Never** point a DC at an ISP or public resolver — put those in **forwarders** instead.
3. Correct **time**: Kerberos tolerates 5 minutes of skew by default.
4. Separate volumes for NTDS database/logs on large deployments (not needed in labs); avoid write-caching disks.
5. A **DSRM** (Directory Services Restore Mode) password, provided as a SecureString — it is the local administrator password for offline repairs.

**Install From Media (IFM)**: `ntdsutil "activate instance ntds" ifm "create sysvol full C:\IFM" quit quit`
on an existing DC produces media for `Install-ADDSDomainController -InstallationMediaPath C:\IFM`,
which avoids replicating the whole database over a slow WAN.

**Virtual DC cloning** (2012+): add a virtualised DC to *Cloneable Domain Controllers*,
run `New-ADDCCloneConfigFile`, export/import the VM. Hypervisor support for
VM-GenerationID is required (Hyper-V, VMware, current KVM).

### 6. Demotion and cleanup

- Graceful: `Uninstall-ADDSDomainController -Credential (Get-Credential)`; use `-LastDomainControllerInDomain` to remove a domain, `-DemoteOperationMasterRole` if it still holds FSMO roles (better: transfer them first).
- Forced (DC is dead): `Uninstall-ADDSDomainController -ForceRemoval` on the box if it boots, then **metadata cleanup** — deleting the computer object in *Active Directory Users and Computers* or the NTDS Settings object in *Sites and Services* on 2008+ performs cleanup automatically; `ntdsutil metadata cleanup` is the CLI path. Remove stale DNS records and seize roles the dead DC held ([Module 02-04](../04-fsmo-and-replication/README.md)).

### 7. Hybrid identity (where AD DS meets the cloud)

| Component | Current name | Purpose |
|---|---|---|
| Directory sync | **Microsoft Entra Connect Sync** (heavyweight, on a member server) or **Microsoft Entra Cloud Sync** (lightweight agents) | Synchronise users/groups/devices from AD DS to Entra ID |
| Authentication | Password hash sync (recommended), pass-through authentication, or federation with AD FS | How cloud sign-ins are validated |
| Managed AD in Azure | **Microsoft Entra Domain Services** | Managed domain for lift-and-shift apps; not an extension of your forest |
| DCs in Azure IaaS | Regular DCs in an Azure VNet as another AD site | Site resilience, close to cloud workloads |

## Configuration Reference

```powershell
# --- First DC of a new forest ---
Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools
$dsrm = Read-Host -Prompt 'DSRM password' -AsSecureString
Test-ADDSForestInstallation -DomainName corp.example.com -DomainNetbiosName CORP -SafeModeAdministratorPassword $dsrm
Install-ADDSForest -DomainName corp.example.com -DomainNetbiosName CORP `
    -ForestMode WinThreshold -DomainMode WinThreshold -InstallDns `
    -DatabasePath C:\Windows\NTDS -LogPath C:\Windows\NTDS -SysvolPath C:\Windows\SYSVOL `
    -SafeModeAdministratorPassword $dsrm -WhatIf

# --- Additional writable DC with GC and DNS ---
Install-ADDSDomainController -DomainName corp.example.com -Credential (Get-Credential CORP\Administrator) `
    -SiteName Default-First-Site-Name -InstallDns -ReplicationSourceDC dc01.corp.example.com `
    -SafeModeAdministratorPassword $dsrm -WhatIf

# --- RODC, staged ---
Add-ADDSReadOnlyDomainControllerAccount -DomainControllerAccountName BR1-RODC1 -DomainName corp.example.com `
    -SiteName BR1 -DelegatedAdministratorAccountName 'CORP\GG-BR1-RODC-Admins' `
    -AllowPasswordReplicationAccountName 'CORP\GG-BR1-Staff'
# later, on the branch server:
Install-ADDSDomainController -DomainName corp.example.com -UseExistingAccount -Credential (Get-Credential) `
    -SafeModeAdministratorPassword $dsrm

# --- GC toggle (on the NTDS Settings object) ---
Set-ADObject -Identity (Get-ADDomainController DC02).NTDSSettingsObjectDN -Replace @{ options = 1 }   # 1 = IS_GC

# --- Functional levels ---
Get-ADForest | Select-Object ForestMode
Set-ADDomainMode -Identity corp.example.com -DomainMode WinThreshold
Set-ADForestMode -Identity corp.example.com -ForestMode WinThreshold

# --- Demote ---
Uninstall-ADDSDomainController -Credential (Get-Credential) -DemoteOperationMasterRole -WhatIf
```

## Verification Commands

| Command | What to look for |
|---|---|
| `Get-ADDomainController -Filter * \| ft Name, IPv4Address, Site, IsGlobalCatalog, IsReadOnly, OperatingSystem` | All DCs, sites, GC and RODC flags |
| `Get-ADForest \| fl ForestMode, RootDomain, SchemaMaster, GlobalCatalogs, Sites` | Expected functional level and GC list |
| `dcdiag /v /c /e` (or `dcdiag /test:dns /v`) | All tests *passed*; DNS test validates SRV records and forwarders |
| `repadmin /replsummary` | 0 fails, small largest delta |
| `repadmin /showrepl DC02` | Inbound partners and "Last attempt … was successful" for every partition |
| `Resolve-DnsName -Type SRV _ldap._tcp.dc._msdcs.corp.example.com` | One SRV record per DC |
| `nltest /dsgetdc:corp.example.com /force` | DC locator finds a DC in the client's site, flags GC, KDC, TIMESERV |
| `Get-SmbShare -Name SYSVOL, NETLOGON` | SYSVOL is shared (initial DFSR sync done) |
| `Get-Service NTDS, DNS, Netlogon, KDC, DFSR` | All running |

## Troubleshooting

```mermaid
flowchart TD
    A[Promotion fails or new DC unhealthy] --> B{Can the server resolve<br/>_ldap._tcp.dc._msdcs.corp.example.com?}
    B -- no --> C[DNS client points to wrong server<br/>Fix Set-DnsClientServerAddress]
    B -- yes --> D{Time within 5 min?}
    D -- no --> E[w32tm /resync, check PDC time source]
    D -- yes --> F{Ports reachable?<br/>53, 88, 135, 389, 445, 464, 636, 3268, 49152-65535}
    F -- no --> G[Firewall between DCs]
    F -- yes --> H[dcpromo.log / dcpromoui.log<br/>%windir%\debug]
```

| Symptom | Likely cause | Diagnose | Fix |
|---|---|---|---|
| "An Active Directory domain controller for the domain could not be contacted" when promoting | DNS client points at a public/ISP resolver or wrong IP | `ipconfig /all`, `nslookup -type=srv _ldap._tcp.dc._msdcs.corp.example.com` | Point DNS at an existing DC |
| Netlogon event 5774/5781, missing SRV records | DC's DNS client uses a non-AD resolver, or dynamic updates disabled | `dcdiag /test:registerindns /dnsdomain:corp.example.com` | Fix DNS client; `ipconfig /registerdns`; `Restart-Service Netlogon` |
| SYSVOL/NETLOGON not shared on new DC | DFSR initial sync not complete or blocked | `Get-WinEvent -LogName 'DFS Replication' -MaxEvents 20`, `dfsrdiag replicationstate` | Fix connectivity; wait for event 4604 |
| Kerberos errors (KRB_AP_ERR_SKEW) | Clock skew > 5 min | `w32tm /stripchart /computer:dc01` | Fix time hierarchy (PDC emulator → external source) |
| Promotion of 2025 DC fails "forest functional level" | Forest still at 2008/2008 R2 | `(Get-ADForest).ForestMode` | Raise to at least 2016 after retiring old DCs |
| DSRM logon impossible | DSRM password unknown | — | `ntdsutil "set dsrm password" "reset password on server null"` |

## Knowledge Check

**Q1.** Which AD component is the security boundary, and why is the domain not one?

<details><summary>Answer</summary>

The forest. All domains share the schema and configuration partitions and transitive trust; a domain administrator can compromise forest-level objects (e.g., via the configuration partition or a DC), so true isolation requires a separate forest.

</details>

**Q2.** You are building a new forest on Windows Server 2022 DCs. Which value do you pass to `-ForestMode` to get the highest available level?

<details><summary>Answer</summary>

`WinThreshold` (Windows Server 2016). There is no 2019/2022 functional level; `Win2025` requires all DCs to run Windows Server 2025.

</details>

**Q3.** What should the DNS client settings be on the second DC of a domain?

<details><summary>Answer</summary>

Preferred DNS: another DC (e.g., DC01, 10.0.100.10); alternate: its own loopback 127.0.0.1 (or own IP). Never a public resolver — those belong in DNS server forwarders.

</details>

**Q4.** In a single-domain forest, which DCs should be global catalogs?

<details><summary>Answer</summary>

All of them. There is no replication cost (every DC already holds the only domain), and GCs are needed for logon and universal group lookups.

</details>

**Q5.** Name three properties that make an RODC suitable for a branch office with poor physical security.

<details><summary>Answer</summary>

Read-only database and one-way replication; no cached passwords except those allowed by the Password Replication Policy; read-only DNS; administrator role separation (local admin without domain rights). A stolen RODC exposes only cached accounts, which can be reset.

</details>

**Q6.** What is IFM and when would you use it?

<details><summary>Answer</summary>

Install From Media: a copy of the AD database (and optionally SYSVOL) created with `ntdsutil ifm` on an existing DC, used with `Install-ADDSDomainController -InstallationMediaPath` so the new DC does not have to replicate the entire database over a slow WAN link.

</details>

**Q7.** Which password does `-SafeModeAdministratorPassword` set and when is it used?

<details><summary>Answer</summary>

The Directory Services Restore Mode (DSRM) administrator password — the local SAM account used to log on when the DC is booted into DSRM for authoritative restores or offline database maintenance.

</details>

**Q8.** A DC died and will not return. What two cleanup tasks are mandatory?

<details><summary>Answer</summary>

Metadata cleanup (delete the DC's computer/NTDS Settings object — ADUC/ADSS on 2008+ does it automatically — or `ntdsutil metadata cleanup`) and seizing any FSMO roles it held. Also remove stale DNS records and check it isn't still referenced as a replication partner or DNS name server.

</details>

**Q9.** What is the current name of Azure AD Connect, and what lighter-weight alternative exists?

<details><summary>Answer</summary>

Microsoft Entra Connect Sync; the lighter alternative is Microsoft Entra Cloud Sync (provisioning agents managed from the cloud).

</details>

## Labs

| Lab | Level | Purpose |
|---|---|---|
| [win-lab-02-01-first-domain-controller](labs/win-lab-02-01-first-domain-controller/README.md) | 1 Fundamentals | Build forest `corp.example.com` on DC01, add DC02 as a second GC/DNS DC, verify locator records and replication, and fix DNS/time faults |
| [win-lab-02-01-02-branch-rodc-prp](labs/win-lab-02-01-02-branch-rodc-prp/README.md) | 2 Intermediate | Branch site BR2 with a staged RODC, password replication policy, delegated RODC administration, prepopulation and a WAN-failure logon test |
| [win-lab-02-01-03-dc-failure-metadata-cleanup](labs/win-lab-02-01-03-dc-failure-metadata-cleanup/README.md) | 3 Advanced | Permanent DC failure: FSMO seizure, ntdsutil metadata and DNS cleanup, DC rebuild from IFM and the faults of an incomplete recovery |
| [win-lab-02-01-04-rodc-install-and-prp-basics](labs/win-lab-02-01-04-rodc-install-and-prp-basics/README.md) | 1 Fundamentals | Direct RODC installation, default and RODC-specific PRP lists, prepopulation, revealed vs authenticated accounts, and a stolen-RODC reset drill |

Previous: [Module 01-02](../../01-fundamentals/02-powershell-administration/README.md) · Next: [Module 02-02 — OUs, Users and Groups](../02-ous-users-and-groups/README.md).

### References

- AD DS installation and removal with PowerShell: <https://learn.microsoft.com/windows-server/identity/ad-ds/deploy/install-active-directory-domain-services--level-100->
- ADDSDeployment module: <https://learn.microsoft.com/powershell/module/addsdeployment/>
- Forest and domain functional levels: <https://learn.microsoft.com/windows-server/identity/ad-ds/active-directory-functional-levels>
- RODC planning and deployment: <https://learn.microsoft.com/windows-server/identity/ad-ds/deploy/rodc/install-a-windows-server-2012-active-directory-read-only-domain-controller--rodc---level-200->
- What's new in AD DS (Windows Server 2025): <https://learn.microsoft.com/windows-server/get-started/whats-new-windows-server-2025>
- Microsoft Entra Connect: <https://learn.microsoft.com/entra/identity/hybrid/connect/whatis-azure-ad-connect>

## ملخص بالعربية

خدمات مجال Active Directory هي العمود الفقري للهوية في شبكات Windows: المصادقة عبر Kerberos، والتفويض
عبر المجموعات، والسياسات عبر Group Policy، وتحديد مواقع الخدمات عبر سجلات DNS من نوع SRV. البنية
المنطقية تتكون من **الغابة** (Forest) وهي الحد الأمني الحقيقي، ثم **الشجرة** والمجال **Domain** والوحدات
التنظيمية OU. البنية المادية تتكون من وحدات التحكم بالمجال DCs والمواقع Sites والشبكات الفرعية.

كل DC يحمل أقسام Schema و Configuration وقسم المجال وأقسام DNS التطبيقية. **مستوى الوظائف** يحدد الميزات
المتاحة؛ لا يوجد مستوى 2019 أو 2022، فأعلى مستوى قبل 2025 هو 2016 (القيمة `WinThreshold`)، ويضيف Windows
Server 2025 مستوى جديداً يتطلب أن تعمل كل وحدات التحكم بإصدار 2025.

قبل الترقية نجهّز الخادم بعنوان IP ثابت واسم نهائي وإعداد DNS يشير إلى وحدة تحكم موجودة — وليس إلى DNS
عام — ووقت صحيح لأن Kerberos لا يقبل فرقاً أكبر من 5 دقائق. ننشئ الغابة الأولى بالأمر `Install-ADDSForest`
ونضيف وحدات التحكم بالأمر `Install-ADDSDomainController` مع كلمة مرور DSRM تُقرأ بـ `Read-Host -AsSecureString`.

في المجال الواحد نجعل كل DC خادم Global Catalog. للفروع ذات الأمان المادي الضعيف نستخدم **RODC** بقاعدة
بيانات للقراءة فقط وسياسة لتخزين كلمات مرور موظفي الفرع فقط، ويمكن تجهيزه مرحلياً عبر
`Add-ADDSReadOnlyDomainControllerAccount`. نتحقق من النشر بـ `dcdiag` و`repadmin /replsummary` واستعلام
سجلات SRV. عند فقدان DC نهائياً يجب تنظيف بياناته الوصفية والاستيلاء على أدوار FSMO. وفي البيئة الهجينة
أصبح اسم Azure AD Connect هو Microsoft Entra Connect Sync.
