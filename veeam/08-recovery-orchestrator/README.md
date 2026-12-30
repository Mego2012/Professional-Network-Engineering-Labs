# Module 08 — Veeam Recovery Orchestrator: Orchestrated, Tested and Documented Disaster Recovery

**Scope:** Exam — VMCE+ (course *Veeam Data Platform: Scale, Automate, Secure*, Veeam Recovery Orchestrator). Not part of the retired VMCE v12.

The third VMCE+ course moves from *having* backups and replicas to *recovering an application* on demand, in the
right order, with proof. **Veeam Recovery Orchestrator** (VRO, "Orchestrator") sits on top of Veeam Backup &
Replication and Veeam ONE: it turns replicas, backups and storage snapshots into **recovery plans**, checks them every
day, tests them in isolated **DataLabs**, runs them with one action, and writes the reports auditors ask for.

This module follows the seven content blocks of the official course description (*Veeam Data Platform: Scale,
Automate, Secure*, data sheet 04222026). They are **course contents, not exam objectives**.

> **Versions (checked 2026-12-30):** the course data sheet names **VRO v7** integrated with **VBR v12.x**. The current
> product is **Veeam Recovery Orchestrator 13** (user guide build 13.2.0.224), aligned with VBR v13. This module teaches
> v13 and marks what changed (Hyper-V restore targets, PostgreSQL reporting database for the embedded Veeam ONE, clean
> room recovery, VBR 12.3+ requirement for agents). Confirm on <https://helpcenter.veeam.com/docs/vro/userguide/overview.html>.
> Nothing here was run against a live Orchestrator server.

## Learning Objectives

- Describe the Orchestrator architecture (Orchestrator Server Service, Web UI, embedded Veeam ONE, SQL Server, PostgreSQL, Orchestrator agents) and its deployment limits.
- Configure Orchestrator: initial configuration, scopes, roles (Administrator, Plan Author, Plan Operator), MFA, credentials, notifications, report retention, licensing.
- Build recovery locations (original VM location, VMware vSphere, Microsoft Hyper-V, storage, Microsoft Azure) and use vSphere tags and Business View categories to form recovery groups.
- Create replica, CDP replica, restore, storage and cloud plans; explain plan modes and states; run, halt, undo, reset, fail over permanently, fail back and commit.
- Group multi-tier applications with correct order, parallelism, critical steps, verification steps and reprotection.
- Integrate VBR servers with Orchestrator agents, template jobs, the Veeam Job Actions step and the clean room role.
- Test and monitor plans: readiness checks, DataLab tests with lab groups, malware scans, schedules, dashboard and reports.
- Extend Orchestrator for real-world use: PowerShell custom scripts with parameter variables, customised report templates, the REST API and delegated scopes.

## Exam Mapping

The VMCE+ registry (`certifications/veeam-vmce-plus.yaml`, domain 3.0) lists the seven content blocks of the course
word for word. They are course outlines published by Veeam, **not** an official exam objective list.

| VMCE+ topic | Course content block (official description) | Section below |
|---|---|---|
| 3.1 | Configuration — infrastructure, recovery locations, permissions and server settings | 1, 2 |
| 3.2 | Recovery Essentials — recovery locations and vSphere tags | 3 |
| 3.3 | Orchestrator Plans — basic plans and simulated failover | 4 |
| 3.4 | Application Grouping and Dependencies — multi-tier applications | 5 |
| 3.5 | Veeam Backup & Replication Integration | 6 |
| 3.6 | Monitoring and Testing | 7 |
| 3.7 | Real-World Applications — usage, customisations and extensions | 8 |

## Key Concepts

### 1. Architecture

