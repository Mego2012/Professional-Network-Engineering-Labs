# Module 01 — Kaspersky Security Center Architecture and Deployment

**Scope:** Modern — Kaspersky Security Center (KSC) 15.1 for Windows with Kaspersky Endpoint Security (KES) for Windows 12.x. KSC for Linux 16.x is covered as a comparison. Facts checked 2026-12-03 — confirm current versions on <https://support.kaspersky.com>.

Kaspersky Security Center is the on-premises management server for Kaspersky
endpoint products. It discovers devices, deploys the **Network Agent** and the
security application, pushes **policies** and **tasks**, distributes signature
and application updates, and collects events and reports. This module explains
how the pieces fit together, how to size and install the Administration Server,
which ports must be open, and how to design hierarchies for larger or
multi-site networks.

> **Product availability:** Kaspersky products are not sold in every country. For
> example, the United States prohibited the sale of Kaspersky software from 2024.
> Check what you are legally allowed to buy and operate in your jurisdiction
> before you build a production design. The lab in this module uses trial
> licenses where they are available.

## Learning Objectives

- Name the KSC components (Administration Server, database, Network Agent, Administration Console, Web Console, distribution points) and describe the role of each.
- Choose a supported database (Microsoft SQL Server, MySQL, MariaDB, PostgreSQL / Postgres Pro) for a given deployment size and KSC version.
- Explain the difference between the MMC-based Administration Console and the KSC Web Console, and why Kaspersky is moving features to the Web Console and Open Single Management Platform (OSMP).
- Design a hierarchy with primary, secondary and virtual Administration Servers and place distribution points.
- Build a port table for the Administration Server and clients and create matching Windows Defender Firewall rules with PowerShell.
- Install KSC 15.1 on Windows Server with SQL Server Express, using a dedicated service account, and verify the installation.

## Exam Mapping

Kaspersky does not publish a public certification exam blueprint comparable to
Cisco or Microsoft exams. Instead it offers **official instructor-led and
online training courses** for Kaspersky Security Center and Kaspersky Endpoint
Security administration (for example, courses on KSC fundamentals and on
systems management features), delivered through Kaspersky and authorized
training partners. Course names and codes change between product versions, so
this academy does not quote them.

| Area in vendor training | Covered here |
|---|---|
| KSC architecture and components | Key Concepts — Components, Database |
| Deployment planning, ports, hierarchy | Key Concepts — Ports, Hierarchy |
| Administration Server installation | Configuration Reference, Lab 01-01 |

Check the current catalogue on the official Kaspersky training page:
<https://www.kaspersky.com/enterprise-security/training>.

## Key Concepts

### Components

```mermaid
flowchart LR
    subgraph SRV["KSC01 — Administration Server host"]
        AS["Administration Server<br/>service kladminserver"]
        DB[("Database<br/>SQL Server / MySQL / MariaDB / PostgreSQL")]
        WC["KSC Web Console<br/>(HTTPS, default 8080)"]
        AS --- DB
        WC -- "TCP 13299 (Open API)" --> AS
    end
    MMC["Administration Console (MMC)<br/>admin workstation"] -- "TCP 13291" --> AS
    subgraph EP["Managed devices"]
        NA1["Network Agent + KES<br/>CL01"]
        NA2["Network Agent + KES<br/>CL02"]
        DP["Network Agent as<br/>distribution point"]
    end
    NA1 -- "TCP 13000 (TLS)" --> AS
    DP -- "TCP 13000 (TLS)" --> AS
    NA2 -- "TCP 13000 to DP" --> DP
    AS -. "UDP 15000 wake / sync request" .-> NA1
```

| Component | What it does | Notes |
|---|---|---|
| **Administration Server** | Central service: stores the device inventory, groups, policies, tasks, events; talks to Network Agents | Windows service `kladminserver` (KSC for Windows). One server manages tens of thousands of devices with correct sizing. |
| **Database** | Stores everything the server knows | Separate DBMS, local or remote. The Administration Server does not work without it. |
| **Network Agent** (`klnagent`) | Agent on every managed device: connects to the server, applies policies, runs tasks, forwards events, inventories software and hardware | Installed on the Administration Server itself too. Also used as distribution point and connection gateway. |
| **Administration Console** | MMC snap-in (Windows) | Classic console; still shipped with KSC 15.1 for Windows. |
| **KSC Web Console** | Browser-based console (Node.js service) | The only console for KSC for Linux; required for some newer features. |
| **Distribution point** | A device with Network Agent that relays updates, installation packages and connections | Formerly "update agent". Reduces WAN traffic. |
| **Security application** | KES for Windows / Linux / Mac, Kaspersky Security for Windows Server, mobile apps | Needs a management plug-in (MMC) or web plug-in (Web Console) of the matching version. |

