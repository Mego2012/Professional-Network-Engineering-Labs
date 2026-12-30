# Module 07 — Veeam ONE: Monitoring, Alarms, Business View and Reporting

**Scope:** Exam — VMCE+ (course *Veeam Data Platform: Monitor, Manage, Analyze*, Veeam ONE v13). Not part of the retired VMCE v12.

VMCE+ requires three courses, not one. After *Veeam Backup & Replication: Configure, Manage, and Recover*
(modules 01–06) comes **Veeam ONE**: the monitoring, alerting, analysis and reporting layer of Veeam Data Platform.
This module follows the twelve content blocks of the official course description (*Veeam Data Platform: Monitor,
Manage, Analyze*, data sheet 03062026). Veeam publishes these as **course contents, not exam objectives** — the topic
list below is the best public guide to what VMCE+ expects about Veeam ONE.

Module 06 introduced Veeam ONE as one monitoring option for VBR. Here it is the main subject: architecture and the
v13 database split (Microsoft SQL Server **plus** PostgreSQL), data collection modes, the alarm model, Business View,
virtual-infrastructure, VMware Cloud Director and Veeam Backup for Microsoft 365 monitoring, the Web Client, report
branding, dashboards and widgets, deployment projects, and the v13 observability features.

> **Versions (checked 2026-12-30 against the Veeam ONE 13 User Guide, build 13.2.0.8221):** Veeam ONE v13 is the
> current major version. The course data sheet names Veeam ONE v13. Menu names move between builds — confirm on
> <https://helpcenter.veeam.com/docs/one/>. Everything in this module is static review; nothing was run against a live
> Veeam ONE server.

## Learning Objectives

- Describe Veeam ONE components (Veeam ONE Server, Web Services, Client, Monitoring database on SQL Server, Reporting database on PostgreSQL, Veeam Analytics Service) and choose all-in-one or custom deployment.
- Install Veeam ONE v13, connect VBR, Hyper-V/vSphere and Veeam Backup for Microsoft 365 servers, pick a data collection mode and verify real-time and scheduled reporting data collection.
- Build an alarm model: rule types, severity, assignment and exclusions, notifications (email, Business View group owner, SNMP, script), suppression and remediation actions.
- Organise infrastructure with Business View: categories and groups, condition-based, tag-based and CSV-based categorisation, exclusions and group owners.
- Monitor vSphere and Hyper-V hosts, clusters, datastores and VMs; monitor VMware Cloud Director tenants; monitor Veeam Backup for Microsoft 365 jobs, proxies and repositories.
- Set up the Veeam ONE Web Client (access, roles, SSO and MFA), customise report settings and branding, build dashboards with widgets and share them safely.
- Use reporting techniques (report catalog, saved reports, Report Builder, schedules, delivery) and deployment projects for capacity simulation.
- Explain the v13 enhancements (new reporting engine on PostgreSQL, Veeam Analytics Service, Intelligent Diagnostics dashboard, access management, Veeam Intelligence) and validate a v12 → v13 upgrade.

## Exam Mapping

The VMCE+ registry (`certifications/veeam-vmce-plus.yaml`, domain 2.0) lists the twelve content blocks of the course.
They are course outlines published by Veeam, **not** an official exam objective list.

| VMCE+ topic | Course content block | Section below |
|---|---|---|
| 2.1 | Veeam ONE — Overview and Installation | 1, 2 |
| 2.2 | Veeam ONE — Configuration and Monitoring | 3 |
| 2.3 | Veeam ONE — Working with Alarms | 4 |
| 2.4 | Veeam ONE — Business View | 5 |
| 2.5 | Veeam ONE — Monitoring vSphere and Hyper-V Virtual Environments | 6 |
| 2.6 | Veeam ONE — VMware Cloud Director Monitoring | 7 |
| 2.7 | Veeam ONE — Backup for Microsoft 365 Monitoring | 8 |
| 2.8 | Veeam ONE Web Client Setup and Configuration | 9 |
| 2.9 | Customizing Report Settings and Branding | 10 |
| 2.10 | Dashboards and Widgets | 11 |
| 2.11 | Reporting Techniques and Deployment Projects | 12 |
| 2.12 | Elevating Observability with Veeam ONE v13 | 13 |

## Key Concepts

### 1. What Veeam ONE is and what it monitors

