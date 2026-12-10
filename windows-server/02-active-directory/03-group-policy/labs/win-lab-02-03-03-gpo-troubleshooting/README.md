# Lab 02-03-03 — Group Policy Troubleshooting: SYSVOL Version Mismatch, WMI and Status Filtering, Loopback and Slow Link

**Scope:** Modern — Windows Server 2022/2025 and Windows 11; maps to AZ-802. Legacy MCSA mapping: 70-742.

| Item | Value |
|---|---|
| Lab ID | `win-lab-02-03-03-gpo-troubleshooting` |
| Track / Module | Windows Server — [02-03 Group Policy](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 evaluation (180 days), Windows 11 Enterprise evaluation (90 days), GPO design from Lab 02-03; not CML-Free compatible |
| Exam mapping | AZ-802 — implement Group Policy; troubleshoot on-premises AD and SYSVOL; manage event logs; legacy 70-742 |
| Validation status | Static review — not executed on an emulator or hypervisor |

## 1. Objective

- Use a fixed method for "my policy does not apply": **scope → filtering → processing → replication → client-side extension**.
- Read `gpresult /r` and `/h` precisely: *Applied*, *Denied (WMI Filter)*, *Denied (Disabled GPO)*, *Denied (Security)*, loopback and slow-link lines.
- Correlate a processing cycle in the **Group Policy operational log** by ActivityId (DC chosen, bandwidth, applicable/filtered GPOs, CSE errors).
- Detect and repair a **GPC/GPT version mismatch** caused by stopped **DFSR SYSVOL** replication.
- Fix a broken **WMI filter**, an unintended **loopback Replace**, a disabled GPO half and a **slow-link** misconfiguration.

## 2. Scenario

Monday morning, five tickets from the same office: Finance users lost their locked screensaver; Windows 11 PCs are
missing the new SmartScreen setting; nobody gets their mapped drives or user settings on any workstation except
the kiosk ones; a setting changed on Friday shows up on some PCs but not others; and logon scripts stopped running.
A colleague made "small performance improvements" to Group Policy and a DC was patched on Friday. Find all causes
with evidence before changing anything.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, GPMC | Windows Server 2025 Desktop Experience | 2 / 4 GB | 1 |
| DC02 | DC with SYSVOL replication stopped | Windows Server 2025 Server Core | 2 / 2 GB | 1 |
| CL01 | Affected Windows 11 client (OU=Workstations) | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |
| LAB-SW | Virtual switch | Hyper-V internal switch `LAB-SW` | — | 1 |

Evaluation media is sufficient. **Not CML-Free compatible** (no Windows images in CML). To see Fault A reliably,
make CL01 use DC02 for logon: `nltest /dsgetdc:corp.example.com /force` until DC02 is returned, or temporarily set
CL01's DNS to 10.0.100.11 only.

## 4. Topology

```mermaid
flowchart LR
    subgraph LAB["LAB-SW — 10.0.100.0/24"]
    end
    DC01["DC01 (GPC + GPT current)<br/>Ethernet 10.0.100.10"] -- "Ethernet — port1" --- LAB
    DC02["DC02 (DFSR stopped: GPT old)<br/>Ethernet 10.0.100.11"] -- "Ethernet — port2" --- LAB
    CL01["CL01 Windows 11<br/>Ethernet 10.0.100.50"] -- "Ethernet — port3" --- LAB
    DC01 -. "AD replication (GPC) OK" .-> DC02
    DC01 -. "DFSR SYSVOL (GPT) blocked" .-x DC02
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 10.0.100.11, 127.0.0.1 | DC |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.1 | 10.0.100.10, 127.0.0.1 | DC |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.1 | 10.0.100.11, 10.0.100.10 | Client (prefers DC02 for this lab) |

## 6. VLAN Table

Not applicable — single untagged segment on the Hyper-V internal switch `LAB-SW`.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Invoke-LabGpoFault.ps1](scripts/Invoke-LabGpoFault.ps1) | DC01 (instructor) | Injects faults A–E; `-WhatIf` |
| [scripts/Test-LabGpoConsistency.ps1](scripts/Test-LabGpoConsistency.ps1) | DC01 | GPC vs GPT version per DC and GPO, DFSR state |
| [scripts/Get-LabGpoProcessingLog.ps1](scripts/Get-LabGpoProcessingLog.ps1) | CL01 (or remotely) | Per-cycle summary of the Group Policy operational log |

## 8. Implementation Steps

**Task 0 — Inject (instructor, DC01)**

```powershell
'A','B','C','D','E' | ForEach-Object { .\Invoke-LabGpoFault.ps1 -Fault $_ -WhatIf }
'A','B','C','D','E' | ForEach-Object { .\Invoke-LabGpoFault.ps1 -Fault $_ }
```

Then on CL01: `gpupdate /force`, sign out, sign in as `aadams`.

**Task 1 — Collect evidence on the client (CL01, elevated)**

```powershell
gpresult /r /scope computer
gpresult /r /scope user /user CORP\aadams
gpresult /h C:\Temp\rsop.html /f
.\Get-LabGpoProcessingLog.ps1 -Cycles 2 | Format-List
```

Write down for each ticket: is the GPO in scope (link/OU)? listed as applied or denied — and why? which DC
served the policy? was the link slow? which loopback mode?

**Task 2 — Fault A: SYSVOL replication (DC01)**

```powershell
.\Test-LabGpoConsistency.ps1 | Where-Object Status -ne 'OK' | Format-Table -AutoSize
Get-WinEvent -ComputerName dc02.corp.example.com -LogName 'DFS Replication' -MaxEvents 10 | Format-Table TimeCreated, Id, Message -Wrap
dfsrmig /getmigrationstate
```

The GPC (AD) on DC02 already shows the new version; the GPT on DC02 is old, so clients that use DC02 apply
stale settings. GPMC shows the same in *Group Policy Management → domain → Status* (*Detect Now* compares SYSVOL
and AD on all DCs). Fix and force replication:

```powershell
Invoke-Command dc02.corp.example.com { Set-Service DFSR -StartupType Automatic; Start-Service DFSR }
Invoke-Command dc02.corp.example.com { dfsrdiag pollad }        # pick up AD config, start syncing
Start-Sleep -Seconds 60; .\Test-LabGpoConsistency.ps1 | Where-Object Status -ne 'OK'
```

If a DC had been disconnected longer than the DFSR `MaxOfflineTimeInDays` (60 days) it would need a non-authoritative
SYSVOL resync (`msDFSR-Options` / `msDFSR-Enabled` procedure, see References) rather than a service start.

**Task 3 — Fault B: WMI filter**

```powershell
Get-CimInstance Win32_OperatingSystem | Select-Object Caption, Version, ProductType     # CL01: Version 10.0.2xxxx
```

`gpresult` lists CORP-C-Win11-Workstations as *Denied (WMI Filter)*. Windows 11 still reports a `10.0` version; the
build number distinguishes it. Correct query (test it locally first with `Get-CimInstance -Query`):

```text
SELECT * FROM Win32_OperatingSystem WHERE Version LIKE "10.0.2%" AND ProductType = "1"
```

Update it with `New-LabWmiFilter.ps1` from Lab 02-03 (it overwrites an existing filter of the same name) or in GPMC
(*WMI Filters → Windows 11 workstations → Edit Query*). WMI filters are evaluated on the client; a syntax error is
treated as **false**.

**Task 4 — Fault C: disabled user half**

gpresult (user scope) shows CORP-U-Finance-Desktop under *filtered out: Disabled (GPO)*.
`Get-GPO CORP-U-Finance-Desktop | Select GpoStatus` → `UserSettingsDisabled`. Fix:
`(Get-GPO CORP-U-Finance-Desktop).GpoStatus = 'AllSettingsEnabled'`. Disable halves only when they are really empty.

**Task 5 — Faults D and E: the "tuning" GPO**

```powershell
Get-GPOReport -Name CORP-C-Workstation-Tuning -ReportType Html -Path C:\Temp\tuning.html
Get-GPRegistryValue -Name CORP-C-Workstation-Tuning -Key 'HKLM\Software\Policies\Microsoft\Windows\System'
```

- `UserPolicyMode = 1` is **loopback Replace**: on these PCs users receive only the user settings of GPOs linked to
  the *computer's* OU path — so their department GPOs (drive maps, Finance screensaver) disappear. gpresult user
  scope shows *Group Policy loopback processing mode: Replace* (wording may vary by build).
- `GroupPolicyMinTransferRate = 100000` sets the slow-link threshold to 100 Mbit/s, so a normal virtual link is
  classified as slow; `gpresult /r` shows *Connected over a slow link?: Yes* and event 5314 records the estimated
  bandwidth. Extensions not configured to process over slow links are skipped (per-CSE settings under *Computer
  Configuration → Administrative Templates → System → Group Policy → Configure … policy processing*).

Fix: remove both values (or the whole GPO) and keep loopback only on the Kiosks OU (Lab 02-03):

```powershell
Remove-GPRegistryValue -Name CORP-C-Workstation-Tuning -Key 'HKLM\Software\Policies\Microsoft\Windows\System' -ValueName UserPolicyMode, GroupPolicyMinTransferRate
```

**Task 6 — Re-test**

On CL01: `gpupdate /force`, sign out/in as aadams, rerun Task 1 and compare with the first evidence set.

## 9. Verification

| Command | What it proves |
|---|---|
| `.\Test-LabGpoConsistency.ps1 \| ? Status -ne OK` | No version mismatch on any DC; DFSR Running on both |
| `gpresult /r /scope computer` on CL01 | CORP-C-Win11-Workstations applied; *slow link: No* |
| `gpresult /r /scope user` as aadams | CORP-U-Finance-Desktop applied; no loopback on OU=Workstations |
| `reg query HKLM\Software\Corp /v BuildTag` on CL01 | `v2-after-fault` received through DC02 |
| `.\Get-LabGpoProcessingLog.ps1 -Cycles 2` | No CSE errors; normal bandwidth; expected applicable GPO list |
| GPMC → domain → *Status* → *Detect Now* | Infrastructure status: replication in sync |

## 10. Expected Output

Representative output during diagnosis:

```text
PS C:\Lab> .\Test-LabGpoConsistency.ps1 | Where-Object Status -ne 'OK' | Format-Table -AutoSize

DC   DFSR    Gpo                       GpcVersion GptVersion GpcUser GpcComputer Status
--   ----    ---                       ---------- ---------- ------- ----------- ------
DC02 Stopped CORP-C-Win11-Workstations          4          3       0           4 Version mismatch
DC02 Stopped CORP-C-Workstation-Tuning          3          0       0           3 Version mismatch
```

```text
C:\> gpresult /r /scope computer
...
    Group Policy was applied from:      DC02.corp.example.com
    Group Policy slow link threshold:   100000 kbps
    Connected over a slow link?:        Yes
...
    The following GPOs were not applied because they were filtered out
    -------------------------------------------------------------------
        CORP-C-Win11-Workstations
            Filtering:  Denied (WMI Filter)
            WMI Filter: Windows 11 workstations
```

## 11. Troubleshooting Scenarios

Faults A–E above are the core exercise. Two follow-ups:

**Fault F — "The processing of Group Policy failed" (event 1058/1030)**

- *Break it:* on DC02 rename one GPO folder in `C:\Windows\SYSVOL\domain\Policies` (lab only) or block SMB from CL01 to DC02 with a firewall rule.
- *Symptoms:* events 1058 (cannot read `gpt.ini`) and 1030 in the System log; gpresult lists no GPOs or old data.
- *Diagnose:* `Test-Path \\dc02\SYSVOL\corp.example.com\Policies\{GUID}\gpt.ini`; `Test-NetConnection dc02 -Port 445`; `.\Test-LabGpoConsistency.ps1` shows *GPT missing*.
- *Root cause:* the client found the GPO in AD but could not read its template from SYSVOL on the DC it uses.
- *Fix:* restore the folder name / firewall rule; for real corruption restore the GPO from backup (`Restore-GPO`) and let DFSR replicate it.

**Fault G — Setting applied but reverted every refresh**

- *Break it:* configure the same registry value in two GPOs on different OUs with different data.
- *Symptoms:* value flips after `gpupdate`; users report "it worked yesterday".
- *Diagnose:* RSoP HTML → setting → *Winning GPO*; `Get-GPResultantSetOfPolicy -ReportType Html`.
- *Root cause:* precedence (LSDOU, link order, Enforced, Block Inheritance) decides the winner — the result is deterministic but not what was intended.
- *Fix:* keep each setting in exactly one GPO; use the exceptions-GPO pattern from Lab 02-03-02 for deliberate overrides.

## 12. Final Solution

DFSR runs on both DCs and every GPO's GPC and GPT versions match; the WMI filter uses `Version LIKE "10.0.2%"` and
matches Windows 11; CORP-U-Finance-Desktop has both halves enabled; CORP-C-Workstation-Tuning no longer sets loopback
Replace or a 100 Mbit/s slow-link threshold (loopback remains only on the Kiosks OU). Evidence before and after is
captured with gpresult, the operational log summary and
[Test-LabGpoConsistency.ps1](scripts/Test-LabGpoConsistency.ps1).

## 13. Lessons Learned

- Separate *scope* (links, OUs) from *filtering* (security, WMI, disabled halves) from *processing* (loopback, slow link, CSE errors) from *replication* (GPC vs GPT).
- A GPO is two objects replicated by two engines; check both on the DC the client actually used.
- Windows 11 reports version 10.0 — filter on build numbers.
- Loopback is a computer setting that changes user policy; link it only where shared devices live.
- The operational log tells the whole story of one cycle when grouped by ActivityId.

> **ملاحظة:** كائن GPO له نصفان: الحاوية في AD والقالب في SYSVOL، ولكل منهما آلية نسخ مختلفة.

### References

- Group Policy processing and troubleshooting: <https://learn.microsoft.com/troubleshoot/windows-server/group-policy/applying-group-policy-troubleshooting-guidance>
- Force authoritative and non-authoritative SYSVOL synchronization (DFSR): <https://learn.microsoft.com/troubleshoot/windows-server/group-policy/force-authoritative-non-authoritative-synchronization>
- Loopback processing: <https://learn.microsoft.com/troubleshoot/windows-server/group-policy/loopback-processing-of-group-policy>

## 14. Cleanup and Reset

```powershell
# DC01
Remove-GPO -Name CORP-C-Workstation-Tuning -WhatIf
Remove-GPO -Name CORP-C-Workstation-Tuning
Remove-GPRegistryValue -Name CORP-C-Win11-Workstations -Key 'HKLM\Software\Corp' -ValueName BuildTag
Invoke-Command dc02.corp.example.com { Set-Service DFSR -StartupType Automatic; Start-Service DFSR }
(Get-GPO CORP-U-Finance-Desktop).GpoStatus = 'AllSettingsEnabled'
```

Restore the WMI query from Lab 02-03 (Task 3 fix), remove any firewall rule or renamed folder from Fault F, set
CL01's DNS back to `10.0.100.10, 10.0.100.11`, and run `gpupdate /force` on CL01. Remove `HKLM\Software\Corp\BuildTag`
on CL01 (preference/registry values written as plain registry are not removed automatically). Alternatively revert
DC01 and DC02 together (never one DC alone) and CL01 to the checkpoint taken before Task 0. In GNS3 delete the project.
