# Lab 04-06-02 — WSUS Update Rings, Deadlines, Compliance Reporting and Pre-Patch Backup

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-06-02-wsus-rings-and-reporting` |
| Track / Module | Windows Server — [04-06 Backup and WSUS](../../README.md) |
| Level | Intermediate (lab.yaml `level: intermediate`) — operate WSUS as a ring-based patch process with reporting |
| Difficulty | Intermediate |
| Estimated time | 150 minutes (+ client scan/install time) |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2022/2025 evaluation (free); Windows 11 Enterprise evaluation (free); final state of [Lab 04-06](../win-lab-04-06-wsus-and-backup/README.md); Internet for WSUS sync; not CML-Free compatible (Windows images, 6 nodes) |
| Exam mapping | Modern: AZ-802 7.2.c troubleshoot Windows Update, 7.1.e manage event logs — confirm on learn.microsoft.com; Legacy: MCSA 70-740 "Maintain server installations" |
| Scope | Modern — Windows Server 2022/2025 (WSUS: deprecated September 2024, still supported) |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Design update rings (Ring 0 pilot servers + workstations, Ring 1 production servers) on top of client-side targeting.
- Create an automatic approval rule with an installation deadline using the WSUS administration API.
- Promote updates to production only after a soak period and only if the pilot ring has no failures.
- Produce per-computer compliance and stale-client reports (CSV/HTML) from WSUS.
- Read the client side: Windows Update operational event log, `Get-WindowsUpdateLog`, registry policy and scan results.
- Keep WSUS healthy: decline superseded updates, server cleanup, IIS `WsusPool` settings.
- Take a bare-metal pre-patch backup of a server to a network share with a credential entered at a secure prompt.

## 2. Scenario

After [Lab 04-06](../win-lab-04-06-wsus-and-backup/README.md) Corp Example has WSUS, groups and GPOs, but approvals are
still manual and nobody can answer "which servers are missing this month's security updates?". The change board now
requires: pilot machines patch automatically with a 3-day deadline, production follows one week later if the pilot
had no failures, a compliance report goes to the board every Monday, and every production server gets a restorable
backup right before its patch window. Because WSUS is deprecated, each step is also mapped to its Azure Update Manager
equivalent for the planned migration.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| DC01 | DC, DNS, GPOs, share `PrePatch` (E:, 60 GB) | Windows Server 2022/2025 (evaluation) | 1 |
| SRV-WSUS01 | WSUS (WID), content D:\WSUS | Windows Server 2022/2025 + 150 GB D: | 1 |
| SRV-CLN01 | Ring 0 server (`Servers-Pilot`) | Windows Server 2022/2025 | 1 |
| SRV-CLN02 | Ring 1 server (`Servers-Production`) | Windows Server 2022/2025 | 1 |
| CL01 | Ring 0 workstation (`Workstations`) | Windows 11 Enterprise (evaluation) | 1 |
| LAB-NAT | Internal switch + host NAT | Hyper-V internal switch + `New-NetNat` | 1 |

Six nodes; no nested virtualization. SRV-CLN02 is new compared with Lab 04-06: join it to the domain, move it to
`OU=Servers` and give it target group `Servers-Production` with a copy of the `WSUS-Servers` GPO
(`WSUS-Servers-Prod`, `TargetGroup` = `Servers-Production`) security-filtered to SRV-CLN02 (or a sub-OU `OU=Production,OU=Servers`).

## 4. Topology

```mermaid
flowchart LR
    MU["Microsoft Update"] -- "HTTPS sync" --> WSUS
    subgraph LAN["LAB-NAT — 10.0.100.0/24 (untagged)"]
        WSUS["SRV-WSUS01 10.0.100.80:8530<br/>rule Ring0-Pilot-Security (deadline +3 d)<br/>promotion → Servers-Production (+7 d soak)"]
        DC01["DC01 10.0.100.10<br/>GPOs WSUS-Servers / -Prod / -Workstations<br/>\\\\DC01\\PrePatch"]
        S1["SRV-CLN01 10.0.100.71<br/>Ring 0 Servers-Pilot"]
        S2["SRV-CLN02 10.0.100.72<br/>Ring 1 Servers-Production"]
        CL01["CL01 10.0.100.50<br/>Ring 0 Workstations"]
    end
    S1 -- "scan/report 8530" --> WSUS
    S2 -- "scan/report 8530" --> WSUS
    CL01 -- "scan/report 8530" --> WSUS
    S2 -- "SMB 445 pre-patch BMR backup" --> DC01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| SRV-WSUS01 | Ethernet | 10.0.100.80/24 | 10.0.100.1 | 10.0.100.10 |
