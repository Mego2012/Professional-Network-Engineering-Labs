# Module 01 — Veeam Backup & Replication Architecture and Deployment

**Scope:** Exam — VMCE+ (Veeam Backup & Replication v13). Legacy mapping: VMCE v12 (exam retired 2026-03-31).

Veeam Backup & Replication (VBR) is a distributed system: one **backup server**
orchestrates many **data movers** (proxies, repositories, gateway and mount
servers) that do the heavy lifting. Most real-world problems with VBR — slow
jobs, failed jobs, insecure designs — are architecture problems, not job
problems. This module explains every component, how data flows between them,
how to size and place them, how to deploy the backup server on Windows or as the
Veeam Software Appliance, and how to run the whole thing with least privilege.

> **Version note (checked 2026-12-03):** the current major version is **v13**
> (released 2025-11-19; 13.1.x is the current maintenance line). v13 can be
> deployed on Windows or as the Linux-based **Veeam Software Appliance**.
> Concepts in this module apply to v12 and v13 unless marked. Always confirm
> version specifics in the Veeam Help Center (helpcenter.veeam.com).

## Learning Objectives

- Name every VBR infrastructure component (backup server, configuration database, console, backup proxy, backup repository, gateway server, mount server, guest interaction proxy, tape and WAN accelerator roles) and explain what each does in the data path.
- Explain the *task* concept and size proxies and repositories from the number of concurrent tasks.
- Choose between a Windows-based installation and the Veeam Software Appliance (v13) and justify the choice; deploy and operate the VSA and the Veeam Infrastructure Appliance (Host Management, Security Officer, lockdown, updates, support bundle).
- Explain why PostgreSQL is the default configuration database since v12 and when Microsoft SQL Server is still used.
- Identify the network ports used between the console, backup server, proxies, repositories and protected hosts, and build firewall rules from them.
- Design service accounts with least privilege and place the backup server outside the production trust boundary.
- Describe licensing (Veeam Universal License, instances) and the free Community Edition.
- Deploy a backup server, add a Hyper-V host and verify the deployment with PowerShell.

## Exam Mapping

| Track | Objective area | Notes |
|---|---|---|
| **VMCE+** (VBR v13, Veeam ONE, Veeam Recovery Orchestrator) | Core components and their roles; deployment and initial configuration; sizing; security best practices; licensing | VMCE+ replaced VMCE v12 on 2026-03-31; official Veeam training is a prerequisite. **Confirm the current outline on veeam.com.** |
| **Legacy — VMCE v12** (retired 2026-03-31) | Architecture, deployment, initial configuration | Same core concepts; v13 adds the Software Appliance and web UI. |

## Key Concepts

### 1. Component overview

```mermaid
flowchart LR
    CON["VBR Console<br/>(admin workstation)"] -- "TCP 9392" --> VBR
    subgraph MGMT["Management plane"]
        VBR["Backup server<br/>Veeam Backup Service<br/>scheduler, catalog"]
        DB[("Configuration DB<br/>PostgreSQL (default v12+)<br/>or MS SQL")]
        VBR --- DB
    end
    subgraph DATA["Data plane"]
        PX["Backup proxy<br/>(Data Mover)"]
        GW["Gateway server<br/>(SMB/NFS/object)"]
        REPO[("Backup repository<br/>Windows / Linux / hardened")]
        MNT["Mount server<br/>(file-level restore)"]
    end
    SRC["Hyper-V host / vSphere<br/>protected VMs"]
    VBR -. "control (6160/6162)" .-> PX
    VBR -. "control" .-> REPO
    SRC == "read VM data" ==> PX
    PX == "compressed, deduplicated<br/>stream TCP 2500-3300" ==> REPO
    PX == "to share via" ==> GW
    REPO --- MNT
```

