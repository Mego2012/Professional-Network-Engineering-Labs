# Module 01-01 — Windows Server Installation and Deployment

**Scope:** Modern — Windows Server 2022/2025; maps to AZ-802 (Windows Server Administrator Associate). Legacy MCSA mapping: 70-740 (Installation, Storage, and Compute with Windows Server 2016 — retired 2021-01-31).

This module covers everything that happens between "I have an ISO" and "I have a
correctly named, addressed, patched, licensed and remotely manageable server
ready for a role". Later modules (Active Directory, DNS, DHCP, Hyper-V) all
assume you can build such a server repeatably.

## Learning Objectives

After this module you will be able to:

- Choose between Windows Server **editions** (Standard, Datacenter, Datacenter: Azure Edition, Essentials) and **installation options** (Server Core, Desktop Experience) for a given workload.
- Explain the main functional differences between Windows Server 2016, 2019, 2022 and 2025 and pick a supported version.
- Perform a Server Core post-installation configuration with `sconfig` **and** with PowerShell (name, IP, DNS, time zone, updates, remoting).
- Install and remove roles and features with `Install-WindowsFeature` / `Uninstall-WindowsFeature`, including offline sources and Features on Demand.
- Manage servers remotely with Server Manager, Windows Admin Center (WAC) and PowerShell remoting.
- Activate a server with a product key, KMS, AVMA or an evaluation conversion, and verify licensing state with `slmgr`.
- Troubleshoot common deployment failures: wrong network profile, missing feature source, evaluation expiry, duplicate SIDs from un-generalised images.

## Exam Mapping

| Track | Objective area | Notes |
|---|---|---|
| **Modern — AZ-802** (Windows Server Administrator Associate) | *Manage Windows Servers and workloads in a hybrid environment* — deploy and manage Windows Server, manage with Windows Admin Center and PowerShell; *Manage virtual machines and containers* (installation media, editions) | AZ-802 replaced AZ-800/AZ-801 on 2026-09-30. Skill-area wording here follows the AZ-800 outline that AZ-802 consolidated — **confirm the current skills outline on learn.microsoft.com** before studying. |
| **Legacy — MCSA 70-740** (retired 2021-01-31) | *Install Windows Servers in host and compute environments* — install, upgrade and migrate servers; Server Core/Nano Server; activation models; create, manage and maintain images | Nano Server as a host OS and the Server Core ↔ GUI conversion were 70-740 topics that no longer apply (see Key Concepts). |

> Hybrid note: AZ-802 expects you to know **Azure Arc** onboarding and Windows
> Admin Center in the Azure portal. This module covers on-premises WAC; Arc is
> mentioned where it changes licensing (Windows Server 2025 pay-as-you-go and
> hotpatching).

## Key Concepts

### 1. Editions and licensing

| Edition | Virtualisation rights (per fully licensed host) | Notable features | Typical use |
|---|---|---|---|
| **Standard** | 2 OSEs (VMs) per license set; stack more licences for more VMs | Core roles, Hyper-V, Storage Replica (limited: 1 partnership, 1 volume up to 2 TB) | Physical or lightly virtualised servers |
| **Datacenter** | Unlimited OSEs | Storage Spaces Direct, Software-Defined Networking, Shielded VMs/HGS, unlimited Storage Replica | Virtualisation hosts, HCI clusters |
| **Datacenter: Azure Edition** | Runs on Azure / Azure Local (Azure Stack HCI) | Hotpatching, SMB over QUIC (first edition to get it in 2022) | Azure-hosted IaaS VMs |
| **Essentials** | 1 physical or 1 VM, max 25 users / 50 devices | No CALs needed; OEM channel only | Very small businesses |

Licensing model essentials (always check the current Microsoft Product Terms):

- **Core-based**: license every physical core, minimum **8 cores per processor** and **16 cores per server**.
- **Client Access Licences (CALs)**: Windows Server CALs (user or device) are needed for each user/device that accesses the server; RDS needs separate RDS CALs.
- **Windows Server 2025 pay-as-you-go**: a server connected to **Azure Arc** can be billed per core-hour through an Azure subscription instead of buying perpetual licences.

### 2. Installation options

