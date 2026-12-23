# Module 05 — Updates, Vulnerabilities and Patch Management

**Scope:** Modern — Kaspersky Security Center 15.1 for Windows and KES for Windows 12.x. Vulnerability and patch management functions require a license tier that includes them — check your license. Facts checked 2026-12-03.

An endpoint protection product is only as good as its last update. KSC
centralises the download of anti-malware databases and application modules,
spreads them through distribution points, and — with the right license — finds
vulnerable software and installs Microsoft and third-party patches. This module
covers update sources, the repository download task, distribution points for
bandwidth control, vulnerability and patch management, integration with
Windows Update, and the application inventory that underpins all of it.

## Learning Objectives

- Configure the Administration Server update source and the *Download updates to the Administration Server repository* task, including proxy settings.
- Configure the KES *Update* task with primary and fallback sources for in-office and out-of-office devices.
- Use distribution points to reduce WAN traffic for updates and packages.
- Explain vulnerability and patch management in KSC and its license dependency.
- Decide between KSC acting as a WSUS-style update source and an existing WSUS/Windows Update for Business design.
- Use the application inventory (applications registry, executable files, third-party updates) for patch and control decisions.

## Exam Mapping

No public exam code. The topics map to the update and systems-management
chapters of Kaspersky's official KSC training
(<https://www.kaspersky.com/enterprise-security/training>).

| Training area | This module |
|---|---|
| Updates and repository | Key Concepts — Update flow |
| Distribution points | Key Concepts — Distribution points |
| Vulnerability and patch management | Key Concepts — Vulnerabilities and patches |

## Key Concepts

### Update flow

```mermaid
flowchart LR
    KL["Kaspersky update servers<br/>(Internet, HTTPS)"]
    PX["Corporate proxy<br/>(optional)"]
    AS["KSC01 Administration Server<br/>repository (shared folder)"]
    DP["Distribution point<br/>Branch-1"]
    HQC["HQ clients<br/>KES Update task"]
    BRC["Branch clients"]
    OOO["Out-of-office laptop"]
    KL --> PX --> AS
    AS -- "TCP 13000" --> HQC
    AS -- "once over WAN" --> DP
    DP --> BRC
    KL -. "fallback source" .-> OOO
```

| Object | What it does |
|---|---|
| **Download updates to the Administration Server repository** | Administration Server task created by the Quick Start Wizard. Downloads databases and modules for the applications KSC manages from Kaspersky update servers (or another source such as a parent server or a network folder) into the repository. |
| **Update source of the server** | Kaspersky update servers by default; alternatives: primary Administration Server (for secondaries), FTP/HTTP server or network folder. |
| **Internet access / proxy** | Administration Server properties → Internet access settings: proxy address, port, authentication; bypass for local addresses. |
| **KES Update task** | Group task on devices. Sources in priority order, typically: *Kaspersky Security Center* (Administration Server or distribution point), then *Kaspersky update servers* as fallback. |
| **Update verification** (optional) | A task option that tests downloaded updates on a set of devices before the rest receive them. Increases safety; delays distribution. |
| **Copy updates to folder / distribution points** | Options to copy downloaded updates to additional folders and to distribution points. |

Schedules: download every hour (Kaspersky publishes updates frequently); KES
update *after the Administration Server repository update* with randomized
start. For out-of-office laptops keep a fallback to Kaspersky servers, or use
a connection gateway in the DMZ.

### Distribution points

- Any device with Network Agent can be a **distribution point** (DP): assigned manually per group or network location, or automatically by KSC.
- A DP caches updates and installation packages, distributes them to devices in its scope, can push installation (acting on behalf of the server), can poll the network, and can act as a **connection gateway** (devices connect to the DP, which relays to the server).
- Scope: by administration group or by network location (IP subnet, DNS domain). Use network location for branches so moving a device between offices changes its DP automatically.
- Sizing: a workstation-class DP can serve a branch; use a server for larger sites. Check the "Distribution points" sizing guidance in the help.
- Some versions can use multicast between DP and devices for package distribution (UDP port configurable) — enable only where the network supports it.

### Vulnerabilities and patches

| Function | Description |
|---|---|
| **Find vulnerabilities and required updates** task | Network Agent compares installed software against Kaspersky's vulnerability database and Microsoft update metadata; results appear under *Software vulnerabilities* and *Software updates* |
| **Install required updates and fix vulnerabilities** task | Installs approved Microsoft and third-party updates for listed vulnerabilities, with rules (severity, approval state, product) |
| **Install Windows Update updates** task | Installs Microsoft updates selected by you |
| **Approval** | Updates have states *Undefined / Approved / Declined*; tasks can install only approved ones. Use a pilot group. |
| **Third-party updates** | KSC can patch many popular third-party applications (browsers, PDF readers, runtimes) using Kaspersky-curated packages |
| **License** | These functions belong to Kaspersky's systems-management features and are available only with license tiers that include *Vulnerability and Patch Management* (check your license). Without it, vulnerability lists may be visible but installation is restricted. |

### Windows Update integration

| Option | When |
|---|---|
| **KSC as update server for Windows Update** | KSC can synchronize Microsoft update metadata (*Perform Windows Update synchronization* task) and act as the update server the Windows Update agent uses, configured through the Network Agent policy. Requires WSUS components on the Administration Server host per the help. |
| **Existing WSUS / Windows Update for Business** | Keep your Microsoft tooling; use KSC only for vulnerability visibility and third-party patches. Make sure the Network Agent policy does **not** also take over Windows Update, or two systems fight over the same `WUServer` setting. |
| **Network Agent policy — Windows Update** | Settings such as *Allow users to manage Windows updates*, *Windows Update search mode* — define who controls installation |

Check the device registry `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate`
(`WUServer`, `UseWUServer`) to see which server Windows Update uses —
the lab script [Get-WindowsUpdateSourceState.ps1](labs/ksc-lab-05-01-update-repository-and-patching/scripts/Get-WindowsUpdateSourceState.ps1) reads it.

### Application inventory

- Network Agent reports installed applications (registry) and, with KES, **executable files** found by the Inventory task.
- Views: *Applications registry*, *Executable files*, *Third-party software updates*, *Software vulnerabilities*.
- Used for: license compliance of third-party software, Application Control categories (Module 04), vulnerability targeting, and reports.

## Configuration Reference

| Setting | Lab value |
|---|---|
| Administration Server → Internet access | Lab: no proxy (R1 provides PAT to the Internet). Production: corporate proxy address/port, authentication if required, bypass for local addresses |
| *Download updates to the Administration Server repository* | Source *Kaspersky update servers*; every 1 hour; copy to distribution points: yes |
| KES *Update* task (Managed devices) | Sources: 1) Kaspersky Security Center, 2) Kaspersky update servers; schedule *after repository update*; randomize 10 min |
| Distribution point | CL02 for the network location `10.0.10.0/24` (lab demonstration) |
| *Find vulnerabilities and required updates* | Workstations, daily 13:00 |
| *Install required updates and fix vulnerabilities* | Pilot group `Workstations/Pilot`; approved updates only; severity ≥ High |

