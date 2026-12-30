# Lab 07-01 — Deploy Veeam ONE v13 All-in-One: SQL Server and PostgreSQL, Connect VBR, Hyper-V and VB365, First Alarms, Dashboards and a Branded Report

**Scope:** Exam — VMCE+ (course *Veeam Data Platform: Monitor, Manage, Analyze*, Veeam ONE v13).

| Item | Value |
|---|---|
| Lab ID | `vone-lab-07-01-deploy-and-connect` |
| Track / Module | Veeam — [07 Veeam ONE: Monitoring, Alarms, Business View and Reporting](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) — first deployment, guided, every step verified |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | Hyper-V (nested), VMware Workstation, GNS3 (via tools/gns3_lab.py) |
| Requirements | Veeam ONE v13 Community Edition or 30-day evaluation/NFR; VBR v13 on VBR01; optional VB365 Community Edition with a test tenant; Windows evaluation images; lab SMTP relay |
| Exam mapping | VMCE+ 2.1–2.12 (Veeam ONE course content blocks — course outline, not exam objectives) |
| Validation status | Static review — product steps not executed; the PowerShell script was checked by reading only (no PowerShell runtime here) |

## 1. Objective

- Size MON01 against the Veeam ONE v13 requirements and prove DNS and ports with a script before installing.
- Install Veeam ONE v13 **all-in-one** with a local **SQL Server Express** monitoring database and a local **PostgreSQL** reporting database, and explain why v13 needs both.
- Choose a **data collection mode**, connect VBR01, HV01 and VBO01, and verify **real-time** (Client) and **scheduled** (Web Client) collection.
- Give people access through the Veeam ONE security groups and open the Web Client on TCP 1239.
- Review predefined alarms, create one email alarm, browse summary dashboards (Hyper-V, VBR, VB365) and read the VMware Cloud Director hierarchy.
- Brand the report header and deliver a scheduled report; list the v13 features you saw.

## 2. Scenario

The backup team runs VBR01 and gets job emails, but nobody can answer the CIO's three questions: *Which VMs are not
protected? Are we meeting our RPO? When will the repository be full?* You install Veeam ONE as a first, small
deployment on MON01 — all components on one server — and connect everything you already have. The licence is the
Community Edition (or a 30-day evaluation if you want every feature); no production data leaves the lab.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| MON01 | Veeam ONE all-in-one | Windows Server 2025 evaluation | 4 / 16 GB, 120 GB disk | 1 |
| VBR01 | Backup server (modules 01–03) | Windows Server 2025 + VBR v13 | 4 / 8 GB | 1 |
| HV01 | Hyper-V host with APP01, FS01 | Windows Server 2025 Datacenter evaluation | 8 / 32 GB | 1 |
| VBO01 | VB365 Community Edition (optional) | Windows Server 2025 evaluation | 4 / 8 GB | 1 |
| DC01 | AD DS, DNS | Windows Server 2025 | 2 / 4 GB | 1 |
| ADM01 | Browser, Veeam ONE Client | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |
| LAB-SW | Server segment | Hyper-V private switch | — | 1 |

## 4. Topology