Veeam ONE monitors, alerts and reports on **Veeam Backup & Replication**, **Veeam Backup for Microsoft 365**,
**VMware vSphere**, **VMware Cloud Director** and **Microsoft Hyper-V** (including SCVMM). It answers questions that
job notifications cannot: which VMs are *not* protected, which workloads breach their RPO, when a repository will be
full, what changed in the infrastructure yesterday, and which business service a failing VM belongs to.

| Component | Role (v13) |
|---|---|
| **Veeam ONE Server** | Collects data from connected servers and stores it. Installs the Monitoring Service, Reporting Service, internal Web API and Veeam Analytics Service (server mode) |
| **Veeam ONE Web Services** | Hosts the **Web Client** (reports, dashboards, configuration) and renders reports; HTTPS **TCP 1239** by default |
| **Veeam ONE Client** | Windows console for real-time monitoring: alarms, performance charts, summary dashboards, Business View, alarm management |
| **Monitoring database** | Microsoft **SQL Server** (local or remote; setup can install SQL Server 2017 Express — 10 GB database limit) |
| **Reporting database** | **PostgreSQL** — new in v13 for the new reporting engine; setup can install PostgreSQL locally (17.x ships with the build checked) or use an existing instance; the account needs the superuser role |
| **Veeam Analytics Service** | Formerly "Veeam ONE agent". *Server* mode on the Veeam ONE server analyses logs and signatures; *client* mode is deployed on each connected VBR server to collect logs and run **remediation actions** |

```mermaid
flowchart LR
    subgraph MON["MON01 10.0.100.42 — Veeam ONE Server + Web Services"]
        MS["Monitoring Service"] --- RS["Reporting Service"]
        RS --- WEB["Web Client :1239"]
        AS["Analytics Service (server)"]
    end
    SQL[("SQL Server<br/>monitoring DB :1433")]
    PG[("PostgreSQL<br/>reporting DB :5432")]
    MS --- SQL
    RS --- PG
    VBR["VBR01 10.0.100.40<br/>Analytics Service (client)"] -- "2805 data + remediation" --> MS
    HV["HV01 Hyper-V 10.0.100.41<br/>WMI 135/445 + RPC"] --> MS
    VBO["VBO01 VB365 10.0.100.65<br/>REST 4443"] --> MS
    CLI["Veeam ONE Client<br/>ADM01"] -- "139/445" --> MS
    ADM["Browser ADM01"] -- "HTTPS 1239" --> WEB
```

### 2. Installation and deployment scenarios

| Scenario | Layout | Use |
|---|---|---|
| **All-in-one** | Server, Web Services and Client on one machine; SQL Server and PostgreSQL local or remote | Small and medium environments, labs |
| **Custom** | Veeam ONE Server and Web Services on separate machines; remote SQL Server and PostgreSQL; extra Clients on admin workstations | Large environments; Veeam recommends remote databases for production |

Planning checklist (Veeam ONE 13 User Guide):

- **Hardware (all-in-one):** 4 cores, 8 GB RAM minimum (16 GB recommended), 50 GB for the product plus database space;
  add 0.03 vCPU and 60 MB RAM per connected VBR server. Size the database with the Veeam ONE Database Calculator.
- **OS:** 64-bit Windows Server 2016–2025 or Windows 10/11 (supported builds only).
- **Databases:** SQL Server 2016 SP3–2025, Azure SQL Database or Amazon RDS for SQL Server for monitoring data;
  **PostgreSQL** for reporting data (required from v13). Optional SSRS / Power BI Report Server integration.
- **Service account:** member of the local *Veeam ONE Administrators* group; rights on the monitored servers
  (VBR: see the Analytics Service deployment credentials; VB365: local Administrator on the VB365 server).
- **Licence:** paid (perpetual or subscription, per socket or per instance; rental for VCSP), **30-day evaluation**,
  **NFR**, or **Community Edition** (no licence file, no expiration, limited features, 10 VBR monitored instances
  free; deployment projects and Veeam Intelligence are not available in Community Edition).
- **Data collection mode** (chosen in setup, changed later in the *Veeam ONE Settings Utility*):