| Component | Role |
|---|---|
| **Veeam Orchestrator Server Service** | Core: recovery plans, roles and permissions, scheduling, execution |
| **Orchestrator Web UI** | Browser UI, TCP **9898** from workstations; the UI talks to a remote server service on TCP 12348 |
| **Embedded Veeam ONE Server** | Full Veeam ONE edition used for inventory and **Business View** categorisation; its Reporter on TCP 1239 |
| **SQL Server** | Orchestrator configuration database and embedded Veeam ONE monitoring database (Express for evaluation only; Enterprise recommended, may be remote) |
| **PostgreSQL** | Reporting database of the embedded Veeam ONE (version 17 installed by default in v13) |
| **Orchestrator agent** | Deployed on every VBR server (Windows, or the Veeam Software Appliance) to run orchestration commands; the server reaches agents on TCP **8888**, VBR servers connect back on 443 |
| Optional | vCenter Servers, SCVMM, standalone Hyper-V/Azure Local clusters, NetApp SVMs, HPE storage, Microsoft Azure (through the VBR compute account) |

**Deployment limits (v13):** Windows Server 2016–2025 (domain or workgroup), not Server Core, not a domain controller,
not on a machine already running Veeam ONE, not together with Enterprise Manager; Orchestrator UI authentication is
**NTLM only**; NAT between Orchestrator and VBR servers is not supported; VBR servers must run **12.3 or later**
(some v13 features need VBR 13). Accounts: the agent account needs local Administrator **and** Veeam Backup
Administrator on the VBR server; service accounts need local Administrator and *Log on as a service*; UI users need
*Allow log on locally*. VBR servers with MFA enforced for the connecting account cannot be added — use a dedicated
service account excluded from MFA.

```mermaid
flowchart LR
    subgraph PROD["Production 10.0.100.0/24"]
        VBR01["VBR01 10.0.100.40<br/>Orchestrator agent"]
        APP["DB01 / APP01 / WEB01"]
    end
    subgraph DR["DR site 10.1.100.0/24"]
        VBRDR01["VBRDR01 10.1.100.40<br/>Orchestrator agent<br/>Clean Room role"]
        HV02["HV02 / ESXi DR hosts"]
    end
    VRO01["VRO01 10.0.100.66<br/>Orchestrator Server + Web UI :9898<br/>embedded Veeam ONE + SQL + PostgreSQL"]
    VRO01 -- "8888 agent" --> VBR01
    VRO01 -- "8888 agent" --> VBRDR01
    VRO01 -- "443 vCenter / WMI Hyper-V" --> HV02
    ADM["Admin browser"] -- "HTTPS 9898" --> VRO01
    VBR01 -. "replication / backup copy" .-> VBRDR01
```

### 2. Configuration: access, infrastructure and server settings

Order recommended by the user guide: **access** (scopes, roles, MFA) → **infrastructure** (VBR agents, vCenter, Hyper-V,
storage) → **recovery locations** and custom groups → credentials, plan steps, template jobs, DataLabs, inventory access →
**general settings** (email server, report subscriptions, report retention).

| Item | Detail |
|---|---|
| **Scopes** | Containers for delegation (a department, site or customer). The *Default Scope* sees every inventory item; new scopes see **nothing** until an Administrator adds items in *Inventory Access* (recovery groups, recovery locations, credentials, template jobs, DataLabs) |
| **Roles** | **Administrator** — everything incl. *Administration*; **Plan Author** — create, edit, enable, disable, reset, test, scan plans, edit reports/templates, no scheduling/running; **Plan Operator** — readiness checks, test/scan/schedule/run **enabled** plans, reset only, reports read-only |
| **MFA** | TOTP (Google/Microsoft Authenticator), enabled globally on *Roles*; statuses Not configured / Configured / Disabled; Administrators reset a user's MFA. Keep a second Administrator (or an admin group) so you are never locked out |
| **Credentials** | Stored centrally (`DOMAIN\user`), used by steps (Windows Credentials, SQL Credentials) and agents; made available per scope |
| **Settings** | SMTP server and report subscriptions (PDF reports by email), report retention (default **full reports 1 year, summary reports 3 years**), UI inactivity timeout (default 60 minutes) |
| **Licensing** | VDP **Premium**, or VDP **Advanced** with additional Orchestrator licences (not Foundation); paid rental/subscription/perpetual; free **30-day evaluation** and **NFR** |

