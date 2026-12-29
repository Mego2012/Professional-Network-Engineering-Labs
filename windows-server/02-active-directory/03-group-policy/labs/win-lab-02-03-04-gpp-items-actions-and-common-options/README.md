# Lab 02-03-04 — Group Policy Preferences Basics: Item Types, Create/Replace/Update/Delete Actions and Common Options

**Scope:** Modern — Windows Server 2022/2025 and Windows 11; maps to AZ-802 1.4.b (and 1.4.a). Legacy MCSA mapping: 70-742.

| Item | Value |
|---|---|
| Lab ID | `win-lab-02-03-04-gpp-items-actions-and-common-options` |
| Track / Module | Windows Server — [02-03 Group Policy](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 120 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025 evaluation (DC01, SRV01), Windows 11 Enterprise evaluation (CL01), OU tree from Labs 02-01/02-02; not CML-Free compatible |
| Exam mapping | AZ-802 1.4.b implement Group Policy preferences · 1.4.a implement Group Policy |
| Validation status | Static review — not executed on an emulator or hypervisor |

## 1. Objective

- Explain the difference between **policy settings** (enforced, Policies registry keys, removed when out of scope) and **preferences** (configured once, user can change, may stay — "tattoo").
- Create six preference **item types**: Registry, Environment, Folders, Files, Shortcuts, Scheduled Tasks (Immediate Task).
- Observe the four **actions** — **Create**, **Replace**, **Update**, **Delete** — across two refreshes after a user changed the result.
- Use the **Common** tab: *Run in logged-on user's security context*, *Remove this item when it is no longer applied*, *Apply once and do not reapply*, and see where *Item-level targeting* is switched on.

## 2. Scenario

The service desk wants new staff to get a data folder, a template file, an intranet shortcut and a `CORP_SITE`
variable without logon scripts, while still letting users personalise their desktop. Before the larger rollout with
item-level targeting (Lab 02-03-02) the team needs to understand exactly what each action does to existing data.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC/DNS/GC, GPMC | Windows Server 2025 (from Lab 02-01) | 2 / 4 GB | 1 |
| SRV01 | Share `\\SRV01\Public` with `Readme-Template.txt` | Windows Server 2025 Server Core evaluation | 2 / 2 GB | 1 |
| CL01 | Domain-joined client in `OU=Computers,OU=Corp` | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |
| LAB-SW | 10.0.100.0/24 | Internal switch with NAT | — | 1 |

Test user: `gppuser1` in `OU=Users,OU=Corp`. Evaluation media are sufficient. Not CML-Free compatible.

## 4. Topology

```mermaid
flowchart LR
    DC01["DC01 10.0.100.10<br/>GPO U-GPP-Basics → OU=Users,OU=Corp"] --- SW["LAB-SW 10.0.100.0/24"]
    SRV01["SRV01 10.0.100.20<br/>\\\\SRV01\\Public\\Readme-Template.txt"] --- SW
    CL01["CL01 10.0.100.50<br/>user gppuser1"] --- SW
    DC01 -. "SYSVOL: User\\Preferences\\*.xml" .-> CL01
    SRV01 -. "Files item source" .-> CL01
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
| [scripts/New-LabGppBasicsGpo.ps1](scripts/New-LabGppBasicsGpo.ps1) | DC01 | GPO, link, computer half disabled, four registry preferences (one per action) |
| [scripts/Test-LabGppResult.ps1](scripts/Test-LabGppResult.ps1) | CL01 (user session) | PASS/FAIL check of every item; `-Tamper` simulates user changes |
| [Get-LabGppInventory.ps1 (Lab 02-03-02)](../win-lab-02-03-02-baseline-preferences-targeting/scripts/Get-LabGppInventory.ps1) | DC01 | Lists all preference items with action and targeting |

## 8. Implementation Steps

**Task 1 — Source share and test user**

```powershell
# SRV01
New-Item C:\Shares\Public -ItemType Directory -Force
Set-Content C:\Shares\Public\Readme-Template.txt 'Corp data folder - read me first'
New-SmbShare -Name Public -Path C:\Shares\Public -ReadAccess 'CORP\Domain Users'
# DC01
New-ADUser gppuser1 -Path 'OU=Users,OU=Corp,DC=corp,DC=example,DC=com' -AccountPassword (Read-Host -AsSecureString 'gppuser1 password') -Enabled $true
```

**Task 2 — GPO and registry preferences (DC01)**

```powershell
.\New-LabGppBasicsGpo.ps1 -WhatIf
.\New-LabGppBasicsGpo.ps1
```

**Task 3 — The other item types (Group Policy Management Editor → U-GPP-Basics → User Configuration → Preferences)**

| # | Node | Item | Action | Common tab |
|---|---|---|---|---|
| 1 | Windows Settings → Environment | User variable `CORP_SITE` = `HQ` | Update | — |
| 2 | Windows Settings → Folders | `%UserProfile%\CorpData` | Create | — |
| 3 | Windows Settings → Files | Source `\\SRV01\Public\Readme-Template.txt` → `%UserProfile%\CorpData\Readme-Template.txt` | Create | **Apply once and do not reapply** |
| 4 | Windows Settings → Shortcuts | URL `Corp Intranet` → `http://intranet.corp.example.com`, location Desktop | Update | **Remove this item when it is no longer applied** (the action switches to Replace) |
| 5 | Control Panel Settings → Scheduled Tasks | New → **Immediate Task (At least Windows 7)** `GppLab-Marker`: program `cmd.exe`, arguments `/c echo ran > "%LocalAppData%\GppLab-task-ran.txt"` | Create | **Run in logged-on user's security context** |

Notes: *Remove this item…* forces the **Replace** action, because the CSE must own the item to delete it later. *Apply once*
writes a GUID marker on the client and never processes the item again, even if the user deletes the result.

**Task 4 — First application (CL01, signed in as gppuser1)**

```powershell
gpupdate /target:user /force
.\Test-LabGppResult.ps1 | Format-Table -AutoSize
gpresult /scope user /r     # U-GPP-Basics listed under Applied Group Policy Objects
```

**Task 5 — Play the user, then refresh**

```powershell
.\Test-LabGppResult.ps1 -Tamper
Remove-Item "$env:UserProfile\CorpData\Readme-Template.txt"
gpupdate /target:user /force
.\Test-LabGppResult.ps1 | Format-Table -AutoSize
```

Record what came back: Replace and Update restore their values; Create keeps the user's change; Delete removes
`OldValue` again; the shortcut returns (Replace); the template file does **not** return (Apply once).

**Task 6 — Out of scope: preference vs policy**

Unlink the GPO (`Remove-GPLink -Name U-GPP-Basics -Target 'OU=Users,OU=Corp,DC=corp,DC=example,DC=com'`), refresh,
run the check again. Only the shortcut (Remove when no longer applied) disappears; everything else stays — preferences
tattoo by default. Compare with a policy setting such as *Prohibit access to Control Panel*, which is removed from
`HKCU\Software\Microsoft\Windows\CurrentVersion\Policies` when the GPO no longer applies. Re-link the GPO afterwards.

## 9. Verification

| Command | What it proves |
|---|---|
| `Get-GPPrefRegistryValue -Name U-GPP-Basics -Context User -Key 'HKCU\Software\Corp\GppLab'` | Four registry items with actions C, R, U, D |
| `.\Test-LabGppResult.ps1` (Task 4) | All nine checks PASS |
| `.\Test-LabGppResult.ps1` (Task 5) | Restore pattern matches the action table |
| `Get-ChildItem "\\corp.example.com\SYSVOL\corp.example.com\Policies\{<GUID>}\User\Preferences" -Recurse` | One XML per extension (Registry, EnvironmentVariables, Folders, Files, Shortcuts, ScheduledTasks) |
| `Get-WinEvent -LogName Application \| ? ProviderName -like 'Group Policy*' \| select -First 10` | Preference CSE events (4098 = item warning/error) |

## 10. Expected Output

Representative output of Task 5 after the refresh:

```text
Item              Expected                                         Actual       Result
----              --------                                         ------       ------
Registry Create   created or user-changed (Create never overwrites) user-changed PASS
Registry Replace  replaced                                          replaced     PASS
Registry Update   updated                                           updated      PASS
Registry Delete   <absent>                                                       PASS
Environment       HQ                                                HQ           PASS
Folder            exists                                            True         PASS
File (apply once) exists                                            False        FAIL
Shortcut          exists                                            True         PASS
Immediate task    marker file                                       True         PASS
```

The single `FAIL` is the expected result: *Apply once* does not restore a deleted file.

| Action | Item missing | Item exists, user changed it |
|---|---|---|
| Create | Created | Left alone |
| Replace | Created | Deleted and recreated (all properties reset) |
| Update | Created | Configured properties rewritten, others kept |
| Delete | Nothing | Deleted |

## 11. Troubleshooting Scenarios

**Fault A — Nothing from the GPO applies**

- *Break it:* run `(Get-GPO U-GPP-Basics).GpoStatus = 'AllSettingsDisabled'` — or link the GPO to `OU=Computers,OU=Corp` instead of the users OU.
- *Symptoms:* `gpresult /scope user /r` does not list U-GPP-Basics (or lists it as *Disabled GPO*/*Not applied (Empty)*).
- *Root cause:* user preferences apply to **user objects** in the linked OU (without loopback), and a disabled user half is skipped.
- *Fix:* `GpoStatus = 'ComputerSettingsDisabled'` and link to the users OU.

**Fault B — Immediate task does not run**

- *Break it:* clear *Run in logged-on user's security context* and leave the task account as `%LogonDomain%\%LogonUser%`.
- *Symptoms:* no marker file; event 4098 in the Application log for the Scheduled Tasks extension.
- *Diagnose:* `Get-WinEvent -FilterHashtable @{LogName='Application'; Id=4098} -MaxEvents 5 | fl Message`.
- *Root cause:* user preferences are processed as SYSTEM unless the item runs in the user's context; the task definition does not match.
- *Fix:* re-enable the option (or define the task to run as SYSTEM with a SYSTEM-appropriate path).

**Fault C — The file item overwrites users' edits**

- *Break it:* change the Files item action to **Replace** and remove *Apply once*.
- *Symptoms:* users complain that their notes in `Readme-Template.txt` vanish after every refresh (every 90 ± 30 minutes).
- *Root cause:* Replace deletes and recreates the item on every processing cycle.
- *Fix:* Create (or Update) with *Apply once*. Use Replace only for items you fully own.

## 12. Final Solution

`U-GPP-Basics` (user half only, linked to `OU=Users,OU=Corp`) delivers four registry values that demonstrate C/R/U/D,
the `CORP_SITE` variable (Update), the `CorpData` folder (Create), the template file (Create, Apply once), the intranet
shortcut (Replace via *Remove when no longer applied*) and an immediate task running in the user's context. Scripts:
[New-LabGppBasicsGpo.ps1](scripts/New-LabGppBasicsGpo.ps1) · [Test-LabGppResult.ps1](scripts/Test-LabGppResult.ps1).

## 13. Lessons Learned

- Preferences configure, policies enforce: users can change preference results between refreshes.
- Update is the safe default; Replace is for items you own completely; Create never touches existing data.
- *Remove this item when it is no longer applied* is the only way to make a preference clean up after itself.
- *Apply once* is for "seed" data that users then own.
- Only registry preferences have PowerShell cmdlets; document GUI-made items with `Get-GPOReport` or the inventory script.

> **ملاحظة:** الإجراء Replace يحذف العنصر ويعيد إنشاءه في كل تحديث؛ لا تستخدمه لملفات يعدلها المستخدمون.

### References

- Group Policy Preferences overview: <https://learn.microsoft.com/previous-versions/windows/it-pro/windows-server-2012-r2-and-2012/dn581922(v=ws.11)>
- Set-GPPrefRegistryValue: <https://learn.microsoft.com/powershell/module/grouppolicy/set-gpprefregistryvalue>

## 14. Cleanup and Reset

1. DC01: `Remove-GPO -Name U-GPP-Basics` (this also removes its links); `Remove-ADUser gppuser1 -Confirm:$false`.
2. CL01 (as gppuser1): preferences tattoo, so remove the results by hand — `Remove-Item HKCU:\Software\Corp\GppLab -Recurse`, `[Environment]::SetEnvironmentVariable('CORP_SITE',$null,'User')`, delete `%UserProfile%\CorpData`, the desktop shortcut and `%LocalAppData%\GppLab-task-ran.txt`; or delete the user profile.
3. SRV01: `Remove-SmbShare Public -Force; Remove-Item C:\Shares\Public -Recurse -Force`.
4. Or revert all three VMs to the checkpoint taken before Task 1.