| Mode | When | Effect (examples from the user guide) |
|---|---|---|
| *Veeam backup data and virtual infrastructure* | Default for most sites | vSphere real-time sampling every 20 s, Hyper-V 60 s, VM file data collected (Active Snapshots and Garbage Files reports) |
| *Veeam backup data and large-scale virtual infrastructure* | Very large vSphere/Hyper-V estates | Coarser sampling (5 min real time), fewer counters, no VM file collection |
| *Veeam Backup Data Only* | Only data protection monitoring is wanted | No virtual infrastructure performance collection |

### 3. Configuration and monitoring

After setup you **connect servers** (Veeam ONE Client *Add Server* or Web Client *Configuration → Data Collection*):
vCenter Server or standalone ESXi, Hyper-V hosts/clusters or SCVMM, VMware Cloud Director, VBR servers (Windows or
Veeam Software Appliance), Enterprise Manager and Veeam Backup for Microsoft 365. Connection settings propagate to all
components:

- **Veeam ONE Client** collects data from connected servers in **real time** (alarms, performance charts).
- **Web Client** collects **reporting data on a schedule** — by default on weekdays at 03:00, with a first session
  right after installation. Run *Start report data collection* manually after big changes.

Ports you will open most often:

| From → To | Port | Purpose |
|---|---|---|
| Veeam ONE → vCenter / ESXi / VCD | TCP 443 (ESXi CIM 5989; tags 10080 on old vCenter) | API data collection |
| Veeam ONE → Hyper-V, Windows guests | TCP 135, 445, 49152–65535 | WMI and remote registry (create firewall rules manually) |
| Veeam ONE → Linux guests | TCP 22 | Guest processes/services over SSH |
| Veeam ONE → VBR 13.0.1+ (Windows) / VBR Linux appliance | TCP 443 | Deploy Veeam Analytics Service |
| VBR / EM → Veeam ONE | TCP 2805 | Analytics Service data to the Monitoring Service |
| Veeam ONE → VB365 | TCP 4443 (REST), 5985/5986, 135/445 | VB365 REST API, WMI |
| Veeam ONE → SQL Server / PostgreSQL | TCP 1433 / 5432 | Databases |
| Client → Server | TCP 139/445, UDP 137 | Veeam ONE Client connection |
| Browser → Web Services | TCP 1239 | Web Client (HTTPS) |

Monitoring views in the Client are organised by inventory: **Veeam Backup & Replication**, **Veeam Backup for
Microsoft 365**, **Virtual Infrastructure**, **VMware Cloud Director** and **Business View**, each with Summary,
Alarms, performance (CPU, Memory, Disk, Network), Tasks & Events and, for VMs, Processes/Services tabs.

### 4. Working with alarms

| Element | Detail |
|---|---|
| **Alarm type** | The object type the alarm applies to (VM, host, datastore, backup job, repository, VB365 job…). Chosen when the alarm is created and **cannot be changed later** |
| **Rules** | Up to **8 rules**, linkable with AND/OR: **state-based**, **event-based**, **based on existing alarms**, **based on resource usage counters** (thresholds and duration) |
| **Severity** | Error (red), Warning (yellow), Resolved (green), Information |
| **Assignment** | Objects or containers in any inventory (VBR, VB365, Virtual Infrastructure, VCD, Business View) with explicit **exclusions** |
| **Notifications** | *Send email to a default group*, *Send email to Business View group owner*, *Send email notification* (specific recipients), *Send SNMP trap*, *Run script* (runs on the Veeam ONE server; parameters `%1` alarm name, `%2` node, `%3` summary, `%4` time, `%5` status, `%6` previous status …). Conditions: errors and warnings, errors only, resolved, any state |
| **Suppression** | During **Veeam Backup activity** (vSphere and Hyper-V alarms; needs a connected VBR server), during **snapshot creation/deletion** (vSphere only), or on a **weekly schedule** (maintenance windows). Suppressed alarms send nothing; if the condition persists after suppression ends, the alarm fires |
| **Remediation actions** | **Predefined** actions for some out-of-the-box backup alarms (one per severity) or **custom scripts** (one or more per severity). Resolution **manual** (approve — the default for predefined actions) or **automatic**. Veeam ONE tries 3 times; success sets the alarm to Acknowledged. Backup-side actions need the Analytics Service on the VBR server |
| **Operations** | Acknowledge, resolve, add knowledge-base notes, export/import alarm definitions, alarm reports (most frequent alarms, alarm history) |

