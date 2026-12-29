# Module 05-04 — Auditing and Event Logs

**Scope:** Modern — Windows Server 2022/2025; AZ-802 skill area *Monitor and troubleshoot Windows Server environments* and *Secure Windows Server* (inherited from AZ-801; confirm on the official AZ-802 study guide); Legacy MCSA mapping: 70-742/70-740.

> **Legacy vs modern.** **[Legacy]** the nine *basic* audit policy categories (Security Settings >
> Local Policies > Audit Policy) are coarse and must not be mixed with advanced policy. **[Modern]**
> use the 59 *Advanced Audit Policy Configuration* subcategories, forward events with WEF/WEC or
> Azure Monitor Agent (data collection rules) to a SIEM such as Microsoft Sentinel.

## Learning Objectives

- Configure **advanced audit policy** by GPO and `auditpol`, and force it to override basic policy.
- Recognise and interpret the key Security event IDs: 4624, 4625, 4634/4647, 4648, 4672, 4720, 4722–4726, 4728/4732/4756, 4740, 4767, 4768, 4769, 4771, 4776, 4719, 1102.
- Query logs efficiently with `Get-WinEvent` using **FilterHashtable** and **XPath**, locally and remotely.
- Build **Event Viewer custom views** and size/retain logs correctly.
- Design **Windows Event Forwarding** (source-initiated subscriptions) to a **Windows Event Collector**.
- Map events to troubleshooting questions: who locked out an account, who added a user to Domain Admins, who cleared a log.
- Monitor with **Performance Monitor** and **data collector sets** (counter, trace, configuration, alert), and analyse logs with relog/PAL-style thresholds (AZ-802 7.1.a, 7.1.b).
- Monitor servers and configure alerts with **Windows Admin Center** and analyse forecasts with **System Insights** (7.1.c, 7.1.d).
- Troubleshoot **performance** (CPU, memory, disk, network) and **storage** problems with a repeatable method (7.2.e, 7.2.h).

## Exam Mapping

| Track | Exam | Objective area | Coverage |
|---|---|---|---|
| **Modern** | AZ-802 | Monitor Windows Server (event logs, performance, Azure Monitor); configure auditing; troubleshoot AD and logon | Full module |
| **Modern** | AZ-802 7.1.a–7.1.d, 7.2.e, 7.2.h | Performance Monitor, data collector sets, Windows Admin Center monitoring and alerts, System Insights, performance and storage troubleshooting | Sections 6–9; labs 05-04-04 to 05-04-06 |
| **Legacy** | 70-742 | Configure advanced audit policies; monitor and audit AD DS | Audit policy, AD change auditing |
| **Legacy** | 70-740 | Monitor server installations (Event Viewer, subscriptions) | Custom views, WEF |

## Key Concepts

### 1. Basic versus advanced audit policy

| | Basic (9 categories) **[Legacy]** | Advanced (10 categories, 59 subcategories) **[Modern]** |
|---|---|---|
| GPO path | *Local Policies > Audit Policy* | *Advanced Audit Policy Configuration > Audit Policies* |
| Granularity | e.g. *Audit logon events* | e.g. *Logon*, *Logoff*, *Account Lockout*, *Special Logon* separately |
| Tool | `secedit` | `auditpol` |
| Conflict | — | Enable *Audit: Force audit policy subcategory settings to override audit policy category settings* (default enabled) and never configure both |

Recommended baseline for domain controllers and member servers (aligned with the Microsoft
security baseline; adjust volume to your SIEM budget):

| Category | Subcategory | DC | Member server |
|---|---|---|---|
| Account Logon | Credential Validation | S/F | S/F |
| Account Logon | Kerberos Authentication Service | S/F | — |
| Account Logon | Kerberos Service Ticket Operations | S/F | — |
| Account Management | User / Security Group / Computer Account Management | S | S |
| DS Access | Directory Service Changes | S | — |
| DS Access | Directory Service Access | S/F | — |
| Logon/Logoff | Logon | S/F | S/F |
| Logon/Logoff | Account Lockout | F | F |
| Logon/Logoff | Special Logon | S | S |
| Object Access | File Share / Detailed File Share | S/F (selective) | S/F (file servers) |
| Object Access | Removable Storage | — | S/F |
| Policy Change | Audit Policy Change, Authentication Policy Change | S | S |
| Privilege Use | Sensitive Privilege Use | S/F | S/F |
| Detailed Tracking | Process Creation (+ command line in events) | S | S |
| System | Security State Change, Security System Extension, System Integrity | S/F | S/F |

