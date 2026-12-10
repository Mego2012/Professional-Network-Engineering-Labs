# Lab 02-03 — GPO Design: Central Store, Enforcement, Security and WMI Filtering, Loopback and Backup

**Scope:** Modern — Windows Server 2022/2025 with Windows 11 clients; maps to AZ-802. Legacy MCSA mapping: 70-742.

| Item | Value |
|---|---|
| Lab ID | `win-lab-02-03-gpo-design-and-filtering` |
| Track / Module | Windows Server — [02-03 Group Policy](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 evaluation (180 days), Windows 11 Enterprise evaluation (90 days), ADMX package (free); not CML-Free compatible |
| Exam mapping | AZ-802 — create and manage GPOs; legacy 70-742 — create and manage Group Policy |
| Validation status | Static review — scripts parsed and analysed with PSScriptAnalyzer, not executed on a hypervisor |

## 1. Objective

- Create a Central Store and verify GPMC uses it.
- Build four purpose-specific GPOs, link them at the right level, enforce one and block inheritance on another OU.
- Target a user GPO with security filtering without breaking MS16-072 requirements.
- Create a WMI filter for Windows 11 and link it to a GPO.
- Apply loopback (Merge) on a kiosk OU and observe the effect on user settings.
- Read `gpresult` / RSoP output to explain why each GPO applied or was filtered, and back up all GPOs with their links.

## 2. Scenario

Corp needs a consistent baseline on every machine (logon banner, PowerShell
logging), a locked screen saver for Finance staff only, Windows 11–specific
settings that must not hit servers or older clients, and a shared kiosk PC in
reception on which any user — including Finance — loses Control Panel. Admin
accounts in `OU=Admin` should receive only the security baseline. The OU
structure and users come from
[Lab 02-02](../../../02-ous-users-and-groups/labs/win-lab-02-02-ou-delegation-gmsa/README.md).

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| DC01, DC02 | Domain controllers (Lab 02-01) | Windows Server 2025 | 2 |
| CL01 | Domain-joined client, starts in `OU=Workstations` | Windows 11 Enterprise (evaluation), 2 vCPU / 4 GB | 1 |
| LAB-SW | Virtual switch | Hyper-V internal vSwitch | 1 |

Join CL01: `Add-Computer -DomainName corp.example.com -OUPath 'OU=Workstations,OU=Computers,OU=Corp,DC=corp,DC=example,DC=com' -Credential (Get-Credential) -Restart`.

## 4. Topology

```mermaid
flowchart LR
    subgraph LAB["LAB-SW 10.0.100.0/24"]
    end
    DC01["DC01 10.0.100.10<br/>GPMC, SYSVOL"] --- LAB
    DC02["DC02 10.0.100.11<br/>SYSVOL replica (DFSR)"] --- LAB
    CL01["CL01 10.0.100.50<br/>Windows 11"] --- LAB
    CL01 -. "LDAP: GPC list / SMB: \\\\corp.example.com\\SYSVOL GPT" .-> DC01
```

GPO link design:

```mermaid
flowchart TD
    DOM["corp.example.com<br/>Default Domain Policy"] --> CORP["OU=Corp<br/>CORP-C-Baseline (ENFORCED)"]
    DOM --> ADM["OU=Admin<br/>Block Inheritance<br/>(Baseline still applies)"]
    CORP --> USR["OU=Users<br/>CORP-U-Finance-Desktop<br/>Apply: GG-Finance-Users"]
    CORP --> CMP["OU=Computers"]
    CMP --> WKS["OU=Workstations<br/>CORP-C-Win11-Workstations<br/>WMI: Windows 11"]
    CMP --> KIO["OU=Kiosks<br/>CORP-C-Kiosk-Loopback<br/>loopback Merge + NoControlPanel"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 10.0.100.11, 127.0.0.1 |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.1 | 10.0.100.10, 127.0.0.1 |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.1 | 10.0.100.10, 10.0.100.11 |

## 6. VLAN Table

Not applicable — single untagged segment. Hyper-V: all VMs on internal vSwitch `LAB-SW` (no VLAN ID); VMware: one VMnet; VirtualBox: NAT Network `LAB-SW`.

## 7. Configuration Files

| Script | Runs on | Purpose |
|---|---|---|
| [scripts/Initialize-GpoCentralStore.ps1](scripts/Initialize-GpoCentralStore.ps1) | DC01 | Copy ADMX/ADML into SYSVOL PolicyDefinitions |
| [scripts/New-LabGpoSet.ps1](scripts/New-LabGpoSet.ps1) | DC01 | Create/configure/link/filter the four GPOs; block inheritance on Admin |
| [scripts/New-LabWmiFilter.ps1](scripts/New-LabWmiFilter.ps1) | DC01 | Create msWMI-Som filter and link it to the Windows 11 GPO |
| [scripts/Test-LabGpoDesign.ps1](scripts/Test-LabGpoDesign.ps1) | DC01 | Read-only design checks + RSoP report |
| [scripts/Backup-LabGpo.ps1](scripts/Backup-LabGpo.ps1) | DC01 | Backup-GPO -All, link export, HTML reports, retention |

Topology metadata: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Central Store**

```powershell
.\Initialize-GpoCentralStore.ps1 -WhatIf
.\Initialize-GpoCentralStore.ps1      # or -SourcePath <extracted Windows 11 ADMX package>
```

Open GPMC, edit any GPO: *Administrative Templates* now reads "Policy definitions (ADMX files) retrieved from the central store".

**Task 2 — Create and link the GPOs**

```powershell
.\New-LabGpoSet.ps1 -WhatIf
.\New-LabGpoSet.ps1
```

**Task 3 — Inspect the security filtering**

```powershell
Get-GPPermission -Name 'CORP-U-Finance-Desktop' -All | Select-Object @{n='Trustee';e={$_.Trustee.Name}}, Permission
```

Authenticated Users must show `GpoRead`, GG-Finance-Users `GpoApply`.

**Task 4 — WMI filter**

```powershell
.\New-LabWmiFilter.ps1 -WhatIf
.\New-LabWmiFilter.ps1
# Test the query on CL01 before trusting it:
Get-CimInstance -Query 'SELECT * FROM Win32_OperatingSystem WHERE Version LIKE "10.0.2%" AND ProductType = "1"' | Select-Object Caption, Version
```

**Task 5 — Apply and observe on CL01**

```powershell
Invoke-GPUpdate -Computer CL01 -RandomDelayInMinutes 0 -Force     # from DC01
```

Log on to CL01 as `CORP\aadams` (Finance), then as `CORP\cclark` (Sales). Run
`gpresult /r /scope:user` and `gpresult /r /scope:computer` each time. Check the
logon banner, `HKCU:\Software\Corp\Department` and the screen-saver settings.

**Task 6 — Loopback**

```powershell
Move-ADObject (Get-ADComputer CL01).DistinguishedName -TargetPath 'OU=Kiosks,OU=Computers,OU=Corp,DC=corp,DC=example,DC=com'
Invoke-GPUpdate -Computer CL01 -RandomDelayInMinutes 0 -Force
```

Restart CL01, log on as aadams: in **Merge** mode she keeps the Finance screen
saver **and** loses Control Panel. Re-run `.\New-LabGpoSet.ps1 -LoopbackMode Replace`,
update and log on again: now only the kiosk's user settings apply (no Finance
screen saver). Move CL01 back to `OU=Workstations` afterwards.

**Task 7 — Verify design and back up**

```powershell
.\Test-LabGpoDesign.ps1 -Computer CL01 -User CORP\aadams -ReportPath C:\Lab\rsop-aadams.html
.\Backup-LabGpo.ps1 -Path C:\GPOBackups -WhatIf
.\Backup-LabGpo.ps1 -Path C:\GPOBackups
```

## 9. Verification

| Command | What it proves |
|---|---|
| `gpresult /r /scope:computer` on CL01 | CORP-C-Baseline and CORP-C-Win11-Workstations applied |
| `gpresult /r /scope:user` as aadams | CORP-U-Finance-Desktop applied |
| `gpresult /r /scope:user` as cclark | CORP-U-Finance-Desktop *filtered out — Security Filtering (Denied)* |
| `Get-GPInheritance -Target 'OU=Admin,DC=corp,DC=example,DC=com'` | `GpoInheritanceBlocked True`; `InheritedGpoLinks` is empty — even Default Domain Policy is blocked (domain account policies still apply, because DCs enforce them from the domain head) |
| `.\Test-LabGpoDesign.ps1` | `ComputerCanRead True` for every GPO, versions match, WMI filter shown |
| `Get-WinEvent -LogName Microsoft-Windows-GroupPolicy/Operational -MaxEvents 30 \| ? Id -in 5312,5313` on CL01 | Lists of applied and filtered GPOs |
| `Import-Csv C:\GPOBackups\<set>\gpo-links.csv` | Links captured alongside the backup |

> Note on `OU=Admin`: it is a sibling of `OU=Corp`, so the enforced Baseline on
> `OU=Corp` never reaches it. To give admins the baseline despite Block
> Inheritance, link CORP-C-Baseline at the **domain** level as Enforced — try it
> and compare `Get-GPInheritance` output.

## 10. Expected Output

Representative output (timestamps and GUIDs differ):

```text
C:\> gpresult /r /scope:user          (as CORP\cclark on CL01)

USER SETTINGS
--------------
    CN=Carol Clark,OU=Sales,OU=Users,OU=Corp,DC=corp,DC=example,DC=com
    Last time Group Policy was applied: 28/11/2026 at 12:04:51
    Group Policy was applied from:      DC01.corp.example.com
    Site Name:                          Default-First-Site-Name

    Applied Group Policy Objects
    -----------------------------
        Default Domain Policy

    The following GPOs were not applied because they were filtered out
    -------------------------------------------------------------------
        CORP-U-Finance-Desktop
            Filtering:  Denied (Security)

        CORP-C-Baseline
            Filtering:  Disabled (GPO)
```

```text
C:\> gpresult /r /scope:computer

    Applied Group Policy Objects
    -----------------------------
        CORP-C-Win11-Workstations
        CORP-C-Baseline
        Default Domain Policy

    The computer is a part of the following security groups
    -------------------------------------------------------
        BUILTIN\Administrators
        Everyone
        ...
```

```text
PS C:\Lab> .\Test-LabGpoDesign.ps1

Gpo                       Status                   WmiFilter               VersionsMatch ComputerCanRead ApplyTo
---                       ------                   ---------               ------------- --------------- -------
CORP-C-Baseline           UserSettingsDisabled                                      True            True Authenticated Users
CORP-U-Finance-Desktop    ComputerSettingsDisabled                                  True            True GG-Finance-Users
CORP-C-Win11-Workstations UserSettingsDisabled     Windows 11 workstations          True            True Authenticated Users
CORP-C-Kiosk-Loopback     AllSettingsEnabled                                        True            True Authenticated Users
```

## 11. Troubleshooting Scenarios

**Fault A — GPO linked to the wrong OU**

- *Break it:* `Remove-GPLink -Name 'CORP-U-Finance-Desktop' -Target 'OU=Users,OU=Corp,DC=corp,DC=example,DC=com'`; `New-GPLink -Name 'CORP-U-Finance-Desktop' -Target 'OU=Workstations,OU=Computers,OU=Corp,DC=corp,DC=example,DC=com'`.
- *Symptoms:* aadams no longer gets the screen saver; `gpresult /r /scope:user` does not list the GPO at all (not even as filtered).
- *Diagnose:* `Get-GPInheritance -Target 'OU=Finance,OU=Users,OU=Corp,DC=corp,DC=example,DC=com'` — GPO absent from `InheritedGpoLinks`; `Get-GPOReport -Name CORP-U-Finance-Desktop -ReportType Xml` shows `<LinksTo>` the Workstations OU.
- *Root cause:* user settings apply only to user objects within the scope of the link; the GPO was linked where computers live (it would work there only with loopback).
- *Fix:* remove the Workstations link, re-link to `OU=Users,OU=Corp`.

**Fault B — Security filtering removes Authenticated Users' Read (MS16-072)**

- *Break it:* `Set-GPPermission -Name 'CORP-U-Finance-Desktop' -TargetName 'Authenticated Users' -TargetType Group -PermissionLevel None -Replace`.
- *Symptoms:* aadams (in GG-Finance-Users) no longer gets the Finance settings; `gpresult /r` shows nothing about the GPO, or event 5313/1058-style "access denied" for the GPT; `Test-LabGpoDesign.ps1` → `ComputerCanRead False`. GPMC shows a warning when you remove Authenticated Users.
- *Diagnose:* `Get-GPPermission -Name 'CORP-U-Finance-Desktop' -All`; GroupPolicy Operational log on CL01.
- *Root cause:* since MS16-072 the client retrieves user policy in the computer's context; CL01$ is not in GG-Finance-Users and lost Read.
- *Fix:* `Set-GPPermission -Name 'CORP-U-Finance-Desktop' -TargetName 'Authenticated Users' -TargetType Group -PermissionLevel GpoRead` (or Domain Computers Read).

**Fault C — WMI filter evaluates false**

- *Break it:* re-run `.\New-LabWmiFilter.ps1 -FilterName 'Win11 typo' -Query 'SELECT * FROM Win32_OperatingSystem WHERE Version LIKE "11.%" AND ProductType = "1"'`.
- *Symptoms:* CORP-C-Win11-Workstations moves to *filtered out — Filtering: Denied (WMI Filter)* in `gpresult /r /scope:computer`; SmartScreen value not set.
- *Diagnose:* run the WQL on CL01 with `Get-CimInstance -Query …` → no result; `(Get-CimInstance Win32_OperatingSystem).Version` shows `10.0.26100` — Windows 11 still reports major version 10.
- *Root cause:* wrong version string in the WQL.
- *Fix:* relink the correct filter (`.\New-LabWmiFilter.ps1` with defaults) and delete the bad `msWMI-Som` object in `CN=SOM,CN=WMIPolicy,CN=System`.

## 12. Final Solution

Central Store populated; CORP-C-Baseline enforced on `OU=Corp`;
CORP-U-Finance-Desktop on `OU=Users,OU=Corp` with Read for Authenticated Users and
Apply for GG-Finance-Users; CORP-C-Win11-Workstations on `OU=Workstations` with WMI
filter *Windows 11 workstations*; CORP-C-Kiosk-Loopback (Merge) on `OU=Kiosks`;
Block Inheritance on `OU=Admin`; dated backup with link inventory. Scripts:
[Initialize-GpoCentralStore.ps1](scripts/Initialize-GpoCentralStore.ps1) ·
[New-LabGpoSet.ps1](scripts/New-LabGpoSet.ps1) ·
[New-LabWmiFilter.ps1](scripts/New-LabWmiFilter.ps1) ·
[Test-LabGpoDesign.ps1](scripts/Test-LabGpoDesign.ps1) ·
[Backup-LabGpo.ps1](scripts/Backup-LabGpo.ps1).

## 13. Lessons Learned

- Name GPOs by scope and side (`-C-` computer, `-U-` user) and disable the unused half.
- Link where the target objects live; use loopback only for genuinely shared machines.
- Security filtering = remove *Apply* from Authenticated Users, never *Read*.
- Test WMI queries on a client before linking; Windows 11 reports version 10.0.2xxxx.
- Enforcement and blocking are powerful but make RSoP harder to reason about — use sparingly and document.
- GPO backups don't include links: export them every time.

> **ملاحظة:** عند تطبيق التصفية الأمنية لا تحذف Authenticated Users بالكامل؛ أزل صلاحية Apply فقط واترك Read، وإلا لن تُطبق إعدادات المستخدم بسبب تحديث MS16-072.

## 14. Cleanup and Reset

Labs 02-03-02 and 02-03-03 reuse the Central Store and CL01; keep them, remove only the lab GPOs if you continue.

**Option A — remove the lab GPOs (DC01).** Back up first so the design can be restored with `Import-GPO`/`Restore-GPO`.

```powershell
.\Backup-LabGpo.ps1 -Path C:\GPOBackups
$gpos = 'CORP-C-Baseline', 'CORP-U-Finance-Desktop', 'CORP-C-Win11-Workstations', 'CORP-C-Kiosk-Loopback'
foreach ($g in $gpos) { Remove-GPO -Name $g -WhatIf }
foreach ($g in $gpos) { Remove-GPO -Name $g }            # also removes every link to the GPO
# WMI filter object (no GroupPolicy cmdlet exists for WMI filters)
Get-ADObject -SearchBase 'CN=SOM,CN=WMIPolicy,CN=System,DC=corp,DC=example,DC=com' -LDAPFilter '(msWMI-Name=Windows 11 workstations)' |
    Remove-ADObject -Confirm:$false
# Move CL01 back from OU=Kiosks if it was moved there
Get-ADComputer CL01 | Move-ADObject -TargetPath 'OU=Workstations,OU=Computers,OU=Corp,DC=corp,DC=example,DC=com'
```

On CL01 run `gpupdate /force` and restart; settings applied as policy (registry *Policies* keys) are removed,
while preference items without *Remove this item when it is no longer applied* stay ("tattooed") and must be
deleted by hand, e.g. `Remove-Item HKCU:\Software\Corp`. Keep the Central Store (`\\corp.example.com\SYSVOL\corp.example.com\Policies\PolicyDefinitions`).

**Option B — revert checkpoints** of DC01, DC02 and CL01 taken before Task 1 (all DCs together). In GNS3 delete the project.
