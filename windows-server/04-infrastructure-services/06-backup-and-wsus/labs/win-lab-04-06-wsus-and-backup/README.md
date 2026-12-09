# Lab 04-06 — WSUS with GPO Targeting and Windows Server Backup

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-06-wsus-and-backup` |
| Track / Module | Windows Server — [04-06 Backup and WSUS](../../README.md) |
| Level | Fundamentals (lab.yaml `level: fundamentals`) — first WSUS deployment with GPO targeting and a first Windows Server Backup policy |
| Difficulty | Intermediate |
| Estimated time | 150 minutes (+ WSUS sync time) |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2022/2025 evaluation (free), Windows 11 Enterprise evaluation (free); Internet access for WSUS sync; not CML-Free compatible |
| Exam mapping | Modern: AZ-802 manage updates and backup/recovery — confirm on learn.microsoft.com; Legacy: MCSA 70-740 "Maintain server installations" |
| Scope | Modern — Windows Server 2022/2025 (WSUS: deprecated Sept 2024, still supported) |
| Validation status | Static review — scripts not executed |

## 1. Objective

- Install WSUS on SRV-WSUS01 with WID and local content, sync English updates for selected products and classifications.
- Use client-side targeting: GPOs put servers in `Servers-Pilot`/`Servers-Production` and clients in `Workstations`.
- Approve security updates for the pilot group, auto-approve Defender definition updates, and run cleanup.
- Configure a nightly system state + bare-metal backup of DC01 to a dedicated volume, run it once, and restore a file from it.
- Document how the same servers would be onboarded to Azure Update Manager as the WSUS replacement.

## 2. Scenario

Corp Example's servers currently download updates directly from the Internet at
random times. The change board requires a pilot ring, controlled approvals and
reports. In parallel, the DC has no restorable backup. Because WSUS is
deprecated, management also wants a short plan for moving servers to Azure Update
Manager next year — WSUS is kept because it is supported and the lab network is
not yet connected to Azure.

## 3. Required Devices

| Device | Role | Image | Disks | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS; backup source | Windows Server 2022/2025 | OS + 60 GB backup volume E: | 1 |
| SRV-WSUS01 | WSUS (WID), Internet access via NAT | Windows Server 2022/2025 | OS + 150 GB D: | 1 |
| SRV-CLN01 | Pilot server | Windows Server 2022/2025 | OS | 1 |
| CL01 | Workstation | Windows 11 | OS | 1 |

SRV-WSUS01 needs outbound HTTPS to Microsoft Update (e.g. an *Internal* Hyper-V switch with `New-NetNat` on the host, or a second NIC on the *Default Switch*).

## 4. Topology

```mermaid
flowchart LR
    MU["Microsoft Update<br/>(Internet via host NAT)"] -- "HTTPS 443 sync" --> WSUS
    subgraph LAB["vSwitch LAB-PRIVATE — VLAN 100, 10.0.100.0/24"]
        DC01["DC01 10.0.100.10<br/>GPOs WSUS-Servers / WSUS-Workstations<br/>WSB → E: (system state + BMR)"]
        WSUS["SRV-WSUS01 10.0.100.80<br/>WID, D:\WSUS, port 8530"]
        S1["SRV-CLN01 10.0.100.71<br/>TargetGroup Servers-Pilot"]
        CL01["CL01 10.0.100.50<br/>TargetGroup Workstations"]
    end
    S1 -- "scan/report HTTP 8530" --> WSUS
    CL01 -- "scan/report HTTP 8530" --> WSUS
    DC01 -- "scan/report HTTP 8530" --> WSUS
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| SRV-WSUS01 | Ethernet | 10.0.100.80/24 | 10.0.100.1 | 10.0.100.10 |
| SRV-CLN01 | Mgmt | 10.0.100.71/24 | 10.0.100.1 | 10.0.100.10 |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.1 | 10.0.100.10 |
| Host NAT gateway | vEthernet (LAB-NAT) | 10.0.100.1/24 | — | — |