```mermaid
flowchart LR
    subgraph SEG["LAB-SW — 10.0.100.0/24 corp.example.com"]
        MON01["MON01 10.0.100.42<br/>Veeam ONE Server + Web Services + Client<br/>SQL Express :1433 (local)<br/>PostgreSQL :5432 (local)"]
        VBR01["VBR01 10.0.100.40<br/>VBR v13 + Analytics Service"]
        HV01["HV01 10.0.100.41<br/>Hyper-V"]
        VBO01["VBO01 10.0.100.65<br/>VB365 (optional)"]
        DC01["DC01 10.0.100.10"]
        ADM01["ADM01 10.0.100.30"]
    end
    MON01 -- "443 install, 2805 data" --> VBR01
    MON01 -- "WMI 135/445 + RPC" --> HV01
    MON01 -- "REST 4443, WinRM 5985" --> VBO01
    ADM01 -- "HTTPS 1239 / Client 445" --> MON01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| ADM01 | Ethernet | 10.0.100.30/24 | 10.0.100.1 | 10.0.100.10 |
| VBR01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |
| HV01 | Ethernet | 10.0.100.41/24 | 10.0.100.1 | 10.0.100.10 |
| MON01 | Ethernet | 10.0.100.42/24 | 10.0.100.1 | 10.0.100.10 |
| VBO01 | Ethernet | 10.0.100.65/24 | 10.0.100.1 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — single untagged server segment.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Test-VeeamOnePrerequisites.ps1](scripts/Test-VeeamOnePrerequisites.ps1) | MON01 | `-Phase Pre`: cores, RAM, disk, OS, DNS forward/reverse, TCP reachability; `-Phase Post`: services, listening ports, security groups. Read-only |

## 8. Implementation Steps

### Part A — Plan and prepare (topic 2.1)

1. Join MON01 to `corp.example.com`. Create the service account `CORP\svc-vone` in AD (password typed at the prompt,
   never in a file) and a domain group `CORP\GG-VONE-Admins` with your admin account in it.
2. Create PTR records for all servers in DC01's reverse zone `100.0.10.in-addr.arpa` — the Analytics Service needs DNS
   in both directions.
3. On HV01 allow WMI and dynamic RPC from MON01 only (Veeam ONE does not create firewall rules):
   `New-NetFirewallRule -DisplayName 'WMI from MON01' -Direction Inbound -Protocol TCP -LocalPort 135,445,49152-65535 -RemoteAddress 10.0.100.42 -Action Allow`.
4. On MON01 run `.\Test-VeeamOnePrerequisites.ps1 -Phase Pre | Format-Table -AutoSize`. Fix every FAIL before you
   install. Write down which ports were blocked and why.

### Part B — Install all-in-one (topic 2.1)

5. Mount the Veeam ONE v13 ISO on MON01 and start setup → **Veeam ONE** (all-in-one). Accept the licence agreements.
   Licence step: leave empty for **Community Edition** or browse to your evaluation/NFR licence file.
6. Service account: `CORP\svc-vone`. Setup adds it to the local **Veeam ONE Administrators** group.
7. Monitoring database: **install a new SQL Server instance** (SQL Server 2017 Express from the setup package). Note the
   10 GB Express limit and why production uses a remote full SQL Server (lab 07-03).
8. **Reporting Database** step: **Install new instance** of PostgreSQL. Answer in your notebook: *what does PostgreSQL
   store in v13 and what stays on SQL Server?*
9. Ports: keep the defaults (Web Client **1239**). Data collection mode: **Veeam backup data and virtual
   infrastructure**. Write down one setting that would change in *large-scale* and in *Backup Data Only* mode.
10. Skip connecting servers in the wizard (you connect them in Part C to see each step). Finish and reboot if asked.
11. Run `.\Test-VeeamOnePrerequisites.ps1 -Phase Post`. Expect running services and listeners on 1239, 2714, 2741–2743,
    2805 and 5432.

### Part C — Connect servers and verify collection (topics 2.2, 2.5)

12. Web Client on ADM01: `https://mon01.corp.example.com:1239/` → *Configuration → Data Collection* → add **VBR01**
    with `CORP\svc-vbr-mon` (a VBR account with the rights the Analytics Service deployment needs). Watch the
    **Veeam Analytics Service** being installed on VBR01 (TCP 443 on VBR 13.0.1+).
13. In the **Veeam ONE Client** (installed on MON01; optionally install another Client on ADM01): *Add Server* →
    **Microsoft Hyper-V** → HV01 (or the cluster). Provide Hyper-V guest credentials when asked so that in-guest
    processes and services are visible.
14. Real-time check: in the Client open *Virtual Infrastructure → HV01 → APP01 → CPU* — the chart moves within
    minutes. Scheduled check: Web Client *Data Collection* shows the first reporting session; open the report
    *Protected VMs* (VBR) and see APP01 and FS01.
15. Change the reporting collection schedule from the default (weekdays 03:00) to daily 02:30 and run *Start report data
    collection* once manually.

### Part D — Optional VB365 and VCD reading (topics 2.6, 2.7)

16. If VBO01 exists: *Add Server → Veeam Backup for Microsoft 365* with a local administrator account of VBO01; allow
    Veeam ONE to enable the REST API (4443). Open the **VB365 Summary** dashboard and the job status view.
17. VMware Cloud Director is not in this lab (it is a service-provider product). Draw the VCD hierarchy that Veeam ONE
    would show (cells → provider VDCs → organizations → org VDCs → vApps → VMs) and list which summary dashboard you
    would open for a tenant complaining about storage (Organization VDC Summary).

### Part E — Access, alarms, dashboards, branding (topics 2.3, 2.4, 2.8–2.12)

18. Add `CORP\GG-VONE-Admins` to *Veeam ONE Administrators* and a help-desk group to *Veeam ONE Read-Only Users*
    (Web Client *Configuration → Access Management → Users and Groups*). Log in as the help-desk user and confirm
    *Configuration* is not available.
19. Configure email notification settings (lab SMTP relay `10.0.100.42:25` drop folder). In the Client *Alarm
    Management*, open the predefined *Backup job state* alarm: read its rules, severity and assignment. Create a new
    **VM** alarm *LAB - APP01 low guest disk space* with a state rule, assign it to APP01, action *Send email
    notification* to `backup-team@corp.example.com` on *Errors and warnings*.
20. Open *Business View*: note the predefined categories and the *Uncategorized* group (lab 07-02 builds real ones).
21. Web Client *Dashboards*: open the predefined **Veeam Backup & Replication** and **Hyper-V Infrastructure**
    dashboards. Clone the VBR dashboard as `LAB - Backup overview`.
