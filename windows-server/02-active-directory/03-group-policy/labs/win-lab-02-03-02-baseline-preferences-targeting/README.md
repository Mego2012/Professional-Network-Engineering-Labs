# Lab 02-03-02 — Security Baseline Import, Group Policy Preferences and Item-Level Targeting

**Scope:** Modern — Windows Server 2022/2025 and Windows 11; maps to AZ-802. Legacy MCSA mapping: 70-742.

| Item | Value |
|---|---|
| Lab ID | `win-lab-02-03-02-baseline-preferences-targeting` |
| Track / Module | Windows Server — [02-03 Group Policy](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 evaluation (180 days), Windows 11 Enterprise evaluation (90 days), Microsoft Security Compliance Toolkit (free); not CML-Free compatible |
| Exam mapping | AZ-802 — implement Group Policy and Group Policy preferences; OS security by Group Policy; legacy 70-742 |
| Validation status | Static review — not executed on an emulator or hypervisor |

## 1. Objective

- Import the **Microsoft security baselines** (Security Compliance Toolkit) as domain GPOs and link them to the right OUs.
- Handle deviations the professional way: an **exceptions GPO** with higher precedence and a documented reason, never edits inside the vendor baseline.
- Configure **Group Policy Preferences (GPP)**: drive maps, a registry value and *Local Users and Groups*, and understand the Create/Replace/Update/Delete actions.
- Use **item-level targeting (ILT)** to replace many small GPOs, and compare it with security filtering and WMI filters.
- Verify with `gpresult`, RSoP HTML reports and a preference inventory script.

## 2. Scenario

The design from [Lab 02-03](../win-lab-02-03-gpo-design-and-filtering/README.md) is in production. The auditor now
requires an industry security baseline on every server and workstation. At the same time, department drive mappings
are still done by a 400-line logon batch file, and the service desk adds itself to local Administrators by hand on
every PC. Replace both with Group Policy, using as few GPOs as possible.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, GPMC authoring | Windows Server 2025 Desktop Experience (from Lab 02-01) | 2 / 4 GB | 1 |
| DC02 | DC | Windows Server 2025 Server Core | 2 / 2 GB | 1 |
| SRV01 | File server (shares Finance, Sales, Public), in OU=FileServers | Windows Server 2025 Server Core | 2 / 2 GB | 1 |
| CL01 | Windows 11 client, in OU=Workstations | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |
| LAB-SW | Virtual switch | Hyper-V internal switch `LAB-SW` | — | 1 |

Software: download the **Security Compliance Toolkit** baselines for Windows Server 2025 and Windows 11 from Microsoft
(free) on the host and copy them to DC01. Baseline content and backup names change with each release — the
import script lists what your download contains. **Not CML-Free compatible** (no Windows images in CML).

## 4. Topology

```mermaid
flowchart LR
    subgraph LAB["LAB-SW — 10.0.100.0/24"]
    end
    DC01["DC01 GPMC<br/>Ethernet 10.0.100.10"] -- "Ethernet — port1" --- LAB
    DC02["DC02<br/>Ethernet 10.0.100.11"] -- "Ethernet — port2" --- LAB
    SRV01["SRV01 \\SRV01\Finance, Sales, Public<br/>Ethernet 10.0.100.20"] -- "Ethernet — port3" --- LAB
    CL01["CL01 Windows 11<br/>Ethernet 10.0.100.50"] -- "Ethernet — port4" --- LAB
    CL01 -. "SMB 445 drive maps F: S: P:" .-> SRV01
```

GPO layout (link order 1 = highest priority):

| OU | Link order → GPO |
|---|---|
| OU=Corp | 1 CORP-C-Baseline (enforced, Lab 02-03) |
| OU=Servers,OU=Corp | 1 CORP-C-Server-Exceptions · 2 MSFT-…Member Server baseline |
| OU=Workstations,OU=Computers,OU=Corp | 1 CORP-C-Workstation-Exceptions · 2 MSFT-…Windows 11 computer baseline · 3 CORP-C-Win11-Workstations · 4 CORP-C-Local-Admins |
| OU=Users,OU=Corp | 1 CORP-U-Drive-Maps · 2 CORP-U-Finance-Desktop |

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 10.0.100.11, 127.0.0.1 | DC |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.1 | 10.0.100.10, 127.0.0.1 | DC |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10, 10.0.100.11 | File server |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.1 | 10.0.100.10, 10.0.100.11 | Client |

## 6. VLAN Table

Not applicable — single untagged segment on the Hyper-V internal switch `LAB-SW`.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Import-LabSecurityBaseline.ps1](scripts/Import-LabSecurityBaseline.ps1) | DC01 | Lists and imports baseline GPO backups (`Import-GPO -CreateIfNeeded`), links them at lowest priority |
| [scripts/Get-LabGppInventory.ps1](scripts/Get-LabGppInventory.ps1) | DC01 / CL01 with RSAT | Inventory of every preference item, action and item-level targeting filter |

