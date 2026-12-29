# Module 02-03 — Group Policy

**Scope:** Modern — Windows Server 2022/2025 with Windows 11 clients; maps to AZ-802 (Windows Server Administrator Associate). Legacy MCSA mapping: 70-742.

Group Policy is the configuration-management engine built into AD DS. A GPO
holds settings (registry-based policies, security settings, scripts, software,
preferences) that clients pull and apply at boot, logon and every refresh
interval. This module explains how GPOs are stored, the processing order and
every mechanism that changes which GPOs apply, then how to troubleshoot with
RSoP and back up policy.

## Learning Objectives

- Explain GPO architecture: Group Policy Container (AD) and Group Policy Template (SYSVOL), version numbers and client-side extensions (CSEs).
- Predict the resulting policy using **LSDOU** order, link order, inheritance blocking and enforcement.
- Target GPOs with **security filtering**, **WMI filtering** and **item-level targeting** (Preferences), and avoid the MS16-072 read-permission pitfall.
- Use **loopback processing** (merge/replace) for kiosks, RDS hosts and labs.
- Distinguish **Policies** (enforced, tattoo-free) from **Preferences** (user-changeable defaults).
- Create a **Central Store** for ADMX templates.
- Troubleshoot with `gpresult`, RSoP/Group Policy Modeling, `Get-GPResultantSetOfPolicy`, event logs and `Invoke-GPUpdate`.
- Back up, restore, import and report GPOs with the GroupPolicy module.

## Exam Mapping

| Track | Objective area | Notes |
|---|---|---|
| **Modern — AZ-802** | *Deploy and manage AD DS in on-premises and cloud environments* — create and manage Group Policy objects (GPO links, filtering, inheritance, central store, backups); *Secure Windows Server…* — apply security baselines through GPO | Wording derived from the AZ-800/801 outlines AZ-802 consolidated — **confirm on learn.microsoft.com**. Cloud alternative: Microsoft Intune policies for Entra-joined devices (hybrid note below). |
| **Legacy — MCSA 70-742** (retired 2021-01-31) | *Create and manage Group Policy* — create and manage GPOs; configure Group Policy processing; configure Group Policy settings; configure Group Policy preferences | Same technology; legacy-only topics: software installation via GPO for MSI apps (still works, rarely used), folder redirection to offline files with roaming profiles. |

> **Hybrid note:** devices that are only **Microsoft Entra joined** do not process
> GPOs; they are managed by Intune configuration profiles. **Hybrid joined**
> devices process both — define which tool owns each setting to avoid conflicts.
> Intune's *Group Policy analytics* helps migrate GPOs.

## Key Concepts

### 1. GPO anatomy

| Part | Location | Contents |
|---|---|---|
| **Group Policy Container (GPC)** | AD: `CN={GUID},CN=Policies,CN=System,DC=corp,DC=example,DC=com` | Name, status, version, WMI filter link (`gPCWMIFilter`), CSE list, ACL |
| **Group Policy Template (GPT)** | SYSVOL: `\\corp.example.com\SYSVOL\corp.example.com\Policies\{GUID}\` | `GPT.INI` (version), `Machine\Registry.pol`, `User\Registry.pol`, `Machine\Microsoft\Windows NT\SecEdit\GptTmpl.inf`, `Preferences\…xml`, scripts |
| **Link** | `gPLink` attribute on site / domain / OU | Ordered list of GPO DNs with link flags (disabled/enforced) |

The GPC replicates with AD; the GPT replicates through **SYSVOL DFSR**. If
version numbers differ between the two (replication lag or DFSR broken), clients
may skip or partially apply the GPO — `gpotool` is gone; use the GPMC *Status*
tab (infrastructure status) or compare `versionNumber` with `GPT.INI`.

Each GPO has a **Computer Configuration** and a **User Configuration** half;
either can be disabled in *GPO Status* to speed up processing.

### 2. Processing order — LSDOU

```mermaid
flowchart LR
    L["1. Local GPO<br/>(LGPO / MLGPO)"] --> S["2. Site GPOs"] --> D["3. Domain GPOs"] --> O1["4. Parent OU GPOs"] --> O2["5. Child OU GPOs<br/>(closest to object)"]
    O2 --> R["Last writer wins<br/>for conflicting settings"]