| Component | Role | Notes |
|---|---|---|
| **Backup server** | The brain: runs the Veeam Backup Service, scheduler, job manager, indexing/catalog, licence and REST API | One per installation (separate installations can be federated through Enterprise Manager). Losing it does not destroy backups; you restore it from a configuration backup. |
| **Configuration database** | Stores infrastructure, jobs, sessions, restore point metadata | PostgreSQL is the default for new installs since v12; Microsoft SQL Server still supported. Local or remote. |
| **Backup & Replication Console** | Admin UI | Can be installed on an admin workstation; connects to the backup server on TCP 9392. v13 adds a web UI (check which tasks it covers). |
| **Backup proxy** | Reads source data, compresses, deduplicates, encrypts, sends to repository | VMware: VMware backup proxy (transport modes Direct SAN, Virtual appliance/hot-add, Network/NBD). Hyper-V: **on-host proxy** (the Hyper-V host itself) or **off-host proxy** (separate Windows server with access to the same storage/CSV snapshots). |
| **Backup repository** | Stores backup files | Windows (ReFS recommended for block cloning), Linux (XFS with reflink), hardened Linux (immutable), SMB/NFS shares (via gateway), deduplicating appliances, object storage. See Module 02. |
| **Gateway server** | Data mover for repositories that cannot run Veeam components (SMB, NFS shares, object storage, dedup appliances) | Often automatic selection. |
| **Mount server** | Mounts restore points for file-level restore and Instant Recovery (vPower NFS / Hyper-V equivalents) | Defaults to the repository or backup server. |
| **Guest interaction proxy** | Deploys runtime process into Windows guests for application-aware processing and indexing | Useful for guests in DMZ/branch where the backup server has no direct path. |
| **WAN accelerator** | Global caching/dedup for backup copy and replication over WAN | Pair of Windows servers (source/target). |
| **Tape server** | Writes backups to tape | Optional; tape is a classic air-gapped copy. |
| **Enterprise Manager** | Web portal, self-service restore, encryption key management (password loss protection) | Windows component; confirm v13 availability/role on veeam.com. |

### 2. The *task* model and sizing