Object access additionally needs a **SACL** on the object (file, folder, registry key, AD object).
*Directory Service Changes* needs SACLs on AD objects (present by default for most) to produce
5136/5137/5141 with old and new values.

### 2. Key Security event IDs

| ID | Meaning | Where | Key fields |
|---|---|---|---|
| **4624** | Successful logon | Target host | Logon Type (2 interactive, 3 network, 4 batch, 5 service, 7 unlock, 10 RDP, 11 cached), Authentication Package, Source Network Address |
| **4625** | Failed logon | Target host | Status/Sub Status (0xC000006A bad password, 0xC0000064 no such user, 0xC0000234 locked, 0xC0000072 disabled) |
| 4634 / 4647 | Logoff / user-initiated logoff | Target host | Logon ID correlates with 4624 |
| 4648 | Logon with explicit credentials (runas) | Source host | Target server and account |
| 4672 | Special privileges assigned (admin logon) | Target host | Privileges list |
| **4720** | User account created | DC | Subject (who), New Account |
| 4722 / 4725 / 4726 | Account enabled / disabled / deleted | DC | |
| 4723 / 4724 | Password change attempt / reset by admin | DC | |
| **4728** / 4732 / 4756 | Member added to global / domain-local / universal security group | DC | Member, Group, Subject |
| 4729 / 4733 / 4757 | Member removed | DC | |
| **4740** | Account locked out | **PDC emulator** (and the DC that processed it) | *Caller Computer Name* = source of bad passwords |
| 4767 | Account unlocked | DC | |
| **4768** | Kerberos TGT requested | DC | Result code (0x6, 0x12, 0x17, 0x18), Client Address |
| **4769** | Kerberos service ticket requested | DC | Service Name, Ticket Encryption Type (0x17 = RC4 → Kerberoasting signal) |
| **4771** | Kerberos pre-authentication failed | DC | Failure Code 0x18 bad password, 0x25 clock skew |
| 4776 | NTLM credential validation | DC / local SAM | Error code |
| 4719 | System audit policy changed | Any | Changed subcategory |
| **1102** | Security log cleared | Any | Subject (who cleared) — always alert |
| 4688 | Process created | Any | New process, command line (if enabled) |

System log references: 6005/6006 (Event Log service start/stop), 6008 (unexpected shutdown),
1074 (planned restart, who and why), 41 (Kernel-Power, unclean reboot).

### 3. Querying with Get-WinEvent

Always filter **at the source** — `FilterHashtable`, `FilterXPath` or `FilterXml` push the filter to
the Event Log service. Piping everything to `Where-Object` is slow and remote-heavy.

```powershell
# Failed logons in the last 24 hours on DC01
Get-WinEvent -ComputerName DC01 -FilterHashtable @{
    LogName = 'Security'; Id = 4625; StartTime = (Get-Date).AddDays(-1)
}

# Lockouts for one user via named EventData field (PowerShell 7+ / WinPS 5.1 support 'Data' key)
Get-WinEvent -FilterHashtable @{ LogName = 'Security'; Id = 4740; TargetUserName = 'jdoe' }

# XPath: group additions to Domain Admins
Get-WinEvent -LogName Security -FilterXPath "*[System[(EventID=4728 or EventID=4732 or EventID=4756)]] and *[EventData[Data[@Name='TargetUserName']='Domain Admins']]"

# Extract fields from the XML
Get-WinEvent -FilterHashtable @{ LogName = 'Security'; Id = 4740 } -MaxEvents 20 | ForEach-Object {
    $x = [xml]$_.ToXml()
    [pscustomobject]@{
        Time   = $_.TimeCreated
        User   = ($x.Event.EventData.Data | Where-Object Name -eq 'TargetUserName').'#text'
        Source = ($x.Event.EventData.Data | Where-Object Name -eq 'TargetDomainName').'#text'
    }
}
```