| SRV-CLN01 | Mgmt | 10.0.100.71/24 | 10.0.100.1 | 10.0.100.10 |
| SRV-CLN02 | Mgmt | 10.0.100.72/24 | 10.0.100.1 | 10.0.100.10 |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.1 | 10.0.100.10 |
| Lab host NAT | vEthernet (LAB-NAT) | 10.0.100.1/24 | — | — |

## 6. VLAN Table

Not applicable — a single untagged subnet on an internal switch with Windows NAT, as in [Lab 04-06](../win-lab-04-06-wsus-and-backup/README.md#6-vlan-table). Rings are WSUS computer groups, not network segments:

| Ring | WSUS group | Members | Approval | Deadline |
|---|---|---|---|---|
| 0 | Servers-Pilot, Workstations | SRV-CLN01, CL01 | Automatic rule `Ring0-Pilot-Security` | +3 days, 03:00 |
| 1 | Servers-Production | SRV-CLN02 | Scripted promotion after 7-day soak, no pilot failures | +5 days, 03:00 |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Set-LabWsusRings.ps1](scripts/Set-LabWsusRings.ps1) | SRV-WSUS01 | Ring 0 automatic approval rule with deadline; `-PromoteToProduction` soak-based promotion |
| [scripts/Get-LabWsusComplianceReport.ps1](scripts/Get-LabWsusComplianceReport.ps1) | SRV-WSUS01 | Per-computer compliance CSV/HTML, stale clients |
| [scripts/Invoke-LabPrePatchBackup.ps1](scripts/Invoke-LabPrePatchBackup.ps1) | SRV-CLN02 | One-time BMR + system state backup to `\\DC01\PrePatch` (credential via `Get-Credential`) |
| [scripts/Remove-LabWsusRings.ps1](scripts/Remove-LabWsusRings.ps1) | SRV-WSUS01 | Cleanup (section 14) |

## 8. Implementation Steps

**Task 1 — Ring 1 client.** On DC01 copy the server GPO and target SRV-CLN02 (pick the OU method or security filtering):

```powershell
Copy-GPO -SourceName WSUS-Servers -TargetName WSUS-Servers-Prod
Set-GPRegistryValue -Name WSUS-Servers-Prod -Key 'HKLM\Software\Policies\Microsoft\Windows\WindowsUpdate' -ValueName TargetGroup -Type String -Value 'Servers-Production'
New-ADOrganizationalUnit -Name Production -Path 'OU=Servers,DC=corp,DC=example,DC=com'
Get-ADComputer SRV-CLN02 | Move-ADObject -TargetPath 'OU=Production,OU=Servers,DC=corp,DC=example,DC=com'
New-GPLink -Name WSUS-Servers-Prod -Target 'OU=Production,OU=Servers,DC=corp,DC=example,DC=com'
```

The sub-OU inherits `WSUS-Servers`; the directly linked `WSUS-Servers-Prod` has higher precedence, so its `TargetGroup` wins. On SRV-CLN02: `gpupdate /force; UsoClient StartScan`.

**Task 2 — Ring 0 rule (SRV-WSUS01).**

```powershell
.\Set-LabWsusRings.ps1 -Product 'Windows Server 2022','Windows 11' -PilotDeadlineDays 3 -WhatIf
.\Set-LabWsusRings.ps1 -Product 'Windows Server 2022','Windows 11' -PilotDeadlineDays 3
```

`ApplyRule()` approves already synchronized matching updates; future ones are approved at every synchronization. In the console the rule appears under *Options → Automatic Approvals*.

**Task 3 — Clients install.** On SRV-CLN01 and CL01 run `UsoClient StartScan`, then watch the client log:

```powershell
Get-WinEvent -LogName 'Microsoft-Windows-WindowsUpdateClient/Operational' -MaxEvents 30 |
    Format-Table TimeCreated, Id, Message -Wrap        # 19 = installed, 20 = failed, 43 = install started, 44 = download started
wevtutil sl Microsoft-Windows-WindowsUpdateClient/Operational /ms:20971520   # 20 MB so a whole patch cycle fits
Get-WindowsUpdateLog -LogPath C:\Reports\WindowsUpdate.log                    # converts the ETW traces to text
```

Servers use `AUOptions=3` (download and notify): install from *Settings → Windows Update* or `sconfig` option 6 on Server Core; the deadline forces installation when it passes.

**Task 4 — Compliance report (SRV-WSUS01).**

```powershell
.\Get-LabWsusComplianceReport.ps1 -StaleDays 3 -WhatIf
.\Get-LabWsusComplianceReport.ps1 -StaleDays 3
```

Open `C:\Reports\WSUS\compliance-<date>.html`. Schedule it weekly with Task Scheduler (`New-ScheduledTaskTrigger -Weekly -DaysOfWeek Monday -At 07:00`) running as a gMSA or a service account in the *WSUS Reporters* group.