## 8. Implementation Steps

**Task 1 — File shares (SRV01)**

```powershell
foreach ($s in 'Finance', 'Sales', 'Public') {
    New-Item "D:\Shares\$s" -ItemType Directory -Force | Out-Null      # use C: if SRV01 has no D:
    New-SmbShare -Name $s -Path "D:\Shares\$s" -FullAccess 'CORP\Domain Admins' -ChangeAccess 'Authenticated Users'
}
# NTFS rights follow AGDLP from Lab 02-02: DL-FS01-<Share>-RW / -RO groups
```

**Task 2 — Import the baselines (DC01)**

```powershell
.\Import-LabSecurityBaseline.ps1 -BaselinePath C:\Baselines\WS2025\GPOs -ListOnly
.\Import-LabSecurityBaseline.ps1 -BaselinePath C:\Baselines\WS2025\GPOs -LinkMap @{ '*Member Server*' = 'OU=Servers,OU=Corp,DC=corp,DC=example,DC=com' } -WhatIf
.\Import-LabSecurityBaseline.ps1 -BaselinePath C:\Baselines\WS2025\GPOs -LinkMap @{ '*Member Server*' = 'OU=Servers,OU=Corp,DC=corp,DC=example,DC=com' }
.\Import-LabSecurityBaseline.ps1 -BaselinePath C:\Baselines\Win11\GPOs -LinkMap @{ '*Computer*' = 'OU=Workstations,OU=Computers,OU=Corp,DC=corp,DC=example,DC=com' }
```

Do **not** import the Domain Controller baseline into this lab blindly — read its settings first (it changes
NTLM and LDAP signing behaviour). Copy any custom ADMX/ADML shipped with the toolkit (e.g. *SecGuide*, *MSS-legacy*)
into the Central Store so GPMC can display those settings.

**Task 3 — Exceptions GPOs**

```powershell
New-GPO -Name CORP-C-Workstation-Exceptions -Comment 'Deviations from MSFT baseline. Each value: ticket, owner, review date.'
New-GPLink -Name CORP-C-Workstation-Exceptions -Target 'OU=Workstations,OU=Computers,OU=Corp,DC=corp,DC=example,DC=com' -Order 1
# Example deviation for the lab: allow the lab's 10-minute screen saver to be 15 minutes (documented)
Set-GPRegistryValue -Name CORP-C-Workstation-Exceptions -Key 'HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\System' -ValueName InactivityTimeoutSecs -Type DWord -Value 900
New-GPO -Name CORP-C-Server-Exceptions | New-GPLink -Target 'OU=Servers,OU=Corp,DC=corp,DC=example,DC=com' -Order 1
```

**Task 4 — Drive maps with item-level targeting (GPMC on DC01)**

Create GPO `CORP-U-Drive-Maps`, link it to `OU=Users,OU=Corp`, edit it:

1. *User Configuration → Preferences → Windows Settings → Drive Maps → New → Mapped Drive*.
2. Action **Update**, Location `\\SRV01.corp.example.com\Finance`, Reconnect, Label *Finance*, drive letter **F:**.
3. *Common* tab: tick **Run in logged-on user's security context** and **Remove this item when it is no longer applied**,
   then **Item-level targeting → Targeting… → New Item → Security Group** → `CORP\GG-Finance-Users` (*User in group*).
4. Repeat for `S:` → `\\SRV01.corp.example.com\Sales` targeted at `CORP\GG-Sales-Users`.
5. `P:` → `\\SRV01.corp.example.com\Public` with **no** targeting (everyone).