### 3. Recovery essentials: recovery locations and vSphere tags

**Recovery locations** are the targets of restore plans, cloud plans and failback. Four types in v13:

| Type | Used by | Notes |
|---|---|---|
| **Original VM Location** (built in) | Restore plans, failback | No resources to configure; you can still set datastore capacity level, backup copy preference, cross-location recovery and Instant VM Recovery |
| **VMware vSphere** | Restore plans, replica/CDP failback to a new location | Compute (cluster/host) and storage resources categorised into resource groups; network mapping; backup server and repositories (automatic or fixed) |
| **Microsoft Hyper-V** | Restore plans (vSphere and Hyper-V VM backups → Hyper-V) | New in v13 |
| **Storage** | Storage plans | Built from connected NetApp/HPE systems and vCenter compute |
| **Microsoft Azure** | Cloud plans | Needs an Azure compute account (Entra ID application) on the VBR server; recovered VMs are deployed without Azure Hybrid Benefit |

Recovery-location options that matter: **backup file selection** — *Automatic* (job holding the newest point), *Primary*,
*Backup Copy*, *SOBR Capacity Tier*; **Instant VM Recovery** (lower RTO, mandatory for Veeam Agent backups); a
**datastore capacity level** that recovery must not breach; whether recovery across VBR *locations* is allowed (data
sovereignty).

**vSphere tags → recovery groups.** The embedded Veeam ONE imports vCenter tags as Business View categories; Orchestrator
creates a recovery group per tag named **Category – Tag** (e.g. `DR-App – ERP`). Hyper-V uses SCVMM custom properties
(*Custom Property – Value*). Tagging in vCenter is therefore a DR action: tag a new VM and it joins its plan after the next
synchronisation (which can take more than 3 hours — force *Start report data collection* in the embedded Reporter at
`https://<vro-fqdn>:1239/`). Orchestrator also creates groups automatically for every VBR backup/replica/CDP job, agent
protection group and vSphere datastore, and a predefined Business View category **B&R Job** — never rename or edit it.

### 4. Orchestrator plans

| Plan type | Protects | Target |
|---|---|---|
| **Replica** | vSphere VM replicas | VMware vSphere |
| **CDP Replica** | vSphere VM CDP replicas | VMware vSphere |
| **Restore** | vSphere VM, Hyper-V VM and Veeam Agent backups | vSphere; Hyper-V (vSphere/Hyper-V VM backups) |
| **Storage** | VMs on datastores replicated by NetApp / HPE | VMware vSphere |
| **Cloud** | vSphere VM, Hyper-V VM and Veeam Agent backups | Microsoft Azure |

Plan wizard (all types): name, description and **contacts**; plan type; recovery groups from the scope; (restore/cloud)
recovery location; **RPO and RTO targets** (recorded in readiness, execution, audit and DataLab reports and on the
dashboard); report template; then steps per group. Every plan has two fixed groups: **Pre-plan steps** and
**Post-plan steps**.

| Modes | Meaning |
|---|---|
| **ENABLED** | Ready to check, test, scan and run; not editable; automatic report updates |
| **DISABLED** | Editable, testable; scheduled execution not available; no automatic reports |
| **IN-USE** | Running or in a stable post-run state; not editable |

| Verification state | Meaning |
|---|---|
| NEEDS VERIFIED | Never tested/scanned/checked, or changed since |
| VERIFIED | Last test/check/scan succeeded |
| NOT VERIFIED | Last test, check or scan failed |

Lifecycle of a replica plan: **Run** (failover; you retype your password) → *Permanent failover* (replicas become
production, failback no longer possible) **or** *Failback* to original/new location → *Commit failback* (or *Undo
failback*). At any point: **Halt**, **Undo** (e.g. undo failover powers off replicas and rolls back), **Reset** (clears
state). Restore plans: run/schedule, halt, reset. **Simulating failover** = readiness check (no impact) + DataLab test
(isolated) — never a real failover.