## Verification Commands

| Where | Command / view | Proves |
|---|---|---|
| KSC01 | `.\Test-KscUpdateSourceReachability.ps1` (lab) | DNS, proxy and HTTPS reachability of the configured update URLs |
| Console | Task *Download updates…* → Results / history | Last successful download, size |
| Console | *Repository → Updates and patches for Kaspersky applications* | Database date in the repository |
| Console | Device → *Protection* → databases date | Device is up to date |
| Client | `.\Get-WindowsUpdateSourceState.ps1` (lab) | Which update server Windows Update uses, last install time |
| Console | *Software vulnerabilities* / *Software updates* | Vulnerability scan results |

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Download task fails "cannot connect to update source" | No Internet path, DNS, proxy not configured or requires auth | Configure Internet access settings; test with the lab script; [TS-KSC-004](../../troubleshooting/kaspersky/TS-KSC-004-update-task-fails-proxy/README.md) |
| Devices out of date although repository is current | Device Update task source wrong or not scheduled; agent not connected | Check task sources and schedule; `klnagchk` |
| Branch WAN saturated at update time | No distribution point, or DP scope by group not location | Assign DP by network location |
| Patch task installs nothing | Updates not approved, license lacks patch management, Windows Update agent controlled elsewhere | Approve; check license; check `WUServer` |
| Windows Update conflict | Both WSUS GPO and Network Agent policy configure Windows Update | Choose one owner |

## Knowledge Check

**Q1.** Which task brings updates from Kaspersky's servers into the KSC repository, and where does it run?

<details><summary>Answer</summary>

*Download updates to the Administration Server repository*, an Administration Server task that runs on KSC01.

</details>

**Q2.** Why does the KES Update task usually list Kaspersky update servers as a second source?