Alarms can also be created from a **task/event** (event-based rule), from a **performance chart counter**
(usage-counter rule) and from an in-guest **process or service** (state rule).

```mermaid
flowchart TB
    C["Collected data / event"] --> R{"Rules (≤ 8, AND/OR)"}
    R -- "no match" --> N0["no alarm"]
    R -- "match" --> S{"Suppressed?<br/>backup activity, snapshot, schedule"}
    S -- "yes" --> W["wait; re-evaluate at end of window"]
    S -- "no" --> A["Alarm: Warning / Error"]
    A --> NT["Notifications<br/>email, BV owner, SNMP, script"]
    A --> RM["Remediation<br/>manual approval or automatic, 3 tries"]
    RM -- "success" --> ACK["Acknowledged"]
```

Design rules: alert on **actionable** conditions only, route by audience (backup team, application owner via Business
View owner, security team), suppress during known maintenance, and measure delivery time (lab 06-02 did this).

### 5. Business View

Business View groups infrastructure objects by **business meaning** (department, SLA tier, application, location,
owner) so alarms, dashboards and reports follow the business rather than the hypervisor tree. Objects: VMs, hosts,
clusters, datastores, and backup objects (Veeam agents, SMB shares in CSV imports).

| Categorisation method | How it works | Membership |
|---|---|---|
| **Single-parameter** | One group per unique value of a property (e.g. guest OS) | Dynamic |
| **Multiple-condition** | Conditions on properties (Equals, Starts with, Contains, Wildcard …, AND/OR, 3 nesting levels); each group can have an **owner email** | Dynamic |
| **Grouping expressions** | An expression builds a set of groups from attributes (e.g. part of the VM name) | Dynamic |
| **vCenter tags / SCVMM custom properties** | Imported at each data collection as read-only categories | Follows the tags |
| **CSV import once** | Columns `Server`, `ObjectType`, `MoRef` + one column per category; value = group, empty, or `Excluded` | Static |
| **CSV synchronisation** | Same file re-imported every collection; optional script runs first to refresh it | Follows the file |
| **Manual** | Drag objects into static groups | Static |

Rules: you cannot sync from vCenter/SCVMM **and** from a CSV at the same time; switching source deletes previously
imported categories. **Global exclusions** remove objects (e.g. templates, powered-off test VMs) from categorisation;
*Hide ungrouped objects* hides the *Uncategorized* group. Veeam Recovery Orchestrator (module 08) builds its recovery
groups on the Business View engine of its embedded Veeam ONE server.

### 6. Monitoring vSphere and Hyper-V

| Area | vSphere | Hyper-V |
|---|---|---|
| Inventory | vCenter → datacenters → clusters → hosts → VMs; datastores | SCVMM / clusters → hosts → VMs; CSVs, local and SMB storage |
| Summary dashboards | Infrastructure, cluster, host, datastore, VM summaries with top-N and alarms | Same model for Hyper-V objects |
| Performance | CPU ready, memory ballooning/swap, datastore latency, network | CPU, dynamic memory, CSV and disk latency, network |
| Typical alarms | Host connection, datastore free space, VM snapshot age/size, CPU ready, VM with no heartbeat | Host availability, CSV free space, checkpoint age, VM integration services |
| Guest monitoring | Windows processes/services (WMI), Linux (SSH) | Same; Hyper-V guest credentials are requested in setup/upgrade |
| Web Client dashboards | vSphere Trends, Alarms, Hosts and Clusters, Datastores, VMs, Infrastructure, Capacity Planning | Hyper-V Trends, Alarms, Hosts and Clusters, Datastores, VMs, Infrastructure |

Approach: start at the Summary dashboard, open the alarm, drill into the performance chart of the affected object,
compare with the parent (host or datastore), check Tasks & Events for the change that started it, then decide.

### 7. VMware Cloud Director monitoring

Veeam ONE connects to the VCD REST API (TCP 443) and shows the cloud hierarchy: **VCD cells → provider VDCs →
organizations → organization VDCs → vApps → VMs**. Summary dashboards exist for each level (VCD Infrastructure
Summary, Provider VDCs Overview, Organizations Overview, Organization VDC Summary, vApp Summary, VM Summary).