## 6. VLAN Table

| Hyper-V vSwitch | VLAN | Subnet | VMs |
|---|---|---|---|
| LAB-NAT (Internal + `New-NetNat -Name LabNat -InternalIPInterfaceAddressPrefix 10.0.100.0/24`) | untagged (NAT works on the untagged host vNIC) | 10.0.100.0/24 | DC01, SRV-WSUS01, SRV-CLN01, CL01 |

This lab uses an untagged internal switch because Windows NAT is bound to the host vNIC; VLAN tagging is not needed for a single subnet.

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Install-LabWsus.ps1](scripts/Install-LabWsus.ps1) | SRV-WSUS01 | Role, postinstall, languages, products, classifications, client-side targeting, groups, auto-approval rule, first sync |
| [scripts/New-LabWsusGpo.ps1](scripts/New-LabWsusGpo.ps1) | DC01 | GPOs `WSUS-Servers` and `WSUS-Workstations` with WSUS URL, target group and AU options; links |
| [scripts/Set-LabServerBackup.ps1](scripts/Set-LabServerBackup.ps1) | DC01 | Windows Server Backup feature, scheduled policy (system state + BMR → E:), optional immediate run, summary |

## 8. Implementation Steps

**Task 1 — WSUS.** On SRV-WSUS01 (D: online and formatted):

```powershell
.\Install-LabWsus.ps1 -ContentPath D:\WSUS -Product 'Windows Server 2022','Windows 11' -WhatIf
.\Install-LabWsus.ps1 -ContentPath D:\WSUS -Product 'Windows Server 2022','Windows 11'
```

The first synchronization of metadata takes 30–90 minutes; the script starts it and returns. Monitor with `(Get-WsusServer).GetSubscription().GetSynchronizationProgress()`.

**Task 2 — GPOs.** On DC01:

```powershell
.\New-LabWsusGpo.ps1 -WsusUrl 'http://srv-wsus01.corp.example.com:8530' `
    -ServerOU 'OU=Servers,DC=corp,DC=example,DC=com' -WorkstationOU 'OU=Workstations,DC=corp,DC=example,DC=com' -WhatIf
```

Run without `-WhatIf`. Servers get `AUOptions=3` (download and notify — admins install in the maintenance window) and target group `Servers-Pilot`; workstations get `AUOptions=4` (install daily 03:00) and `Workstations`. Production servers later get a separate GPO or security-filtered copy with `Servers-Production`.

> For production, issue a Web Server certificate to SRV-WSUS01, bind it to the *WSUS Administration* site, run `wsusutil configuressl srv-wsus01.corp.example.com` and use `https://...:8531`.

**Task 3 — Clients report.** On SRV-CLN01 and CL01: `gpupdate /force`, then `UsoClient StartScan` (Windows 10/11/2019+). After a few minutes `Get-WsusComputer -All` on SRV-WSUS01 shows them in their groups.

**Task 4 — Approvals.** On SRV-WSUS01:

```powershell
Get-WsusUpdate -Approval Unapproved -Classification Security -Status FailedOrNeeded |
    Approve-WsusUpdate -Action Install -TargetGroupName 'Servers-Pilot'
Invoke-WsusServerCleanup -DeclineSupersededUpdates -CleanupObsoleteUpdates -CleanupUnneededContentFiles
```

**Task 5 — Backup.** On DC01 (E: online, empty):

```powershell
.\Set-LabServerBackup.ps1 -TargetVolume E: -ScheduleTime 21:00 -RunNow -WhatIf
.\Set-LabServerBackup.ps1 -TargetVolume E: -ScheduleTime 21:00 -RunNow
```

**Task 6 — File restore.** Delete `C:\Windows\System32\drivers\etc\hosts.bak` (create it first as a test file), then:

```powershell
$set = Get-WBBackupSet | Sort-Object BackupTime | Select-Object -Last 1
Start-WBFileRecovery -BackupSet $set -SourceFilePathName 'C:\Windows\System32\drivers\etc\hosts.bak' `
    -TargetPath 'C:\Restore' -Option CreateCopyIfExists -Force