```

- Within one container, GPOs with **link order 1 are processed last** — i.e., link order 1 has the *highest* precedence.
- Computer settings apply at startup (and background refresh); user settings at logon (and refresh). **Background refresh**: 90 minutes ± random 0–30 minutes for members; **5 minutes** for DCs.
- Some settings need foreground processing (software installation, folder redirection, some scripts) — on clients enable *Always wait for the network at computer startup and logon* if needed.
- **Account policies** (password, lockout, Kerberos) for domain accounts only take effect from GPOs linked at the **domain** level (classically the Default Domain Policy); for finer control use PSOs ([Module 02-02](../02-ous-users-and-groups/README.md)).

### 3. Changing the default flow

| Mechanism | Set on | Effect |
|---|---|---|
| **Block Inheritance** | OU (or domain) | GPOs from parent containers are not applied — **except** enforced links |
| **Enforced** (formerly *No Override*) | GPO **link** | The link cannot be blocked, and its settings win over conflicting settings from lower (child) containers |
| **Link disabled** | GPO link | That link is ignored |
| **GPO status** | GPO | Disable user and/or computer half, or entire GPO |
| **Security filtering** | GPO ACL | Only principals with **Read + Apply group policy** process it |
| **WMI filter** | GPO (one filter per GPO) | GPO applies only if the WQL query returns true on the computer |
| **Loopback** | Computer policy setting | User settings come from the GPOs that apply to the **computer** object |

Conflict resolution with enforced links: if both a parent and a child link are
enforced, the **parent** (higher in the hierarchy) wins.

### 4. Security filtering and MS16-072

By default *Authenticated Users* has **Read** and **Apply group policy**. To
target a group, remove *Apply* from Authenticated Users and grant it to the
group. Since **MS16-072** (June 2016) user-side policy is retrieved using the
**computer's** security context, so the computer must be able to **read** the
GPO. If you remove Authenticated Users entirely, user settings silently stop
applying. Correct pattern:

| Principal | Read | Apply group policy |
|---|---|---|
| Authenticated Users (or Domain Computers) | Allow | — |
| GG-Finance-Users | Allow | Allow |

`Set-GPPermission -PermissionLevel GpoRead` / `GpoApply` implement this. Deny
ACEs (e.g., to exclude admins) work but are harder to audit.

### 5. WMI filters

Stored in `CN=SOM,CN=WMIPolicy,CN=System,<domain>` as `msWMI-Som` objects and
linked to a GPO via its `gPCWMIFilter` attribute. Examples:

| Purpose | WQL (namespace `root\CIMv2`) |
|---|---|
| Windows 11 clients only | `SELECT * FROM Win32_OperatingSystem WHERE Version LIKE "10.0.2%" AND ProductType = "1"` |
| Servers (member) only | `SELECT * FROM Win32_OperatingSystem WHERE ProductType = "3"` |
| Laptops (has a battery) | `SELECT * FROM Win32_Battery` |
| 64-bit | `SELECT * FROM Win32_Processor WHERE AddressWidth = "64"` |

`ProductType`: 1 workstation, 2 domain controller, 3 member server. WMI filters
cost evaluation time on every refresh; prefer OU placement or security groups
when possible. The GroupPolicy module has no cmdlet for WMI filters — use GPMC,
or create the `msWMI-Som` object with `New-ADObject` (see the lab script).

### 6. Loopback processing

*Computer Configuration → Policies → Administrative Templates → System → Group
Policy → Configure user Group Policy loopback processing mode*.

| Mode | Resulting user policy |
|---|---|
| **Merge** | User's normal GPOs first, then the computer's user-side GPOs (computer's win on conflicts) |
| **Replace** | Only the user-side settings of GPOs that apply to the computer's location |

Typical uses: RDS session hosts, kiosks, classroom/lab PCs.

### 7. Policies vs Preferences

| | Policies (`Policies` node) | Preferences (`Preferences` node, GPP) |
|---|---|---|
| Enforcement | Enforced; UI greyed out | User can change; re-applied on refresh unless "Apply once" |
| Removal | Removed when GPO no longer applies (no tattooing for true policies under `Policies` keys) | Stays (tattoos) unless *Remove this item when it is no longer applied* |
| Scope | ADMX-defined settings, security settings | Drive maps, printers, registry, files, shortcuts, local users/groups, scheduled tasks, services… |
| Targeting | Security / WMI filters per GPO | Plus **Item-Level Targeting** per item (group, OU, IP range, OS, battery…) |

Preference actions: **Create, Replace, Update, Delete** (Update is the usual default).
Never store passwords in Preferences — the old `cpassword` feature was removed by **MS14-025** because the AES key is public.

### 8. Administrative templates and the Central Store

ADMX (language-neutral) + ADML (language) files define registry-based policies.
By default GPMC reads them from the local `C:\Windows\PolicyDefinitions` of the
admin workstation — so admins with different OS versions see different settings.
A **Central Store** fixes that: copy the latest templates (download the current
Windows 11/Server ADMX package) into
`\\corp.example.com\SYSVOL\corp.example.com\Policies\PolicyDefinitions\` (with
`en-US\` subfolder). GPMC then uses the store automatically and shows
"Administrative Templates: Policy definitions (ADMX files) retrieved from the
central store".

### 9. Backup, restore, migration

- `Backup-GPO -All -Path \\fs01\gpo-backups` — backs up GPC + GPT (not links!).
- `Restore-GPO -Name … -Path …` — restores into the same GPO (same GUID) in the same domain.
- `Import-GPO -BackupGpoName … -TargetName … -Path … -CreateIfNeeded` — copies settings into another GPO/domain; use a **migration table** for UNC paths and security principals.
- Links and WMI filter associations are not part of the backup — document them (e.g., `Get-GPInheritance` export) or use `Get-GPOReport -All -ReportType Xml`.
- Microsoft **Security Compliance Toolkit** baselines are delivered as GPO backups to import.

## Configuration Reference

```powershell
# Create, configure and link
New-GPO -Name 'CORP-U-Finance-DriveMap' -Comment 'Finance drive and desktop settings'
Set-GPRegistryValue -Name 'CORP-U-Finance-DriveMap' -Key 'HKCU\Software\Policies\Microsoft\Windows\Control Panel\Desktop' `
    -ValueName ScreenSaveTimeOut -Type String -Value 600
New-GPLink -Name 'CORP-U-Finance-DriveMap' -Target 'OU=Finance,OU=Users,OU=Corp,DC=corp,DC=example,DC=com' -LinkEnabled Yes -Order 1
Set-GPLink -Name 'CORP-C-Baseline' -Target 'OU=Corp,DC=corp,DC=example,DC=com' -Enforced Yes
Set-GPInheritance -Target 'OU=Admin,DC=corp,DC=example,DC=com' -IsBlocked Yes
(Get-GPO -Name 'CORP-U-Finance-DriveMap').GpoStatus = 'ComputerSettingsDisabled'

# Security filtering (MS16-072-safe)
Set-GPPermission -Name 'CORP-U-Finance-DriveMap' -TargetName 'Authenticated Users' -TargetType Group -PermissionLevel GpoRead -Replace
Set-GPPermission -Name 'CORP-U-Finance-DriveMap' -TargetName 'GG-Finance-Users' -TargetType Group -PermissionLevel GpoApply

# Loopback (1 = Merge, 2 = Replace)
Set-GPRegistryValue -Name 'CORP-C-Kiosk' -Key 'HKLM\Software\Policies\Microsoft\Windows\System' -ValueName UserPolicyMode -Type DWord -Value 1

# Preferences: registry preference (GroupPolicy module supports registry preferences only)
Set-GPPrefRegistryValue -Name 'CORP-U-Finance-DriveMap' -Context User -Action Update `
    -Key 'HKCU\Software\Corp\Finance' -ValueName Department -Type String -Value 'Finance'

