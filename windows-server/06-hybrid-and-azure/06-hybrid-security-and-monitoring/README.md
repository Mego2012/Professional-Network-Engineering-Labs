# 06-06 — Hybrid Security and Monitoring: Defender for Servers, Entra Password Protection, Azure Monitor Agent, Alerts, VM Insights and Extension Troubleshooting

**Scope:** Modern — Windows Server 2022/2025 on-premises (Azure Arc–enabled) and Azure VMs; AZ-802 6.1.h
*Configure and manage Defender for Servers*, 6.2.b *Implement Microsoft Entra Password Protection for AD DS*,
7.1.f–7.1.h *Azure Monitor data collection rules, alerts, VM insights* and 7.2.f *Troubleshoot VM and Azure Arc
extension issues*. There is no legacy MCSA equivalent for these cloud services.

> **Cost warning.** Labs create real resources in **your own Azure subscription and Microsoft Entra tenant**:
> Log Analytics ingestion, Defender for Servers plans (30-day trial on first enablement), and Microsoft Entra ID P1
> (trial) for the custom banned password list. Every lab lists its cost drivers, tags resources with
> `lab=<lab-id>` and deletes its resource group and returns plans to *Free/Off* in *14. Cleanup and Reset*. Prices
> change — check the [Azure pricing calculator](https://azure.microsoft.com/pricing/calculator/).

## Learning Objectives

After this module you can:

- Compare Defender for Servers Plan 1 and Plan 2, enable a plan at subscription or resource level, onboard Azure VMs and Arc-enabled servers, and act on recommendations and alerts (6.1.h).
- Deploy Microsoft Entra Password Protection for AD DS (proxy and DC agent), run it in audit mode, move to enforce, and manage the global and custom banned password lists (6.2.b).
- Collect Windows events and performance counters with the **Azure Monitor Agent (AMA)** using **data collection rules (DCRs)** and associations, with XPath filters to control cost (7.1.f).
- Create metric, log search and activity log alerts with action groups and alert processing rules (7.1.g).
- Enable **VM insights** for Azure VMs and Arc-enabled servers and use its performance and map views (7.1.h).
- Troubleshoot VM extensions on Azure VMs and Azure Arc extensions on hybrid servers: states, logs, agents, network and policy (7.2.f).

## Exam Mapping

| Track | Exam | Objective | Coverage in this module |
|---|---|---|---|
| **Modern** | AZ-802 Windows Server Administrator Associate | 6.1.h Configure and manage Defender for Servers | Plans, onboarding, MDE integration, recommendations, alerts, JIT and FIM awareness |
| **Modern** | AZ-802 | 6.2.b Microsoft Entra Password Protection for AD DS | Architecture, deployment, audit/enforce, banned lists, events |
| **Modern** | AZ-802 | 7.1.f DCRs; 7.1.g alerts; 7.1.h VM insights | AMA, DCR/DCRA/DCE, KQL, alert types, action groups, VM insights |
| **Modern** | AZ-802 | 7.2.f Troubleshoot VM and Azure Arc extension issues | Guest agent, Connected Machine agent, extension logs, allow/block lists, network |
| **Legacy** | 70-740/741/742 | — | No equivalent (cloud services are new in AZ-800/AZ-801/AZ-802) |

Confirm objective wording on the official AZ-802 study guide. Related: [06-02 Azure Arc and hybrid management](../02-azure-arc-and-hybrid-management/README.md)
(Arc onboarding, extensions), [05-04 Auditing and event logs](../../05-security-and-troubleshooting/04-auditing-and-event-logs/README.md)
(on-premises monitoring), [05-01 Hardening](../../05-security-and-troubleshooting/01-hardening-and-security-policies/README.md).

## Key Concepts

```mermaid
flowchart LR
    subgraph ONP["On-premises 10.0.100.0/24"]
      DC["DC01<br/>Password Protection DC agent"] -->|"RPC"| PX["PROXY01<br/>Password Protection proxy"]
      SRV["SRV01<br/>Arc agent · AMA · MDE"]
    end
    subgraph AZ["Azure (learner subscription)"]
      VM["VM-AZ01<br/>guest agent · AMA · MDE"]
      LAW[("Log Analytics workspace")]
      DCR["DCRs"]
      MDC["Defender for Cloud"]
      ENTRA["Microsoft Entra ID<br/>banned password lists"]
    end
    PX -->|"HTTPS 443"| ENTRA
    SRV -->|"HTTPS 443"| LAW
    VM --> LAW
    DCR -.-> SRV
    DCR -.-> VM
    SRV --> MDC
    VM --> MDC
```

### 1. Defender for Servers (6.1.h)

Defender for Servers is a plan of **Microsoft Defender for Cloud**, billed per server per hour while enabled.

| Capability | Plan 1 | Plan 2 |
|---|---|---|
| Microsoft Defender for Endpoint (EDR, AV management) integration and automatic onboarding | Yes | Yes |
| Defender Vulnerability Management (core) | Yes | Yes (premium features added) |
| Just-in-time VM access | — | Yes |
| File integrity monitoring | — | Yes |
| Agentless machine scanning (vulnerabilities, secrets, malware) | — | Yes |
| Regulatory compliance dashboards beyond the default benchmark, free data ingestion allowance for some security tables | — | Yes |

Check the current feature split on learn.microsoft.com — it has changed several times.

Enablement: Defender for Cloud → *Environment settings* → subscription → *Defender plans* → *Servers* (Plan 1 or 2).
Plan 1 can also be enabled per resource. PowerShell: `Set-AzSecurityPricing -Name VirtualMachines -PricingTier Standard -SubPlan P2`.

| Machine type | How it is covered |
|---|---|
| Azure VM | Automatically once the plan is on; the **MDE.Windows** extension installs Defender for Endpoint |
| Arc-enabled server | Same, through the Arc Connected Machine agent; the plan bills Arc servers too |
| Server without Arc | Defender for Endpoint direct onboarding (limited Defender for Cloud features) |

Evidence: Defender for Cloud *Inventory* (coverage column), *Recommendations* (e.g. *Machines should have
vulnerability findings resolved*), *Security alerts*; on the server `Get-MpComputerStatus` and the `Sense` service
(Defender for Endpoint sensor). Test detection only with the **EICAR** test file.

### 2. Microsoft Entra Password Protection for AD DS (6.2.b)

Brings Entra ID's **global banned password list** and your tenant's **custom banned list** (up to 1000 terms,
Entra ID P1/P2) to on-premises password changes and resets.

| Component | Where | Notes |
|---|---|---|
| **Proxy service** | One or two member servers (not DCs required) | Only component that talks to Entra ID (HTTPS 443); forwards policy downloads for DC agents; register with `Register-AzureADPasswordProtectionProxy` and `Register-AzureADPasswordProtectionForest` |
| **DC agent** | Every DC | Password filter DLL + service; evaluates every change/set on that DC; gets policy via the proxy (RPC, optional static port) and stores it in SYSVOL; **reboot required** after install |
| Tenant setting | Entra admin center → *Authentication methods* → *Password protection* | *Enable password protection on Windows Server Active Directory*; **Mode: Audit or Enforced**; custom banned list |

Behaviour: normalisation (lower case, common substitutions such as `0`→`o`, `@`→`a`), fuzzy matching and a points
score; a password must reach 5 points. The existing domain password policy (length, complexity, PSOs) still applies —
both must pass. Only **new** passwords are evaluated. DCs need no Internet access.

| DC agent Admin log event (representative) | Meaning |
|---|---|
| 10014 / 10015 | Change / set validated and accepted |
| 10016 / 10017 | Change / set rejected by the policy |
| 10024 / 10025 | Change / set **would** have been rejected (audit mode) |

Health: `Get-AzureADPasswordProtectionDCAgent`, `Get-AzureADPasswordProtectionProxy`,
`Test-AzureADPasswordProtectionDCAgentHealth -TestAll`, `Test-AzureADPasswordProtectionProxyHealth -TestAll`.

### 3. Azure Monitor Agent and data collection rules (7.1.f)

The **Azure Monitor Agent (AMA)** replaces the retired Log Analytics agent (MMA). AMA collects **nothing** until a
**data collection rule** is associated.

| Object | Purpose |
|---|---|
| **DCR** | *What* (data sources: Windows event logs with XPath, performance counters, text/IIS logs) and *where* (Log Analytics workspace, Azure Monitor Metrics) |
| **DCR association (DCRA)** | Links a DCR to a VM or Arc server (one machine can have several DCRs) |
| **Data collection endpoint (DCE)** | Needed for some sources (custom text logs) and for Azure Monitor Private Link |
| Destination tables | `Event` (Windows events), `Perf` (counters), `InsightsMetrics` (VM insights), `Heartbeat` (agent health) |

Cost control: collect only what you will query or alert on. XPath examples:

```text
System!*[System[(Level=1 or Level=2 or Level=3)]]
Application!*[System[Provider[@Name='MSSQLSERVER'] and (Level=1 or Level=2)]]
Microsoft-Windows-DFSR/Operational!*[System[(EventID=2213)]]
```

Test an XPath locally first: `Get-WinEvent -LogName System -FilterXPath '*[System[(Level=1 or Level=2)]]' -MaxEvents 5`.
Deploy at scale with Azure Policy (*Configure Windows machines to run AMA* + *associate with a DCR*).

### 4. Alerts (7.1.g)

| Alert type | Source | Example |
|---|---|---|
| **Metric alert** | Platform/guest metrics (near real time) | `Percentage CPU > 85` for 15 min on VM-AZ01 |
| **Log search alert** | KQL over Log Analytics, evaluated every *frequency* over a *lookback window* | Heartbeat missing, event 2213, disk free < 10 % from `Perf` |
| **Activity log alert** | Azure control plane and service health | VM deallocated, DCR deleted |

```kusto
Heartbeat
| summarize LastSeen = max(TimeGenerated) by Computer
| where LastSeen < ago(10m)
```

**Action groups** define *who/what* is notified (email, SMS, push, webhook, Logic App, Automation runbook, ITSM);
**alert processing rules** suppress or add actions (for example during maintenance). Severity 0 (critical) – 4
(verbose); metric and log alerts can be *stateful* (resolve automatically). Split by dimension (`Computer`) to get one
alert per server.

### 5. VM insights (7.1.h)

VM insights is a curated experience for Azure VMs, scale sets and Arc-enabled servers: AMA plus a DCR (named
`MSVMI-<workspace>` by the portal) that sends a fixed set of performance counters to `InsightsMetrics`, and optionally
the **Dependency agent** for the **Map** (processes and TCP connections). Views: *Performance* (top N charts across
machines: CPU, available memory, logical disk, network), per-VM charts, *Map*, and workbooks.

```kusto
InsightsMetrics
| where Namespace == "LogicalDisk" and Name == "FreeSpacePercentage"
| summarize avg(Val) by Computer, bin(TimeGenerated, 15m)
```

Check the current status of the Map/Dependency agent feature before you design around it; the performance view works
with AMA alone.

### 6. Troubleshooting VM and Azure Arc extensions (7.2.f)

| | Azure VM | Arc-enabled server |
|---|---|---|
| Agent | Azure **VM guest agent** (`WindowsAzureGuestAgent`, `RdAgent`) | **Connected Machine agent** (`himds`, `GCArcService`, `ExtensionService`) |
| Status | Portal *Extensions + applications*; `Get-AzVMExtension -Status` | `azcmagent show`; `Get-AzConnectedMachineExtension`; `azcmagent extension list` |
| Logs | `C:\WindowsAzure\Logs\WaAppAgent.log`, `C:\WindowsAzure\Logs\Plugins\<publisher.type>\<version>\` | `C:\ProgramData\AzureConnectedMachineAgent\Log\`, `C:\ProgramData\GuestConfig\extension_logs\<publisher.type>\` |
| Network | Wire server `168.63.129.16` (must not be blocked), Azure endpoints | `azcmagent check` (required endpoints), proxy settings `azcmagent config set proxy.url` |
| Local policy | — | `azcmagent config list`: `extensions.enabled`, `extensions.allowlist`, `extensions.blocklist`, `guestconfiguration.enabled` |

Common causes: agent stopped or outdated; outbound HTTPS blocked or proxy missing; a local **block list** or
`extensions.enabled=false`; Azure Policy *deny* or missing role for the managed identity; conflicting old agents (MMA
and AMA side by side); disk full; a failed extension stuck in *Transitioning*. Fix the cause, then **remove and
re-add** the extension (`Remove-AzConnectedMachineExtension` / `Remove-AzVMExtension`) rather than editing files.

## Configuration Reference

```powershell
# Defender for Servers (subscription level)
Set-AzSecurityPricing -Name VirtualMachines -PricingTier Standard -SubPlan P1
Get-AzSecurityPricing -Name VirtualMachines | Select-Object Name, PricingTier, SubPlan

# Entra Password Protection - proxy (PROXY01) and forest registration
Import-Module AzureADPasswordProtection
Register-AzureADPasswordProtectionProxy -AccountUpn admin@corp.example.com
Register-AzureADPasswordProtectionForest -AccountUpn admin@corp.example.com
Set-AzureADPasswordProtectionProxyConfiguration -StaticRPCPort 50001

# AMA + DCR association (Arc server)
New-AzConnectedMachineExtension -Name AzureMonitorWindowsAgent -ExtensionType AzureMonitorWindowsAgent `
  -Publisher Microsoft.Azure.Monitor -ResourceGroupName rg-lab -MachineName SRV01 -Location westeurope -EnableAutomaticUpgrade
New-AzDataCollectionRuleAssociation -AssociationName srv01-dcr -ResourceUri <machine resource id> -DataCollectionRuleId <dcr id>

# Arc agent local extension policy
azcmagent config list
azcmagent config set extensions.blocklist ""
```

## Verification Commands

| Command | Shows |
|---|---|
| `Get-AzSecurityPricing -Name VirtualMachines` | Plan and sub-plan |
| `Get-MpComputerStatus \| Select AMRunningMode, RealTimeProtectionEnabled`; `Get-Service Sense` | Defender AV mode, MDE sensor |
| `Get-AzureADPasswordProtectionDCAgent` | DC agents, versions, heartbeat |
| `Get-WinEvent -LogName Microsoft-AzureADPasswordProtection-DCAgent/Admin -MaxEvents 10` | Accept/reject/audit events |
| `Get-AzDataCollectionRuleAssociation -ResourceUri <id>` | DCRs linked to a machine |
| `Heartbeat \| summarize max(TimeGenerated) by Computer` (KQL) | Agent reporting |
| `azcmagent show`; `azcmagent check` | Arc agent status and connectivity |

## Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Server shows *Defender for Endpoint not installed* | Plan off for that subscription/resource, MDE.Windows extension failed, Arc agent disconnected | Plan status; extension status; `azcmagent show` |
| Weak passwords still accepted | Tenant mode *Audit*, DC agent not installed on the DC that processed the change, or DC not rebooted | Events 10024/10025; agent list; reboot |
| DC agent has no policy | Proxy unreachable (RPC/firewall) or proxy cannot reach Entra | `Test-AzureADPasswordProtectionDCAgentHealth -TestAll` |
| No data in `Event`/`Perf` | No DCR association, wrong XPath, AMA not running | DCRA list; `Heartbeat`; test XPath locally |
| Alert never fires | Wrong scope/threshold, lookback shorter than ingestion delay, action group missing | Alert rule *History*; run the KQL manually |
| Extension *Failed* | Agent/network/policy/disk | Logs in section 6; remove and re-add |

## Knowledge Check

**Q1.** Which Defender for Servers plan do you need for just-in-time VM access and file integrity monitoring?

<details><summary>Answer</summary>

Plan 2. Plan 1 covers Defender for Endpoint integration and core vulnerability management.

</details>

**Q2.** Which Password Protection component needs Internet access, and which servers must have the DC agent?

<details><summary>Answer</summary>

Only the proxy service (HTTPS 443 to Entra ID). Every DC should run the DC agent; a DC without it accepts any password the domain policy allows.

</details>

**Q3.** In audit mode, how do you know which passwords would have been rejected?

<details><summary>Answer</summary>

DC agent Admin log events for *would have been rejected* (10024 change / 10025 set in this module's representative table) — review them before switching to Enforced.

</details>

**Q4.** AMA is installed and running on SRV01 but no events arrive. Name the first thing you check.

<details><summary>Answer</summary>

Whether a DCR is associated with the machine — AMA collects nothing without a DCR association. Then the DCR's XPath and destination.

</details>

**Q5.** Which alert type would you use to detect that an Arc server stopped reporting?

<details><summary>Answer</summary>

A log search alert on the `Heartbeat` table (no heartbeat for N minutes), split by `Computer`.

</details>

**Q6.** What does VM insights add on top of a plain AMA + DCR deployment?

<details><summary>Answer</summary>

A predefined performance counter set in `InsightsMetrics`, curated performance views/workbooks across machines and, with the Dependency agent, the Map of processes and connections.

</details>

**Q7.** An Arc extension install fails immediately with a policy-related message although Azure Policy allows it. Where else can extensions be blocked?

<details><summary>Answer</summary>

Locally on the server: `azcmagent config list` — `extensions.enabled=false` or an `extensions.blocklist`/`allowlist` entry.

</details>

**Q8.** Why should the Azure wire server address 168.63.129.16 never be blocked on Azure VMs?

<details><summary>Answer</summary>

The guest agent uses it for health reporting and extension delivery (and it provides DNS/DHCP functions); blocking it breaks extensions and VM status.

</details>

## Labs

| Lab | Level | Purpose | Time |
|---|---|---|---|
| [win-lab-06-06-01-defender-for-servers-and-password-protection](labs/win-lab-06-06-01-defender-for-servers-and-password-protection/README.md) | Fundamentals | Enable Defender for Servers P1 for an Arc server and an Azure VM, verify MDE and EICAR alert; deploy Entra Password Protection in audit mode | 150 min |
| [win-lab-06-06-02-ama-dcr-alerts-and-vm-insights](labs/win-lab-06-06-02-ama-dcr-alerts-and-vm-insights/README.md) | Fundamentals | Log Analytics workspace, AMA on Arc server and Azure VM, DCR with XPath, heartbeat and CPU alerts with an action group, VM insights, extension status checks | 150 min |
| [win-lab-06-06-03-hybrid-security-rollout-tickets](labs/win-lab-06-06-03-hybrid-security-rollout-tickets/README.md) | Intermediate | Password Protection to Enforced with a custom banned list, Defender recommendations and P2 features, four tickets including a failed MDE extension | 150 min |
| [win-lab-06-06-04-dcr-design-and-vm-insights-operations](labs/win-lab-06-06-04-dcr-design-and-vm-insights-operations/README.md) | Intermediate | Role-based DCRs with XPath and cost estimate, policy-based association, VM insights for Arc, KQL workbook, four tickets | 150 min |
| [win-lab-06-06-05-hybrid-security-fault-hunt](labs/win-lab-06-06-05-hybrid-security-fault-hunt/README.md) | Advanced | Six faults across Defender coverage, Password Protection proxy/agents and Arc/VM extension delivery | 180 min |
| [win-lab-06-06-06-azure-monitoring-fault-hunt](labs/win-lab-06-06-06-azure-monitoring-fault-hunt/README.md) | Advanced | Six faults that silence Azure Monitor: DCR association, XPath, destination, alert scope and window, action group, VM insights DCR | 180 min |

### References

- Defender for Servers overview: <https://learn.microsoft.com/azure/defender-for-cloud/defender-for-servers-overview>
- Plan Defender for Servers deployment: <https://learn.microsoft.com/azure/defender-for-cloud/plan-defender-for-servers>
- Microsoft Entra Password Protection on-premises: <https://learn.microsoft.com/entra/identity/authentication/concept-password-ban-bad-on-premises>
- Deploy and monitor Password Protection: <https://learn.microsoft.com/entra/identity/authentication/howto-password-ban-bad-on-premises-deploy>
- Azure Monitor Agent overview: <https://learn.microsoft.com/azure/azure-monitor/agents/azure-monitor-agent-overview>
- Data collection rules: <https://learn.microsoft.com/azure/azure-monitor/essentials/data-collection-rule-overview>
- Azure Monitor alerts overview: <https://learn.microsoft.com/azure/azure-monitor/alerts/alerts-overview>
- VM insights overview: <https://learn.microsoft.com/azure/azure-monitor/vm/vminsights-overview>
- Troubleshoot Arc-enabled server VM extensions: <https://learn.microsoft.com/azure/azure-arc/servers/troubleshoot-vm-extensions>
- Azure VM extensions troubleshooting: <https://learn.microsoft.com/azure/virtual-machines/extensions/troubleshoot>

## ملخص بالعربية

**Defender for Servers** خطة ضمن Microsoft Defender for Cloud تُفعَّل على مستوى الاشتراك (أو المورد للخطة 1)، وتثبّت
Defender for Endpoint تلقائياً على أجهزة Azure والخوادم الممكّنة عبر Azure Arc، وتضيف الخطة 2 ميزات مثل الوصول في
الوقت المناسب (JIT) ومراقبة سلامة الملفات والفحص دون وكيل. **Microsoft Entra Password Protection** يطبّق قوائم كلمات
المرور المحظورة (العامة والمخصصة) على تغييرات كلمات المرور في AD DS عبر خدمة وكيل (Proxy) تتصل بـ Entra ID ووكيل على
كل وحدة تحكم بالمجال، ويبدأ بوضع التدقيق ثم الفرض.

للمراقبة نستخدم **Azure Monitor Agent** مع **قواعد جمع البيانات (DCR)** التي تحدد ماذا نجمع (أحداث بفلاتر XPath وعدادات
أداء) وإلى أين، ولا يجمع الوكيل شيئاً دون ربط القاعدة بالجهاز. ننشئ **تنبيهات** من نوع المقاييس أو استعلامات السجلات أو
سجل النشاط ونربطها بمجموعات إجراءات، ويقدّم **VM insights** عروض أداء جاهزة وخريطة للاتصالات. ولحل مشكلات **الإضافات
(Extensions)** نفحص وكيل الضيف في Azure أو وكيل Connected Machine في Arc، وسجلات الإضافة، والاتصال الشبكي، وقوائم السماح
والحظر المحلية، ثم نحذف الإضافة ونعيد تثبيتها.