### 5. Application grouping and dependencies

```mermaid
flowchart TB
    PRE["Pre-plan steps<br/>(Send Email, Veeam Job Actions)"] --> G1
    G1["Group 1 — Infrastructure (DC lab group / DNS)<br/>sequential, critical"] --> G2
    G2["Group 2 — Database DB01<br/>Verify SQL Port, Verify SQL Database<br/>critical"] --> G3
    G3["Group 3 — Application APP01<br/>Start Service, Custom Script"] --> G4
    G4["Group 4 — Web WEB01 (2 nodes)<br/>parallel, max 2, Verify Web Site (IIS)"] --> POST
    POST["Post-plan steps<br/>(Custom Script: DNS update, Send Email)"]
```

| Control | Effect |
|---|---|
| **Group order** | Groups recover top to bottom; dependent tiers go after what they need (Move Up / Move Down) |
| **Recover VMs in** | *Sequence* or *Parallel* with *Maximum in parallel* |
| **On critical error** | Halt the plan or continue when a machine in the group fails a critical step |
| **Critical step** | Failure of this step on a machine in a critical group halts the plan |
| **Verification steps** | Check VM Heartbeat, Check Networks, Verify DNS/DC/Global Catalog/SQL/Mail/Web Server ports, Verify SQL Database, Verify Web Site (IIS), Verify SharePoint URL, Verify Exchange Mailbox/Services/MAPI |
| **Restore VM Tags / Reprotect group** | Keep tags on recovered VMs; create a backup or replication job from a **template job** to protect them after recovery (consumes VBR licences; not for Hyper-V targets) |
| **Custom groups** | Groups defined in Orchestrator itself, or condition/CSV-based categories in the embedded Veeam ONE Client |

Domain controllers: do not fail over an old DC replica into production. Provide a DC in a **lab group** for DataLab tests
with the **Prepare VM as Domain Controller** step (it always runs first), then Verify Domain Controller Port / Global
Catalog Port after Check Networks.

### 6. Veeam Backup & Replication integration

| Task | Detail |
|---|---|
| Deploy agent | *Administration → Infrastructure → Veeam Data Platform → Deploy Agent* (Windows or Linux); target a VBR server by DNS name (or a VBR HA cluster address), or an **Enterprise Manager** server to deploy agents to all its VBR servers |
| Ports | Orchestrator → VBR (Windows) TCP 135, 445, 49152–65535 for deployment; Orchestrator → agent TCP 8888; VBR → Orchestrator 443; Orchestrator → EM 50001 |
| Sync | Changes appear after up to **15 minutes** |
| Linux VBR / appliance | Enable remote data collection in *Veeam Host Management*; set a **Windows** default mount server to recover Windows machines |
| Clean Room role | First connected VBR server gets it by default (reassign it to the remote/clean-room server); when the production VBR server is unavailable Orchestrator switches to it, rescans the replica and completes failover, or restores from vSphere backups in an immutable remote repository. Not for DataLab tests of replicas, not for Veeam Agent backups, no tape |
| What Orchestrator uses | Replica and CDP jobs, backup and backup copy jobs, agent protection groups, virtual labs (for DataLabs), malware flags, template jobs, Azure compute accounts |
| **Veeam Job Actions** step | Enable, disable, start or stop a VBR job inside a plan (e.g. stop replication before failover, start a backup after) |
| Upgrades | Upgrade VBR to the required version, then edit virtual labs, update components, and confirm agents upgraded (repair if not) |

### 7. Monitoring and testing

