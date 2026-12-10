# Module 01-02 — PowerShell Administration

**Scope:** Modern — Windows Server 2022/2025 with Windows PowerShell 5.1 and PowerShell 7.4 LTS; maps to AZ-802 (Windows Server Administrator Associate). Legacy MCSA mapping: 70-740 / 70-742 (PowerShell was tested inside every MCSA exam rather than as its own objective).

PowerShell is the management plane of Windows Server: every console in Server
Manager and Windows Admin Center calls PowerShell under the hood. This module
teaches the object pipeline, remoting at scale, least-privilege administration
with **Just Enough Administration (JEA)**, Desired State Configuration concepts
and — just as important — how to run scripts *safely* and *auditably*.

## Learning Objectives

- Explain the cmdlet model (Verb-Noun, parameters, parameter sets, common parameters) and discover commands with `Get-Command`, `Get-Help` and `Get-Member`.
- Build pipelines that filter, sort, select and export **objects**, not text.
- Configure and use PowerShell remoting over WinRM (one-to-one, one-to-many, persistent sessions) and over SSH.
- Design and deploy a **JEA** endpoint with role capabilities and a session configuration.
- Manage modules: discovery, installation from a repository, auto-loading and version pinning.
- Describe Desired State Configuration (DSC) and its current status (PSDSC 1.1 in-box, DSC v3, Azure Machine Configuration).
- Write safe scripts: `[CmdletBinding(SupportsShouldProcess)]`, `-WhatIf`/`-Confirm`, parameter validation, error handling and secure credential handling.
- Configure execution policy correctly and enable script-block logging, module logging and transcription for auditing.

## Exam Mapping

| Track | Objective area | Notes |
|---|---|---|
| **Modern — AZ-802** | *Manage Windows Servers and workloads in a hybrid environment* — manage Windows Server by using PowerShell remoting, Windows Admin Center and JEA; *Secure Windows Server on-premises and hybrid infrastructures* — restrict administrative access | Wording follows the AZ-800/AZ-801 outlines that AZ-802 consolidated on 2026-09-30 — **confirm on learn.microsoft.com**. |
| **Legacy — MCSA 70-740 / 70-742** (retired 2021-01-31) | 70-740: *Install Windows Servers…* (PowerShell DSC, remote management); 70-742: *Manage and maintain AD DS* (AD PowerShell), JEA as part of privileged access | JEA and DSC first appeared in the 2016-era exams; DSC pull servers are now legacy. |

## Key Concepts

### 1. Two PowerShells

| | Windows PowerShell 5.1 | PowerShell 7.x (7.4 LTS, 7.5+) |
|---|---|---|
| Runtime | .NET Framework 4.x | .NET 8/9 |
| Ships with Windows | Yes (`powershell.exe`) | No — install MSI/winget (`pwsh.exe`) |
| Platforms | Windows | Windows, Linux, macOS |
| Role modules (ActiveDirectory, DnsServer, GroupPolicy…) | Native | Most load natively; others via the **Windows Compatibility** layer (implicit remoting to a 5.1 session) |
| Remoting endpoint name | `Microsoft.PowerShell` | `PowerShell.7` (after `Enable-PSRemoting` in pwsh) |

On servers, administrative scripts in this academy target **5.1** syntax so they
run everywhere, and are also tested for parse compatibility with 7.x.

### 2. Cmdlet model

- **Verb-Noun** with approved verbs (`Get-Verb`): `Get`, `Set`, `New`, `Remove`, `Add`, `Enable`, `Test`, `Install`… PSScriptAnalyzer flags unapproved verbs.
- **Parameters**: named, positional, switch; **parameter sets** make some combinations mutually exclusive (`Get-Help Get-ADUser -Parameter Identity`).
- **Common parameters** (added by `[CmdletBinding()]`): `-Verbose`, `-Debug`, `-ErrorAction`, `-WarningAction`, `-ErrorVariable`, `-OutVariable`, `-InformationAction`; plus `-WhatIf`/`-Confirm` when `SupportsShouldProcess` is declared.
- **Discovery triad**: `Get-Command -Module DnsServer -Verb Add`, `Get-Help Add-DnsServerPrimaryZone -Examples`, `Get-ADUser jdoe | Get-Member`.

### 3. The object pipeline