```

**Task 7 — Migration note.** Write down, for each server: Arc onboarding (`azcmagent connect`), Azure Update Manager periodic assessment, and a maintenance configuration that mirrors the WSUS rings (pilot week 1, production week 2).

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Sync | `(Get-WsusServer).GetSubscription().GetLastSynchronizationInfo()` | Result Succeeded |
| Targeting mode | `(Get-WsusServer).GetConfiguration().TargetingMode` | Client |
| Groups / clients | `Get-WsusComputer -All \| ft FullDomainName,ComputerTargetGroupIds,LastReportedStatusTime` | SRV-CLN01 and CL01 reporting |
| Client policy | `Get-ItemProperty HKLM:\Software\Policies\Microsoft\Windows\WindowsUpdate` | WUServer, TargetGroup |
| Approvals | `Get-WsusUpdate -Approval Approved \| Measure-Object` | > 0 |
| Backup policy | `Get-WBPolicy` | SystemState, BMR, target E:, 21:00 |
| Backup result | `Get-WBSummary \| fl LastSuccessfulBackupTime,LastBackupResultHR` | today, 0 |
| Versions | `wbadmin get versions -backupTarget:E:` | ≥ 1 version, can recover System State |

## 10. Expected Output

Representative output.

```text
PS C:\> Get-WsusComputer -All | Format-Table FullDomainName, IPAddress, LastReportedStatusTime -AutoSize

FullDomainName              IPAddress   LastReportedStatusTime
--------------              ---------   ----------------------
srv-cln01.corp.example.com  10.0.100.71 01/12/2026 11:42:10
cl01.corp.example.com       10.0.100.50 01/12/2026 11:44:57
dc01.corp.example.com       10.0.100.10 01/12/2026 11:40:03
```

```text
C:\> wbadmin get versions -backupTarget:E:
wbadmin 1.0 - Backup command-line tool
(C) Copyright Microsoft Corporation. All rights reserved.

Backup time: 01/12/2026 21:00
Backup target: Fixed Disk labeled E:
Version identifier: 12/01/2026-21:00
Can recover: Volume(s), File(s), Application(s), Bare Metal Recovery, System State
Snapshot ID: {3f2a9c4e-6b1d-4c8a-9e57-1a2b3c4d5e6f}
```

## 11. Troubleshooting Scenarios

**Fault A — Wrong WSUS port in the GPO (clients do not report)**

- *Break it:* in `WSUS-Workstations` set `WUServer`/`WUStatusServer` to `http://srv-wsus01.corp.example.com:80`.
- *Symptoms:* CL01 never appears in WSUS (or its LastReportedStatusTime stops); Settings → Windows Update shows error **0x8024401C** / **0x80072EFD**; `Get-WindowsUpdateLog` output contains "SOAP Client failed" against port 80.
- *Diagnose:* `Get-ItemProperty HKLM:\Software\Policies\Microsoft\Windows\WindowsUpdate`; `Test-NetConnection srv-wsus01 -Port 80` (fails — the default WSUS site listens on 8530); `gpresult /h` shows the winning GPO.
- *Root cause:* WSUS 2012+ uses 8530/8531, not 80/443, unless installed on the default website.
- *Fix:* correct both URLs to `:8530`, `gpupdate /force`, `UsoClient StartScan`.

**Fault B — Client-side targeting not enabled on the server**

- *Break it:* `$c = (Get-WsusServer).GetConfiguration(); $c.TargetingMode = 'Server'; $c.Save()`.
- *Symptoms:* SRV-CLN01 and CL01 report but sit in *Unassigned Computers*; pilot approvals never reach SRV-CLN01.
- *Diagnose:* `(Get-WsusServer).GetConfiguration().TargetingMode` = Server; client registry has `TargetGroup` correctly.
- *Fix:* set `TargetingMode = 'Client'`, save, `UsoClient StartScan` on clients.

**Fault C — System state backup to a critical volume**