**Management plug-ins.** Every managed application ships a plug-in for the
console. If the plug-in version is older than the KES version on the devices,
new settings are invisible or the policy cannot be edited. Always update the
plug-in before or together with the application.

### Administration Console vs Web Console

| | Administration Console (MMC) | KSC Web Console |
|---|---|---|
| Runs on | Windows admin workstation or the server | Any modern browser; service on a Windows or Linux host |
| Connects to | Administration Server TCP 13291 | Web Console service; service connects to the server TCP 13299 (Open API) |
| KSC for Linux | Not supported | Required (Web Console 16 for KSC 16) |
| Direction | Maintained for compatibility | Kaspersky is moving new functionality to the Web Console and to Open Single Management Platform (OSMP), its XDR-oriented platform. Some newer features are available only in the Web Console. |

Kaspersky has not tied this guide to a firm end-of-life date for the MMC
console; read the release notes of the version you deploy and plan for the
Web Console as the long-term interface.

### KSC for Windows vs KSC for Linux

- **KSC for Windows** current line: **15.1** (Update 2 is build 15.1.0.22239; Update 3 is expected to add SQL Server 2025 support).
- **KSC for Linux** current line: **16.x** (16.3). It runs on supported Linux distributions, uses MySQL/MariaDB/PostgreSQL (no Microsoft SQL Server), and is managed only through **Web Console 16** — the Web Console version must match the server version.
- Both manage the same endpoint products; feature parity differs per release — check the comparison table in the help for your version.

### Database options

| DBMS | KSC 15.1 for Windows | Typical use |
|---|---|---|
| Microsoft SQL Server (Express, Standard, Enterprise; Azure SQL) | Supported | Most Windows deployments. **Express** is limited to a 10 GB database, which caps the number of devices and events you can keep. |
| MySQL | Supported versions listed in the requirements | Linux-oriented teams |
| MariaDB | Supported versions listed in the requirements | Common with KSC for Linux |
| PostgreSQL / Postgres Pro | Supported in recent versions | Common with KSC for Linux |

Rules of thumb:

- Read the **hardware and software requirements** page for your exact version; supported DBMS versions change with each update.
- SQL Server Express is fine for labs and small sites. Kaspersky's sizing guidance recommends a full edition above a few thousand devices and whenever you store many events.
- Put the database on the same host for small deployments (simplest, fewest firewall rules) or on a dedicated SQL Server for large ones. A remote SQL Server needs the KSC service account to have the rights described in the "Accounts for work with the DBMS" help article.
- Event storage is the main driver of database growth. Limit the number of stored events in the Administration Server properties.

### Hierarchy: primary, secondary and virtual servers

```mermaid
flowchart TB
    P["Primary Administration Server<br/>HQ — KSC01"]
    S1["Secondary server<br/>Branch 1"]
    S2["Secondary server<br/>Branch 2"]
    V1["Virtual server<br/>Tenant A"]
    V2["Virtual server<br/>Tenant B"]
    P -- "TCP 13000" --> S1
    P -- "TCP 13000" --> S2
    P --- V1
    P --- V2
```

- **Secondary server** — a full Administration Server that appears as a node under the primary. Policies and tasks of the primary can be inherited down; reports and events can be consolidated up. Use it for large or independent sites, or when one server cannot handle the device count.
- **Virtual Administration Server** — a logical server hosted inside a physical one, with its own groups, policies and administrators. Intended for MSP / multi-tenant scenarios; it has limitations (for example, no own distribution of some features) — see the help.
- **Distribution point** — not a server: a Network Agent that caches updates and packages and can serve as a connection gateway for devices in a DMZ or remote network. Often the better answer than a secondary server for a small branch.

### Ports