*Update* creates the mapping if missing and modifies it if present; *Replace* deletes and recreates it each refresh
(useful to correct drifted mappings, but it disconnects in-use drives); *Create* only adds when missing; *Delete* removes.

**Task 5 — Local Administrators and a registry preference**

GPO `CORP-C-Local-Admins` linked to `OU=Workstations`:
*Computer Configuration → Preferences → Control Panel Settings → Local Users and Groups → New → Local Group* →
Group name **Administrators (built-in)**, Action **Update**, *Members → Add* `CORP\GG-HelpDesk` (Add to this group).
Leave *Delete all member users/groups* **unticked** so the local Administrator account and existing members survive.
Add ILT *Operating System* → *Windows 11* on the item.

Registry preference from PowerShell (the GroupPolicy module supports registry preferences only; ILT is GUI-only):

```powershell
Set-GPPrefRegistryValue -Name CORP-U-Drive-Maps -Context User -Action Update -Key 'HKCU\Software\Corp' -ValueName ShareRoot -Type String -Value '\\SRV01.corp.example.com'
```

**Task 6 — Apply and verify (CL01)**

```powershell
gpupdate /force
gpresult /scope user /r
gpresult /h C:\Temp\rsop.html /f
net use
Get-LocalGroupMember Administrators
```

Sign in as `aadams` (Finance) and `ddavis` (Sales, re-enable if Lab 02-02-02 disabled him) and compare the drives.
On DC01: `.\Get-LabGppInventory.ps1 -Name 'CORP-*' | Format-Table -Wrap`.

## 9. Verification

| Command | What it proves |
|---|---|
| `Get-GPInheritance 'OU=Workstations,OU=Computers,OU=Corp,DC=corp,DC=example,DC=com'` | Exceptions GPO at order 1, baseline below it |
| `gpresult /scope computer /r` on CL01 | MSFT baseline and exceptions GPOs in *Applied Group Policy Objects* |
| `net use` as aadams / ddavis | F:+P: for Finance, S:+P: for Sales |
| `Get-LocalGroupMember Administrators` on CL01 | CORP\GG-HelpDesk added, Administrator still present |
| RSoP HTML → *Winning GPO* column for *InactivityTimeoutSecs* | CORP-C-Workstation-Exceptions wins over the baseline |
| `.\Get-LabGppInventory.ps1 -Name CORP-*` | Each preference item with its action and targeting filter |

## 10. Expected Output

Representative output (aadams on CL01):

```text
C:\> net use
Status       Local     Remote                                  Network
-------------------------------------------------------------------------------
OK           F:        \\SRV01.corp.example.com\Finance        Microsoft Windows Network
OK           P:        \\SRV01.corp.example.com\Public         Microsoft Windows Network
```

```text
PS C:\Lab> .\Get-LabGppInventory.ps1 -Name 'CORP-*' | Format-Table Gpo, Scope, Type, Item, Action, Targeting -Wrap

Gpo                Scope    Type     Item           Action Targeting
---                -----    ----     ----           ------ ---------
CORP-U-Drive-Maps  User     Drive    F:             U      FilterGroup[bool=AND,not=0,name=CORP\GG-Finance-Users,userContext=1]
CORP-U-Drive-Maps  User     Drive    S:             U      FilterGroup[bool=AND,not=0,name=CORP\GG-Sales-Users,userContext=1]
CORP-U-Drive-Maps  User     Drive    P:             U
CORP-U-Drive-Maps  User     Registry ShareRoot      U
CORP-C-Local-Admins Computer Group   Administrators (built-in) U FilterOs[bool=AND,not=0,version=…]
```

## 11. Troubleshooting Scenarios

**Fault A — Drive F: missing for a Finance user**

- *Break it:* in the F: item's targeting, change the group to `CORP\GG-Finance-User` (typo) or untick *User in group* context so the computer's membership is evaluated.
- *Symptoms:* no F:; gpresult shows CORP-U-Drive-Maps *applied* (the GPO applies — the item is filtered).
- *Diagnose:* enable preference tracing (*Computer Configuration → Administrative Templates → System → Group Policy → Logging and tracing → Drive Maps preference logging and tracing*) or read *Event Viewer → Application* events from source *Group Policy Drive Maps*; RSoP report shows the item and its targeting.
- *Root cause:* ILT is evaluated per item on the client; a false filter silently skips the item.
- *Fix:* correct the group and context; `gpupdate /force` and log off/on.