- *Break it:* `wbadmin start systemstatebackup -backupTarget:C: -quiet`.
- *Symptoms:* the operation fails: *"The backup storage location is invalid. You cannot use a volume that is included in the backup as a storage location."* (critical volume check).
- *Root cause:* C: hosts system state components.
- *Fix:* back up to E: (non-critical), or deliberately allow it with `AllowSSBToAnyVolume` = 1 (not recommended).

**Fault D — Backup target is a network share; only one version kept**

- *Symptoms:* after two nights `wbadmin get versions` shows a single version.
- *Fix:* by design; use a dedicated disk/volume or an enterprise/Azure Backup product with retention.

## 12. Final Solution

- SRV-WSUS01: WSUS with WID, content `D:\WSUS`, English only, products Windows Server 2022 + Windows 11, classifications Critical/Security/Definition, client-side targeting, groups `Servers-Pilot`, `Servers-Production`, `Workstations`, automatic approval rule *Auto-Definitions* ([Install-LabWsus.ps1](scripts/Install-LabWsus.ps1)).
- DC01: GPOs `WSUS-Servers` (AUOptions 3, Servers-Pilot) and `WSUS-Workstations` (AUOptions 4, 03:00, Workstations) linked to their OUs ([New-LabWsusGpo.ps1](scripts/New-LabWsusGpo.ps1)); nightly WSB policy (system state + BMR → E:) ([Set-LabServerBackup.ps1](scripts/Set-LabServerBackup.ps1)).
- Migration plan to Azure Update Manager documented per server.

## 13. Lessons Learned

- WSUS is deprecated but supported; operate it well (HTTPS, cleanup, rings) while planning the move to Azure Update Manager/Autopatch.
- Client-side targeting needs **both** the GPO values and the server's targeting mode.
- The WSUS port is 8530/8531; most "clients not reporting" tickets are URL, port, firewall or GPO scope.
- Use a dedicated disk or non-critical volume for system state; network-share targets keep a single version.
- A backup is only proven by a restore — test file and system state recovery regularly.

> **ملاحظة:** إعلان Microsoft في سبتمبر 2024 يعني أن WSUS لن يحصل على ميزات جديدة، لكنه ما زال يعمل ومدعوماً؛ خطط للانتقال إلى Azure Update Manager.

## 14. Cleanup and Reset

The intermediate lab [04-06-02](../win-lab-04-06-02-wsus-rings-and-reporting/README.md) reuses this WSUS server and its first synchronization (which takes a long time) — take a checkpoint `WSUS-Synced` of SRV-WSUS01 before resetting.

1. **Fastest — revert checkpoints** (VMs off): `Restore-VMCheckpoint -VMName DC01, SRV-WSUS01, SRV-CLN01, CL01 -Name Baseline -Confirm:$false`.
2. **GPOs (DC01):** `Remove-GPO -Name WSUS-Servers; Remove-GPO -Name WSUS-Workstations` (removes the links too). On every client run `gpupdate /force`; the policy keys under `HKLM:\Software\Policies\Microsoft\Windows\WindowsUpdate` disappear when the GPO no longer applies — if they remain, delete them and restart the *wuauserv* service.
3. **WSUS (SRV-WSUS01):** remove the approval rule and groups from the console (*Options → Automatic Approvals*, *Computers*), or uninstall the role: `Uninstall-WindowsFeature UpdateServices, UpdateServices-WidDB, UpdateServices-Services -IncludeManagementTools`, restart, then delete `D:\WSUS` and the WID database files in `C:\Windows\WID\Data\SUSDB*.?df`.
4. **Backup (DC01):** remove the schedule with `Remove-WBPolicy -All -Force` (or `wbadmin disable backup -quiet`), delete old versions with `wbadmin delete backup -backupTarget:E: -keepVersions:0 -quiet` if you want the space back, and delete `C:\Restore` and the test file `hosts.bak`.
5. Remove the host NAT only if no other lab uses it: `Remove-NetNat -Name LabNat -Confirm:$false`.