22. *Configuration → Reporting → Report branding*: upload your own PNG logo → *Apply*.
23. Save the report *Protected VMs* to **My Reports** with scope VBR01, then **Schedule** it daily to
    `backup-team@corp.example.com` as PDF. Check *View delivery results*.
24. Write a short list of the v13-specific items you met (PostgreSQL reporting database, Analytics Service, Access
    Management, Intelligent Diagnostics page, Veeam Intelligence button — absent on Community Edition).

## 9. Verification

| # | Criterion | Check |
|---|---|---|
| 1 | Pre-check has no FAIL before installation | Script output saved in the notebook |
| 2 | Services running and ports listening | `-Phase Post` all PASS |
| 3 | VBR01 collection succeeds; Analytics Service installed | Web Client *Data Collection* |
| 4 | HV01 real-time charts and APP01 processes visible | Veeam ONE Client |
| 5 | Report data collected; *Protected VMs* shows APP01 and FS01 | Web Client report |
| 6 | Help-desk user cannot open *Configuration* | Log on as that user |
| 7 | Custom alarm fires on a test condition and the email arrives | Fill APP01 disk temporarily, check drop folder |
| 8 | Scheduled PDF arrives with your logo | Drop folder / *View delivery results* |

## 10. Expected Output

Representative output.

```text
PS C:\Lab> .\Test-VeeamOnePrerequisites.ps1 -Phase Post | Format-Table -AutoSize

Check   Item                                   Result Detail
-----   ----                                   ------ ------
Service Veeam ONE Monitoring Service           PASS   Running
Service Veeam ONE Reporting Service            PASS   Running
Service Veeam ONE Web Service                  PASS   Running
Service Veeam Analytics Service                PASS   Running
Service postgresql-x64-17                      PASS   Running
Service SQL Server (VEEAMSQL2017)              PASS   Running
Listen  TCP 1239                               PASS   listening
Listen  TCP 2805                               PASS   listening
Listen  TCP 5432                               PASS   listening
Group   Veeam ONE Administrators               PASS   CORP\svc-vone, CORP\GG-VONE-Admins
16 checks, 0 failed
```

Service display names vary between builds; the script matches them by prefix.

## 11. Troubleshooting Scenarios

### Fault A — Hyper-V host added but charts stay empty

- **Break it:** remove the firewall rule from step 3 on HV01, then reconnect HV01.
- **Symptoms:** host listed, performance data missing, connection errors in *Tasks & Events*.
- **Fix:** restore WMI/RPC from MON01 (135, 445, 49152–65535). Veeam ONE never opens firewall ports itself.

### Fault B — VBR01 shows "no data"

- **Break it:** delete the PTR record of VBR01 and re-add the server.
- **Symptoms:** Analytics Service deployment or data collection fails.
- **Fix:** recreate the PTR record; repair the Analytics Service from *Data Collection*.

### Fault C — Scheduled report arrives without the logo / never arrives

- **Break it:** stop the SMTP relay; or preview the report in the browser only.
- **Symptoms:** delivery result *Failed*; or no logo on screen.
- **Fix:** restore SMTP and re-run the schedule; branding shows in **scheduled or downloaded PDF/XLSX**, not in the preview.

## 12. Final Solution

- MON01: Veeam ONE v13 all-in-one, SQL Server Express (monitoring DB), PostgreSQL (reporting DB), mode *Veeam backup
  data and virtual infrastructure*, Web Client on 1239, script [Test-VeeamOnePrerequisites.ps1](scripts/Test-VeeamOnePrerequisites.ps1).
- Connected: VBR01 (Analytics Service), HV01, optionally VBO01; reporting collection daily 02:30.
- Access: GG-VONE-Admins (Administrators), help desk (Read-Only Users).
- One custom VM alarm with email; cloned dashboard; branded daily *Protected VMs* PDF.

## 13. Lessons Learned

- v13 needs **two** database engines: SQL Server for monitoring, PostgreSQL for reporting — plan both.
- Real-time monitoring and scheduled reporting are separate data paths; an empty report is not a broken alarm.
- Most "no data" problems are DNS (including PTR) and firewall, not Veeam ONE itself.
- Branding and schedules only matter if the report reaches its audience — verify delivery, not just configuration.

## 14. Cleanup and Reset

1. Keep MON01 and the connected servers for lab 07-02.
2. Delete the test file you used to fill APP01's disk; disable the *LAB - APP01 low guest disk space* alarm if you do
   not continue.
3. Remove the daily schedule or point it to the drop folder only; reset the branding to default if you share the lab.
4. To uninstall: *Programs and Features* → Veeam ONE components, then the SQL Server and PostgreSQL instances created by setup.