# Central store
Copy-Item C:\Windows\PolicyDefinitions -Destination \\corp.example.com\SYSVOL\corp.example.com\Policies\ -Recurse

# Refresh, results, reports
Invoke-GPUpdate -Computer CL01 -RandomDelayInMinutes 0 -Force
gpresult /r /scope:user
gpresult /h C:\Lab\rsop.html /f
Get-GPResultantSetOfPolicy -Computer CL01 -User CORP\aadams -ReportType Html -Path C:\Lab\aadams.html
Get-GPInheritance -Target 'OU=Finance,OU=Users,OU=Corp,DC=corp,DC=example,DC=com'
Get-GPOReport -Name 'CORP-U-Finance-DriveMap' -ReportType Html -Path C:\Lab\gpo.html

# Backup / restore
Backup-GPO -All -Path C:\GPOBackups
Restore-GPO -Name 'CORP-U-Finance-DriveMap' -Path C:\GPOBackups
```

## Verification Commands

| Command | What to look for |
|---|---|
| `Get-GPInheritance -Target <OU>` | `GpoInheritanceBlocked`, `GpoLinks` (direct) and `InheritedGpoLinks` in precedence order |
| `gpresult /r` (as the user, on the client) | *Applied Group Policy Objects* and *The following GPOs were not applied because they were filtered out* with reason (Security Filtering / WMI Filter / Disabled / Empty) |
| `gpresult /h report.html` | Winning GPO per setting |
| `Get-GPPermission -Name <GPO> -All` | Authenticated Users `GpoRead`, target group `GpoApply` |
| `Get-GPO -Name <GPO> \| fl GpoStatus, WmiFilter, User, Computer` | Status, WMI filter, AD vs SYSVOL versions equal |
| Event Viewer `Microsoft-Windows-GroupPolicy/Operational` | 4000/8000 (start/end), 5312 (list of applicable GPOs), 5313 (filtered GPOs), 7xxx errors |
| GPMC → domain → *Status* tab | Infrastructure status: all DCs in sync for SYSVOL/AD versions |

## Troubleshooting

```mermaid
flowchart TD
    A[Setting not applied] --> B{gpresult lists the GPO?}
    B -- "Not listed at all" --> C[Link missing / wrong OU / link disabled<br/>Block inheritance?]
    B -- "Filtered out: Security" --> D[Apply/Read permissions<br/>MS16-072: computer needs Read]
    B -- "Filtered out: WMI" --> E[Test the WQL locally:<br/>Get-CimInstance -Query]
    B -- "Applied" --> F{Winning GPO different?}
    F -- yes --> G[Precedence: link order, enforced, LSDOU]
    F -- no --> H[CSE failure / setting needs reboot or logon<br/>GroupPolicy Operational log]
    B -- "Denied (Unknown)/ errors" --> I[SYSVOL/DFSR or DNS problem<br/>dcdiag, DFS Replication log]
