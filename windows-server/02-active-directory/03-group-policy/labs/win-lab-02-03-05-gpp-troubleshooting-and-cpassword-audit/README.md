# Lab 02-03-05 — Group Policy Preferences Troubleshooting: Tracing, Targeting, Stop-on-Error, Cross-GPO Precedence and a cpassword Audit

**Scope:** Modern — Windows Server 2022/2025 and Windows 11; maps to AZ-802 1.4.b. Legacy MCSA mapping: 70-742.

| Item | Value |
|---|---|
| Lab ID | `win-lab-02-03-05-gpp-troubleshooting-and-cpassword-audit` |
| Track / Module | Windows Server — [02-03 Group Policy](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025 evaluation (DC01, SRV01), Windows 11 Enterprise evaluation (CL01), Lab 02-03-02 or 02-03-04; not CML-Free compatible |
| Exam mapping | AZ-802 1.4.b implement Group Policy preferences |
| Validation status | Static review — not executed on an emulator or hypervisor |

## 1. Objective

- Turn on **preference logging and tracing** and read the trace files and event 4098.
- Diagnose an **item-level targeting** filter evaluated in the wrong context (computer vs user).
- Diagnose **Stop processing items in this extension if an error occurs** hiding later items.
- Resolve a drive letter mapped by **two GPOs** using link order and precedence.
- Recognise data loss caused by the **Replace** action.
- Audit SYSVOL for **cpassword** (MS14-025) and other risky preference patterns, and write the remediation.

## 2. Scenario

Monday ticket queue after a weekend of "GPO tidying" by three administrators:
1. *Finance users lost their F: drive.* 2. *Nobody gets the new S: drive for Sales, but P: still works.*
3. *My T: drive points to the wrong share depending on the day.* 4. *My notes in the onboarding file keep disappearing.*
Security also asks for proof that no GPO contains a stored password from the pre-2014 era.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC/DNS/GC, GPMC | Windows Server 2025 (from Lab 02-01) | 2 / 4 GB | 1 |
| SRV01 | Shares `Finance`, `Sales`, `Public`, `TeamA`, `TeamB` | Windows Server 2025 Server Core evaluation | 2 / 2 GB | 1 |
| CL01 | Domain-joined client | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |
| LAB-SW | 10.0.100.0/24 | Internal switch with NAT | — | 1 |

Users: `fin1` (member of `GG-Finance-Users`), `sales1` (member of `GG-Sales-Users`), both in `OU=Users,OU=Corp`. Not CML-Free compatible.

## 4. Topology

```mermaid
flowchart LR
    DC01["DC01 10.0.100.10<br/>GPOs U-Drives-Finance, U-Drives-Sales,<br/>U-Drives-TeamA, U-Drives-TeamB, U-Onboarding"] --- SW["LAB-SW 10.0.100.0/24"]
    SRV01["SRV01 10.0.100.20<br/>Finance, Sales, Public, TeamA, TeamB"] --- SW
    CL01["CL01 10.0.100.50<br/>%ProgramData%\\GroupPolicy\\Preference\\Trace"] --- SW
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10 |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.1 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — single lab segment `LAB-SW` without 802.1Q.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Find-LabGppRisk.ps1](scripts/Find-LabGppRisk.ps1) | DC01 | Read-only SYSVOL scan: cpassword, Replace on files, stop-on-error, drive conflicts, wrong-context group filters |
| [scripts/New-LabGppLegacyArtifact.ps1](scripts/New-LabGppLegacyArtifact.ps1) | DC01 | Unlinked fixture GPO with a placeholder cpassword (for the audit) |
| [Get-LabGppInventory.ps1 (Lab 02-03-02)](../win-lab-02-03-02-baseline-preferences-targeting/scripts/Get-LabGppInventory.ps1) | DC01 | Inventory of all preference items |

## 8. Implementation Steps

**Task 1 — Baseline GPOs (GUI, DC01).** Create and link to `OU=Users,OU=Corp`, all as **User Configuration → Preferences → Windows Settings → Drive Maps** unless stated:

| GPO | Item | Action | Targeting / options |
|---|---|---|---|
| U-Drives-Finance | F: → `\\SRV01\Finance` | Update | ILT: **the user** is a member of `CORP\GG-Finance-Users` |
| U-Drives-Sales | 1) X: → `\\SRV01\Archive` (does not exist) 2) S: → `\\SRV01\Sales` 3) P: → `\\SRV01\Public` | Update | Item 1 order 1; all items with default Common options |
| U-Drives-TeamA / U-Drives-TeamB | T: → `\\SRV01\TeamA` / T: → `\\SRV01\TeamB` | Update | Both linked; TeamA link order 1 |
| U-Onboarding | Files: `\\SRV01\Public\Readme-Template.txt` → `%UserProfile%\Documents\Onboarding.txt` | Create | Apply once |

Confirm on CL01 as fin1 and sales1 that everything works (`net use`), then take a checkpoint of all VMs.

**Task 2 — Enable preference tracing (computer GPO `C-GPP-Tracing` linked to `OU=Computers,OU=Corp`).**
*Computer Configuration → Policies → Administrative Templates → System → Group Policy → Logging and tracing*: enable
**Configure Drive Maps preference logging and tracing** and **Configure Files preference logging and tracing** with
*Event logging: Informational, Warnings and Errors* and *Tracing: On*. On CL01 `gpupdate /force` and confirm trace files
appear under `%ProgramData%\GroupPolicy\Preference\Trace\` (`User.log`, `Computer.log`).

**Task 3 — Fault injection (partner, GUI; the learner does not watch).** Each fault is one change:

| Ticket | Change made by the partner |
|---|---|
| 1 | U-Drives-Finance F: item: ILT changed from *User in group* to **Computer in group** (`GG-Finance-Users`) |
| 2 | U-Drives-Sales X: item: Common tab **Stop processing items in this extension if an error occurs** enabled |
| 3 | U-Drives-TeamB link moved to link order 1 **and** TeamA re-ordered; both kept enabled |
| 4 | U-Onboarding Files item: action **Replace**, *Apply once* cleared |

**Task 4 — Hunt with evidence.** For each ticket collect, in this order: `gpresult /scope user /h C:\Temp\u.html`; the
trace file; `Get-WinEvent -FilterHashtable @{LogName='Application'; Id=4098} -MaxEvents 20`; then the static scan:

```powershell
# DC01
.\Find-LabGppRisk.ps1 | Sort-Object Finding | Format-Table Finding, Gpo, Item, Detail -AutoSize -Wrap
Get-GPInheritance -Target 'OU=Users,OU=Corp,DC=corp,DC=example,DC=com' | Select-Object -ExpandProperty GpoLinks |
    Select-Object Order, DisplayName, Enabled, Enforced
```

**Task 5 — Fix each ticket** (answers in section 11) and re-test on CL01 with `gpupdate /target:user /force`, signing out and in for drive maps.

**Task 6 — cpassword audit**

```powershell
.\New-LabGppLegacyArtifact.ps1 -WhatIf
.\New-LabGppLegacyArtifact.ps1
.\Find-LabGppRisk.ps1 | Where-Object Finding -eq CPassword
# The same search without the script - any domain user can read SYSVOL, so attackers do exactly this:
Get-ChildItem "\\corp.example.com\SYSVOL\corp.example.com\Policies" -Recurse -Include *.xml | Select-String -Pattern 'cpassword="[^"]+"' | Select-Object Path
```

Remediation for a real finding: delete the item (or the GPO), then **change the password of that account on every
machine it was deployed to** — the AES key that "protects" cpassword was published by Microsoft, so the value must be
treated as disclosed. Replace the use case with **Windows LAPS** (local admin passwords) or a gMSA (services).

**Measurable success criteria**

| # | Criterion | Evidence |
|---|---|---|
| S1 | fin1 gets F:, sales1 does not | `net use` on CL01 for both users |
| S2 | sales1 gets S: and P:; X: failure no longer blocks later items | `net use`; event 4098 only for X: |
| S3 | T: deterministic: TeamA for everyone, documented precedence | `gpresult` shows the winning GPO; one GPO maps T: |
| S4 | User edits to `Onboarding.txt` survive two refreshes | Edit, `gpupdate /force` ×2, file unchanged |
| S5 | `Find-LabGppRisk.ps1` returns no CPassword, ReplaceOnFile or DriveConflict findings | Empty output for those findings |

## 9. Verification

| Command | What it proves |
|---|---|
| `gpresult /scope user /h` → *Preferences* section | Each item's result and which GPO won |
| Trace file `%ProgramData%\GroupPolicy\Preference\Trace\User.log` | Filter evaluation (`filter … returned false`), item errors, stop-on-error |
| `Get-WinEvent … Id=4098` | Preference CSE warnings/errors with the item name |
| `Get-GPInheritance -Target <OU>` | Link order (1 = highest precedence, processed last) |
| `.\Find-LabGppRisk.ps1` | Static risks gone (S5) |

## 10. Expected Output

Representative scan output during the hunt (before fixes):

```text
Finding       Gpo                           Item       Detail
-------       ---                           ----       ------
ContextFilter U-Drives-Finance              F:         Targets group CORP\GG-Finance-Users with 'Computer in group' inside a user item
CPassword     LEGACY-LocalAdminPassword     LabLocalAdmin cpassword present - remove the item, change that password everywhere it was used
DriveConflict U-Drives-TeamA, U-Drives-TeamB T:        Paths: \\SRV01\TeamA | \\SRV01\TeamB - the GPO processed last (highest precedence) wins
ReplaceOnFile U-Onboarding                  Onboarding.txt Replace recreates the item on every refresh
StopOnError   U-Drives-Sales                X:         An error in this item stops the remaining items of the extension
```

Representative trace excerpt for ticket 1 (wording varies by build): the drive map item is skipped because the
security-group filter evaluated the **computer** CL01$, which is not in `GG-Finance-Users`.

## 11. Troubleshooting Scenarios

Answer key — use after Task 5.

<details><summary>Ticket 1 — F: missing for Finance (wrong ILT context)</summary>

- *Evidence:* trace shows the group filter evaluated false; scanner `ContextFilter`; `whoami /groups` as fin1 shows GG-Finance-Users.
- *Root cause:* *Computer in group* tests the computer account's groups even inside a user item.
- *Fix:* ILT → *the user is a member of the security group*; sign out/in.

</details>

<details><summary>Ticket 2 — S: and P: missing (stop on error)</summary>

- *Evidence:* event 4098 for X: (path not found); trace stops after the first item; S: and P: never attempted.
- *Root cause:* the failing first item has *Stop processing items in this extension if an error occurs*, which aborts the rest of the Drive Maps extension for that GPO.
- *Fix:* remove the dead X: item (or create the share) and clear the option; keep it only where later items truly depend on earlier ones.

</details>

<details><summary>Ticket 3 — T: flips between shares</summary>

- *Evidence:* both GPOs apply; `gpresult` shows the winning GPO; link order changed.
- *Root cause:* two GPOs configure the same drive letter; the GPO processed **last** (link order 1, highest precedence) wins, so any re-ordering changes the result.
- *Fix:* one owner per drive letter: remove T: from U-Drives-TeamB, or target the items with ILT so they never overlap.

</details>

<details><summary>Ticket 4 — Onboarding notes disappear</summary>

- *Evidence:* scanner `ReplaceOnFile`; file timestamp equals last refresh time.
- *Root cause:* Replace deletes and recreates the file at every refresh (about every 90 minutes ± 30).
- *Fix:* action Create + *Apply once* (users own the file afterwards).

</details>

## 12. Final Solution

Tracing is on through `C-GPP-Tracing`. F: targets the **user** group; the dead X: item is gone and stop-on-error is
cleared; T: is owned by U-Drives-TeamA only; the onboarding file is Create + Apply once; the fixture GPO is deleted and
the scanner returns no CPassword, ReplaceOnFile or DriveConflict findings. Scripts:
[Find-LabGppRisk.ps1](scripts/Find-LabGppRisk.ps1) · [New-LabGppLegacyArtifact.ps1](scripts/New-LabGppLegacyArtifact.ps1).

## 13. Lessons Learned

- Preference problems are invisible in `gpresult /r`: use the HTML report, event 4098 and tracing.
- ILT security-group filters have a **user/computer** switch; a user item filtered on the computer almost never matches.
- Stop-on-error is a dependency tool, not a default.
- Two GPOs, one setting: the last processed GPO wins — avoid overlap instead of relying on link order.
- Any `cpassword` in SYSVOL is a disclosed password: delete it, rotate the password, move to Windows LAPS.

> **ملاحظة:** وجود cpassword في SYSVOL يعني أن كلمة المرور مكشوفة لأي مستخدم في الـ Domain؛ احذف العنصر وغيّر كلمة المرور فوراً.

### References

- MS14-025 (passwords in Group Policy Preferences): <https://learn.microsoft.com/security-updates/securitybulletins/2014/ms14-025>
- Group Policy Preferences (including item-level targeting): <https://learn.microsoft.com/previous-versions/windows/it-pro/windows-server-2012-r2-and-2012/dn581922(v=ws.11)>
- Windows LAPS overview: <https://learn.microsoft.com/windows-server/identity/laps/laps-overview>

## 14. Cleanup and Reset

1. DC01: `.\New-LabGppLegacyArtifact.ps1 -Remove`; `'U-Drives-Finance','U-Drives-Sales','U-Drives-TeamA','U-Drives-TeamB','U-Onboarding','C-GPP-Tracing' | ForEach-Object { Remove-GPO -Name $_ -ErrorAction SilentlyContinue }`.
2. SRV01: remove the shares created for the lab (`Remove-SmbShare -Name Finance,Sales,Public,TeamA,TeamB -Force`) and their folders.
3. CL01: `net use * /delete /y` for each test user, delete `%ProgramData%\GroupPolicy\Preference\Trace` and the user profiles of fin1/sales1.
4. Or revert all VMs to the checkpoint taken at the end of Task 1 (repeat the hunt) or before Task 1 (full reset).