**Task 5 — Pre-patch backup (SRV-CLN02).** On DC01 create the share: `New-Item E:\PrePatch -ItemType Directory; New-SmbShare -Name PrePatch -Path E:\PrePatch -ChangeAccess 'CORP\Domain Admins'` (grant the backup account Modify on the folder). Then on SRV-CLN02:

```powershell
.\Invoke-LabPrePatchBackup.ps1 -NetworkPath \\dc01.corp.example.com\PrePatch -WhatIf
.\Invoke-LabPrePatchBackup.ps1 -NetworkPath \\dc01.corp.example.com\PrePatch      # prompts for the share credential
```

**Task 6 — Promote to production.** In a real cycle wait 7 days; in the lab use `-SoakDays 0`:

```powershell
.\Set-LabWsusRings.ps1 -PromoteToProduction -SoakDays 0 -ProductionDeadlineDays 5 -WhatIf
.\Set-LabWsusRings.ps1 -PromoteToProduction -SoakDays 0 -ProductionDeadlineDays 5
```

Updates that failed on any pilot server are skipped with a warning — investigate them before the next run.

**Task 7 — WSUS maintenance (SRV-WSUS01).**

```powershell
Invoke-WsusServerCleanup -DeclineSupersededUpdates -DeclineExpiredUpdates -CleanupObsoleteUpdates -CleanupUnneededContentFiles -CompressUpdates
Import-Module WebAdministration
Set-ItemProperty IIS:\AppPools\WsusPool -Name queueLength -Value 2000
Set-ItemProperty IIS:\AppPools\WsusPool -Name recycling.periodicRestart.privateMemory -Value 0   # avoid recycling under load
```

Re-index the WID database monthly with the *WSUS database maintenance* T-SQL script from Microsoft Learn ("The complete guide to WSUS and Configuration Manager SUP maintenance"), run with `sqlcmd` against `np:\\.\pipe\MICROSOFT##WID\tsql\query`.

**Task 8 — Azure Update Manager mapping.** Fill in: ring → maintenance configuration + dynamic scope (tag `Ring=0/1`); deadline → maintenance window; compliance report → periodic assessment + Update Manager workbook; pre-patch backup → pre-event (Automation runbook / Azure Backup); Arc onboarding for on-premises servers.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Rule | `(Get-WsusServer).GetInstallApprovalRules() \| ft Name, Enabled` | Ring0-Pilot-Security True |
| Deadline | `((Get-WsusServer).GetInstallApprovalRules() \| ? Name -eq 'Ring0-Pilot-Security').Deadline` | DayOffset 3, MinutesAfterMidnight 180 |
| Ring membership | `Get-WsusComputer -ComputerTargetGroups 'Servers-Production'` | srv-cln02.corp.example.com |
| Client policy | `Get-ItemProperty HKLM:\Software\Policies\Microsoft\Windows\WindowsUpdate \| fl TargetGroup` (SRV-CLN02) | Servers-Production |
| Approvals | `(Get-WsusUpdate -Approval Approved \| Select-Object -First 1).Update.GetUpdateApprovals() \| ft ComputerTargetGroupId, Action, Deadline` | Install approvals for pilot and production groups with deadlines |
| Client install | `Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-WindowsUpdateClient/Operational'; Id=19}` | Installation successful events |
| Report | `Test-Path C:\Reports\WSUS\compliance-*.csv` | True |
| Backup | `Get-WBJob -Previous 1 \| fl JobState, HResult` (SRV-CLN02) | Completed, 0 |

## 10. Expected Output

Representative output.

```text
PS C:\> .\Get-LabWsusComplianceReport.ps1 -StaleDays 3

Group              Computer                    Installed Needed PendingReboot Failed Unknown CompliancePct LastReported        Stale
-----              --------                    --------- ------ ------------- ------ ------- ------------- ------------        -----
Servers-Pilot      srv-cln01.corp.example.com         14      0             1      0       0          93.3 10/12/2026 09:41  False
Servers-Production srv-cln02.corp.example.com          9      5             0      0       0          64.3 10/12/2026 09:38  False
Workstations       cl01.corp.example.com              21      0             0      0       0           100 10/12/2026 09:44  False
```

```text
PS C:\> Get-WinEvent -LogName 'Microsoft-Windows-WindowsUpdateClient/Operational' -MaxEvents 3 | ft Id, Message -Wrap
Id Message
-- -------
19 Installation Successful: Windows successfully installed the following update: 2026-12 Cumulative Update for Microsoft server operating system ...
43 Installation Started: Windows has started installing the following update: 2026-12 Cumulative Update ...
44 Windows Update started downloading an update.
```

## 11. Troubleshooting Scenarios

**Fault A — SRV-CLN02 lands in the pilot ring**

