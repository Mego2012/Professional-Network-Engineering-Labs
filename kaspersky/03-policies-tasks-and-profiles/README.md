# Module 03 — Policies, Policy Profiles and Tasks

**Scope:** Modern — Kaspersky Security Center 15.1 for Windows (Administration Console and Web Console) managing Kaspersky Endpoint Security for Windows 12.x. Facts checked 2026-12-03; confirm menu names in the help for your build.

Policies and tasks are how KSC turns a list of devices into a consistently
protected fleet. A **policy** defines *settings* (what KES must look like); a
**task** defines *actions* (what to do and when). **Policy profiles** let one
policy carry variations that switch on automatically by conditions such as AD
group membership or device tags. This module explains inheritance, the
"padlock" locks, profiles and activation rules, out-of-office policies,
task types and schedules, and the safe way to manage exclusions and the
trusted zone.

## Learning Objectives

- Explain how policies are inherited down the administration group tree and how locks (padlocks) decide whether a lower policy or the local user can change a setting.
- Use the policy states *active*, *inactive* and *out-of-office* correctly.
- Create policy profiles with activation rules and predict which profile wins when several match.
- Distinguish group tasks, tasks for specific devices and local tasks; schedule update, scan and installation tasks.
- Manage scan exclusions and trusted applications in a policy with least privilege.
- Verify on a device which policy and profile are applied and why a setting is not.

## Exam Mapping