```mermaid
flowchart LR
    A["Get-Service<br/>(produces ServiceController objects)"] --> B["Where-Object Status -eq 'Stopped'<br/>(filter)"]
    B --> C["Where-Object StartType -eq 'Automatic'"]
    C --> D["Select-Object Name, DisplayName<br/>(project)"]
    D --> E["Export-Csv / ConvertTo-Json<br/>(serialize at the end)"]
```

Rules of thumb:

- **Filter left**: use the provider's own filter (`Get-ADUser -Filter`, `Get-WinEvent -FilterHashtable`) instead of fetching everything and piping to `Where-Object`.
- **Format right**: `Format-Table`/`Format-List` produce formatting objects — only use them as the last command for display, never before `Export-Csv`.
- **Pipeline binding**: parameters accept input `ByValue` (object type) or `ByPropertyName` (matching property names), which is why `Import-Csv users.csv | New-ADUser` works when CSV columns match parameter names.

### 4. Remoting

| Pattern | Command | Notes |
|---|---|---|
| Interactive 1:1 | `Enter-PSSession -ComputerName SRV01` | Like SSH for PowerShell |
| Fan-out 1:many | `Invoke-Command -ComputerName SRV01,SRV02 -ScriptBlock {…}` | Runs in parallel (`-ThrottleLimit` 32 default); results tagged with `PSComputerName` |
| Persistent session | `$s = New-PSSession SRV01; Invoke-Command -Session $s {…}` | Keeps state between calls; `Disconnect-PSSession`/`Connect-PSSession` |
| Implicit remoting | `Import-PSSession $s -Module ActiveDirectory` | Use a remote module as if local |
| SSH transport | `Enter-PSSession -HostName srv01 -UserName corp\admin` | PowerShell 7 + OpenSSH; cross-platform |

**WinRM** listens on TCP **5985** (HTTP — but the payload is still encrypted by
Kerberos/NTLM message encryption) and **5986** (HTTPS with a certificate).
Authentication: **Kerberos** in a domain (default), **NTLM** + TrustedHosts or
HTTPS in workgroups, **CredSSP** only when you must delegate credentials (it
caches your credential on the target — avoid; prefer resource-based Kerberos
constrained delegation).

**Second hop problem**: from MGMT01 you remote into SRV01 and try to read
`\\FS01\share`. The SRV01 session holds no delegable credential, so access is
denied. Fixes in order of preference: run the command directly against FS01,
configure resource-based constrained delegation
(`Set-ADComputer FS01 -PrincipalsAllowedToDelegateToAccount (Get-ADComputer SRV01)`),
pass a credential explicitly inside the script block, or (last resort) CredSSP.

### 5. Just Enough Administration (JEA)

JEA is a constrained remoting endpoint: users connect with **their own**
non-admin account, can run **only** the commands you whitelisted, and those
commands execute under a temporary **virtual account** (local admin on member
servers, Domain Admin-equivalent on DCs — so be careful) or a **gMSA**.

```mermaid
flowchart LR
    U["CORP\\helpdesk1<br/>(member of GG-SRV-Helpdesk)"] -- "Enter-PSSession -ConfigurationName HelpDesk" --> E
    subgraph SRV01
    E["Session configuration<br/>HelpDesk.pssc<br/>SessionType RestrictedRemoteServer<br/>RunAsVirtualAccount"] --> R["Role capability<br/>HelpDeskOperator.psrc<br/>(VisibleCmdlets, VisibleFunctions)"]
    R --> V["Virtual account<br/>WinRM VA_1_CORP_helpdesk1<br/>(local admin)"]
    E --> T["Transcripts<br/>C:\\ProgramData\\JEA\\Transcripts"]
    end
```

| File | Created with | Contents |
|---|---|---|
| Role capability `*.psrc` | `New-PSRoleCapabilityFile` | `VisibleCmdlets` (with optional `ValidateSet`/`ValidatePattern` on parameters), `VisibleFunctions`, `VisibleExternalCommands`, `FunctionDefinitions` |
| Session configuration `*.pssc` | `New-PSSessionConfigurationFile` | `SessionType RestrictedRemoteServer`, `RunAsVirtualAccount` or `GroupManagedServiceAccount`, `RoleDefinitions` (group → role capability), `TranscriptDirectory`, `LanguageMode NoLanguage` |
| Registration | `Register-PSSessionConfiguration -Name HelpDesk -Path .\HelpDesk.pssc` | Creates the WinRM endpoint (restarts WinRM) |

