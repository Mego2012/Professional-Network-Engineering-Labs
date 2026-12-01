# TS-WIN-002 — Workstation baseline GPO does not apply to new laptops

| Item | Value |
|---|---|
| Domain | Group Policy |
| Difficulty | Intermediate |
| Systems | DC01, laptops LT-0141…LT-0158 (Windows 11 Enterprise) |
| Related module | [Windows Server — Group Policy](../../../windows-server/02-active-directory/03-group-policy/) |
| Validation status | Static review — not executed on a lab host |

## Scenario

```mermaid
flowchart TB
    D["corp.example.com"]
    C["CN=Computers (container)<br/>LT-0141 … LT-0158 (fault)"]
    O["OU=Corp"]
    W["OU=Workstations<br/>GPO link: CORP-Workstation-Baseline"]
    G["CORP-Workstation-Baseline<br/>Security filtering: GG-Workstation-Admins (fault)"]
    D --> C
    D --> O --> W
    G -. linked to .-> W
```

> **Security audit finding SEC-118:** "18 new laptops have no screen-lock timeout,
> no audit policy and BitLocker is not enforced. The baseline GPO is linked and
> enabled. Please explain and remediate."

Two weeks ago a helpdesk technician "tidied up" the GPO's delegation so that "only
admins can see it", and the laptops were joined by a new imaging task sequence.

## Symptoms

| Works | Does not work |
|---|---|
| Older desktops (in OU=Workstations) had the baseline until the filter change; now none apply it | No computer applies CORP-Workstation-Baseline any more |
| Default Domain Policy applies to all machines | `gpresult /r /scope computer` does not list the baseline GPO |
| Group Policy processing itself succeeds (no errors in event log) | New laptops are not even in the OU where the GPO is linked |

## Diagnostic Commands

**1. On an affected laptop — resultant set of policy (computer scope, elevated).**

```text
C:\> gpresult /r /scope computer
COMPUTER SETTINGS
------------------
    CN=LT-0141,CN=Computers,DC=corp,DC=example,DC=com
    Last time Group Policy was applied: 12/1/2026 at 8:14:03 AM
    Group Policy was applied from:      DC01.corp.example.com
    Site Name:                          HQ

    Applied Group Policy Objects
    -----------------------------
        Default Domain Policy

    The following GPOs were not applied because they were filtered out
    -------------------------------------------------------------------
        Local Group Policy
            Filtering:  Not Applied (Empty)
```

The computer's DN is in **CN=Computers** — a container, not an OU. GPOs cannot be
linked to containers, so the baseline is not even in scope.

**2. On an older desktop that *is* in the correct OU.**

```text
C:\> gpresult /r /scope computer
    CN=PC-0087,OU=Workstations,OU=Corp,DC=corp,DC=example,DC=com
    The following GPOs were not applied because they were filtered out
    -------------------------------------------------------------------
        CORP-Workstation-Baseline
            Filtering:  Denied (Security)
```

In scope, but **denied by security filtering**: a second, independent fault.

**3. Inspect the GPO's links and permissions.**

```powershell
PS C:\> Get-GPInheritance -Target 'OU=Workstations,OU=Corp,DC=corp,DC=example,DC=com' |
>>   Select-Object -ExpandProperty GpoLinks | Select DisplayName, Enabled, Enforced
DisplayName                Enabled Enforced
-----------                ------- --------
CORP-Workstation-Baseline     True    False

PS C:\> Get-GPPermission -Name 'CORP-Workstation-Baseline' -All | Select Trustee, Permission
Trustee                    Permission
-------                    ----------
GG-Workstation-Admins      GpoApply
Domain Admins              GpoEditDeleteModifySecurity
Enterprise Admins          GpoEditDeleteModifySecurity
ENTERPRISE DOMAIN CONTROLLERS GpoRead
SYSTEM                     GpoEditDeleteModifySecurity
```

`Authenticated Users` (which contains all computer accounts) is gone; the only
Apply entry is a group of **users**. Computer settings apply to computer accounts.

**4. Where do newly joined computers land?**

```powershell
PS C:\> (Get-ADDomain).ComputersContainer
CN=Computers,DC=corp,DC=example,DC=com
PS C:\> Get-ADComputer -Filter "Name -like 'LT-*'" | Select Name, DistinguishedName
```

**5. Optional detail: Group Policy operational log.**

```powershell
Get-WinEvent -LogName 'Microsoft-Windows-GroupPolicy/Operational' -MaxEvents 50 |
    Where-Object Id -in 4004, 5312, 5313 | Format-List TimeCreated, Id, Message
```

Event 5313 lists GPOs filtered out with the reason.

## Root Cause Analysis

| Fault | Effect | Evidence |
|---|---|---|
| Laptops joined without `-OUPath`, default container never redirected | Accounts in `CN=Computers`; GPO linked to OU=Workstations is out of scope | gpresult DN, `ComputersContainer` |
| Security filtering changed to a user group, Authenticated Users removed | Computers in the OU lack Read/Apply → `Denied (Security)` | `Get-GPPermission`, gpresult on PC-0087 |

**Root cause:** wrong placement of computer objects (never redirected default
container) combined with incorrect security filtering on CORP-Workstation-Baseline.
State descriptions: [`broken/GPO-Scope-Broken.md`](broken/GPO-Scope-Broken.md) →
[`fixed/GPO-Scope-Fixed.md`](fixed/GPO-Scope-Fixed.md).

## Correction

Run [`fixed/Repair-GpoScope.ps1`](fixed/Repair-GpoScope.ps1) with `-WhatIf` first.
Reproduction for the lab: [`broken/Set-LabGpoScopeFault.ps1`](broken/Set-LabGpoScopeFault.ps1).

```diff
 Default computer container
-CN=Computers,DC=corp,DC=example,DC=com
+OU=Workstations,OU=Corp,DC=corp,DC=example,DC=com   (redircmp)
 LT-0141..LT-0158
-CN=Computers
+OU=Workstations,OU=Corp
 CORP-Workstation-Baseline security filtering
-GG-Workstation-Admins : Apply
+Authenticated Users   : Apply (Read + Apply)
```

Also fix the imaging task sequence to join with `Add-Computer -OUPath
'OU=Workstations,OU=Corp,DC=corp,DC=example,DC=com'`.

## Verification

```text
C:\> gpupdate /target:computer /force
C:\> gpresult /r /scope computer
    CN=LT-0141,OU=Workstations,OU=Corp,DC=corp,DC=example,DC=com
    Applied Group Policy Objects
    -----------------------------
        CORP-Workstation-Baseline
        Default Domain Policy
```

```powershell
# Spot-check actual settings
Get-ItemPropertyValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -Name InactivityTimeoutSecs  # 900
auditpol /get /subcategory:"Logon"                                                                                  # Success and Failure
Get-NetFirewallProfile -Profile Domain -PolicyStore ActiveStore | Select Enabled, DefaultInboundAction
```

Generate a Group Policy Results report from GPMC for one laptop and one desktop
and attach it to SEC-118.

## Lessons Learned

- Redirect `CN=Computers` and `CN=Users` (`redircmp`/`redirusr`) on day one; nothing
  should live in containers that cannot hold GPO links.
- Computer settings are filtered on **computer** accounts. To target a subset, use a
  computer security group and keep `Authenticated Users: Read`.
- Read gpresult's two lists literally: *not in the list at all* = scope (link/OU/
  site), *filtered out* = security/WMI filtering, *Empty* = no settings.
- Put GPO delegation changes under change control and back up GPOs
  (`Backup-GPO -All`) before edits.