| Need | Feature |
|---|---|
| Provider capacity | Provider VDC CPU, memory and storage usage counters; capacity reports |
| Tenant SLA | Organization VDC storage usage, vApp/VM state alarms |
| Tenant self-service | **Restricted access**: VCD organization users (and vSphere users with object permissions) see only their objects in published reports and dashboards |
| Data collection mode | VCD counters are not collected in *Backup Data Only* mode |

### 8. Veeam Backup for Microsoft 365 monitoring

Connect the VB365 server (account: **local Administrator** on the VB365 server; REST API on **TCP 4443**; Veeam ONE
can enable the REST service remotely over WinRM 5985/5986). Veeam ONE monitors **cloud organisations only** — hybrid
and on-premises Exchange protection is not monitored.

| View | What you check |
|---|---|
| Summary dashboards | Jobs, proxies, proxy pools, repositories, backup window |
| Alarms | Job failed/warning, repository space, proxy state, licence, connection to the VB365 server |
| Data protection | Latest job status per organisation and object type (Exchange, SharePoint, OneDrive, Teams) |
| Performance | CPU, memory, disk, network of VB365 servers and proxies — bottleneck hunting |
| Protected data / reports | Protected and unprotected users, SLA compliance, job history, restore operator activity, security and audit overview dashboard |

### 9. Web Client setup and configuration

Open `https://mon01.corp.example.com:1239/`. *Configuration* (top right) holds: **Data Collection** (connected servers,
schedule, Analytics Service management, Intelligent Diagnostics signatures), **Reporting** (branding, SSRS, report
settings), **Access Management** (users and groups, identity providers, MFA), **Notifications**, licence and other
settings.

| Role / group | Access |
|---|---|
| **Veeam ONE Administrators** (local group, must contain the service account) | Everything, including configuration |
| **Veeam ONE Power Users** | All Web Client tabs except configuration; read access in the Client; can run report/dashboard scheduling scripts — add with care |
| **Veeam ONE Read-Only Users** | Reports and monitoring data, no configuration changes |
| **Veeam ONE Backup Administrators** (role assigned in Access Management) | Scoped, mostly read access to the backup servers assigned |
| Restricted (multi-tenant) users | Only the vSphere/VCD objects they hold permissions on |

**SSO:** SAML 2.0 identity providers (SP entity ID `https://<FQDN>:<port>/api/Saml2/<Client ID>`, signed assertions,
NameID in email-address format matching the user name). **MFA:** TOTP for Web Client *and* Client logins, enabled
globally then overridden per user; SAML users bypass Veeam ONE MFA — enforce it at the identity provider. Prefer
domain groups over local accounts for administration.

### 10. Report settings and branding

| Setting | Detail |
|---|---|
| **Report branding** | *Configuration → Reporting → Report branding*: replace the default header with an image (PNG, JPEG, JPG or BMP); *Reset to Default* restores it. Branding appears in **scheduled or downloaded PDF/XLSX** reports, for legacy and new-engine reports |
| Report parameters | Scope (infrastructure objects or Business View groups), time interval, thresholds, grouping |
| Date/time format | Configurable for report output |
| Save a customised report | Save to **My Reports** (needed for scheduling, sharing and Report Builder) |
| SSRS / Power BI Report Server | Optional external rendering; from 13.2 configure over **HTTPS only** |

### 11. Dashboards and widgets

Dashboards are pages of **widgets** (charts, tables, counters). Veeam ONE ships **predefined dashboards** (Veeam Backup
& Replication, Heatmap, Veeam Backup for Microsoft 365, VB365 Security and Audit Overview, vSphere and Hyper-V Trends,
Alarms, Hosts and Clusters, Datastores, VMs, Infrastructure, vSphere Capacity Planning).

| Task | How |
|---|---|
| Custom dashboard | *Dashboards → Create*, name and description, then *New Widget* from **widget packs** (VBR, VB365, vSphere, Hyper-V) or a widget built from a report; set scope, jobs, interval, top-N |
| Layout | Preview image and colour, drag/resize widgets, clone a dashboard instead of editing a predefined one |
| Delivery | **Schedule** dashboards by email; view delivery results |
| Sharing | **Public access** toggle (Veeam ONE users, including vSphere/VCD users with permissions; predefined dashboards are public by default) or **Direct link** (copy link; *Reset Link* invalidates the old one) — use for intranet/SharePoint embedding |

### 12. Reporting techniques and deployment projects