The `.psrc` must live in a folder named **`RoleCapabilities`** inside a module
on `$env:PSModulePath` (e.g., `C:\Program Files\WindowsPowerShell\Modules\LabJEA\RoleCapabilities\HelpDeskOperator.psrc`),
and the role name in `RoleDefinitions` is the file's base name.

Danger list — never expose through JEA without parameter constraints:
`Invoke-Expression`, `Start-Process`, `New-Service`, `Add-LocalGroupMember`,
`Set-ExecutionPolicy`, `*-Item` on arbitrary paths, `cmd.exe`/`powershell.exe`
as external commands. Any of these lets the user escalate to the virtual
account's admin rights.

### 6. Modules

- Auto-loading: any module in `$env:PSModulePath` loads the first time one of its commands runs.
- Paths: `C:\Program Files\WindowsPowerShell\Modules` (all users, 5.1), `C:\Program Files\PowerShell\Modules` (7.x), `$HOME\Documents\…\Modules` (current user).
- Repositories: `Find-Module`, `Install-Module -Name PSScriptAnalyzer -Scope AllUsers -RequiredVersion 1.23.0` (PowerShellGet) or `Install-PSResource` (PSResourceGet, PowerShell 7.4+). Air-gapped servers: `Save-Module` on an internet-connected host, then copy.
- Pin versions in production scripts with `#Requires -Modules @{ ModuleName='ActiveDirectory'; ModuleVersion='1.0.1' }`.

### 7. Desired State Configuration (overview)

| Generation | Status | Notes |
|---|---|---|
| **PSDSC 1.1** (in-box in Windows PowerShell 5.1) | Supported but in maintenance | `Configuration` keyword → MOF → Local Configuration Manager (LCM) in Push or Pull mode. Pull servers (DSC Service) are **legacy**. |
| **PSDSC 2.0** | Module for PowerShell 7 | Used by Azure Machine Configuration; no LCM |
| **DSC v3** | Current, cross-platform CLI (`dsc`) | Resources in any language, JSON/YAML documents |
| **Azure Machine Configuration** (formerly Guest Configuration) | Current hybrid path | Audits/enforces settings on Azure VMs and **Azure Arc** servers |

Concepts you must know regardless of generation: declarative **desired state**,
**idempotent** resources (`Test` → `Set` only if needed), drift detection
(`ApplyAndMonitor` vs `ApplyAndAutoCorrect`), and keeping configuration in
source control.

### 8. Script safety

| Control | Purpose |
|---|---|
| `[CmdletBinding(SupportsShouldProcess, ConfirmImpact='High')]` + `if ($PSCmdlet.ShouldProcess(target, action))` | Gives every change `-WhatIf` and `-Confirm` |
| Parameter validation (`[ValidateSet()]`, `[ValidatePattern()]`, `[ValidateRange()]`, `[ValidateScript()]`, `Mandatory`) | Fail fast before any change |
| `$ErrorActionPreference = 'Stop'` + `try/catch/finally` | Non-terminating errors stop the script instead of continuing half-done |
| `Set-StrictMode -Version Latest` | Catches typos in variable names |
| `Get-Credential` / `Read-Host -AsSecureString` / SecretManagement | No plaintext secrets in scripts or history |
| Signing (`Set-AuthenticodeSignature`) + `AllSigned` | Integrity of scripts distributed by GPO |
| PSScriptAnalyzer in CI | Style, unapproved verbs, plaintext password parameters, missing ShouldProcess |

**Execution policy** is a safety belt, **not** a security boundary — a user can
bypass it with `powershell -ExecutionPolicy Bypass` or by pasting code. Servers
default to `RemoteSigned` (scripts downloaded from the internet, marked with
Zone.Identifier, must be signed; `Unblock-File` removes the mark). Precedence:
`MachinePolicy` (GPO) > `UserPolicy` (GPO) > `Process` > `CurrentUser` > `LocalMachine`.

### 9. Logging and auditing

| Logging | Where it lands | Enable via |
|---|---|---|
| **Script Block Logging** | `Microsoft-Windows-PowerShell/Operational`, event **4104** (deobfuscated code); suspicious blocks logged even when disabled | GPO *Administrative Templates → Windows Components → Windows PowerShell → Turn on PowerShell Script Block Logging* (`HKLM\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging\EnableScriptBlockLogging=1`) |
| **Module Logging** | Event **4103** (pipeline execution details) | Same GPO node, module names `*` |
| **Transcription** | Text files per session (input + output) | Same GPO node, output directory (use a write-only network share) |
| **JEA transcripts** | `TranscriptDirectory` in the `.pssc` | Session configuration |
| WinRM | `Microsoft-Windows-WinRM/Operational` | Always on |