There is no public Kaspersky exam code. These topics correspond to the
policies-and-tasks part of Kaspersky's official KSC/KES administration training
(<https://www.kaspersky.com/enterprise-security/training>).

| Training area | This module |
|---|---|
| Policies, inheritance, locks | Key Concepts — Inheritance and locks |
| Policy profiles | Key Concepts — Profiles |
| Tasks and scheduling | Key Concepts — Tasks |
| Exclusions and trusted zone | Key Concepts — Exclusions |

## Key Concepts

### Policies

- A policy belongs to **one application** (for example, KES for Windows 12.x) and to **one administration group**. A group can hold several policies for the same application, but only **one is active** at a time (plus optionally one *out-of-office* policy).
- The Network Agent has its own policy (synchronization settings, distribution point behaviour, network locations, Windows Update handling). Many "agent does not sync" problems are agent-policy problems.
- Applied settings flow: Administration Server → Network Agent (at synchronization) → application. A setting is not effective until the agent synchronized and the application applied it.

### Inheritance and locks

```mermaid
flowchart TB
    R["Managed devices<br/>KES policy 'Baseline' (active)<br/>Firewall ON 🔒 · Web Threat Protection ON 🔒<br/>Scan schedule 🔓"]
    W["Workstations<br/>KES policy 'Workstations'<br/>inherits from parent"]
    S["Servers<br/>KES policy 'Servers'<br/>inherits from parent"]
    D["Device CL01<br/>local KES settings"]
    R -- "locked settings forced" --> W
    R -- "locked settings forced" --> S
    W -- "locked: user cannot change<br/>unlocked: local value allowed" --> D
```

| Mechanism | Effect |
|---|---|
| **Lock (padlock) closed** on a setting | Child policies cannot change it; on the device the user/local admin cannot change it |
| **Lock open** | Child policy may change it; on the device the value is a default the user can change locally |
| **Inherit settings from parent policy** (child policy option) | Child receives parent's *locked* settings; on by default |
| **Force inheritance of settings in child policies** (parent policy option) | Every child policy must inherit; child cannot switch inheritance off |
| Secondary servers | Policies of the primary can be inherited by groups on secondary servers in the hierarchy |

Rule of thumb: lock security-critical settings at the top (protection
components on, password protection, self-defence), leave operational settings
(scan schedules, notifications) unlocked for lower groups.

### Policy states

| State | Meaning |
|---|---|
| **Active** | Applied to devices of the group (and subgroups through inheritance) |
| **Inactive** | Stored, not applied. Use to stage a new policy or keep a rollback copy. |
| **Out-of-office** | Applied when the device is *out of office* — decided by the Network Agent's network location / connection profile settings (for example, the Administration Server is not reachable or the device is outside defined networks). Typically stricter firewall and web control. |

### Policy profiles

A **profile** is a named set of *differences* inside one policy, activated
on a device when its **activation rules** match.

| Activation rule condition (examples) | Use case |
|---|---|
| Device has a specific **tag** | Kiosk devices get Application Control in allow-list mode |
| Device owner is a member of an **AD security group** | Developers get extra trusted folders for build tools |
| Device in an **AD OU** | Finance OU gets stricter device control |
| Device **hardware / OS** properties | Laptops get stricter out-of-office web filtering |
| Device is in a **network location** / out-of-office status | Alternative to a separate out-of-office policy |

- Profiles are ordered by **priority**; when several match, settings of the highest-priority profile override lower ones, and profiles override the base policy only for settings they define.
- Profiles inherit the lock state of the policy: a setting locked by a **parent** policy cannot be changed by a profile in a child policy.
- Rules are evaluated on the **device**, using data the Network Agent reports (for example, tags and AD membership). If AD data or tags are stale, the profile does not activate.

### Tasks

| Kind | Scope | Example |
|---|---|---|
| **Group task** | All devices in an administration group (and subgroups) | *Update* for Workstations |
| **Task for specific devices** (device selection) | Devices chosen directly or by a selection query | *Virus scan* for all devices with "Critical" status |
| **Local task** | Defined on one device | Special scan schedule for a lab server |
| **Administration Server task** | Runs on the server | *Download updates to the Administration Server repository*, *Backup of Administration Server data* |

Common KES tasks: **Update**, **Virus scan** (full, critical areas, custom),
**Integrity check**, **Inventory** (applications for Application Control),
**Install application remotely**, **Change application components**,
**Wipe data** (where licensed). Task results are per device; failed devices
can be targeted by a "re-run on failed" option.

**Schedules.** Manual, every N hours/days, weekly, at application launch,
*after the repository update* (for update tasks), and options such as *Run
missed tasks* and *Randomize start within N minutes* — use randomization to
avoid hundreds of devices hitting the server or disks at the same second.

### Exclusions and trusted zone

- **Scan exclusions**: objects (path, mask, hash, detected object name) excluded from selected components (for example, File Threat Protection only). Prefer the narrowest form: a specific file path or hash, for specific components.
- **Trusted applications**: processes whose file activity is not scanned or whose network traffic is not inspected. A trusted application is a powerful bypass — restrict by full path and, where possible, certificate.
- **Lock the exclusion list** in the top policy and add exceptions in child policies/profiles with *merge values* so lower policies add to, rather than replace, the parent list (option name depends on the plug-in version — check the help).
- Document every exclusion with a ticket number in its comment field; review quarterly.
- Vendor exclusion lists (for example, for SQL Server or Exchange) should be applied only to servers that run that product.

## Configuration Reference

### Lab policy design

| Group | Policy (KES for Windows) | Key settings |
|---|---|---|
| Managed devices | `KES Baseline` (active) | File/Web/Mail Threat Protection on 🔒, Firewall on 🔒, Password protection on 🔒, scan schedule weekly 🔓 |
| Managed devices | `KES Baseline - Out of office` (out-of-office) | Firewall: deny inbound except DHCP/DNS; Web Control stricter |
| Workstations/HQ | `KES HQ Workstations` (active, inherits) | Scan schedule Wednesday 12:00 randomized 30 min |
| Workstations/HQ | Profile `Developers` | Activation: owner in AD group `GG-Developers`; adds trusted folder `C:\Build\` for File Threat Protection only |
| Workstations/HQ | Profile `Kiosk` | Activation: tag `kiosk`; Device Control blocks removable drives |

### Tasks

| Task | Target | Schedule |
|---|---|---|
| Download updates to the Administration Server repository | Server | Every hour |
| KES Update | Managed devices | After the repository update, randomized |
| Virus scan — critical areas | Workstations | Daily 12:30, run if missed |
| Install application remotely (KES upgrade) | Workstations/HQ | Manual, pilot first |

### Device-side commands

| Command | Purpose |
|---|---|
| `klnagchk` (Network Agent folder) | Agent connected and last synchronization |
| KES local interface → *Support / Information* | Applied policy indicator (settings locked by policy show a lock icon) |
| `avp.com` (KES folder) | KES command-line utility for local tasks; available commands and switches vary by version — run `avp.com help` |
| `Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct` | Windows Security Center sees KES as the registered AV and its state |

## Verification Commands

| Where | Command / view | Proves |
|---|---|---|
| Console | Device properties → **Applications** → KES → *Policy* / *Profiles* | Which policy and active profiles apply |
| Console | Policy → **Device status / Policy application** columns | Number of devices that received the policy |
| Console | Task → **Results** | Per-device task status and error text |
| Client | `.\Test-KscPolicyApplication.ps1` (lab) | Agent connection, time since last sync, KES service, Security Center state |
| Client | `Get-ADPrincipalGroupMembership` for the device owner (on DC) | AD data used by profile rules |

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| New setting not on devices | Policy inactive, wrong group, agent not synchronizing, plug-in mismatch | Activate the policy; check `klnagchk`; force synchronization |
| Child policy value ignored | Setting locked in parent policy, *Force inheritance* on | Change it in the parent or unlock there |
| Profile never activates | Activation rule condition wrong (group vs OU, tag spelling), AD data not reported yet | Check device properties (tags, owner), rule logic, priority |
| User changes a setting locally | Setting unlocked | Lock it in the policy |
| Scan tasks slow every device at 12:00 | No randomization | Enable *Randomize start* |
| Exclusion works on one device only | Exclusion added locally or in a profile with narrow activation | Move it to the right policy level |

Full ticket: [TS-KSC-003](../../troubleshooting/kaspersky/TS-KSC-003-policy-settings-not-applied/README.md).

## Knowledge Check

**Q1.** A parent policy has Web Threat Protection *on* with the lock closed. The child policy sets it *off*. What happens on devices in the child group?

<details><summary>Answer</summary>

Web Threat Protection stays on. A closed lock in the parent policy prevents child policies (with inheritance) from changing the setting.

</details>

**Q2.** What is the difference between an inactive policy and an out-of-office policy?

<details><summary>Answer</summary>

An inactive policy is never applied; an out-of-office policy is applied automatically when the device's Network Agent determines it is out of the office network.

</details>

**Q3.** Two profiles match a device: `Developers` (priority 1, highest) and `Kiosk` (priority 2). Both change Device Control. Which wins?

<details><summary>Answer</summary>

The higher-priority profile, `Developers`, for settings both define; settings only `Kiosk` defines still apply.

</details>

**Q4.** Why should scan and update tasks use start randomization?

<details><summary>Answer</summary>

To spread the load: hundreds of devices starting simultaneously can overload the Administration Server, distribution points, storage (VDI) and WAN links.

</details>

**Q5.** A developer needs `C:\Build\` excluded only from File Threat Protection. Which configuration is narrower: a trusted application or a scan exclusion?

<details><summary>Answer</summary>

A scan exclusion for the folder, limited to File Threat Protection. A trusted application would exempt everything that process does, across components.

</details>

**Q6.** A profile with an activation rule "owner is member of GG-Developers" does not activate for a new team member. Name two likely reasons.

<details><summary>Answer</summary>

The device owner is not set or is another user in KSC; AD membership has not been refreshed (KSC AD polling / user logon); or the rule uses an OU condition instead of group membership.

</details>

**Q7.** Which task downloads updates from Kaspersky servers to the KSC repository, and where does it run?

<details><summary>Answer</summary>

*Download updates to the Administration Server repository* — an Administration Server task that runs on the server itself.

</details>

**Q8.** What does "Force inheritance of settings in child policies" add on top of normal inheritance?

<details><summary>Answer</summary>

Child policies cannot switch off *Inherit settings from parent policy*; every child policy is bound to the parent's locked settings.

</details>

**Q9.** You changed a policy five minutes ago but a device still shows the old setting. Which component and which interval do you check first?

<details><summary>Answer</summary>

The Network Agent and its synchronization interval (set in the Network Agent policy); use `klnagchk` and force synchronization from the console.

</details>

## Labs

| Lab | Level | Description |
|---|---|---|
| [ksc-lab-03-01-policy-profiles-and-tasks](labs/ksc-lab-03-01-policy-profiles-and-tasks/README.md) | Fundamentals | Build a locked baseline policy, an inherited workstation policy, a Developers profile with an AD activation rule, an out-of-office policy and scheduled tasks; verify application on clients and fix inheritance and profile faults |
| [ksc-lab-03-02-nested-policies-and-task-orchestration](labs/ksc-lab-03-02-nested-policies-and-task-orchestration/README.md) | Intermediate | Third policy level for Finance with a prediction worksheet, forced inheritance test, per-group Network Agent policies, MSI deployment with a custom package, repository-triggered and chained tasks and a device-selection task |
| [ksc-lab-03-03-policy-conflict-troubleshooting](labs/ksc-lab-03-03-policy-conflict-troubleshooting/README.md) | Advanced | Four-ticket conflict hunt: profile priority, inactive group policy, out-of-office switching rule and an opened root lock, proved with an effective-policy map, revision history and device-side probes |

Previous: [Module 02](../02-discovery-and-agent-deployment/README.md) · Next: [Module 04 — Endpoint Protection Components](../04-endpoint-protection-components/README.md).

### References

- Kaspersky Security Center 15.1 help (sections *Policies and policy profiles*, *Tasks*): <https://support.kaspersky.com/KSC/15.1/en-US/>
- Kaspersky Endpoint Security for Windows help (sections *Exclusions*, *Trusted applications*): <https://support.kaspersky.com/KESWin/>
- Windows Security Center WMI (AntiVirusProduct): <https://learn.microsoft.com/windows/win32/secprov/security-center>

## ملخص بالعربية

**السياسة Policy** تحدد إعدادات KES المطلوبة، و**المهمة Task** تحدد الإجراء وتوقيته. تُورث السياسات من
المجموعة الأم إلى المجموعات الفرعية، و**القفل Padlock** يحدد ما إذا كان يمكن للسياسة الفرعية أو للمستخدم
المحلي تغيير الإعداد. نقفل الإعدادات الأمنية الحرجة في السياسة العليا ونترك الإعدادات التشغيلية مفتوحة.

لكل مجموعة سياسة **نشطة** واحدة لكل تطبيق، ويمكن إضافة سياسة **خارج المكتب Out-of-office** تُطبق عندما
يحدد Network Agent أن الجهاز خارج شبكة الشركة. **ملفات تعريف السياسة Profiles** تحمل فروقات تُفعّل تلقائياً
عبر **قواعد تفعيل** مثل الوسوم Tags أو عضوية مجموعة AD أو الوحدة التنظيمية، ويفوز الملف ذو الأولوية الأعلى.

المهام قد تكون مهام مجموعات أو لأجهزة محددة أو محلية أو مهام خادم مثل تنزيل التحديثات إلى المستودع.
نستخدم التوزيع العشوائي لوقت البدء لتخفيف الحمل. الاستثناءات Exclusions يجب أن تكون ضيقة قدر الإمكان
(مسار أو Hash ولمكوّن محدد)، والتطبيقات الموثوقة Trusted applications تجاوز قوي يجب تقييده وتوثيقه.