| Activity | Detail |
|---|---|
| **Readiness check** | Fast, near-zero impact: replicas/backups present, servers online, credentials and step parameters set, recovery location resources available. Runs **daily** for every ENABLED plan; run after any change; schedulable; summary and full reports |
| **DataLab test** | Uses a VBR virtual lab: Orchestrator starts plan machines (plus **lab groups**, e.g. a DC) in isolation, runs the plan steps and records results. On-demand or scheduled; scheduled test duration equals the plan RTO (max RTO if several plans). Steps *Generate Event, Send Email, Shutdown Source VM, VM Power Actions* are skipped in tests unless set to *Execute*. **Default lab groups** (Administrator-managed) are offered to Plan Authors/Operators of a scope |
| **Malware scan** | Flag check (Suspicious/Infected marks from VBR) for all plan types except storage; antivirus and **YARA** scans (`.yar`/`.yara`) for restore and cloud plans; on demand, during execution or during a DataLab test; infected points produce MALWARE ISSUE |
| **Dashboard** | Plan Verification, Plan Execution, Plan Testing and Plan Scanning charts; RPO/RTO panes comparing achieved vs target for plans |
| **Reports** | **Plan Definition** (auto daily for enabled plans, change log in full version), **Readiness Check**, **DataLab Test**, **Plan Execution**, **Plan Audit** (monthly), malware scan report; summary or full; PDF by email to subscribers |

### 8. Real-world applications: customisation and extension

| Extension | Detail |
|---|---|
| **Custom Script step** | **PowerShell only**; runs on the VBR server (default), the Orchestrator server or **in-guest** (Windows with PowerShell 3.0 and .NET 4.0; not Linux guests, not Hyper-V restores). Common parameters: Critical (default No), Run during DataLab test (Yes), Run during undo and failback (Yes), Timeout (600 s), Retries (3), execution location, Windows credentials |
| **Parameter variables** | `%current_vm_name%`, `%current_vm_ip%`, `%target_vm_ip%`, `%source_vm_name%`, `%plan_name%`, `%plan_state%`, `%plan_test_mode%`, `%group_name%`, `%vm_fqdn%`, `%plan_summary%` … passed into scripts and step parameters |
| **Report templates** | Clone the default template (it cannot be edited), edit in **Microsoft Word** (Office 2010 SP2+), insert variables such as `~PlanName`, `~PlanContactName`, `~SiteScopeName`; assign per plan |
| **REST API** | Veeam Recovery Orchestrator REST API (reference at helpcenter.veeam.com/references/vro/13/rest/) for integration with ITSM or runbooks |
| **Scopes as tenants** | Separate plan authors, operators, locations and credentials per business unit or customer |
| **Clean room scenario** | Keep a second VBR server with an immutable repository in a remote environment; if production VBR or vCenter is lost (or Orchestrator must be disconnected for security), Orchestrator restores and fails over through the Clean Room server |
| Compliance | Plan definition + readiness + test + audit reports = documented, repeatedly tested DR for auditors |

## Configuration Reference

```powershell
# Pre-install checks on VRO01 (Orchestrator cannot run on a DC, on Server Core, next to Veeam ONE or Enterprise Manager)
(Get-CimInstance Win32_OperatingSystem).Caption
(Get-CimInstance Win32_ComputerSystem).DomainRole        # 4 or 5 = domain controller -> not supported
Get-Service -DisplayName 'Veeam ONE*', 'Veeam Backup Enterprise Manager*' -ErrorAction SilentlyContinue

# Ports the Orchestrator server must reach / expose
Test-NetConnection vbr01.corp.example.com -Port 8888     # agent (after deployment)
Test-NetConnection vbr01.corp.example.com -Port 445      # agent deployment to a Windows VBR server
New-NetFirewallRule -DisplayName 'VRO Web UI 9898' -Direction Inbound -Protocol TCP -LocalPort 9898 `
    -RemoteAddress 10.0.100.30 -Action Allow