In event 4740 the *Caller Computer Name* is stored in `TargetDomainName` — a well-known quirk.

FilterHashtable keys: `LogName`, `ProviderName`, `Path` (`.evtx` files), `Keywords`, `ID`, `Level`
(1 Critical, 2 Error, 3 Warning, 4 Information), `StartTime`, `EndTime`, `UserID`, `Data`, and any
named EventData field. Use `wevtutil qe Security /q:"<xpath>" /c:10 /rd:true /f:text` when PowerShell is unavailable.

### 4. Log size, retention and custom views

- Default Security log size is 20 MB on member servers (128 MB on DCs in recent versions) — far too
  small for real auditing. Set 1–4 GB by GPO (*Administrative Templates > Windows Components > Event
  Log Service > Security*) or `wevtutil sl Security /ms:1073741824`.
- Retention: *Overwrite as needed* plus forwarding; *Archive the log when full* for forensic hosts.
- **Custom views** (Event Viewer > Custom Views) save XPath queries across multiple logs; export
  them as XML and distribute by copying into `%ProgramData%\Microsoft\Event Viewer\Views`.
- *Server Manager > All Servers > Events* uses the same engine for quick multi-server viewing.

### 5. Windows Event Forwarding (WEF) and Collector (WEC)

```mermaid
flowchart LR
    subgraph Sources["Event sources (GPO: SubscriptionManager)"]
        DC01["DC01"]
        DC02["DC02"]
        SRV01["SRV01"]
    end
    WEC["WEC01 — Windows Event Collector<br/>Wecsvc, ForwardedEvents log<br/>HTTP 5985 (Kerberos)"]
    SIEM["SIEM / Microsoft Sentinel<br/>(Azure Monitor Agent on WEC01)"]
    DC01 -- "WinRM push, source-initiated" --> WEC
    DC02 -- "WinRM push" --> WEC
    SRV01 -- "WinRM push" --> WEC
    WEC --> SIEM
```

| Mode | Who initiates | Use |
|---|---|---|
| **Collector-initiated** | WEC pulls from a fixed list of sources | Small, static estates |
| **Source-initiated** **[Recommended]** | Sources (configured by GPO) push to the WEC | Scales to thousands; new servers join automatically by OU/group |

Requirements for source-initiated over Kerberos:

1. On the WEC: `wecutil qc /q` (sets Wecsvc to automatic, configures WinRM listener).
2. Create the subscription (`wecutil cs subscription.xml`) with *AllowedSourceDomainComputers* set to a group SDDL.
3. GPO for sources: *Windows Components > Event Forwarding > Configure target Subscription Manager* =
   `Server=http://wec01.corp.example.com:5985/wsman/SubscriptionManager/WEC,Refresh=60`; WinRM service automatic.
4. The **Network Service** account must read the Security log on sources: add it to the built-in
   *Event Log Readers* group (GPO Restricted Groups/GPP), or append `(A;;0x1;;;NS)` to the Security channel access SDDL.
5. Delivery optimisation: *Normal* (15 min batches), *Minimize Bandwidth* (6 h), *Minimize Latency* (30 s).

### 6. Performance Monitor and data collector sets (7.1.a, 7.1.b)

Performance Monitor (`perfmon.exe`) shows **counters** (`\Object(Instance)\Counter`) live or from logs (`.blg`).
**Data collector sets (DCS)** group collectors and run on a schedule or on demand:

| Collector type | Collects | Typical use |
|---|---|---|
| Performance counter | Counter samples at an interval | Baselines, capacity trends |
| Event trace | ETW providers (kernel, SMB, DNS...) | Deep analysis with WPA |
| Configuration | Registry keys, WMI, files | State at capture time |
| **Performance counter alert** | Threshold on a counter | Action: log an event (Microsoft-Windows-Diagnosis-PLA/Operational **2031**), start another DCS, run a task |