```

| Symptom | Cause | Fix |
|---|---|---|
| User settings don't apply after security filtering | Authenticated Users removed entirely (MS16-072) | Give Authenticated Users or Domain Computers **Read** |
| GPO applies to nobody | Linked to the OU where the *computers* are but contains only user settings (or vice versa) | Link where the target objects live, or use loopback |
| "The processing of Group Policy failed… could not read GPT.INI" (event 1058) | SYSVOL inaccessible / DFSR not replicated / DNS | Fix DFSR, check `\\corp.example.com\SYSVOL` from the client |
| Setting from a parent OU wins over child | Parent link is **Enforced** | Review enforcement; remove or move the setting |
| Drive map preference fails silently | Item-level targeting excludes the user, or *Run in logged-on user's security context* not set | Preference tracing via *Logging and tracing* policy; check ILT |
| New Windows 11 settings missing in GPMC | No/old central store | Update ADMX in the central store |
| WMI-filtered GPO never applies | Wrong WQL (quotes, version string) or WMI repository broken | `Get-CimInstance -Query '<WQL>'` on the client; `winmgmt /verifyrepository` |

## Knowledge Check

**Q1.** In which order are GPOs processed, and which one wins a conflict?

<details><summary>Answer</summary>

Local → Site → Domain → OU (parent to child) — LSDOU. The last processed (closest to the object) wins, unless a higher-level link is Enforced.

</details>

**Q2.** Two GPOs are linked to the same OU with link order 1 and 2. Which has higher precedence?

<details><summary>Answer</summary>

Link order 1 — it is processed last within that container, so its settings overwrite those of link order 2.

</details>

**Q3.** An OU has Block Inheritance; a domain-level GPO link is Enforced. Does the GPO apply to objects in the OU?

<details><summary>Answer</summary>

Yes. Enforced links cannot be blocked, and their settings win over conflicting settings in lower containers.

</details>

**Q4.** You removed Authenticated Users from a GPO's security filtering and added GG-Finance-Users. User settings no longer apply. Why, and how do you fix it?

<details><summary>Answer</summary>

Since MS16-072 the computer account reads user-side GPOs, and computers aren't in GG-Finance-Users. Grant Authenticated Users (or Domain Computers) Read without Apply.

</details>

**Q5.** What is loopback processing in Replace mode?

<details><summary>Answer</summary>

User policy for anyone logging on to that computer comes only from the user-side settings of GPOs that apply to the computer object; the user's own OU GPOs are ignored.

</details>

**Q6.** What are the two storage locations of a GPO and how is each replicated?

<details><summary>Answer</summary>

The Group Policy Container in AD (replicated by AD replication) and the Group Policy Template in SYSVOL (replicated by DFSR).

</details>

**Q7.** Name two differences between a Policy setting and a Preference.

<details><summary>Answer</summary>

Policies are enforced (UI locked) and are removed when the GPO no longer applies; Preferences can be changed by the user and tattoo the setting unless "remove when no longer applied" is selected. Preferences also support item-level targeting and cover drives, printers, files, scheduled tasks etc.

</details>

**Q8.** What does a GPO backup not include?

<details><summary>Answer</summary>

Links (gPLink on sites/domains/OUs) and the WMI filter objects themselves (only the reference). Document links separately.

</details>

**Q9.** Why should you create a Central Store?

<details><summary>Answer</summary>

So every administrator edits GPOs with the same, current set of ADMX/ADML templates from SYSVOL rather than the local PolicyDefinitions folder of whatever OS they happen to use.

</details>

**Q10.** Where must a GPO containing the domain password policy be linked?

<details><summary>Answer</summary>

At the domain level (normally the Default Domain Policy). Account policies in OU-linked GPOs only affect local accounts of computers in that OU. Use fine-grained password policies for per-group domain password rules.

</details>

## Labs

| Lab | Level | Purpose |
|---|---|---|
| [win-lab-02-03-gpo-design-and-filtering](labs/win-lab-02-03-gpo-design-and-filtering/README.md) | 1 Fundamentals | Central store, enforced baseline, MS16-072-safe security filtering, WMI-filtered Windows 11 GPO, kiosk loopback, gpresult verification and GPO backup |
| [win-lab-02-03-02-baseline-preferences-targeting](labs/win-lab-02-03-02-baseline-preferences-targeting/README.md) | 2 Intermediate | Import Microsoft security baselines with an exceptions GPO, then deliver drive maps, registry values and local admin membership with Group Policy Preferences and item-level targeting |
| [win-lab-02-03-03-gpo-troubleshooting](labs/win-lab-02-03-03-gpo-troubleshooting/README.md) | 3 Advanced | Multi-fault GPO troubleshooting: GPC/GPT version mismatch from stopped DFSR SYSVOL replication, broken WMI filter, disabled GPO half, unintended loopback Replace and slow-link threshold |
| [win-lab-02-03-04-gpp-items-actions-and-common-options](labs/win-lab-02-03-04-gpp-items-actions-and-common-options/README.md) | 1 Fundamentals | Six preference item types, the Create/Replace/Update/Delete actions observed across refreshes, Common-tab options and preference vs policy tattooing |
| [win-lab-02-03-05-gpp-troubleshooting-and-cpassword-audit](labs/win-lab-02-03-05-gpp-troubleshooting-and-cpassword-audit/README.md) | 3 Advanced | Preference tracing and event 4098, wrong-context item-level targeting, stop-on-error, cross-GPO drive-letter precedence, Replace data loss and a SYSVOL cpassword (MS14-025) audit |

Previous: [Module 02-02](../02-ous-users-and-groups/README.md) · Next: [Module 02-04 — FSMO and Replication](../04-fsmo-and-replication/README.md).

### References

- Group Policy overview: <https://learn.microsoft.com/windows-server/identity/ad-ds/manage/group-policy/group-policy-overview>
- GroupPolicy PowerShell module: <https://learn.microsoft.com/powershell/module/grouppolicy/>
- Create and manage the Central Store: <https://learn.microsoft.com/troubleshoot/windows-client/group-policy/create-and-manage-central-store>
- MS16-072 security update (Group Policy): <https://learn.microsoft.com/security-updates/securitybulletins/2016/ms16-072>
- Loopback processing: <https://learn.microsoft.com/troubleshoot/windows-server/group-policy/loopback-processing-of-group-policy>
- Security Compliance Toolkit: <https://learn.microsoft.com/windows/security/operating-system-security/device-management/windows-security-configuration-framework/security-compliance-toolkit-10>

## ملخص بالعربية

سياسات المجموعة Group Policy هي محرك إدارة الإعدادات في Active Directory. يتكون كل GPO من جزأين: **GPC**
داخل قاعدة بيانات AD ويتكرر مع تكرار AD، و**GPT** داخل مجلد SYSVOL ويتكرر عبر DFSR. للكائن نصفان: إعدادات
الكمبيوتر وتُطبق عند الإقلاع، وإعدادات المستخدم وتُطبق عند تسجيل الدخول، ثم يتم التحديث كل 90 دقيقة تقريباً.

ترتيب المعالجة هو **LSDOU**: المحلي ثم الموقع ثم المجال ثم الوحدات التنظيمية من الأب إلى الابن، والأخير يفوز
عند التعارض. داخل الحاوية نفسها رقم الربط 1 له الأولوية الأعلى. يمكن تغيير هذا التدفق عبر **Block
Inheritance** على OU، و**Enforced** على الربط الذي لا يمكن حجبه ويتغلب على الإعدادات الأدنى.

التصفية الأمنية تحدد من يطبّق السياسة: نزيل صلاحية Apply من Authenticated Users ونمنحها للمجموعة المستهدفة،
لكن بعد تحديث MS16-072 يجب أن تبقى صلاحية **Read** لـ Authenticated Users أو Domain Computers وإلا توقفت
إعدادات المستخدم. مرشحات WMI تطبق السياسة فقط إذا أعاد استعلام WQL نتيجة، ووضع **Loopback** يجعل إعدادات
المستخدم تأتي من موقع الكمبيوتر (Merge أو Replace) وهو مفيد لخوادم RDS والأكشاك.

الفرق بين Policies و Preferences أن الأولى مفروضة وتُزال عند انتهاء التطبيق، بينما الثانية قيم افتراضية قابلة
للتغيير وتدعم Item-Level Targeting. ننشئ **Central Store** لملفات ADMX داخل SYSVOL لتوحيد القوالب. للتشخيص
نستخدم `gpresult /r` و`gpresult /h` وسجل GroupPolicy Operational، وللحماية نأخذ نسخاً احتياطية بـ `Backup-GPO`
مع توثيق الروابط لأنها لا تُحفظ في النسخة الاحتياطية.