```

```powershell
# Skeleton of a VRO custom script: parameters arrive from the step (values such as %current_vm_name%)
param(
    [Parameter(Mandatory)][string]$VmName,
    [Parameter(Mandatory)][string]$TargetIp,
    [string]$TestMode = 'False'
)
if ($TestMode -eq 'True') { Write-Output "DataLab test: no production change for $VmName"; return }
Write-Output "Would update DNS for $VmName to $TargetIp"   # real logic in lab 08-03
```

Scripts in the labs: [Test-VroPrerequisites.ps1](labs/vro-lab-08-01-deploy-and-first-restore-plan/scripts/Test-VroPrerequisites.ps1),
[plan_order.py](labs/vro-lab-08-02-multi-tier-replica-plan-and-datalab/scripts/plan_order.py),
[rto_evidence.py](labs/vro-lab-08-03-dr-drill-custom-scripts-and-clean-room/scripts/rto_evidence.py) and
[Update-DrDnsRecord.ps1](labs/vro-lab-08-03-dr-drill-custom-scripts-and-clean-room/scripts/Update-DrDnsRecord.ps1).

## Verification Commands

| Check | Expect |
|---|---|
| `https://vro01.corp.example.com:9898/` | Orchestrator UI login (MFA prompt when enabled) |
| *Administration → Infrastructure* | Each VBR server *Connected*, agent version current |
| *Administration → Recovery Locations* | Locations with resources; Original VM Location present |
| *Recovery Plans* | Plans ENABLED and VERIFIED; readiness check from today |
| *DataLabs* | Lab with lab groups (DC first) assigned to the scope |
| *Reporting* | Plan Definition and Readiness Check reports generated; subscribers receive PDFs |
| Home dashboard | Achieved RTO/RPO inside targets |

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| New VM not in its recovery group | vSphere tag added but Veeam ONE sync not run (can take > 3 h) | Start report data collection in the embedded Reporter (1239), refresh |
| Plan Author sees no recovery locations or credentials | Items not added to the scope in *Inventory Access* | Add items to the scope |
| Cannot add VBR server | MFA on the connecting account, NAT, wrong account rights, blocked 135/445/RPC/8888 | Service account without MFA, local admin + Veeam Backup Administrator, direct routing, open ports |
| Readiness check fails "credentials" | Step parameter needs credentials not available in scope | Add credentials to the scope and set the parameter |
| DataLab test: app VMs fail to verify | No domain controller in the lab, or DC lacks the *Prepare VM as Domain Controller* step | Add a DC lab group with that step |
| Scheduled test ends early | Duration equals plan RTO | Set a realistic RTO or test separately |
| Custom script fails in-guest on a Linux VM / Hyper-V restore | Not supported | Run on the VBR or Orchestrator server instead |
| Plan cannot be edited | Plan is ENABLED or IN-USE | Disable (or reset) first |
| Linux VBR cannot recover Windows machines | No Windows default mount server | Configure a Windows mount server in VBR |

## Knowledge Check

**Q1.** Which three roles exist in Orchestrator and who may *run* a plan?

<details><summary>Answer</summary>

Administrator, Plan Author, Plan Operator. Administrators can run any plan; Plan Operators can run (and schedule) only
enabled plans; Plan Authors cannot schedule or run plans.

</details>

**Q2.** A Plan Author in scope *Finance* cannot select a recovery location that exists. Why?

<details><summary>Answer</summary>

New scopes have no inventory items. An Administrator must add the recovery location (and credentials, DataLabs, template
jobs, recovery groups) to the *Finance* scope in *Inventory Access*.

</details>

**Q3.** What is the difference between a readiness check and a DataLab test?

<details><summary>Answer</summary>

A readiness check verifies configuration and availability (replicas/backups present, servers online, credentials, step
parameters, resources) with almost no impact; a DataLab test actually starts the machines in an isolated virtual lab and
runs the plan steps, proving recoverability.

</details>

**Q4.** How do vSphere tags become recovery groups?

<details><summary>Answer</summary>

The embedded Veeam ONE imports tags into Business View; Orchestrator creates a recovery group named *Category – Tag* for
each tag value.

</details>

**Q5.** Which recovery location option is mandatory for Veeam Agent backups?

<details><summary>Answer</summary>

Instant VM Recovery must be enabled for the location.