Built-in templates: *System Performance* and *System Diagnostics* (60 s, report with warnings). Command line:
`logman create counter Baseline -c "\Processor(_Total)\% Processor Time" "\Memory\Available MBytes" -si 00:00:15 -f bincirc -max 512 -o C:\PerfLogs\Baseline`,
`logman start|stop|query`, `relog in.blg -f csv -o out.csv`, `Get-Counter -ListSet *`. Remote collection needs the
*Performance Log Users* group and firewall rules for *Performance Logs and Alerts*.

Starting thresholds (investigate, do not alarm blindly):

| Area | Counter | Investigate when |
|---|---|---|
| CPU | `\Processor(_Total)\% Processor Time`; `\System\Processor Queue Length` | > 85 % sustained; queue > 2 per core |
| Memory | `\Memory\Available MBytes`; `\Memory\Pages/sec`; `\Memory\Committed Bytes` vs `Commit Limit` | < 10 % of RAM free; paging with low available memory |
| Disk | `\LogicalDisk(*)\Avg. Disk sec/Read` and `/Write`; `Current Disk Queue Length`; `% Free Space` | > 20 ms (HDD) / > 5 ms (SSD) latency; < 15 % free |
| Network | `\Network Interface(*)\Bytes Total/sec`; `Output Queue Length`; `\TCPv4\Segments Retransmitted/sec` | > 70 % link; queue > 2; rising retransmits |

### 7. System Insights (7.1.d)

System Insights (Windows Server 2019+) runs local machine-learning **forecasts** on performance data.

| Capability | Forecasts |
|---|---|
| CPU capacity forecasting | CPU usage |
| Networking capacity forecasting | Throughput per adapter |
| Total storage consumption forecasting | All local volumes |
| Volume consumption forecasting | Each volume |

```powershell
Add-WindowsFeature System-Insights -IncludeManagementTools
Get-InsightsCapability
Invoke-InsightsCapability -Name 'Volume consumption forecasting' -Confirm:$false
Get-InsightsCapabilityResult -Name 'Volume consumption forecasting' -History
Set-InsightsCapabilitySchedule -Name 'CPU capacity forecasting' -Daily -DaysOfWeek Monday -AtTime 03:00
Set-InsightsCapabilityAction -Name 'Volume consumption forecasting' -Type Warning -Action C:\Ops\Expand-Volume.ps1 -ActionCredential (Get-Credential)
```

Results are *Ok*, *Warning*, *Critical*, *Error* or *None* (not enough data — forecasts need some days of history).
Actions turn a forecast into automatic remediation; WAC has a *System Insights* tool for the same tasks.

### 8. Windows Admin Center monitoring and alerts (7.1.c)

| WAC tool | Use |
|---|---|
| Overview | Live CPU, memory, network charts; restart/shutdown |
| Performance Monitor | Workspaces with counters from several servers side by side (saved per user) |
| Events | Filter and export event logs remotely |
| Processes / Services / Storage | Live drill-down, kill process, disk/volume state |
| System Insights | Capabilities, forecasts, schedules, actions |
| Azure Monitor / *Monitoring alerts* | Onboards the server to Azure Monitor (agent + Log Analytics workspace) and creates alert rules — WAC itself does not send alerts |

On-premises-only alerting: PerfMon alert collectors (event 2031) or System Insights actions, forwarded with WEF.
Hybrid alerting: Azure Monitor alerts on Log Analytics data (see module 06-06).

### 9. Troubleshooting performance and storage (7.2.e, 7.2.h)

Method: **define** the symptom (what, since when, who) → **baseline** comparison → **bottleneck** by resource (USE:
utilisation, saturation, errors) → **process** level (`Get-Process | Sort CPU -Desc`, Resource Monitor, `Get-Counter
'\Process(*)\% Processor Time'`) → **change** one thing → **measure** again.