| Technique | Use |
|---|---|
| **Report Catalog** | Hundreds of predefined reports grouped by product (VBR, VB365, vSphere, Hyper-V, VCD) and purpose (protection, capacity, configuration tracking, optimisation, audit) |
| **Saved reports (My Reports)** | Custom parameters kept; folders; prerequisite for schedules, sharing and Report Builder |
| **Report schedules** | Email, disk or network share; one report or a folder of reports; view delivery results |
| **Share report** | Public access or direct link, as for dashboards |
| **Report Builder** | Merges sections from several saved reports into one document |
| **Data Sovereignty** reports | Where production data, backups, copies and replicas live, based on VBR locations |
| **Deployment projects** | *What-if* capacity simulation: add/evict hosts, add/decommission VMs in a **container** (host or cluster) with due dates. New VMs are assumed to use all provisioned resources; an existing VM used as a model uses its average consumption this week; storage must fit all virtual disks. Results: success, success with warnings (thresholds breached but below 100 %), failure. Overlapping projects are recalculated. **Not available in Community Edition** |

Reporting technique that works: one audience → one saved report → one schedule → one owner. Executives get a monthly
protection/RPO summary; operators a daily exceptions list; capacity planners a weekly forecast.

### 13. Elevating observability with Veeam ONE v13

| v13 change | What it means |
|---|---|
| **New reporting engine on PostgreSQL** | Reporting database moves to PostgreSQL; monitoring data stays on SQL Server. Plan, size, back up and patch **both** databases. Upgrade to 13.1 re-collects report data |
| **Veeam Analytics Service** | Replaces the Veeam ONE agent; client side on VBR collects logs/data and runs remediation; installed over TCP 443 on VBR 13.0.1+ and the Linux appliance; needs two-way DNS (including PTR); one owner Veeam ONE per VBR server |
| **Intelligent Diagnostics dashboard** | Web Client page with critical VID issues, signature package version, servers with VID disabled, alarms by day, top signatures |
| **Access Management** | Users and groups, SAML SSO identity providers and MFA in the Web Client |
| **Veeam Intelligence** | AI assistant (Basic mode: documentation; Advanced mode: reads Veeam ONE API data). Administrators only; needs internet access; not for Community or expired-support perpetual licences; queries leave your organisation |
| **Reporting integration** | SSRS/Power BI Report Server over HTTPS only (13.2) |

**Upgrade path:** v12 (12.0.0.2498 or later) → v13 with the setup wizard (component review, licence, service account,
configuration check, **Reporting Database** (PostgreSQL), ports, **upgrade Analytics Service agents**, certificate,
Hyper-V guest credentials, updates). **Validate** afterwards: data collection sessions succeed for every server,
reports render with expected history, alarms fire and notifications arrive, dashboards and schedules still deliver.

## Configuration Reference

```powershell
# Veeam ONE has no public PowerShell module; these Windows-side checks prepare and verify MON01.
# Firewall: allow the Web Client and the Analytics Service listener on the Veeam ONE server (lab values).
New-NetFirewallRule -DisplayName 'Veeam ONE Web Client 1239' -Direction Inbound -Protocol TCP -LocalPort 1239 -Action Allow
New-NetFirewallRule -DisplayName 'Veeam ONE Analytics 2805' -Direction Inbound -Protocol TCP -LocalPort 2805 `
    -RemoteAddress 10.0.100.40 -Action Allow

# Services and listening ports after installation
Get-Service -DisplayName 'Veeam ONE*', 'Veeam Analytics*', 'postgresql*' | Select-Object Status, Name, DisplayName
Get-NetTCPConnection -State Listen -LocalPort 1239, 2714, 2741, 2742, 2743, 2805, 5432 -ErrorAction SilentlyContinue |
    Select-Object LocalPort, OwningProcess

# Membership of the Veeam ONE security groups (local groups created by setup)
Get-LocalGroupMember -Group 'Veeam ONE Administrators'
Get-LocalGroupMember -Group 'Veeam ONE Read-Only Users'