Forward 4103/4104 to a SIEM or Windows Event Forwarding collector — attackers
heavily use PowerShell, and script-block logs show the decoded payload.
Use **Protected Event Logging** (certificate-based CMS encryption) if logs may
contain secrets.

## Configuration Reference

```powershell
# Discovery
Get-Command -Module ActiveDirectory -Noun ADUser
Get-Help Invoke-Command -Parameter ThrottleLimit
Get-Service WinRM | Get-Member -MemberType Property

# Pipeline: automatic services that are stopped, exported to CSV
Get-CimInstance Win32_Service -Filter "StartMode='Auto' AND State<>'Running'" |
    Select-Object Name, State, StartName |
    Export-Csv -Path .\stopped-auto.csv -NoTypeInformation

# Remoting
Enable-PSRemoting -Force
Invoke-Command -ComputerName SRV01, DC01 -ScriptBlock { Get-HotFix | Select-Object -Last 1 }
$s = New-PSSession -ComputerName SRV01
Invoke-Command -Session $s -ScriptBlock { $env:COMPUTERNAME }
Remove-PSSession $s

# JEA (run on the target)
New-PSRoleCapabilityFile -Path 'C:\Program Files\WindowsPowerShell\Modules\LabJEA\RoleCapabilities\HelpDeskOperator.psrc' `
    -VisibleCmdlets 'Get-Service', @{ Name = 'Restart-Service'; Parameters = @{ Name = 'Name'; ValidateSet = 'Spooler', 'W32Time' } }
New-PSSessionConfigurationFile -Path .\HelpDesk.pssc -SessionType RestrictedRemoteServer -RunAsVirtualAccount `
    -TranscriptDirectory 'C:\ProgramData\JEA\Transcripts' -RoleDefinitions @{ 'CORP\GG-SRV-Helpdesk' = @{ RoleCapabilities = 'HelpDeskOperator' } }
Test-PSSessionConfigurationFile -Path .\HelpDesk.pssc
Register-PSSessionConfiguration -Name HelpDesk -Path .\HelpDesk.pssc -Force

# Modules
Find-Module PSScriptAnalyzer
Save-Module -Name PSScriptAnalyzer -Path \\fs01\software\psmodules
Get-Module -ListAvailable ActiveDirectory

# Execution policy and logging
Get-ExecutionPolicy -List
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope LocalMachine
Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-PowerShell/Operational'; Id = 4104 } -MaxEvents 5
```

## Verification Commands

| Command | What to look for |
|---|---|
| `$PSVersionTable` | `PSVersion` 5.1.x or 7.x, `PSEdition` Desktop/Core |
| `Get-PSSessionConfiguration` | Endpoints `microsoft.powershell`, `PowerShell.7`, custom `HelpDesk` with the right `Permission` |
| `winrm enumerate winrm/config/listener` | HTTP listener on `*` port 5985 (and HTTPS 5986 if configured) |
| `Test-WSMan SRV01 -Authentication Kerberos` | Kerberos remoting works |
| `Get-PSSessionCapability -ConfigurationName HelpDesk -Username CORP\helpdesk1` | Exactly the commands the role should see |
| `Get-ExecutionPolicy -List` | Scope precedence; GPO-set values appear under MachinePolicy |
| `Get-ItemProperty HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging` | `EnableScriptBlockLogging : 1` |
| `Get-WinEvent -LogName Microsoft-Windows-PowerShell/Operational -MaxEvents 5` | 4104 events appearing |

## Troubleshooting

```mermaid
flowchart TD
    A[Enter-PSSession fails] --> B{Error text}
    B -- "cannot connect / timed out" --> C[Network: Test-NetConnection -Port 5985<br/>firewall, profile, WinRM service]
    B -- "Access is denied" --> D[Not in Administrators / Remote Management Users<br/>or JEA RoleDefinitions group]
    B -- "Kerberos ... TrustedHosts" --> E[Using IP or alias instead of FQDN<br/>missing SPN / workgroup]
    B -- "role capability not found" --> F[.psrc not in Module\\RoleCapabilities<br/>or name mismatch]
    D --> G[klist purge after group change<br/>log off/on]
```