| Storage symptom | First checks |
|---|---|
| Volume full / growing fast | `Get-Volume`, System Insights volume forecast, shadow copy storage (`vssadmin list shadowstorage`), dedup GC |
| High latency | `Avg. Disk sec/Transfer` per disk, `Get-StorageQoSFlow` (S2D/CSV), `Get-PhysicalDisk \| Get-StorageReliabilityCounter` |
| Disk offline/read-only | `Get-Disk` (*OperationalStatus*, *IsReadOnly*), SAN policy `Get-StorageSetting`, System log *disk*/*Ntfs*/*storvsc* events |
| Pool/space degraded | `Get-VirtualDisk`, `Get-StorageJob`, `Get-PhysicalDisk` health, `Repair-VirtualDisk` |
| File system errors | `Repair-Volume -Scan`, `chkdsk /scan`, events 55/98 (*Ntfs*) |

## Configuration Reference

```powershell
# Inspect and set advanced audit policy locally (prefer GPO in a domain)
auditpol /get /category:*
auditpol /set /subcategory:"Logon" /success:enable /failure:enable
auditpol /set /subcategory:"Account Lockout" /failure:enable
auditpol /set /subcategory:"Security Group Management" /success:enable
auditpol /set /subcategory:"Kerberos Authentication Service" /success:enable /failure:enable
auditpol /backup /file:C:\Temp\audit-backup.csv
auditpol /restore /file:C:\Temp\audit-backup.csv

# Include command line in 4688 events (GPO: System > Audit Process Creation)
New-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\Audit' -Name ProcessCreationIncludeCmdLine_Enabled -Value 1 -PropertyType DWord -Force

# Log size
wevtutil sl Security /ms:1073741824
Limit-EventLog -LogName System -MaximumSize 256MB      # Windows PowerShell 5.1 classic logs

# Collector
wecutil qc /q
wecutil cs C:\WEF\sub-security.xml
wecutil gr "Security-Baseline"       # runtime status per source
```

## Verification Commands

| Command | What it proves |
|---|---|
| `auditpol /get /category:*` | Effective advanced audit settings (after `gpupdate`) |
| `gpresult /h rsop.html` | Audit GPO applied, no basic-policy conflict |
| `Get-WinEvent -ListLog Security \| Select-Object MaximumSizeInBytes,LogMode,RecordCount` | Log size and retention mode |
| `Get-WinEvent -FilterHashtable @{LogName='Security';Id=4719} -MaxEvents 5` | Audit policy changes tracked |
| `wecutil es` / `wecutil gr <name>` | Subscription exists; sources *Active* with last heartbeat |
| `Get-WinEvent -LogName ForwardedEvents -MaxEvents 10` | Events arriving on the collector |
| `winrm get winrm/config/client` on a source | WinRM client configuration, trusted hosts not needed with Kerberos |
| `Get-WinEvent -LogName 'Microsoft-Windows-Forwarding/Operational' -MaxEvents 20` (source) | Subscription retrieved (event 100) or errors (105) |

## Troubleshooting

| Symptom | Likely cause | Diagnose | Fix |
|---|---|---|---|
| No 4625/4740 events although lockouts happen | Advanced policy not configured, or basic policy overrides | `auditpol /get /subcategory:"Account Lockout"`; check *Force audit policy subcategory* | Configure advanced policy GPO; enable force-subcategory option |
| Lockout source unknown | Looking on wrong DC | Query **PDC emulator** for 4740; *Caller Computer Name* | Find stale credentials (mapped drives, services, mobile mail) on caller |
| Security events missing in ForwardedEvents only | Network Service cannot read Security log | Source `Forwarding/Operational` event 102/105 *access denied* | Add NETWORK SERVICE to *Event Log Readers*, reboot or restart WinRM |
| Sources never appear in `wecutil gr` | GPO not applied, wrong URL, WinRM stopped, firewall 5985 | `Microsoft-Windows-Forwarding/Operational`; `Test-WSMan wec01` | Fix GPO URL (case sensitive path `/wsman/SubscriptionManager/WEC`) |
| Log fills in hours; old events lost | Default 20 MB size | `Get-WinEvent -ListLog Security` | Increase size, forward, filter noise (e.g. 4662, 5156) |
| Log cleared, no trace | Not alerting on 1102 | Search ForwardedEvents for 1102 | Alert on 1102 and 104 (System log cleared) centrally |

## Knowledge Check

**Q1.** Why should basic and advanced audit policies not be configured together?