<details><summary>Answer</summary>

So devices outside the office (no path to the Administration Server or DP) still update directly from the Internet.

</details>

**Q3.** What is the benefit of assigning distribution points by network location instead of by administration group?

<details><summary>Answer</summary>

Devices use the DP of the network they are currently in, so a laptop moving between offices automatically uses the local DP, regardless of its group.

</details>

**Q4.** What does the update verification option do?

<details><summary>Answer</summary>

It tests downloaded updates on selected devices before releasing them to the rest of the network, reducing the risk of a bad update.

</details>

**Q5.** The vulnerability list is full but the *Install required updates* task does nothing. Name two causes.

<details><summary>Answer</summary>

Updates are not approved (task set to approved only), or the license does not include patch management; also Windows Update could be controlled by another system.

</details>

**Q6.** Which registry values tell you which update server the Windows Update agent uses?

<details><summary>Answer</summary>

`WUServer` and `UseWUServer` under `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate` (and `...\WindowsUpdate\AU`).

</details>

**Q7.** Why should you avoid having both a WSUS GPO and the Network Agent policy manage Windows Update?

<details><summary>Answer</summary>

They overwrite each other's settings (update server, installation behaviour), leading to unpredictable patching and failed tasks.

</details>

**Q8.** What can a distribution point do besides caching updates?

<details><summary>Answer</summary>

Distribute installation packages, perform push installation, poll the network for devices, and act as a connection gateway for devices that cannot reach the server directly.

</details>

## Labs

| Lab | Level | Description |
|---|---|---|
| [ksc-lab-05-01-update-repository-and-patching](labs/ksc-lab-05-01-update-repository-and-patching/README.md) | Fundamentals | Internet path through R1 PAT, repository download task, KES update sources with fallback, distribution point CL02, vulnerability scan and pilot patch task, Windows Update ownership; fix proxy and DNS faults |
| [ksc-lab-05-02-branch-distribution-points-and-app-inventory](labs/ksc-lab-05-02-branch-distribution-points-and-app-inventory/README.md) | Intermediate | Branch distribution point scoped by network location with direct downloads, update source and WAN packet measurement before/after, update rollback drill, Applications registry reconciliation and inventory/vulnerability reports |
| [ksc-lab-05-03-update-and-patch-troubleshooting](labs/ksc-lab-05-03-update-and-patch-troubleshooting/README.md) | Advanced | Four faults along the update and patch chain: full repository drive, narrowed update task scope, unapproved updates and a leftover WSUS GPO; early-warning selection, notification and reports |

Previous: [Module 04](../04-endpoint-protection-components/README.md) · Next: [Module 06 — Monitoring, Reporting and Maintenance](../06-monitoring-reporting-and-maintenance/README.md).

### References

- Kaspersky Security Center 15.1 help (sections *Updating databases and software modules*, *Distribution points*, *Managing third-party applications*): <https://support.kaspersky.com/KSC/15.1/en-US/>
- Kaspersky Endpoint Security for Windows help — Update: <https://support.kaspersky.com/KESWin/>
- Configure Windows Update policy registry keys: <https://learn.microsoft.com/windows/deployment/update/waas-wu-settings>

## ملخص بالعربية

يحمّل خادم الإدارة تحديثات قواعد البيانات والوحدات من خوادم Kaspersky إلى **المستودع Repository** عبر مهمة
*Download updates to the Administration Server repository*، مع إعداد البروكسي في خصائص الخادم إن لزم.
تستخدم مهمة **Update** على الأجهزة خادم KSC أو نقطة التوزيع كمصدر أول، وخوادم Kaspersky كمصدر احتياطي
للأجهزة خارج المكتب، وتُجدول بعد تحديث المستودع مع توزيع عشوائي لوقت البدء.

**نقاط التوزيع** تخزن التحديثات والحزم محلياً في الفروع، ويفضل تعيينها حسب **الموقع الشبكي** لا حسب المجموعة،
ويمكنها أن تعمل كبوابة اتصال. إدارة **الثغرات والتصحيحات** تتطلب ترخيصاً يتضمنها: مهمة البحث عن الثغرات
ومهمة تثبيت التحديثات المعتمدة، مع مجموعة تجريبية أولاً. يمكن لـ KSC أن يعمل كمصدر لتحديثات Windows، لكن
يجب ألا يتعارض مع WSUS أو GPO آخر يتحكم في نفس الإعدادات. جرد التطبيقات هو أساس قرارات التصحيح والتحكم.