| Symptom | Cause | Fix |
|---|---|---|
| `Invoke-Command` by IP fails with "Kerberos… TrustedHosts" | Kerberos needs a name with an SPN; IPs force NTLM | Use the FQDN, or add IP to TrustedHosts (workgroup only) |
| JEA: "The term 'Restart-Service' is not recognized" | Role capability not applied (file location, name, or user not in mapped group) | `Get-PSSessionCapability`; check `RoleCapabilities` folder and group membership; user must get a new Kerberos ticket after group change |
| JEA: "Access is denied" on connect | User not in any `RoleDefinitions` group (registration grants connect rights only to those) | Add to group, `klist purge`, reconnect |
| Script runs with no effect, no error | Non-terminating errors swallowed | `$ErrorActionPreference='Stop'`, check `$Error[0]` |
| "running scripts is disabled on this system" | Execution policy Restricted/AllSigned | `Get-ExecutionPolicy -List`; adjust at the right scope or sign the script |
| Second hop "Access denied" to a share from a remote session | No credential delegation | RBCD, explicit credential, or run against the file server directly |
| No 4104 events | Policy not applied or log disabled | `gpresult /h`, check registry value, `wevtutil gl Microsoft-Windows-PowerShell/Operational` |

## Knowledge Check

**Q1.** Why is `Get-ADUser -Filter * | Where-Object Department -eq 'Sales'` worse than `Get-ADUser -Filter "Department -eq 'Sales'"`?

<details><summary>Answer</summary>

The first retrieves every user from the DC and filters on the client (slow, heavy on network and DC). The second sends an LDAP filter so the DC returns only matching objects — "filter left".

</details>

**Q2.** What does `[CmdletBinding(SupportsShouldProcess)]` give a script, and what else must the script do?

<details><summary>Answer</summary>

It adds the `-WhatIf` and `-Confirm` common parameters. The script must wrap each change in `if ($PSCmdlet.ShouldProcess($target, $action)) { … }`; otherwise `-WhatIf` is silently ignored.

</details>

**Q3.** Name the two files that define a JEA endpoint and the folder requirement for one of them.

<details><summary>Answer</summary>

The role capability file (`.psrc`) and the session configuration file (`.pssc`). The `.psrc` must be in a `RoleCapabilities` subfolder of a module found on `$env:PSModulePath`.

</details>

**Q4.** Under which identity do commands run in a JEA session with `RunAsVirtualAccount`, and why is that risky on a domain controller?

<details><summary>Answer</summary>

A temporary virtual account that is a member of the local Administrators group. On a DC the local Administrators group is the domain's built-in Administrators group, so a poorly constrained role can grant domain-wide admin rights. Use a gMSA or very tight role capabilities on DCs.

</details>

**Q5.** Is execution policy a security boundary? Explain.

<details><summary>Answer</summary>

No. It prevents accidental execution of unsigned scripts but any user can bypass it (`-ExecutionPolicy Bypass`, pasting code, `Invoke-Expression`). Real controls are least privilege, JEA, AppLocker/WDAC with Constrained Language Mode, and logging.

</details>

**Q6.** Which event ID records script block logging, and in which log?

<details><summary>Answer</summary>

Event 4104 in `Microsoft-Windows-PowerShell/Operational` (4103 is module logging).

</details>

**Q7.** From MGMT01 you `Enter-PSSession SRV01` and `Get-ChildItem \\FS01\Data` returns Access denied, though you are admin everywhere. Why, and what is the preferred fix?

<details><summary>Answer</summary>

The Kerberos double-hop: the remote session on SRV01 has no delegable credential to present to FS01. Preferred fix: resource-based constrained delegation on FS01 allowing SRV01, or run the command directly against FS01; avoid CredSSP.

</details>

**Q8.** What is the difference between `ApplyAndMonitor` and `ApplyAndAutoCorrect` in DSC?

<details><summary>Answer</summary>

Both apply the configuration once; `ApplyAndMonitor` then only reports drift, while `ApplyAndAutoCorrect` re-applies the configuration on each consistency check to correct drift.

</details>

**Q9.** Which TCP ports does WinRM use, and is traffic on 5985 sent in clear text?

<details><summary>Answer</summary>