<details><summary>Answer</summary>

They write to the same underlying settings; the result depends on processing order and can silently
disable subcategories. Use advanced policy only and keep *Force audit policy subcategory settings to override...* enabled.

</details>

**Q2.** On which DC do you look for event 4740 first, and which field identifies the source of the bad passwords?

<details><summary>Answer</summary>

The PDC emulator (bad-password attempts are forwarded to it, and it records lockouts). The *Caller Computer Name* field (stored in `TargetDomainName` in the XML) names the machine sending the bad passwords.

</details>

**Q3.** What do 4624 logon types 3 and 10 indicate?

<details><summary>Answer</summary>

Type 3 = network logon (SMB, WinRM, most remote access to resources); type 10 = RemoteInteractive (RDP).

</details>

**Q4.** Which event shows a member added to a domain-local security group, and which to a global group?

<details><summary>Answer</summary>

4732 for domain-local (and local built-in groups), 4728 for global groups (4756 for universal).

</details>

**Q5.** A 4771 event shows failure code 0x18. What happened?

<details><summary>Answer</summary>

Kerberos pre-authentication failed because of a wrong password (`KDC_ERR_PREAUTH_FAILED`). 0x25 would indicate clock skew.

</details>

**Q6.** Why is `Get-WinEvent -FilterHashtable` preferred over `Get-WinEvent -LogName Security | Where-Object Id -eq 4625`?

<details><summary>Answer</summary>

The hashtable filter is evaluated by the event log service at the source; only matching events are
returned. The pipeline approach retrieves and deserialises every event first, which is very slow, especially remotely.

</details>

**Q7.** In a source-initiated WEF design, how do sources learn where to send events?

<details><summary>Answer</summary>

Through the GPO *Configure target Subscription Manager* (`Server=http://wec01.corp.example.com:5985/wsman/SubscriptionManager/WEC,Refresh=60`). Sources then fetch the subscriptions that allow them.

</details>

**Q8.** Forwarded System events arrive but Security events do not. What is the usual fix?

<details><summary>Answer</summary>

Grant the NETWORK SERVICE account read access to the Security log, normally by adding it to the built-in *Event Log Readers* group on the sources, then restart the WinRM service or reboot.

</details>

**Q9.** Which event must always generate an alert because it indicates evidence destruction?

<details><summary>Answer</summary>

1102 — *The audit log was cleared* (Security log). Also 104 for other logs in the System log.

</details>

**Q10.** A *Performance counter alert* fires but nobody notices. How can the alert reach your WEF collector?

<details><summary>Answer</summary>

Configure the alert action *Log an entry in the application event log*: it writes event 2031 to *Microsoft-Windows-Diagnosis-PLA/Operational*. Add that channel (event ID 2031) to the WEF subscription, or start a task that sends a notification.

</details>

**Q11.** `Get-InsightsCapabilityResult` shows status *None* on a newly built server. Why?

<details><summary>Answer</summary>

System Insights needs enough historical data before it can forecast; on a new server the capability has nothing to predict from yet.

</details>

## Labs

| Lab | Level | Purpose | Time |
|---|---|---|---|
| [win-lab-05-04-advanced-audit-and-wef](labs/win-lab-05-04-advanced-audit-and-wef/README.md) | Fundamentals | Advanced audit policy by GPO, lockout and group-change investigation, source-initiated Windows Event Forwarding | 120 min |
| [win-lab-05-04-02-perfmon-dcs-and-powershell-logging](labs/win-lab-05-04-02-perfmon-dcs-and-powershell-logging/README.md) | Intermediate | PerfMon baseline, data collector set alert forwarded as an event, System Insights, PowerShell logging and log sizing | 150 min |
| [win-lab-05-04-03-incident-timeline-investigation](labs/win-lab-05-04-03-incident-timeline-investigation/README.md) | Advanced | Reconstruct a replayed intrusion and its CPU incident from local and forwarded events; contain and report | 180 min |
| [win-lab-05-04-04-performance-baseline-and-wac-monitoring](labs/win-lab-05-04-04-performance-baseline-and-wac-monitoring/README.md) | Fundamentals | Baseline DCS with logman, counter alert to event 2031, WAC Performance Monitor workspace, System Insights, guided CPU/memory/disk/storage triage | 150 min |
| [win-lab-05-04-05-performance-troubleshooting-tickets](labs/win-lab-05-04-05-performance-troubleshooting-tickets/README.md) | Intermediate | Four performance tickets (CPU runaway, memory leak, disk latency, network saturation) worked with WAC, PerfMon and Resource Monitor against a baseline | 150 min |
| [win-lab-05-04-06-monitoring-pipeline-fault-hunt](labs/win-lab-05-04-06-monitoring-pipeline-fault-hunt/README.md) | Advanced | Six faults that silence monitoring: stopped DCS, wrong counter path, alert without action, PLA log disabled, System Insights schedule off, WAC gateway trust | 180 min |