| Option | What you get | Pros | Cons |
|---|---|---|---|
| **Server Core** (default in Setup) | No Explorer shell, no MMC on the box; `cmd`/PowerShell + `sconfig` | Smaller attack surface, ~fewer patches and reboots, less disk and RAM | Must be managed remotely or by CLI; some apps need the GUI |
| **Desktop Experience** | Full shell, Server Manager, MMC snap-ins | Familiar, supports GUI-only apps | Larger footprint and patch surface |

Key facts that catch people out:

- Since **Windows Server 2016** you **cannot convert** between Server Core and Desktop Experience. Choose at install time; switching means reinstalling. (On 2012/2012 R2 you could add/remove `Server-Gui-Shell` — that is legacy 70-410/70-740-era knowledge.)
- **Nano Server** is no longer supported as a host OS; it exists only as a **container base image**.
- The **Server Core App Compatibility Feature on Demand** (2019+) adds MMC, Event Viewer, Performance Monitor, File Explorer and others to Core without turning it into Desktop Experience: `Add-WindowsCapability -Online -Name ServerCore.AppCompatibility~~~~0.0.1.0`.

### 3. Version differences (what changed and why it matters)

| Version | Support model | Highlights relevant to administrators |
|---|---|---|
| **2016** | LTSC (extended support ends 2027-01-12) | Nano Server, Windows/Hyper-V containers, Shielded VMs, Storage Spaces Direct, Storage Replica, Credential Guard, JEA in-box, functional level "Windows Server 2016" |
| **2019** | LTSC | System Insights, Storage Migration Service, Kubernetes node support, App Compat FOD for Core, Windows Defender ATP integration, OpenSSH in-box |
| **2022** | LTSC | **Secured-core server** (TPM 2.0, DRTM, VBS/HVCI), TLS 1.3 on by default, DNS-over-HTTPS client, SMB AES-256 encryption, SMB compression, SMB over QUIC (Azure Edition), hotpatching (Azure Edition) |
| **2025** | LTSC | Hotpatching for on-prem via Azure Arc (subscription), SMB over QUIC in **all** editions, **new AD functional level "Windows Server 2025"** with optional 32k database pages, delegated Managed Service Accounts (dMSA), NTLMv1 removed, LDAP signing/channel-binding hardening, GPU partitioning for Hyper-V, upgrade to the next version through Windows Update |

There is no "Windows Server 2019" or "2022" **AD functional level**: the highest
level before 2025 is still *Windows Server 2016* (see
[Module 02-01](../../02-active-directory/01-adds-deployment/README.md)).

### 4. Deployment methods

```mermaid
flowchart TD
    A[Need a new server] --> B{How many?}
    B -- One-off --> C[Boot ISO / USB<br/>interactive Setup]
    B -- Many --> D{Physical or virtual?}
    D -- Virtual --> E[Sysprep'd golden VHDX<br/>or template + unattend.xml]
    D -- Physical --> F[WDS / MDT / Configuration Manager<br/>PXE + task sequence]
    C --> G[Post-install baseline<br/>sconfig or PowerShell]
    E --> G
    F --> G
    G --> H[Role install<br/>Install-WindowsFeature]
    H --> I[Remote management<br/>WAC / Server Manager / PS remoting]
```

- **Sysprep** (`C:\Windows\System32\Sysprep\sysprep.exe /generalize /oobe /shutdown`) removes machine-specific data (SID, drivers state) so a template can be cloned. Cloning without `/generalize` produces duplicate machine SIDs — harmless for workgroup machines in practice, but **unsupported**, and two DCs or clustered nodes cloned this way will break.
- **unattend.xml** answers Setup/OOBE questions (computer name, locale, product key, local admin password — store the password in the answer file only as an encrypted value generated by Windows System Image Manager, and never commit it).
- **In-place upgrade** is supported from N-2 (e.g., 2019 → 2025 or 2022 → 2025) for most roles; DCs should normally be replaced rather than upgraded.

### 5. Post-installation baseline

Every new server should end up with:

1. A meaningful **name** (DC01, SRV-FS01 — see ADDRESSING-STANDARD) set **before** joining a domain or installing roles.
2. A **static IP** (servers) and correct **DNS client** settings (domain DCs, never a public resolver).
3. Correct **time zone** and time source (domain members sync from the domain hierarchy automatically).
4. Latest **cumulative update**.
5. **Remote management**: WinRM listener (on by default since 2012), firewall rules for the *Domain*/*Private* profile, optionally WAC.
6. **Activation**.

`sconfig` (PowerShell-based since 2022) offers each of these as a numbered menu
item; every menu item maps to a cmdlet you should know for automation:

| sconfig item | PowerShell equivalent |
|---|---|
| 1 Domain/workgroup | `Add-Computer -DomainName corp.example.com -Credential (Get-Credential) -Restart` |
| 2 Computer name | `Rename-Computer -NewName SRV01 -Restart` |
| 4 Remote management | `Enable-PSRemoting`, `Configure-SMRemoting.exe` (legacy) |
| 6 Install updates | `Install-WindowsUpdate` is **not** in-box; use `sconfig`, WSUS, Azure Update Manager or the `PSWindowsUpdate` gallery module |
| 7 Remote Desktop | `Set-ItemProperty 'HKLM:\System\CurrentControlSet\Control\Terminal Server' -Name fDenyTSConnections -Value 0` + `Enable-NetFirewallRule -DisplayGroup 'Remote Desktop'` |
| 8 Network settings | `New-NetIPAddress`, `Set-DnsClientServerAddress` |
| 9 Date and time | `Set-TimeZone -Id 'W. Europe Standard Time'` |
| 11 Windows activation | `slmgr.vbs /ipk`, `/ato`, `/dli` |

### 6. Roles, role services and features

- **Role**: a major server function (AD DS, DNS, DHCP, Hyper-V, File and Storage Services).
- **Role service**: a component of a role (e.g., *DFS Namespaces* inside File and Storage Services).
- **Feature**: supporting capability (Failover Clustering, .NET Framework 3.5, BitLocker, RSAT tools).

All three are installed with the **ServerManager** module (`Install-WindowsFeature`,
alias `Add-WindowsFeature`). Removed payloads ("Features on Demand" with
`Uninstall-WindowsFeature -Remove`) and .NET 3.5 need a **source**
(`-Source D:\sources\sxs` or a WIM index `wim:D:\sources\install.wim:2`) when
the server cannot reach Windows Update.

### 7. Remote management tools

| Tool | Transport | Best for |
|---|---|---|
| **Server Manager** (Desktop Experience / RSAT) | WinRM + DCOM | Multi-server role installation, dashboards |
| **Windows Admin Center** | HTTPS gateway → WinRM/PowerShell remoting to targets | Browser-based management of Core servers, clusters, HCI, Azure Arc integration |
| **PowerShell remoting** | WinRM (HTTP 5985 / HTTPS 5986) or SSH | Automation at scale ([Module 01-02](../02-powershell-administration/README.md)) |
| **RSAT on Windows 11** | Various | MMC consoles from an admin workstation (`Add-WindowsCapability -Online -Name Rsat.*`) |

WAC is installed on a gateway server (or a Windows 11 admin PC) and listens on
HTTPS (default 443 on a server install). Its users authenticate with Windows
credentials, and it then uses PowerShell remoting to the managed nodes — so a
server that refuses WinRM also fails in WAC.

### 8. Activation

| Method | How it works | Commands |
|---|---|---|
| Retail/MAK key | Activates online or by phone with Microsoft | `slmgr /ipk <key>`, `slmgr /ato` |
| **KMS** | Clients find a KMS host via DNS SRV `_vlmcs._tcp` and renew every 7 days (180-day validity); threshold of 5 servers | `slmgr /skms kms01.corp.example.com:1688`, `slmgr /ato` |
| **Active Directory-Based Activation** | Activation object stored in AD; domain members activate when joined | Volume Activation Tools role |
| **AVMA** | Guest VMs on an activated Datacenter Hyper-V host activate with the published AVMA key — no network to Microsoft needed | `slmgr /ipk <AVMA key>` inside the guest |
| Evaluation → full | 180-day evaluation can be converted | `DISM /Online /Get-TargetEditions`, `DISM /Online /Set-Edition:ServerStandard /ProductKey:<key> /AcceptEula` |

Verification: `slmgr /dli` (short), `slmgr /dlv` (verbose), `slmgr /xpr`
(expiry). A domain controller cannot be converted from evaluation with DISM;
demote, convert and re-promote, or build the DC from full media.

## Configuration Reference

```powershell
# --- Identify what you are running ---
Get-ComputerInfo -Property WindowsProductName, WindowsInstallationType, OsVersion, OsBuildNumber
# WindowsInstallationType = 'Server Core' or 'Server'

# --- Name, IP and DNS (Server Core or Desktop Experience) ---
Rename-Computer -NewName 'SRV01' -Restart -WhatIf          # remove -WhatIf to apply
New-NetIPAddress -InterfaceAlias 'Ethernet' -IPAddress 10.0.100.20 -PrefixLength 24 -DefaultGateway 10.0.100.1
Set-DnsClientServerAddress -InterfaceAlias 'Ethernet' -ServerAddresses 10.0.100.10, 10.0.100.11
Set-TimeZone -Id 'UTC'

# --- Network profile: WinRM firewall rules for Public are restricted to the local subnet ---
Get-NetConnectionProfile
Set-NetConnectionProfile -InterfaceAlias 'Ethernet' -NetworkCategory Private

# --- Roles and features ---
Get-WindowsFeature | Where-Object Installed
Install-WindowsFeature -Name DNS, RSAT-DNS-Server -IncludeManagementTools -WhatIf
Install-WindowsFeature -Name NET-Framework-Core -Source 'D:\sources\sxs'
Uninstall-WindowsFeature -Name Telnet-Client -Remove       # removes the payload too
Install-WindowsFeature -Name Web-Server -ComputerName SRV02 # install on a remote server

# Export a role set from a reference server and replay it elsewhere
Get-WindowsFeature | Where-Object Installed | Export-Clixml .\features.xml
Install-WindowsFeature -Name (Import-Clixml .\features.xml).Name

# --- Features on Demand (Core) ---
Get-WindowsCapability -Online -Name ServerCore.AppCompatibility*
Add-WindowsCapability -Online -Name ServerCore.AppCompatibility~~~~0.0.1.0

# --- Remote management ---
Enable-PSRemoting -Force
Test-WSMan -ComputerName SRV01

# --- Activation ---
cscript.exe //Nologo C:\Windows\System32\slmgr.vbs /dli
DISM.exe /Online /Get-CurrentEdition
```

## Verification Commands

| Command | What to look for |
|---|---|
| `Get-ComputerInfo -Property CsName, WindowsInstallationType` | Correct name; `Server Core` vs `Server` |
| `Get-NetIPConfiguration` | Static address, gateway 10.0.100.1, DNS pointing at internal DCs |
| `Get-NetConnectionProfile` | `NetworkCategory` is `DomainAuthenticated` (joined) or `Private` (workgroup lab) — **not** `Public` |
| `Get-WindowsFeature -Name DNS,RSAT*` | `[X]` in front of installed items; `InstallState` = `Installed` |
| `Test-WSMan SRV01` | Returns `wsmid`/`ProtocolVersion` — WinRM is listening |
| `Get-Service WinRM` | `Running`, start type `Automatic` |
| `slmgr /dli` / `/xpr` | "License Status: Licensed"; evaluation shows the expiry date |
| `Get-HotFix | Sort-Object InstalledOn -Descending | Select-Object -First 3` | Recent cumulative update present |
| `Get-WindowsCapability -Online -Name ServerCore*` | `State : Installed` for App Compat FOD |

## Troubleshooting

```mermaid
flowchart TD
    S[Cannot manage new server remotely] --> P{Ping / Test-NetConnection -Port 5985?}
    P -- fails --> F[Firewall / network profile Public?<br/>Get-NetConnectionProfile]
    P -- ok --> W{Test-WSMan works?}
    W -- no --> R[WinRM service stopped or listener missing<br/>winrm enumerate winrm/config/listener]
    W -- yes --> A{Access denied?}
    A -- yes --> T[Workgroup: TrustedHosts + local admin<br/>LocalAccountTokenFilterPolicy]
    A -- no --> K[Kerberos/SPN or DNS name mismatch<br/>use FQDN, check Resolve-DnsName]
```

| Symptom | Likely cause | Diagnose | Fix |
|---|---|---|---|
| `Install-WindowsFeature` fails with 0x800f0906 / "source files could not be found" | Payload removed or no Windows Update access (.NET 3.5) | `Get-WindowsFeature NET-Framework-Core` shows *Removed* | `-Source D:\sources\sxs` or set "Specify settings for optional component installation" GPO |
| Remote WinRM works from same subnet only | Network profile **Public**: the inbound WinRM rule for Public is scoped to *LocalSubnet* | `Get-NetConnectionProfile`; `Get-NetFirewallRule -Name WINRM-HTTP-In-TCP-PUBLIC | Get-NetFirewallAddressFilter` | Set profile to Private, or join the domain |
| Server shows "Windows License is expired" and shuts down every hour | Evaluation expired | `slmgr /dlv` | Convert with DISM before expiry; `slmgr /rearm` gives limited extensions |
| Two cloned VMs fail to join/cluster or WSUS shows one entry | Image not generalised (duplicate SID / SusClientId) | `whoami /user` on both, compare machine SID with PsGetSid | Rebuild from a sysprep `/generalize` template |
| Server Manager "Online — Data retrieval failures" | WinRM or WMI blocked, or Kerberos to target failing | Event log *Microsoft-Windows-ServerManager-MultiMachine* | Enable remote management (`sconfig` option 4), fix DNS |
| WAC: "You can't connect to this server" | Target WinRM unreachable, CredSSP/Kerberos delegation, or gateway cert not trusted | WAC "Manage as" credentials; `Test-WSMan` from the gateway | Fix WinRM; import the gateway certificate into Trusted Root on admin PCs |

## Knowledge Check

**Q1.** A new virtualisation host will run 14 Windows Server VMs. Which edition is usually the most cost-effective, and why?

<details><summary>Answer</summary>

Datacenter. Standard grants 2 OSEs per fully licensed host, so 14 VMs would require stacking 7 full Standard licence sets; Datacenter grants unlimited OSEs on the licensed host.

</details>

**Q2.** You installed Server Core and later decide you need the full Desktop Experience. What must you do on Windows Server 2022?

<details><summary>Answer</summary>

Reinstall. Conversion between Server Core and Desktop Experience has not been supported since Windows Server 2016. If you only need a few GUI tools, add the Server Core App Compatibility Feature on Demand instead.

</details>

**Q3.** Which cmdlet installs DNS Server plus its management tools, and what switch shows what would happen without changing anything?

<details><summary>Answer</summary>

`Install-WindowsFeature -Name DNS -IncludeManagementTools -WhatIf`.

</details>

**Q4.** `Install-WindowsFeature NET-Framework-Core` fails on an isolated server. What is the usual cause and fix?

<details><summary>Answer</summary>

The .NET 3.5 payload is not in the local component store and Windows Update is unreachable. Provide `-Source D:\sources\sxs` (or a WIM source) from matching installation media, or configure the optional-component source via Group Policy.

</details>

**Q5.** Why does WinRM from another subnet fail on a freshly installed workgroup server while it works from the same subnet?

<details><summary>Answer</summary>

The NIC is in the **Public** network profile; the built-in *Windows Remote Management (HTTP-In)* rule for Public only allows the local subnet. Change the profile to Private (lab) or join the domain.

</details>

**Q6.** Name two features introduced with Windows Server 2025 that affect Active Directory.

<details><summary>Answer</summary>

Examples: the Windows Server 2025 domain/forest functional level with optional 32k database page size; delegated Managed Service Accounts (dMSA); removal of NTLMv1; stronger LDAP signing/channel binding defaults.

</details>

**Q7.** How do guest VMs on a Datacenter Hyper-V host activate without contacting Microsoft or a KMS host?

<details><summary>Answer</summary>

Automatic Virtual Machine Activation (AVMA): the guest uses the published AVMA client key and activates against the licensed Datacenter host through Hyper-V integration services.

</details>

**Q8.** What does `sysprep /generalize` accomplish and why is it mandatory for templates?

<details><summary>Answer</summary>

It removes machine-specific information (machine SID, unique IDs, hardware state) so each clone generates its own identity on first boot. Cloning un-generalised images is unsupported and breaks domain controllers, clusters and tools that key on unique IDs (e.g., WSUS SusClientId).

</details>

**Q9.** Which command shows whether a server is running an evaluation edition and which editions it can be converted to?

<details><summary>Answer</summary>

`DISM /Online /Get-CurrentEdition` (e.g., `ServerStandardEval`) and `DISM /Online /Get-TargetEditions`. `slmgr /dlv` also shows the evaluation channel and expiry.

</details>

## Labs

| Lab | Level | Purpose |
|---|---|---|
| [win-lab-01-01-server-core-deployment](labs/win-lab-01-01-server-core-deployment/README.md) | 1 Fundamentals | Build and baseline a Server Core node and a Desktop Experience management server with PowerShell, install roles, enable remote management and verify licensing |
| [win-lab-01-01-02-golden-image-unattend](labs/win-lab-01-01-02-golden-image-unattend/README.md) | 2 Intermediate | Sysprep a golden VHDX, deploy three Server Core nodes with unattend.xml and SetupComplete.cmd, roll out roles in parallel from a CSV and manage the fleet in WAC |
| [win-lab-01-01-03-deployment-fault-recovery](labs/win-lab-01-01-03-deployment-fault-recovery/README.md) | 3 Advanced | Multi-fault recovery: un-generalized clone, removed feature payload, WinRM HTTPS certificate, WinRM disabled (PowerShell Direct) and a failed specialize pass |

Next: [Module 01-02 — PowerShell Administration](../02-powershell-administration/README.md).

### References

- Windows Server installation options: <https://learn.microsoft.com/windows-server/get-started/install-options-server-core-desktop-experience>
- Compare Windows Server editions: <https://learn.microsoft.com/windows-server/get-started/editions-comparison>
- What's new in Windows Server 2025: <https://learn.microsoft.com/windows-server/get-started/whats-new-windows-server-2025>
- Configure Server Core with SConfig: <https://learn.microsoft.com/windows-server/administration/server-core/server-core-sconfig>
- Install-WindowsFeature: <https://learn.microsoft.com/powershell/module/servermanager/install-windowsfeature>
- Key Management Services (KMS) client activation keys: <https://learn.microsoft.com/windows-server/get-started/kms-client-activation-keys>
- Windows Admin Center overview: <https://learn.microsoft.com/windows-server/manage/windows-admin-center/overview>

## ملخص بالعربية

تشرح هذه الوحدة كيفية تجهيز خادم Windows Server من الصفر حتى يصبح جاهزاً لاستضافة الأدوار.
نبدأ باختيار **الإصدار** المناسب: Standard يمنح حق تشغيل جهازين افتراضيين لكل ترخيص كامل، بينما
Datacenter يمنح عدداً غير محدود من الأجهزة الافتراضية ويضيف ميزات مثل Storage Spaces Direct و
Shielded VMs. الترخيص يعتمد على عدد الأنوية (حد أدنى 16 نواة لكل خادم) إضافة إلى تراخيص CAL للمستخدمين أو الأجهزة.

خيار التثبيت **Server Core** هو الافتراضي لأنه أصغر وأكثر أماناً ويحتاج تحديثات أقل، لكن لا يمكن
التحويل بينه وبين Desktop Experience منذ إصدار 2016، فيجب اتخاذ القرار عند التثبيت. يمكن إضافة بعض
الأدوات الرسومية إلى Core عبر ميزة App Compatibility FOD.

بعد التثبيت نطبّق خط أساس ثابتاً: اسم الخادم، عنوان IP ثابت، خوادم DNS داخلية (وليس عامة)، المنطقة
الزمنية، التحديثات، تفعيل الإدارة عن بُعد عبر WinRM، ثم التفعيل (KMS أو AVMA أو مفتاح MAK). أداة
`sconfig` توفر قائمة لهذه المهام، ولكل خيار فيها أمر PowerShell مكافئ مثل `Rename-Computer` و
`New-NetIPAddress` و`Set-DnsClientServerAddress`.

تُثبَّت الأدوار والميزات بالأمر `Install-WindowsFeature` مع `-IncludeManagementTools`، ونستخدم
`-WhatIf` لمعاينة التغيير قبل تنفيذه و`-Source` عندما لا يتوفر Windows Update. للإدارة عن بُعد نستخدم
Server Manager و Windows Admin Center و PowerShell Remoting، وكلها تعتمد على WinRM. من أشهر الأعطال:
ملف الشبكة Public الذي يقيّد WinRM بالشبكة المحلية، وغياب ملفات .NET 3.5، وانتهاء النسخة التجريبية،
واستنساخ قوالب لم تُعالج بـ `sysprep /generalize`. محتوى MCSA 70-740 أصبح قديماً (Legacy) بينما يغطي
AZ-802 الإدارة الحديثة والهجينة عبر Azure Arc.