- *Break it:* unlink `WSUS-Servers-Prod` from `OU=Production` (or move SRV-CLN02 back to `OU=Servers`).
- *Symptoms:* SRV-CLN02 installs updates on the pilot schedule; the report shows it under Servers-Pilot.
- *Diagnose:* `gpresult /r /scope computer` on SRV-CLN02 lists only `WSUS-Servers`; registry `TargetGroup` = Servers-Pilot.
- *Root cause:* client-side targeting follows the winning GPO; the group in WSUS only reflects what the client reports.
- *Fix:* restore the link/OU, `gpupdate /force`, `UsoClient StartScan`.

**Fault B — Automatic rule approves nothing**

- *Break it:* run `Set-LabWsusRings.ps1 -Product 'Windows Server 2025'` while the server only synchronizes *Windows Server 2022*.
- *Symptoms:* the rule exists and is enabled, but new security updates stay *Not approved*.
- *Diagnose:* compare the rule's categories (`$rule.GetCategories()`) with the subscription (`(Get-WsusServer).GetSubscription().GetUpdateCategories()`).
- *Fix:* add the product to the synchronization (`Get-WsusProduct | ? { $_.Product.Title -eq 'Windows Server 2025' } | Set-WsusProduct`) and to the rule, synchronize, run the rule.

**Fault C — Client reports but compliance shows Unknown**

- *Symptoms:* `Unknown` > 0 for CL01 although it reported recently.
- *Diagnose:* the client has not scanned since the latest approvals or sync; `LastSyncTime` in `Get-WsusComputer` vs `LastReportedStatusTime`; client event log has no recent 26/41 scan events.
- *Fix:* `UsoClient StartScan` on the client; check that the Windows Update service (`wuauserv`) is not disabled.

**Fault D — Pre-patch backup fails with access denied**

- *Break it:* give the backup account only Read on `E:\PrePatch`.
- *Symptoms:* `Start-WBBackup` fails; `Get-WBJob -Previous 1` shows HResult 0x80070005; Microsoft-Windows-Backup event 5.
- *Fix:* Modify (or Full Control) on the share folder for the account entered at the prompt; rerun.

## 12. Final Solution

- SRV-WSUS01: rule `Ring0-Pilot-Security` (Critical + Security, Windows Server 2022 + Windows 11, Servers-Pilot + Workstations, deadline +3 d 03:00); production approvals via `Set-LabWsusRings.ps1 -PromoteToProduction`; weekly compliance report; cleanup and `WsusPool` tuning — [Set-LabWsusRings.ps1](scripts/Set-LabWsusRings.ps1), [Get-LabWsusComplianceReport.ps1](scripts/Get-LabWsusComplianceReport.ps1).
- DC01: GPO `WSUS-Servers-Prod` (TargetGroup Servers-Production) on `OU=Production,OU=Servers`; share `PrePatch`.
- SRV-CLN02: Ring 1, BMR + system state pre-patch backup on `\\dc01.corp.example.com\PrePatch` — [Invoke-LabPrePatchBackup.ps1](scripts/Invoke-LabPrePatchBackup.ps1).
- Clients: Windows Update operational log sized to 20 MB.

## 13. Lessons Learned

- Rings are a process (groups + approvals + deadlines + soak + evidence), not just groups.
- Automatic rules only see products and classifications that are synchronized; check both lists together.
- Deadlines turn "approved" into "installed"; reports turn "installed" into evidence for the change board.
- Most client problems are visible locally first: policy registry, operational event log, `Get-WindowsUpdateLog`.
- WSUS needs housekeeping (decline superseded, cleanup, WID re-index, IIS pool tuning) or it slows down until it fails.
- A pre-patch BMR backup makes rollback independent of the update's own uninstall; a network share keeps only one version.
- Each WSUS concept has an Azure Update Manager equivalent — plan the migration while WSUS is still supported.

## 14. Cleanup and Reset

1. **Fastest:** revert to the checkpoint taken before this lab (`WSUS-Synced` from Lab 04-06 for SRV-WSUS01, `Baseline` for the others):
   `Restore-VMCheckpoint -VMName SRV-WSUS01 -Name WSUS-Synced -Confirm:$false` (VMs off).
2. **Script removal:** on SRV-WSUS01 `.\Remove-LabWsusRings.ps1 -RemoveProductionApprovals -WhatIf`, then without `-WhatIf`.
3. **DC01:** `Remove-GPO -Name WSUS-Servers-Prod`; move SRV-CLN02 back and remove `OU=Production` (clear *Protect from accidental deletion* first);
   `Remove-SmbShare -Name PrePatch -Force` and delete `E:\PrePatch`.
4. **Clients:** delete `C:\Reports\WindowsUpdate.log`; optionally reset the log size (`wevtutil sl Microsoft-Windows-WindowsUpdateClient/Operational /ms:1052672`).
5. Delete the scheduled report task if you created one (`Unregister-ScheduledTask -TaskName <name> -Confirm:$false`).