# Two-way DNS that the Analytics Service needs
Resolve-DnsName vbr01.corp.example.com; Resolve-DnsName 10.0.100.40 -Type PTR
```

```text
# Business View CSV (static import) — mandatory columns, then one column per category
Server,ObjectType,MoRef,SLA Tier,Application
hv01.corp.example.com,HvVirtualMachine,<VM UUID>,Tier 1,ERP
hv01.corp.example.com,HvVirtualMachine,<VM UUID>,Excluded,
```

Scripts used in the labs: [Test-VeeamOnePrerequisites.ps1](labs/vone-lab-07-01-deploy-and-connect/scripts/Test-VeeamOnePrerequisites.ps1),
[bv_csv.py](labs/vone-lab-07-02-alarms-business-view-and-dashboards/scripts/bv_csv.py),
[alarm_ticket.py](labs/vone-lab-07-02-alarms-business-view-and-dashboards/scripts/alarm_ticket.py),
[repo_forecast.py](labs/vone-lab-07-03-v13-upgrade-observability-and-capacity/scripts/repo_forecast.py) and
[upgrade_check.py](labs/vone-lab-07-03-v13-upgrade-observability-and-capacity/scripts/upgrade_check.py).

## Verification Commands

| Check | Expect |
|---|---|
| `Get-Service -DisplayName 'Veeam ONE*'` on MON01 | Monitoring, Reporting and Web services running |
| Web Client *Configuration → Data Collection* | Every server listed, last session *Success*, Analytics Service installed on VBR01 |
| Veeam ONE Client inventory | VBR, VB365, Virtual Infrastructure and Business View trees populated |
| *Alarm Management* | Custom alarms enabled, assignment and exclusions as designed |
| Trigger a test condition | Alarm in the Client; notification received; remediation logged |
| Business View tree | Categories and groups as designed; *Uncategorized* only holds expected objects |
| Scheduled report / dashboard | *View delivery results* shows success; PDF shows the custom header |
| PostgreSQL | `psql -h pgs01 -U <admin> -l` lists the Veeam ONE reporting database (custom deployment) |

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Web Client loads, reports empty after install | First report data collection still running or failed | *Data Collection* → check session; run *Start report data collection* |
| VBR server shows no data | Analytics Service not installed (ports 443/135/445 blocked, Host Management request not approved on the appliance), or owned by another Veeam ONE | Install/repair from *Data Collection*; check DNS both ways and TCP 2805 to MON01 |
| Hyper-V performance charts empty | WMI/RPC blocked (135, 445, 49152–65535) | Add firewall rules on the host; Veeam ONE does not create them |
| Alarm storm every night | High CPU/IO alarms during backup windows | Enable *Veeam Backup activity* suppression or a schedule |
| Remediation action never runs | Resolution type manual and nobody approves, or Analytics Service missing | Approve in the alarm, or set automatic for safe actions; deploy the service |
| Business View groups vanished | Categorisation source switched (tags ↔ CSV) | Re-import; only one sync source at a time |
| Custom header missing in report | Viewing in the browser | Branding shows in scheduled or downloaded PDF/XLSX |
| Setup stops at Reporting Database | No PostgreSQL instance / account lacks superuser | Install new instance or grant superuser |
| VB365 server cannot be added | Account not local admin; REST 4443 or WinRM blocked | Fix rights and ports |
| Deployment projects missing | Community Edition | Use a trial/NFR or paid licence |

## Knowledge Check

**Q1.** Which two database engines does Veeam ONE v13 need, and what does each hold?

<details><summary>Answer</summary>

Microsoft SQL Server for the monitoring database (configuration, monitoring data) and PostgreSQL for the reporting
database used by the new v13 reporting engine. Both can be local or remote; remote is recommended for production.

</details>

**Q2.** A host CPU alarm fires every night between 22:00 and 23:30 while backups run. What do you change?

<details><summary>Answer</summary>

Enable alarm suppression during *Veeam Backup activity* (needs the VBR server connected) or a weekly suppression
schedule for the window; keep the alarm active for the rest of the day.

</details>

**Q3.** What is the difference between real-time and scheduled data collection?

<details><summary>Answer</summary>

The Client/Monitoring Service collects in real time for alarms and performance charts; the Web Client collects
reporting data on a schedule (weekdays 03:00 by default) for reports and dashboards.

</details>

**Q4.** Name three ways to populate Business View groups.

<details><summary>Answer</summary>

Condition-based categorisation (single-parameter, multiple-condition, grouping expressions), import of vCenter tags /
SCVMM custom properties, CSV import (once or synchronised), or manual static groups.

</details>

**Q5.** Why might a custom logo not appear in a report?

<details><summary>Answer</summary>

Branding is applied to scheduled or downloaded PDF/XLSX output, not to the on-screen preview; also check the image
format (PNG, JPEG, JPG, BMP).

</details>

**Q6.** What does a deployment project tell you and when is it a warning?

<details><summary>Answer</summary>

Whether a host/cluster can absorb planned changes (new VMs, new or evicted hosts, decommissioned VMs) by a due date.
"Success with warnings" means thresholds are breached but usage stays below 100 %.

</details>

**Q7.** Which component runs remediation actions on a VBR server in v13?

<details><summary>Answer</summary>

The Veeam Analytics Service in client mode, deployed on the VBR server when it is connected to Veeam ONE.

</details>

**Q8.** How do you prove that a v12 → v13 upgrade worked?

<details><summary>Answer</summary>

Check that every data collection session succeeds, historical reports render, alarms fire and notifications arrive,
scheduled reports/dashboards deliver, and the Analytics Service on each VBR server is upgraded.

</details>

## Labs

| Lab | Level | Description |
|---|---|---|
| [vone-lab-07-01-deploy-and-connect](labs/vone-lab-07-01-deploy-and-connect/README.md) | Fundamentals | All-in-one Veeam ONE v13 with SQL Server Express and PostgreSQL, connect VBR, Hyper-V and VB365, data collection mode, Web Client access, first alarms, dashboards and a branded report |
| [vone-lab-07-02-alarms-business-view-and-dashboards](labs/vone-lab-07-02-alarms-business-view-and-dashboards/README.md) | Intermediate | Business View from a generated CSV, owner-routed alarms with suppression and a ticketing script, remediation actions, VCD and VB365 alarm design, a custom dashboard and shared reports, injected faults |
| [vone-lab-07-03-v13-upgrade-observability-and-capacity](labs/vone-lab-07-03-v13-upgrade-observability-and-capacity/README.md) | Advanced | Custom deployment with remote SQL Server and PostgreSQL, v12 → v13 upgrade validation, Intelligent Diagnostics, SSO/MFA, deployment projects checked against an independent forecast, timed fault hunt |

### References

- Veeam ONE 13 User Guide: <https://helpcenter.veeam.com/docs/one/userguide/about_one.html>
- Architecture, deployment scenarios, system requirements, ports: <https://helpcenter.veeam.com/docs/one/userguide/architecture.html>
- Alarms, suppression and remediation: <https://helpcenter.veeam.com/docs/one/userguide/about_alarms.html>
- Business View CSV structure: <https://helpcenter.veeam.com/docs/one/userguide/bv_import_export_csv.html>
- Deployment projects: <https://helpcenter.veeam.com/docs/one/userguide/deployment_projects.html>
- Course description *Veeam Data Platform: Monitor, Manage, Analyze*: <https://www.veeam.com/veeam_vdp_monitor_manage_analyze_on-demand_one_ds.pdf>

## ملخص بالعربية

Veeam ONE هو طبقة المراقبة والتنبيه والتحليل والتقارير في Veeam Data Platform، وهو الدورة الثانية الإلزامية لشهادة
VMCE+. يتكون من Veeam ONE Server الذي يجمع البيانات، وWeb Services التي تقدم الـ Web Client على المنفذ 1239، وVeeam
ONE Client للمراقبة اللحظية، وقاعدة مراقبة على SQL Server، وقاعدة تقارير على **PostgreSQL** وهي جديدة في الإصدار 13،
وخدمة **Veeam Analytics Service** التي تُثبت على خوادم VBR لجمع البيانات وتنفيذ إجراءات المعالجة. تتعلم في هذه الوحدة
التثبيت الموحد والموزع، وأوضاع جمع البيانات، وبناء الإنذارات بقواعدها وشدتها وإسنادها وإشعاراتها وكتمها وإجراءات
المعالجة اليدوية والتلقائية، وتصنيف البنية حسب الأعمال عبر Business View، ومراقبة vSphere وHyper-V وVMware Cloud
Director وVeeam Backup for Microsoft 365، وإعداد الـ Web Client بالأدوار وSSO وMFA، وتخصيص هوية التقارير، وبناء
اللوحات بالـ Widgets ومشاركتها، وتقنيات التقارير ومشاريع النشر لمحاكاة السعة، ثم مزايا الإصدار 13 والتحقق من الترقية.