Present these values in firewall change requests only after verifying them
against the official list for your version ("Ports used by Kaspersky Security
Center" in the KSC help: [KSC 15.1 for Windows](https://support.kaspersky.com/KSC/15.1/en-US/158830.htm),
[KSC Linux](https://support.kaspersky.com/ksc-linux/15.4/158830)). Ports 13000, 14000, 13291 and 8061 were confirmed
against the 15.1 page on 2026-12-03. 13299 is listed for Web Console/Open API connections in the Linux
edition, but some 15.1 pages list those connections on 13291, so confirm it for your version.

| Port | Protocol | Listener | Purpose |
|---|---|---|---|
| 13000 | TCP | Administration Server (and distribution points / secondary servers) | Network Agents and secondary servers connect over TLS. This is the main agent port. |
| 13000 | UDP | Administration Server | Receives information from Network Agents about devices being shut down. |
| 14000 | TCP | Administration Server | Network Agent connection without TLS (legacy; keep closed unless needed). |
| 13291 | TCP | Administration Server | Administration Console (MMC) connections. |
| 13299 | TCP | Administration Server | Web Console and Open API (KSC automation) connections. **Verify for your version** (see note above). |
| 8060 / 8061 | TCP | Administration Server | Publishing installation packages over HTTP / HTTPS (for example, stand-alone package download links). |
| 8080 | TCP | Web Console host | Default HTTPS port of the KSC Web Console (configurable during setup). |
| 15000 | UDP | Network Agent on devices | Receives requests from the server (for example, "synchronize now") on the local network. |

Additional ports exist for KSN Proxy, mobile device management, activation
proxy and distribution point multicast; open them only when the feature is used.

### Installation types

| Option | When |
|---|---|
| **Standard installation** | Small/medium networks; installs Administration Server, the console and Network Agent with mostly default values. |
| **Custom installation** | Choose the DBMS, database name, service account, ports, shared folder and additional components (for example, mobile device support). Use for anything beyond a lab. |
| **Shared folder** | Created during setup (default name `KLSHARE`); stores installation packages and updates. Size the drive accordingly. |

### Service accounts

- The Administration Server service runs by default under an automatically created local account (on a non-domain-controller host). In a domain with a remote SQL Server, a **domain account** (or gMSA where the version supports it) is used so SQL can authenticate it with Windows authentication.
- Grant this account only what the help requires on the database (create database during install, then `db_owner` on the KSC database is typical) — no domain admin rights.
- Use a separate account (for example `CORP\svc-ksc-install`) with local administrator rights on clients for **remote installation tasks**; never reuse a Domain Admin.
- Administrators of KSC itself are managed in the server's security settings and should be AD groups (for example `CORP\GG-KSC-Admins`).

## Configuration Reference

### Pre-installation checklist (KSC01)

| Item | Value in this academy |
|---|---|
| OS | Windows Server 2022/2025 Standard, domain member of `corp.example.com` |
| Name / IP | `KSC01` / 10.0.100.20/24, gateway 10.0.100.1, DNS 10.0.100.10 |
| DBMS | SQL Server Express (supported version per KSC 15.1 requirements), instance `KSCSQL`, Windows authentication |
| Service account | `CORP\svc-ksc` (Administration Server), `CORP\svc-ksc-install` (remote installation) |
| Shared folder | `D:\KLSHARE` (share `KLSHARE`) |
| Consoles | Administration Console on KSC01, Web Console on KSC01 port 8080 |

### Firewall rules with PowerShell

```powershell
# Inbound rules on the Administration Server (see lab script Set-KscServerFirewallRule.ps1)
New-NetFirewallRule -DisplayName 'KSC - Network Agent TLS (TCP 13000)' -Direction Inbound `
    -Protocol TCP -LocalPort 13000 -Action Allow -Profile Domain -Group 'Kaspersky Security Center'
New-NetFirewallRule -DisplayName 'KSC - Device shutdown notifications (UDP 13000)' -Direction Inbound `
    -Protocol UDP -LocalPort 13000 -Action Allow -Profile Domain -Group 'Kaspersky Security Center'
New-NetFirewallRule -DisplayName 'KSC - Administration Console (TCP 13291)' -Direction Inbound `
    -Protocol TCP -LocalPort 13291 -RemoteAddress 10.0.100.0/24 -Action Allow -Profile Domain `
    -Group 'Kaspersky Security Center'
```

Setup normally creates its own firewall exceptions; explicit rules make the
design auditable and are necessary when firewall rules are centrally managed
by GPO (local rules merged = off).

### Installation outline

1. Join KSC01 to the domain; create the service accounts and admin group in AD.
2. Install SQL Server Express (supported version) with a named instance and Windows authentication.
3. Download the KSC 15.1 full distribution from the official site and verify its digital signature.
4. Run setup → **Custom installation** → select components → choose **Microsoft SQL Server**, point to `KSC01\KSCSQL` → select the service account → shared folder → ports (keep defaults unless a conflict exists).
5. Install the KSC Web Console (separate installer or option in setup) and choose its port and certificate.
6. Run the **Quick Start Wizard**: license (trial key), KSN participation, notification settings, update download task, creation of default KES policy and tasks.
7. Install management plug-ins for KES for Windows of the version you will deploy.

## Verification Commands

| Command | What it proves |
|---|---|
| `Get-Service kladminserver, klnagent` | Administration Server and the local Network Agent are running |
| `Get-NetTCPConnection -State Listen -LocalPort 13000,13291,13299` | The server listens on the agent, console and API ports |
| `Get-NetFirewallRule -Group 'Kaspersky Security Center' \| Get-NetFirewallPortFilter` | Firewall rules exist with the right ports |
| `Test-NetConnection KSC01 -Port 13000` (from a client) | TCP path from clients to the server is open |
| `Get-Service 'MSSQL$KSCSQL'` and `sqlcmd -S .\KSCSQL -E -Q "SELECT name FROM sys.databases"` | SQL instance runs and the KSC database exists |
| `klnagchk.exe` on the server (Network Agent folder) | The local agent is connected to its own server |
| Administration Console → Administration Server → **Monitoring** | Dashboard loads, license valid, update task configured |

## Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Setup stops at the database step | SQL instance not reachable, wrong instance name, missing rights | `Get-Service MSSQL*`; SQL Browser for named instances; check the account has rights to create a database |
| Console cannot connect "Administration Server is unavailable" | `kladminserver` stopped, port 13291 blocked, wrong server name | Service status, `Test-NetConnection -Port 13291`, DNS |
| Web Console login fails after upgrade | Web Console version does not match the server (mandatory for KSC 16 for Linux) | Install the matching Web Console build |
| Policies show "plug-in not installed" | Management plug-in for that KES version missing | Install plug-in on every console host |
| Server slow, events missing | SQL Express hit 10 GB, too many stored events | Reduce event retention, move to full SQL edition — see [TS-KSC-005](../../troubleshooting/kaspersky/TS-KSC-005-sql-express-database-full/README.md) |
| Devices never appear as managed | Port 13000 blocked or wrong server address in Network Agent | See [TS-KSC-001](../../troubleshooting/kaspersky/TS-KSC-001-devices-not-connecting-port-13000/README.md) |

## Knowledge Check

**Q1.** Which component actually talks to the Administration Server from a managed device, KES or Network Agent?

<details><summary>Answer</summary>

Network Agent. KES runs locally and is controlled by the Network Agent, which synchronizes policies, tasks, events and inventory with the Administration Server.

</details>

**Q2.** What is the main TCP port that Network Agents use to reach the Administration Server, and is the connection encrypted?

<details><summary>Answer</summary>

TCP 13000, using TLS. TCP 14000 is the legacy unencrypted alternative and should stay closed unless explicitly needed.

</details>

**Q3.** An administrator can open the Web Console login page but logging in fails with a server connection error. Which port between the Web Console service and the Administration Server do you check?

<details><summary>Answer</summary>

TCP 13299 (Open API). The browser reaches the Web Console on its HTTPS port (default 8080), but the Web Console service talks to the Administration Server on 13299.

</details>

**Q4.** Why is SQL Server Express a risk for a 3,000-device deployment that keeps 90 days of events?

<details><summary>Answer</summary>

Express limits each database to 10 GB. Events and inventory grow until the limit is reached; then the server cannot write and starts failing. Use a full SQL edition or strictly limit event storage.

</details>

**Q5.** Branch offices of 30 devices each are connected over slow WAN links. Secondary server or distribution point?

<details><summary>Answer</summary>

A distribution point. It caches updates and packages locally and can act as a connection gateway without the cost and administration of a full secondary server with its own database.

</details>

**Q6.** What is a virtual Administration Server used for?

<details><summary>Answer</summary>

Multi-tenancy, typically by service providers: each tenant gets isolated groups, policies and administrators inside one physical Administration Server.

</details>

**Q7.** Which console must you use with KSC 16 for Linux, and what version rule applies?

<details><summary>Answer</summary>

The KSC Web Console; its version must match the server version (Web Console 16 for KSC 16). The MMC Administration Console is not supported with KSC for Linux.

</details>

**Q8.** Why should the remote installation account not be a Domain Admin?

<details><summary>Answer</summary>

It is stored in KSC tasks and used on many endpoints. If an endpoint is compromised, a Domain Admin credential exposed there compromises the whole domain. A dedicated account with local admin rights only on client computers limits the blast radius.

</details>

**Q9.** You updated KES on clients to a new version but cannot see the new settings in the policy. What is missing?

<details><summary>Answer</summary>

The matching management plug-in (MMC) or web plug-in (Web Console) for the new KES version.

</details>

## Labs

| Lab | Level | Description |
|---|---|---|
| [ksc-lab-01-01-administration-server-install](labs/ksc-lab-01-01-administration-server-install/README.md) | Fundamentals | Prepare KSC01 (domain member, SQL Server Express, service accounts, firewall rules), install KSC 15.1 and the Web Console, and verify ports and services |
| [ksc-lab-01-02-web-console-hierarchy-virtual-servers](labs/ksc-lab-01-02-web-console-hierarchy-virtual-servers/README.md) | Intermediate | Web Console on a separate host trusting the server certificate on TCP 13299, scoped firewall rules, a branch secondary Administration Server behind an R1 ACL, policy inheritance through the hierarchy and a virtual Administration Server for delegation |
| [ksc-lab-01-03-ksc-linux-deployment-fault-hunt](labs/ksc-lab-01-03-ksc-linux-deployment-fault-hunt/README.md) | Advanced | KSC Linux 16.x with PostgreSQL, IAM and Web Console 16, ufw port design, a scripted health check, and a five-fault hunt (DBMS, firewall order, IAM, loopback FQDN, stale DNS) |

Next: [Module 02 — Discovery and Agent Deployment](../02-discovery-and-agent-deployment/README.md).

### References

- Kaspersky Security Center 15.1 for Windows help: <https://support.kaspersky.com/KSC/15.1/en-US/>
- Ports used by Kaspersky Security Center — search this title in the KSC 15.1 help above
- Hardware and software requirements — search this title in the KSC 15.1 help above
- Kaspersky Security Center Linux help: <https://support.kaspersky.com/KSC/16/en-US/>
- Kaspersky training: <https://www.kaspersky.com/enterprise-security/training>

Kaspersky renumbers help articles between versions, so this academy links to the help start pages and names the article titles to search for.

## ملخص بالعربية

**Kaspersky Security Center (KSC)** هو خادم الإدارة المركزي لمنتجات Kaspersky على الأجهزة الطرفية. يتكون
من **خادم الإدارة** (خدمة `kladminserver`) و**قاعدة بيانات** منفصلة (SQL Server أو MySQL أو MariaDB أو
PostgreSQL حسب الإصدار) و**Network Agent** على كل جهاز، وهو المسؤول عن الاتصال بالخادم وتطبيق السياسات
والمهام، وليس برنامج الحماية KES نفسه. للإدارة توجد **Administration Console** المبنية على MMC و**Web
Console** عبر المتصفح، وتنقل Kaspersky الميزات الجديدة تدريجياً إلى Web Console ومنصة OSMP.

الإصدار الحالي لنظام Windows هو 15.1، ولنظام Linux هو 16.x ويعمل فقط مع Web Console بنفس الإصدار. نسخة
SQL Server Express محدودة بحجم 10 GB لقاعدة البيانات، لذا تصلح للمختبرات والمواقع الصغيرة فقط.

المنافذ الأساسية: TCP 13000 لاتصال Network Agent المشفّر، و13291 لـ Administration Console، و13299
لـ Web Console و Open API، و8080 لصفحة Web Console، و UDP 15000 على الأجهزة. يجب التحقق منها دائماً من
قائمة المنافذ الرسمية. للتوسع نستخدم خوادم ثانوية أو افتراضية، ونقاط توزيع Distribution Points للفروع.
نستخدم حسابات خدمة مخصصة بدون صلاحيات Domain Admin، ونتحقق من توفر المنتج قانونياً في بلدك قبل التصميم.