</details>

**Q6.** What does *Permanent failover* change compared with *Failback*?

<details><summary>Answer</summary>

Permanent failover makes the replicas the production VMs (snapshots removed, originals removed from replication jobs) and
failback is no longer possible; failback switches back to original/new location and must then be committed or undone.

</details>

**Q7.** Where can a custom script run, and what are the defaults for timeout and retries?

<details><summary>Answer</summary>

On the VBR server (default), on the Orchestrator server or in-guest (Windows only, not for Hyper-V restores). Timeout 600 s,
3 retries.

</details>

**Q8.** Which reports would you give an auditor for one plan?

<details><summary>Answer</summary>

Plan Definition (with change log), Readiness Check, DataLab Test, Plan Execution (if run) and Plan Audit reports.

</details>

## Labs

| Lab | Level | Description |
|---|---|---|
| [vro-lab-08-01-deploy-and-first-restore-plan](labs/vro-lab-08-01-deploy-and-first-restore-plan/README.md) | Fundamentals | Install Orchestrator, scopes/roles/MFA, connect VBR with an agent, Hyper-V recovery location, first restore plan with readiness check, plan definition report and a restore into an isolated location |
| [vro-lab-08-02-multi-tier-replica-plan-and-datalab](labs/vro-lab-08-02-multi-tier-replica-plan-and-datalab/README.md) | Intermediate | vSphere tags to recovery groups, ordered multi-tier replica plan with verification steps, DC lab group and DataLab test, malware flag scan, injected faults |
| [vro-lab-08-03-dr-drill-custom-scripts-and-clean-room](labs/vro-lab-08-03-dr-drill-custom-scripts-and-clean-room/README.md) | Advanced | Custom scripts with parameter variables, Veeam Job Actions, scheduled tests, full failover → failback → commit drill with measured RTO, customised report template, delegated scope, clean room role |

### References

- Veeam Recovery Orchestrator 13 User Guide: <https://helpcenter.veeam.com/docs/vro/userguide/overview.html>
- Roles, permissions, ports and system requirements: <https://helpcenter.veeam.com/docs/vro/userguide/roles.html>
- Recovery plans, readiness checks, DataLabs: <https://helpcenter.veeam.com/docs/vro/userguide/recovery_plans_overview.html>
- REST API reference: <https://helpcenter.veeam.com/references/vro/13/rest/index.html>
- Course description *Veeam Data Platform: Scale, Automate, Secure*: <https://www.veeam.com/veeam_vdp_scale_automate_secure_on-demand_vro_ds.pdf>

## ملخص بالعربية

Veeam Recovery Orchestrator هو الدورة الثالثة الإلزامية لشهادة VMCE+، ويحول الـ Backups والـ Replicas ولقطات التخزين إلى
**خطط استعادة (Recovery plans)** تُفحص يومياً وتُختبر في بيئات معزولة (DataLabs) وتُنفذ بخطوة واحدة مع تقارير جاهزة
للمدققين. يتكون من خدمة Orchestrator Server وواجهة ويب على المنفذ 9898 وVeeam ONE مدمج يبني مجموعات الاستعادة عبر Business
View، وقاعدة SQL Server وقاعدة PostgreSQL، ووكيل (Agent) على كل Backup Server. تتعلم الإعداد بالنطاقات (Scopes) والأدوار
الثلاثة Administrator وPlan Author وPlan Operator وMFA، ومواقع الاستعادة الأربعة ومعها Original VM Location، وتحويل
وسوم vSphere إلى مجموعات، وأنواع الخطط الخمسة (Replica وCDP Replica وRestore وStorage وCloud) وحالاتها، وترتيب تطبيقات
متعددة الطبقات بخطوات التحقق، والتكامل مع VBR عبر الوكيل وClean Room، والاختبار بـ Readiness Check وDataLab وفحص
الـ Malware، ثم التخصيص بسكربتات PowerShell ومتغيراتها وقوالب التقارير وREST API.