Reusable tooling: [Get-AcademyEventLogSummary.ps1](../../scripts/Get-AcademyEventLogSummary.ps1) in the [scripts library](../../scripts/README.md).

### References

- Advanced security audit policy settings: <https://learn.microsoft.com/windows/security/threat-protection/auditing/advanced-security-audit-policy-settings>
- Audit policy recommendations: <https://learn.microsoft.com/windows-server/identity/ad-ds/plan/security-best-practices/audit-policy-recommendations>
- Get-WinEvent: <https://learn.microsoft.com/powershell/module/microsoft.powershell.diagnostics/get-winevent>
- Use Windows Event Forwarding to help with intrusion detection: <https://learn.microsoft.com/windows/security/threat-protection/use-windows-event-forwarding-to-assist-in-intrusion-detection>
- auditpol: <https://learn.microsoft.com/windows-server/administration/windows-commands/auditpol>

## ملخص بالعربية

التدقيق (Auditing) في Windows Server يعتمد على سياسة التدقيق المتقدمة (Advanced Audit Policy) ذات
59 فئة فرعية، ولا يجوز خلطها مع السياسة الأساسية القديمة ذات الفئات التسع. تُضبط عبر Group Policy أو
الأداة `auditpol`، ويحتاج تدقيق الملفات والكائنات إلى SACL على الكائن نفسه.

أهم الأحداث: 4624 دخول ناجح (مع نوع الدخول 3 للشبكة و10 لـ RDP)، 4625 دخول فاشل، 4740 قفل حساب
(يُبحث عنه في الـ PDC Emulator ويحدد حقل Caller Computer Name مصدر كلمات المرور الخاطئة)، 4768 و4769
و4771 لأحداث Kerberos، 4720 إنشاء مستخدم، 4728/4732/4756 إضافة عضو لمجموعة، و1102 مسح سجل الأمان
الذي يجب أن يولّد تنبيهاً دائماً.

للاستعلام نستخدم `Get-WinEvent` مع FilterHashtable أو XPath لأن التصفية تتم في المصدر وتكون أسرع
بكثير. يجب زيادة حجم سجل Security وإنشاء Custom Views. لتجميع الأحداث مركزياً نستخدم Windows Event
Forwarding بنمط source-initiated حيث يرسل الخادم الأحداث إلى الـ Collector حسب GPO، مع إضافة حساب
NETWORK SERVICE إلى مجموعة Event Log Readers ليتمكن من قراءة سجل الأمان، ثم يمكن إرسالها إلى SIEM
مثل Microsoft Sentinel.

**مراقبة الأداء:** نستخدم Performance Monitor ومجموعات جمع البيانات (Data Collector Sets) لبناء خط أساس للأداء وتنبيهات
تكتب الحدث 2031، ونستخدم Windows Admin Center لعرض العدادات والأحداث والعمليات من عدة خوادم، أما التنبيهات المركزية فتتم
عبر Azure Monitor. وتقدّم ميزة System Insights تنبؤات محلية لاستهلاك المعالج والشبكة والتخزين، ويمكن ربطها بسكربتات
إصلاح تلقائية. ولحل مشكلات الأداء والتخزين نعرّف العَرَض، ونقارن بخط الأساس، ونحدد المورد المختنق ثم العملية المسببة.