**Fault B — Helpdesk removed the local Administrator**

- *Break it:* in CORP-C-Local-Admins tick **Delete all member users** and **Delete all member groups**.
- *Symptoms:* after refresh only CORP\GG-HelpDesk is in Administrators on CL01; the built-in Administrator and Domain Admins are gone (LAPS-managed account no longer admin).
- *Diagnose:* `Get-LocalGroupMember Administrators`; inventory shows the item with action U but the delete flags in the GPO report.
- *Root cause:* the delete-all options make the preference authoritative, like Restricted Groups.
- *Fix:* untick them, explicitly add `Administrator` and `CORP\Domain Admins` if an authoritative list is intended.

**Fault C — Baseline breaks a legacy application**

- *Break it:* none needed — e.g. the baseline disables SMBv1 / requires SMB signing and an old NAS stops working.
- *Symptoms:* access to the NAS fails after the baseline is linked; works on a PC in an unlinked OU.
- *Diagnose:* RSoP *Winning GPO* for the relevant setting; compare `gpresult /h` between a working and failing PC.
- *Root cause:* the baseline is intentionally strict.
- *Fix:* record a deviation in the **exceptions GPO** scoped as narrowly as possible (security filter or separate OU), never edit the MSFT GPO — otherwise the next baseline release cannot be compared or re-imported.

## 12. Final Solution

Microsoft baselines are imported as `MSFT-…` GPOs and linked at the lowest priority on the server and workstation
OUs, with `CORP-C-*-Exceptions` GPOs above them holding documented deviations. `CORP-U-Drive-Maps` maps F:/S:/P: via
item-level targeting (one GPO instead of three), `CORP-C-Local-Admins` adds GG-HelpDesk to local Administrators on
Windows 11 without removing existing members, and a registry preference publishes the share root. Scripts:
[Import-LabSecurityBaseline.ps1](scripts/Import-LabSecurityBaseline.ps1) ·
[Get-LabGppInventory.ps1](scripts/Get-LabGppInventory.ps1).

## 13. Lessons Learned

- Import baselines unchanged and override with an exceptions GPO; deviations become visible and reviewable.
- Policies (Administrative Templates) are removed when out of scope; preferences "tattoo" unless *Remove this item when it is no longer applied* is set.
- ILT targets **items**; security and WMI filtering target **whole GPOs** — choose ILT to reduce GPO count, filters for large independent policies.
- *Update* is the safe default action; *Replace* and delete-all options are authoritative and can remove what you did not intend.
- The GroupPolicy PowerShell module covers registry preferences only; document GUI steps or manage the XML carefully.

> **ملاحظة:** لا تعدّل خط الأساس الأمني من Microsoft مباشرة؛ ضع الاستثناءات في GPO منفصل ذي أولوية أعلى.

### References

- Security Compliance Toolkit: <https://learn.microsoft.com/windows/security/operating-system-security/device-management/windows-security-configuration-framework/security-compliance-toolkit-10>
- Group Policy Preferences overview: <https://learn.microsoft.com/previous-versions/windows/it-pro/windows-server-2012-r2-and-2012/dn581922(v=ws.11)>
- Import-GPO: <https://learn.microsoft.com/powershell/module/grouppolicy/import-gpo>

## 14. Cleanup and Reset

```powershell
# DC01
$names = Get-GPO -All | Where-Object { $_.DisplayName -like 'MSFT-*' -or $_.DisplayName -in 'CORP-C-Workstation-Exceptions', 'CORP-C-Server-Exceptions', 'CORP-U-Drive-Maps', 'CORP-C-Local-Admins' }
$names | ForEach-Object { Remove-GPO -Guid $_.Id -WhatIf }
$names | ForEach-Object { Remove-GPO -Guid $_.Id }
# SRV01
'Finance', 'Sales', 'Public' | ForEach-Object { Remove-SmbShare -Name $_ -Force }
```

Baseline settings are mostly security policy and registry *policy* values and are removed or reset at the next
refresh, but some security options persist on the client after unlinking (security template settings tattoo). For
a truly clean CL01, revert it to its pre-lab checkpoint (clients can be reverted independently; DCs only together).
Mapped drives created without *Remove this item…* must be removed with `net use F: /delete`. In GNS3 delete the project.