VBR processes work in **tasks**: one task = one VM disk (or one machine for
agent backups, depending on settings). Every proxy and repository has a
*maximum concurrent tasks* setting. Jobs wait for free task slots ("resource
scheduling"). Sizing is therefore driven by how many disks must be processed
in parallel to fit the backup window.

| Item | Starting point to discuss in design reviews | Comment |
|---|---|---|
| Backup server | Small deployments: about 4 cores, 8 GB RAM plus the database | Grows with the number of jobs/VMs; check system requirements per version. |
| Backup proxy | ~1 CPU core and ~2 GB RAM per concurrent task | Commonly cited Veeam best-practice rule of thumb; confirm on bp.veeam.com. |
| Repository | Enough task slots to accept all proxy streams; CPU/RAM per task | Too few slots = proxies idle waiting for the repository. |
| Throughput | Changed data per day ÷ backup window = required MB/s | Measure change rate first (e.g. with Veeam ONE or monitoring). |

Worked example: 40 VMs, 80 disks, daily change 400 GB, window 4 h →
400 000 MB / 14 400 s ≈ 28 MB/s average — trivial; the limit will be the
first full (e.g. 8 TB / 4 h ≈ 580 MB/s), which is why the first full is
usually run over a weekend or seeded.

### 3. Deployment options

| Option | What it is | When to use |
|---|---|---|
| **Windows installation** | Install VBR on Windows Server (all-in-one or distributed). Wizard installs the backup server, console, PostgreSQL (or uses existing SQL), Veeam Explorers | Labs, small/medium sites, environments that need Windows-only roles (e.g. some Explorers, tape on Windows, Enterprise Manager) |
| **Veeam Software Appliance (v13)** | Linux-based, pre-hardened appliance with Veeam-managed OS; deployed from an ISO image | New v13 deployments that want a minimal attack surface and no Windows patching/AD exposure on the backup server |
| **All-in-one** | Backup server + proxy + repository on one box | Labs, very small sites; single point of failure |
| **Distributed** | Separate proxies and repositories near the data | Anything beyond a few dozen VMs, multiple sites |

> **v12 vs v13:** v12 is Windows-only for the backup server. v13 adds the
> Veeam Software Appliance and a web UI. Upgrades from v12 to v13 on Windows
> are in-place; moving from Windows to the appliance is a migration
> (configuration backup/restore) — check the v13 upgrade guide for supported
> paths and prerequisites.

### 3a. Veeam Software Appliance and Veeam Infrastructure Appliance (v13)

v13 ships two Linux appliances built on **Veeam JeOS** (a "just enough OS" based on Rocky Linux from CIQ). Veeam
manages the operating system and its updates; you never get an unrestricted root shell in normal operation.

| Appliance | Roles | Deploy from |
|---|---|---|
| **Veeam Software Appliance (VSA)** | Backup server (with configuration database, web UI and console access), optionally Enterprise Manager | ISO (choose *Veeam Backup & Replication* at boot), OVA for vSphere, VHDX image for Hyper-V |
| **Veeam Infrastructure Appliance (VIA)** | Managed infrastructure roles: *Infrastructure Server* (proxy, CDP proxy, mount, gateway, WAN accelerator, cache repository…), *with iSCSI/FC/NVMe-oF*, or **Hardened Repository** | ISO, Standard (multi-disk) or Single-Disk layout; UEFI Secure Boot required |

Sizing (VSA, Help Center v13): **8 vCPU / 16 GB RAM** minimum (6 vCPU acceptable up to 5 workloads), **two disks of at
least 240 GB** (OS and data). Initial configuration runs in a **web UI** that needs DHCP or in the text UI (TUI) on
the local console; MFA is mandatory for the web accounts. Default NTP server is `time.nist.gov` — change it to your own.

**Host Management** (web UI on TCP **10443**, plus the TUI) is where the appliance OS is administered. Built-in
accounts:

| Account | Purpose |
|---|---|
| `veeamadmin` | Host Administrator: network, time, updates, logs, services |
| `veeamso` | **Security Officer**: approves sensitive requests; web UI only; password ≥ 15 characters, MFA, recovery token, configuration-backup passphrase at first logon |

Accounts lock after three failed logons. Requests that need **Security Officer approval** include: enabling SSH,
stopping a service, a temporary root session, resetting a locked account, importing configuration files, changing
domain membership, adding another Security Officer, enabling high availability, disabling **backup infrastructure
lockdown**, changing the Host Management certificate, adding trusted certificates, FIPS mode, and **restoring the
backup server configuration** (including migration from a Windows backup server). Skipping the Security Officer at
setup cannot be undone without reinstalling.

**Backup infrastructure lockdown** blocks adding new Windows/Linux managed servers until a Security Officer approves —
a control against an attacker who has the backup admin password. **Updates** come through the Veeam Updater
(checks `repository.veeam.com` every 12 h; needs a valid licence). Support data: *Host Management → Logs and Services
→ Logs → Create support bundle*, or the console *Export Logs* wizard. A **time shift protection** stops services if
the clock jumps; resetting it is a TUI action.

VIA servers are added to the backup server with **certificate-based authentication** and a pairing code (TUI shows
it); a hardened-repository VIA supports immutability of 7–9999 days and XFS fast clone. Roles not allowed on a VIA:
tape server, off-host proxy, NDMP.

Migration from Windows to the VSA uses the **Veeam Backup & Replication Migration Tool** (same build, one-way, source
jobs are disabled) or a configuration backup restored through *Host Management → Backup Infrastructure →
Configuration Restore* (Security Officer approval, v13 encrypted backups only).

### 4. Configuration database

- **PostgreSQL** became the default for new installations in v12 (bundled
  instance installed by the setup). It avoids SQL Server Express limits
  (10 GB database size) and licensing.
- **Microsoft SQL Server** remains supported; existing upgraded installs keep
  SQL unless migrated (migration is done with configuration backup and restore
  into a new database).
- The database holds *configuration and metadata*, not backup data. Protect it
  with the built-in **configuration backup** job (Module 06), encrypted, written
  to a repository other than the backup server's own disk.

### 5. Network ports (core set)

| From | To | Port | Purpose |
|---|---|---|---|
| Console / admin workstation | Backup server | TCP 9392 | Console connection (Veeam Backup Service) |
| REST client | Backup server | TCP 9419 | VBR REST API (HTTPS) |
| Backup server | Windows server being added (proxy, repo, Hyper-V host) | TCP 445, TCP 135 + dynamic RPC 49152–65535 | Initial deployment of Veeam components (admin share + RPC) |
| Backup server | Windows managed server | TCP 6160 | Veeam Installer Service |
| Backup server | Windows managed server | TCP 6162 | Veeam Data Mover service control |
| Backup server | Hyper-V host | TCP 6163 | Veeam Hyper-V Integration Service |
| Backup server | Linux server / hardened repo | TCP 22 (deployment only), TCP 6162 | SSH for install (single-use credentials), Data Mover afterwards |
| Proxy ↔ repository / between data movers | — | TCP 2500–3300 (default range) | Data transfer channels |
| Backup server | Remote SQL / PostgreSQL | TCP 1433 / TCP 5432 | Configuration database |
| Browser | Enterprise Manager | TCP 9443 | Web UI (HTTPS) |

This is the core set used in this track. The authoritative and complete list is
the **Used Ports** section of the Help Center for your exact version — always
build firewall rules from it, not from memory.

### 6. Service accounts and least privilege

```mermaid
flowchart TB
    subgraph MGMTZONE["Management zone (no trust to production AD)"]
        VBR["VBR01<br/>workgroup or separate mgmt forest<br/>local admin vbradmin + MFA"]
    end
    subgraph PROD["Production — corp.example.com"]
        HV["HV01 Hyper-V host"]
        VMS["Guest VMs (DC01, FS01, SQL01)"]
    end
    VBR -- "CORP\\svc-vbr-hv<br/>(local admin on Hyper-V hosts only)" --> HV
    VBR -- "CORP\\svc-vbr-guest<br/>(local admin in guests, VSS)" --> VMS
```

| Credential | Used for | Required rights | Do not |
|---|---|---|---|
| `vbradmin` (local on VBR01) | Logging on to the console | VBR *Veeam Backup Administrator* role; MFA enabled (Module 06) | Use a shared domain admin account |
| `CORP\svc-vbr-hv` | Adding/accessing Hyper-V hosts | Local Administrators on each Hyper-V host | Make it Domain Admin |
| `CORP\svc-vbr-guest` | Application-aware processing, indexing | Local Administrators in guests; SQL `sysadmin` for log backup; on DCs the built-in Administrators group | Reuse for host access |
| Linux repo user `veeamrepo` | Data Mover on the hardened repository | Owner of the backup directory only; **not** in sudo after deployment | Store its password in VBR (use single-use credentials) |

Key design rules:

1. **Do not join the backup server to the production domain** if you can avoid
   it. A compromised production domain admin must not be able to log on to the
   backup server and delete backups. Use a workgroup or a separate management
   forest; v13's Software Appliance enforces this separation by design.
2. Store credentials in the VBR **Credentials Manager** (encrypted in the
   configuration database), never in scripts.
3. Use separate accounts per function so one leaked password does not open
   everything.
4. Restrict console access with VBR roles (Backup Administrator, Backup
   Operator, Restore Operator, Backup Viewer, plus *Incident API Operator*,
   where present).

### 7. Licensing and Community Edition

| Edition | Model | Notes |
|---|---|---|
| **Veeam Universal License (VUL)** | Per *instance* (a VM, a server, a workstation; workloads consume different instance weights) | Portable between workload types; subscription. |
| **Community Edition** | Free | Limited number of instances (historically 10 — **check the current limit on veeam.com**) and a reduced feature set; ideal for this track's labs. |
| **NFR / evaluation** | Time-limited full feature set | For trainers and proofs of concept. |

Check what is licensed with `Get-VBRInstalledLicense`.

## Configuration Reference

PowerShell module (v11 and later): `Veeam.Backup.PowerShell`. Reference:
<https://helpcenter.veeam.com/docs/vbr/powershell/> (pick your version).

```powershell
# Load the module and connect (prompts for credentials, nothing stored)
Import-Module Veeam.Backup.PowerShell
Connect-VBRServer -Server 'vbr01' -Credential (Get-Credential -Message 'VBR console account')

# Licence and installation overview
Get-VBRInstalledLicense | Select-Object Edition, Type, Status, ExpirationDate
Get-VBRServer | Select-Object Name, Type, Description | Sort-Object Type

# Store a credential set in Credentials Manager (password prompted securely)
$hv = Get-Credential -Message 'CORP\svc-vbr-hv' -UserName 'CORP\svc-vbr-hv'
$cred = Add-VBRCredentials -Credential $hv -Description 'Hyper-V hosts (lab)'

# Register a standalone Hyper-V host
Add-VBRHvHost -Name 'hv01.corp.example.com' -Credentials $cred

# Default repository and proxies
Get-VBRBackupRepository | Select-Object Name, Path, Type
Get-VBRHvProxy | Select-Object Name, Description

Disconnect-VBRServer
```

Windows prerequisites on the backup server (run before setup):

```powershell
# Static addressing and name (lab values)
New-NetIPAddress -InterfaceAlias 'Ethernet' -IPAddress 10.0.100.40 -PrefixLength 24 -DefaultGateway 10.0.100.1
Set-DnsClientServerAddress -InterfaceAlias 'Ethernet' -ServerAddresses 10.0.100.10
Rename-Computer -NewName 'VBR01' -Restart
```

## Verification Commands

| Command | What to look for |
|---|---|
| `Get-Service Veeam*` (on VBR01) | `Veeam Backup Service`, `Veeam Data Mover Service`, `Veeam Installer Service` running; on v12+ a `postgresql-x64-*` service for the bundled DB |
| `Get-VBRServer` | Backup server (`Local`), Hyper-V host (`HvServer`) present |
| `Get-VBRBackupRepository` | `Default Backup Repository` exists — move it off the system drive |
| `Get-VBRInstalledLicense` | Edition (Community / Enterprise Plus / Foundation…) and expiry |
| `Test-NetConnection hv01 -Port 6160` | `TcpTestSucceeded : True` from VBR01 to managed servers |
| `Get-Service Veeam*` on HV01 | Installer, Data Mover, Hyper-V Integration services after host added |

## Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Adding a Windows server fails with RPC or "network path not found" | TCP 445/135 blocked, admin share disabled, or wrong credentials | `Test-NetConnection -Port 445`; firewall rules; use an account in local Administrators |
| Console cannot connect | TCP 9392 blocked, Veeam Backup Service stopped, version mismatch console/server | `Get-Service VeeamBackupSvc`; console version must match server |
| Jobs stay *Pending* / "waiting for resources" | Proxy or repository task slots exhausted | Increase *max concurrent tasks* or add proxies; check repository slots |
| Data transfer errors after components install fine | 2500–3300 range blocked between proxy and repository | Open the data-mover range in host firewalls and network ACLs |
| Configuration DB errors after upgrade | Unsupported PostgreSQL/SQL version or database too large for Express | Check system requirements; migrate to PostgreSQL via configuration restore |
| Domain admin deleted backups during ransomware drill | Backup server joined to production domain | Move to workgroup/management forest, enable MFA, use immutable repository |

Diagnostic flow:

```mermaid
flowchart TD
    A["Component add / job fails"] --> B{"Name resolves and ping OK?"}
    B -- No --> B1["Fix DNS / IP"]
    B -- Yes --> C{"TCP 445/135 and 6160/6162 open?"}
    C -- No --> C1["Firewall rules per Used Ports"]
    C -- Yes --> D{"Credential in local Administrators?"}
    D -- No --> D1["Correct account / UAC remote restrictions"]
    D -- Yes --> E["Read job log:<br/>%ProgramData%\\Veeam\\Backup"]
```

Logs on Windows components live under `%ProgramData%\Veeam\Backup` (backup
server: one folder per job, plus `Svc.VeeamBackup.log`); on Linux under
`/var/log/VeeamBackup/`.

## Knowledge Check

**Q1.** Which component reads VM data and sends it to the repository?

<details><summary>Answer</summary>

The **backup proxy** (data mover on the source side). On Hyper-V the host itself can act as an *on-host proxy*, or a dedicated *off-host proxy* can be used.

</details>

**Q2.** What is a "task" in VBR and why does it matter for sizing?

<details><summary>Answer</summary>

A task is the processing of one VM disk (or one machine for some agent modes). Proxies and repositories have a maximum number of concurrent tasks; sizing CPU/RAM and slot counts determines how many disks are processed in parallel and therefore whether jobs fit in the window.

</details>

**Q3.** Which database engine does a fresh v12 or v13 Windows installation use by default?

<details><summary>Answer</summary>

PostgreSQL (bundled). Microsoft SQL Server is still supported, mainly for upgraded installations.

</details>

**Q4.** Why should the backup server not be a member of the production Active Directory domain?

<details><summary>Answer</summary>

If production AD is compromised, the attacker could log on to the backup server with domain credentials and delete or encrypt backups. A workgroup or separate management forest removes that path.

</details>

**Q5.** A console on an admin PC cannot connect to the backup server. Which port do you check first?

<details><summary>Answer</summary>

TCP 9392 (Veeam Backup Service). Also confirm the console version matches the server.

</details>

**Q6.** What role does a gateway server play?

<details><summary>Answer</summary>

It runs the Veeam data mover on behalf of a repository that cannot host Veeam components itself — SMB/NFS shares, deduplication appliances and object storage.

</details>

**Q7.** Name two differences between v12 and v13 deployment options.

<details><summary>Answer</summary>

v13 adds the Linux-based **Veeam Software Appliance** for the backup server (v12 is Windows-only), and v13 adds a web UI. Both use PostgreSQL by default.

</details>

**Q8.** Which credential should be used for application-aware processing, and should it be the same as the Hyper-V host account?

<details><summary>Answer</summary>

A dedicated guest processing account with local administrator rights inside the guests (plus application rights such as SQL `sysadmin` where log backup is needed). It should be separate from the host account to limit blast radius.

</details>

**Q9.** What is the free edition of VBR called, and what must you check before using it?

<details><summary>Answer</summary>

Community Edition. Check the current instance limit (historically 10) and feature restrictions on veeam.com.

</details>

**Q10.** Which account approves enabling SSH or disabling backup infrastructure lockdown on a Veeam Software Appliance, and where does it log on?

<details><summary>Answer</summary>

The **Security Officer** (`veeamso`), in the Host Management web UI (TCP 10443) — not in the text console.

</details>

**Q11.** Name two roles a Veeam Infrastructure Appliance can run and one it cannot.

<details><summary>Answer</summary>

Allowed, for example: backup proxy, hardened repository, mount server, gateway, WAN accelerator, cache repository. Not allowed: tape server, off-host backup proxy, NDMP server.

</details>

## Labs

| Lab | Level | Description |
|---|---|---|
| [vbr-lab-01-01-deploy-backup-server](labs/vbr-lab-01-01-deploy-backup-server/README.md) | Fundamentals | Prepare VBR01 (workgroup), install VBR, add a Hyper-V host with a least-privilege credential, verify ports and services |
| [vbr-lab-01-02-software-appliance-deployment](labs/vbr-lab-01-02-software-appliance-deployment/README.md) | Fundamentals | Deploy the Veeam Software Appliance on Hyper-V: sizing, TUI/web initial configuration, MFA, Security Officer, NTP, first connection and verification |
| [vbr-lab-01-03-appliance-operations-and-support](labs/vbr-lab-01-03-appliance-operations-and-support/README.md) | Intermediate | Add a Veeam Infrastructure Appliance as hardened repository, backup infrastructure lockdown with Security Officer approvals, update window, support bundle, fault scenarios |
| [vbr-lab-01-04-backup-server-loss-drill](labs/vbr-lab-01-04-backup-server-loss-drill/README.md) | Advanced | Timed loss of the backup server: configuration restore on a new appliance, re-pairing, rescans, RTO/RPO evidence and Windows-to-appliance migration readiness |

### References

- Veeam Backup & Replication User Guide for Microsoft Hyper-V / VMware vSphere — Architecture, System Requirements, Used Ports: <https://helpcenter.veeam.com/docs/vbr/>
- Veeam PowerShell Reference: <https://helpcenter.veeam.com/docs/vbr/powershell/>
- Veeam Best Practices: <https://bp.veeam.com/>
- Veeam certification (VMCE+): <https://www.veeam.com/> → Training & Certification

## ملخص بالعربية

يتكوّن Veeam Backup & Replication من **خادم نسخ احتياطي** (Backup server) يدير
كل شيء ويحفظ إعداداته في **قاعدة بيانات الإعدادات** (PostgreSQL افتراضياً منذ
الإصدار v12)، ومن مكوّنات نقل البيانات: **Backup proxy** الذي يقرأ بيانات
الأجهزة الافتراضية ويضغطها ويرسلها، و**Backup repository** الذي يخزّن ملفات
النسخ، إضافة إلى **Gateway server** و**Mount server**. يعتمد التحجيم على مفهوم
**task** (قرص افتراضي واحد لكل مهمة) وعدد المهام المتزامنة على كل proxy و
repository. الإصدار الحالي هو v13 (صدر في 2025-11-19) ويمكن تثبيته على Windows
أو كـ **Veeam Software Appliance** المبني على Linux. من أهم قواعد الأمان: عدم
ضمّ خادم النسخ إلى نطاق الإنتاج، واستخدام حسابات خدمة منفصلة بأقل صلاحيات
(حساب لمضيفات Hyper-V وآخر لمعالجة التطبيقات داخل الأجهزة)، وحفظ كلمات المرور
في Credentials Manager فقط. يجب فتح المنافذ الأساسية مثل TCP 9392 للكونسول و
445/135 للتثبيت و6160/6162 للخدمات و2500–3300 لنقل البيانات، مع الرجوع دائماً
إلى قائمة Used Ports الرسمية. النسخة المجانية **Community Edition** مناسبة
للمختبرات ضمن حدّ عدد محدود من الأجهزة (تحقّق من الحدّ الحالي على veeam.com).

في الإصدار v13 يوجد جهازان مبنيان على Linux (Veeam JeOS): **Veeam Software Appliance** لخادم النسخ نفسه و
**Veeam Infrastructure Appliance** لأدوار البنية (proxy أو مستودع مُحصَّن). تُدار من **Host Management** (المنفذ 10443)
بحسابين: `veeamadmin` للإدارة و`veeamso` (**Security Officer**) الذي يوافق على العمليات الحساسة مثل تفعيل SSH أو إلغاء
**Backup infrastructure lockdown** أو استعادة الإعدادات.