5985 (HTTP) and 5986 (HTTPS). With Kerberos or NTLM authentication, WinRM encrypts the SOAP payload at the message level even over 5985; HTTPS adds TLS and server authentication by certificate (required for workgroup scenarios without TrustedHosts).

</details>

## Labs

| Lab | Level | Purpose |
|---|---|---|
| [win-lab-01-02-powershell-remoting-jea](labs/win-lab-01-02-powershell-remoting-jea/README.md) | 1 Fundamentals | Fan-out remoting, a constrained HelpDesk JEA endpoint with transcripts, and PowerShell script-block logging |
| [win-lab-01-02-02-cim-inventory-reporting](labs/win-lab-01-02-02-cim-inventory-reporting/README.md) | 2 Intermediate | Package a CIM inventory module (WSMan with DCOM fallback), discover servers from AD, publish CSV/HTML reports with event-log alerts and schedule it under a gMSA |
| [win-lab-01-02-03-remoting-security-troubleshooting](labs/win-lab-01-02-03-remoting-security-troubleshooting/README.md) | 3 Advanced | Multi-fault remoting security: Kerberos double hop with RBCD instead of CredSSP, misplaced HTTP SPN, NTLM fallback by IP, JEA with a gMSA and 4104 log forensics |

Previous: [Module 01-01 — Installation and Deployment](../01-installation-and-deployment/README.md) · Next: [Module 02-01 — AD DS Deployment](../../02-active-directory/01-adds-deployment/README.md).

### References

- About Remote Requirements: <https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_remote_requirements>
- Just Enough Administration overview: <https://learn.microsoft.com/powershell/scripting/security/remoting/jea/overview>
- JEA role capabilities: <https://learn.microsoft.com/powershell/scripting/security/remoting/jea/role-capabilities>
- Making the second hop in PowerShell Remoting: <https://learn.microsoft.com/powershell/scripting/security/remoting/ps-remoting-second-hop>
- about_Execution_Policies: <https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_execution_policies>
- about_Logging_Windows: <https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_logging_windows>
- DSC overview: <https://learn.microsoft.com/powershell/dsc/overview>

## ملخص بالعربية

PowerShell هو أداة الإدارة الأساسية في Windows Server، وكل واجهة رسومية مثل Server Manager و Windows Admin
Center تستدعي أوامر PowerShell في الخلفية. تعتمد الأوامر على صيغة Verb-Noun بأفعال معتمدة، وتمرّر
**كائنات** (Objects) عبر خط الأنابيب Pipeline وليس نصوصاً، لذلك نرشّح البيانات مبكراً (Filter left) وننسّقها
في النهاية فقط (Format right).

الإدارة عن بُعد تتم عبر WinRM على المنفذين 5985 و5986 باستخدام `Enter-PSSession` و`Invoke-Command` التي
تنفّذ الأوامر على عشرات الخوادم بالتوازي. في بيئة المجال تُستخدم مصادقة Kerberos، أما في مجموعة العمل
فنحتاج TrustedHosts أو HTTPS. مشكلة "القفزة الثانية" تُحل بالتفويض المقيد المعتمد على المورد RBCD بدلاً من CredSSP.

**JEA** تتيح لموظف الدعم الاتصال بحسابه العادي وتنفيذ أوامر محددة فقط (مثل إعادة تشغيل خدمة الطباعة)،
وتُنفّذ الأوامر بحساب افتراضي مؤقت مع تسجيل كامل للجلسة. تتكون من ملف قدرات الدور `.psrc` داخل مجلد
`RoleCapabilities` في وحدة PowerShell، وملف إعداد الجلسة `.pssc` الذي يربط المجموعات بالأدوار.

لكتابة سكربتات آمنة نستخدم `SupportsShouldProcess` لتوفير `-WhatIf` و`-Confirm`، والتحقق من المعاملات،
ومعالجة الأخطاء، و`Get-Credential` بدلاً من كلمات المرور النصية. سياسة التنفيذ ليست حدّاً أمنياً بل حزام
أمان فقط. للتدقيق نفعّل Script Block Logging (الحدث 4104) و Module Logging (4103) و Transcription عبر
Group Policy ونرسلها إلى نظام SIEM. أما DSC فهي إدارة تصريحية للحالة المطلوبة، وخوادم Pull أصبحت قديمة
لصالح DSC v3 و Azure Machine Configuration عبر Azure Arc.
