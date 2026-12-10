# Lab 04-06-03 — Recovery Drill and WSUS Client Repair: Bare-Metal Restore and Clients Not Reporting

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-06-03-bmr-recovery-and-wsus-client-repair` |
| Track / Module | Windows Server — [04-06 Backup and WSUS](../../README.md) |
| Level | Advanced (lab.yaml `level: advanced`) — disaster-recovery drill plus multi-fault troubleshooting |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2022/2025 evaluation (free) + its ISO for Windows RE; Windows 11 Enterprise evaluation (free); WSUS from [Lab 04-06](../win-lab-04-06-wsus-and-backup/README.md); not CML-Free compatible (Windows images) |
| Exam mapping | Modern: AZ-802 7.2.c troubleshoot Windows Update, 7.2.b name resolution, 7.2.a connectivity, 7.1.e event logs — confirm on learn.microsoft.com; Legacy: MCSA 70-740 "Maintain server installations" |
| Scope | Modern — Windows Server 2022/2025 (WSUS deprecated September 2024, still supported) |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Take a bare-metal recovery (BMR) backup of a member server to a network share and prove it is restorable.
- Simulate total loss of the OS disk and rebuild the server from Windows RE (*System Image Recovery*) onto a blank disk; measure RTO.
- Restore individual files from the same backup and verify domain membership after recovery.
- Troubleshoot WSUS clients that stop reporting, with five simultaneous causes across client, network/name resolution and server.
- Use the Windows Update client event log, `Get-WindowsUpdateLog`, policy registry and a layered health check as evidence.
- Repair cloned clients (duplicate `SusClientId`) with the documented client reset.

## 2. Scenario

Two incidents land on the same Monday. (1) SRV-APP01's OS disk is corrupted after a storage fault; the business wants
the server back with the same name, IP and domain trust, and the CIO wants to know the real recovery time.
(2) The WSUS compliance report shows SRV-APP01 and CL01 "not reported for 7 days" and one other client keeps
appearing and disappearing in the console. A colleague also "hardened" SRV-WSUS01 last week. Restore the server, then
find every reason the clients do not report.

## 3. Required Devices

| Device | Role | Image | Disks | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS, share `BMR` on E: | Windows Server 2022/2025 (evaluation) | OS + 100 GB E: | 1 |
| SRV-WSUS01 | WSUS (WID) | Windows Server 2022/2025 | OS + 150 GB D: | 1 |
| SRV-APP01 | Member server to recover; WSUS client in Servers-Pilot | Windows Server 2022/2025 gen 2 | OS 60 GB (replaced by a blank 60 GB disk in Part A) | 1 |
| CL01 | WSUS client in Workstations | Windows 11 Enterprise (evaluation) | OS | 1 |
| LAB-NAT | Internal switch + host NAT | Hyper-V internal switch + `New-NetNat` | — | 1 |

Five nodes; no nested virtualization. The Windows Server ISO must be attachable to SRV-APP01 to boot Windows RE.
Join SRV-APP01 to the domain in `OU=Servers` so it receives `WSUS-Servers` (Servers-Pilot) from Lab 04-06. Take a checkpoint
**`Before-Faults`** of all VMs once SRV-APP01 and CL01 report to WSUS.

## 4. Topology

```mermaid
flowchart LR
    subgraph LAN["LAB-NAT 10.0.100.0/24"]
        DC01["DC01 10.0.100.10<br/>DNS corp.example.com<br/>\\\\DC01\\BMR (E:)"]
        WSUS["SRV-WSUS01 10.0.100.80<br/>IIS WsusPool, TCP 8530"]
        APP["SRV-APP01 10.0.100.73<br/>BMR source / restore target<br/>Servers-Pilot"]
        CL01["CL01 10.0.100.50<br/>Workstations"]
    end
    APP -- "SMB 445: BMR backup / WinRE restore" --> DC01
    APP -- "HTTP 8530 scan/report" --> WSUS
    CL01 -- "HTTP 8530 scan/report" --> WSUS
    CL01 -- "DNS 53" --> DC01
    WSUS -- "HTTPS sync (host NAT)" --> MU["Microsoft Update"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| SRV-WSUS01 | Ethernet | 10.0.100.80/24 | 10.0.100.1 | 10.0.100.10 |
| SRV-APP01 | Ethernet | 10.0.100.73/24 | 10.0.100.1 | 10.0.100.10 |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.1 | 10.0.100.10 |
| Windows RE on SRV-APP01 (temporary) | Ethernet | 10.0.100.73/24 (set with `netsh` if DHCP is absent) | — | 10.0.100.10 |
| (fault) bogus WSUS address | — | 10.0.100.88 (unused) | — | — |

## 6. VLAN Table

Not applicable — one untagged subnet on an internal switch with Windows NAT (as in [Lab 04-06](../win-lab-04-06-wsus-and-backup/README.md#6-vlan-table)); all faults are host, name-resolution or service faults, not Layer 2 faults.

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [Invoke-LabPrePatchBackup.ps1](../win-lab-04-06-02-wsus-rings-and-reporting/scripts/Invoke-LabPrePatchBackup.ps1) (reused from Lab 04-06-02) | SRV-APP01 | One-time BMR + system state backup to `\\dc01.corp.example.com\BMR` (credential via `Get-Credential`) |
| [scripts/Invoke-LabWsusClientFault.ps1](scripts/Invoke-LabWsusClientFault.ps1) | CL01, SRV-APP01, SRV-WSUS01 | Fault injection (instructor) |
| [scripts/Test-LabWsusClientHealth.ps1](scripts/Test-LabWsusClientHealth.ps1) | Each client | Read-only layered health check (policy, DNS vs effective resolution, TCP/HTTP, services, identity, events) |
| [scripts/Reset-LabWsusClient.ps1](scripts/Reset-LabWsusClient.ps1) | Affected client | Client identity/cache reset and rescan |

## 8. Implementation Steps

### Part A — Bare-metal recovery drill

**Task 1 — Backup share (DC01).** `New-Item E:\BMR -ItemType Directory; New-SmbShare -Name BMR -Path E:\BMR -ChangeAccess 'CORP\Domain Admins'` and grant the backup account Modify on `E:\BMR`.

**Task 2 — Marker data and backup (SRV-APP01).** Create `C:\AppData\marker.txt` with the current time, then:

```powershell
..\..\win-lab-04-06-02-wsus-rings-and-reporting\scripts\Invoke-LabPrePatchBackup.ps1 -NetworkPath \\dc01.corp.example.com\BMR -WhatIf
..\..\win-lab-04-06-02-wsus-rings-and-reporting\scripts\Invoke-LabPrePatchBackup.ps1 -NetworkPath \\dc01.corp.example.com\BMR
wbadmin get versions -backupTarget:\\dc01.corp.example.com\BMR
```

Note the version identifier and that the version lists *Bare Metal Recovery* and *System State* as recoverable items.

**Task 3 — File-level restore.** Delete `C:\AppData\marker.txt`, then restore it to an alternate location:

```powershell
$target = New-WBBackupTarget -NetworkPath \\dc01.corp.example.com\BMR -Credential (Get-Credential)
$set = Get-WBBackupSet -BackupTarget $target | Sort-Object BackupTime | Select-Object -Last 1
Start-WBFileRecovery -BackupSet $set -SourceFilePathName C:\AppData\marker.txt -TargetPath C:\Restore -Option CreateCopyIfExists -Force
```

**Task 4 — Simulate disk loss (lab host).** Record the start time (RTO clock starts). Shut down SRV-APP01, detach its OS disk and attach a blank one:

```powershell
Stop-VM SRV-APP01 -TurnOff -Force
$os = Get-VMHardDiskDrive -VMName SRV-APP01 | Select-Object -First 1
Remove-VMHardDiskDrive -VMHardDiskDrive $os                     # keep the old VHDX file for the post-mortem
New-VHD -Path D:\VMs\SRV-APP01-new.vhdx -SizeBytes 60GB -Dynamic
Add-VMHardDiskDrive -VMName SRV-APP01 -Path D:\VMs\SRV-APP01-new.vhdx
Add-VMDvdDrive -VMName SRV-APP01 -Path D:\ISO\WindowsServer.iso
Set-VMFirmware -VMName SRV-APP01 -FirstBootDevice (Get-VMDvdDrive -VMName SRV-APP01)
Start-VM SRV-APP01
```

**Task 5 — Restore from Windows RE (SRV-APP01 console).** Boot the ISO → *Next* → *Repair your computer* → *Troubleshoot* → *System Image Recovery*.
The wizard searches local disks first; choose *Select a system image* → *Advanced* → *Search for a system image on the network*, enter
`\\10.0.100.10\BMR` (use the IP — DNS may not be available in WinRE) and the backup account credential. If WinRE has no IP, open
*Command Prompt* and run `wpeutil InitializeNetwork` / `netsh interface ipv4 set address "Ethernet" static 10.0.100.73 255.255.255.0 10.0.100.1`.
Select the version from Task 2, tick *Format and repartition disks*, finish, and let the VM restart. Detach the ISO.

**Task 6 — Validate the recovery.** Stop the RTO clock when you can log on. Check: `Test-ComputerSecureChannel` (True — the computer password in the backup must still be valid; machine passwords change every 30 days by default, so restore within that window or reset with `Test-ComputerSecureChannel -Repair -Credential (Get-Credential)`), `C:\AppData\marker.txt` content, IP configuration, and `Get-WBSummary`.

### Part B — WSUS clients not reporting (multi-fault)

**Task 7 — Baseline.** On SRV-APP01 and CL01 run `.\Test-LabWsusClientHealth.ps1` (all PASS) and save the output. On CL01 read its client ID:
`(Get-ItemProperty HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate).SusClientId`.

**Task 8 — Inject faults (instructor).**

```powershell
# CL01
.\Invoke-LabWsusClientFault.ps1 -Fault HostsOverride -Confirm:$false
# SRV-APP01
.\Invoke-LabWsusClientFault.ps1 -Fault DuplicateId -SusClientId '<CL01 SusClientId>' -Confirm:$false
.\Invoke-LabWsusClientFault.ps1 -Fault ServiceDisabled -Confirm:$false
# SRV-WSUS01
.\Invoke-LabWsusClientFault.ps1 -Fault AppPoolStopped -Confirm:$false
.\Invoke-LabWsusClientFault.ps1 -Fault FirewallBlock -Confirm:$false
```

**Task 9 — Investigate (learner).** Work client by client and layer by layer, re-running the health check after each fix:

1. *Symptom* — console/`Get-WsusComputer -All | ft FullDomainName, LastReportedStatusTime`; client *Settings → Windows Update* error code.
2. *Policy* — `Get-ItemProperty HKLM:\Software\Policies\Microsoft\Windows\WindowsUpdate`, `gpresult /r`.
3. *Name resolution* — `Resolve-DnsName srv-wsus01.corp.example.com -DnsOnly` vs `Test-NetConnection srv-wsus01.corp.example.com -Port 8530` (which IP was used?) and `Get-Content C:\Windows\System32\drivers\etc\hosts`.
4. *Transport* — `Test-NetConnection <ip> -Port 8530`; on the server `Get-NetFirewallRule -Direction Inbound -Action Block -Enabled True`.
5. *Server application* — `Invoke-WebRequest http://srv-wsus01.corp.example.com:8530/ClientWebService/client.asmx -UseBasicParsing` (503 = pool stopped); `Get-WebAppPoolState WsusPool`; Application log WAS events.
6. *Client service and identity* — `Get-Service wuauserv`; SusClientId on each client; `Get-WindowsUpdateLog` (look for *SOAP*, *0x8024401F*, *0x80072EE2*/*0x80072EFD*).

**Task 10 — Fix and prove.** Apply the fixes from section 11, run `.\Reset-LabWsusClient.ps1` on SRV-APP01, then `UsoClient StartScan` on both clients. Both must appear with a fresh `LastReportedStatusTime` and distinct IDs.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Backup version | `wbadmin get versions -backupTarget:\\dc01.corp.example.com\BMR` | Version with Bare Metal Recovery and System State |
| Recovered server | `Test-ComputerSecureChannel`; `Get-Content C:\AppData\marker.txt` | True; marker from before the backup |
| RTO | Start/stop times from Tasks 4–6 | Documented (typically 20–45 min in a lab) |
| Client health | `.\Test-LabWsusClientHealth.ps1` on SRV-APP01 and CL01 | All PASS |
| Server | `Get-WebAppPoolState WsusPool`; `(Get-ItemProperty IIS:\AppPools\WsusPool).autoStart` | Started; True |
| Identity | SusClientId on SRV-APP01 vs CL01 | Different GUIDs |
| Reporting | `Get-WsusComputer -All \| ft FullDomainName, LastReportedStatusTime` | Both clients, recent time |

## 10. Expected Output

Representative output during the fault phase on CL01:

```text
PS C:\> .\Test-LabWsusClientHealth.ps1
PASS  Policy                 WUServer=http://srv-wsus01.corp.example.com:8530 TargetGroup=Workstations UseWUServer=1
FAIL  Name resolution        DNS=10.0.100.80 effective=10.0.100.88 (mismatch = hosts file/cache)
FAIL  TCP                    srv-wsus01.corp.example.com:8530
FAIL  HTTP                   client.asmx -> Unable to connect to the remote server
PASS  Service wuauserv       StartType=Manual Status=Running
PASS  Service BITS           StartType=Manual Status=Running
PASS  SusClientId            7c3e9f0a-1b2d-4c5e-8f90-0a1b2c3d4e5f (must be unique per computer)
FAIL  Update client errors   3 error event(s) in 24 h
```

After fixing the hosts file, CL01 reaches the server but gets HTTP 503 until the pool is started:

```text
FAIL  HTTP                   client.asmx -> The remote server returned an error: (503) Server Unavailable.
```

```text
C:\> wbadmin get versions -backupTarget:\\dc01.corp.example.com\BMR
Backup time: 10/12/2026 14:05
Backup target: Network Share labeled \\dc01.corp.example.com\BMR
Version identifier: 12/10/2026-13:05
Can recover: Volume(s), File(s), Application(s), Bare Metal Recovery, System State
```

## 11. Troubleshooting Scenarios

**Fault 1 — hosts file override on CL01 (name resolution)**

- *Symptoms:* CL01 not reporting; error 0x80072EE2/0x80072EFD; DNS on DC01 is correct.
- *Diagnose:* `Resolve-DnsName -DnsOnly` returns 10.0.100.80 but the effective address is 10.0.100.88; `Get-DnsClientCache` shows the hosts entry; hosts file contains the line.
- *Root cause:* the hosts file is consulted before DNS.
- *Fix:* remove the line, `Clear-DnsClientCache`.

**Fault 2 — Windows Update service disabled on SRV-APP01**

- *Symptoms:* no scans, *Settings → Windows Update* shows an error or "Some settings are managed by your organization" without progress; no new operational events.
- *Diagnose:* `Get-Service wuauserv` → Disabled/Stopped.
- *Fix:* `Set-Service wuauserv -StartupType Manual` (trigger-start is the default), `Start-Service wuauserv`.

**Fault 3 — Duplicate SusClientId (cloned client)**

- *Symptoms:* SRV-APP01 and CL01 replace each other in the console — only one is listed at a time, with the name of whichever reported last.
- *Diagnose:* same `SusClientId` on both machines; WSUS keys computers by this ID, not by name.
- *Root cause:* a VM cloned without Sysprep (simulated here by copying the value).
- *Fix:* `Reset-LabWsusClient.ps1` on one client (deletes SusClientId/SusClientIdValidation/PingID/AccountDomainSid, restarts services, scans). Prevention: always Sysprep templates.

**Fault 4 — WsusPool stopped on SRV-WSUS01**

- *Symptoms:* all clients fail with 0x8024401F (HTTP 503); the WSUS console may fail to connect.
- *Diagnose:* `Get-WebAppPoolState WsusPool` → Stopped; `autoStart` False; System/Application log WAS events (e.g. 5002/5117 when a pool is disabled due to failures).
- *Fix:* `Set-ItemProperty IIS:\AppPools\WsusPool -Name autoStart -Value $true; Start-WebAppPool WsusPool`; review private memory limit and queue length (Lab 04-06-02 Task 7).

**Fault 5 — Inbound block rule for TCP 8530**

- *Symptoms:* after fixes 1 and 4, TCP 8530 still fails from every client while ping and RDP work.
- *Diagnose:* `Get-NetFirewallRule -Direction Inbound -Action Block -Enabled True | Get-NetFirewallPortFilter` on SRV-WSUS01 shows 8530.
- *Fix:* `Remove-NetFirewallRule -DisplayName 'Legacy web block 8530'` (block rules override the WSUS allow rule).

**Fault 6 (Part A) — WinRE cannot see the backup share**

- *Symptoms:* *"No network connectivity"* or the share path is rejected in the System Image Recovery wizard.
- *Diagnose:* WinRE command prompt: `ipconfig`, `ping 10.0.100.10`, `net use \\10.0.100.10\BMR /user:CORP\<account>`.
- *Fix:* `wpeutil InitializeNetwork`, set a static IP with `netsh`, use the IP instead of the FQDN; for gen 2 VMs make sure the VM has a synthetic network adapter (supported by WinRE).

## 12. Final Solution

- Part A: SRV-APP01 restored from version `<id>` on `\\dc01.corp.example.com\BMR` onto a new 60 GB disk; secure channel OK; marker file present; RTO documented; old VHDX kept for analysis.
- Part B: hosts entry removed (CL01); wuauserv Manual + running and new SusClientId (SRV-APP01, [Reset-LabWsusClient.ps1](scripts/Reset-LabWsusClient.ps1)); WsusPool started with AutoStart and block rule removed (SRV-WSUS01). [Test-LabWsusClientHealth.ps1](scripts/Test-LabWsusClientHealth.ps1) PASS on both clients; both report to WSUS.

## 13. Lessons Learned

- A BMR backup is only proven when you have restored it onto empty hardware; measure RTO, do not estimate it.
- Restores must respect the machine-account password age; keep backups younger than the password change interval or plan a secure-channel repair.
- WinRE networking is minimal — use IPs, know `wpeutil` and `netsh`, and keep the backup credential available offline.
- "Client not reporting" is a layered problem: policy → name resolution → TCP → IIS/WSUS → client service → client identity.
- Compare DNS answers with the effective address; hosts files and caches lie quietly.
- WSUS identifies clients by SusClientId — cloning without Sysprep makes machines overwrite each other.
- Keep the WSUS app pool healthy (AutoStart, memory limit, queue length); a stopped pool breaks every client at once.

## 14. Cleanup and Reset

1. **Fastest:** revert all VMs to `Before-Faults` (VMs off): `Restore-VMCheckpoint -VMName DC01, SRV-WSUS01, SRV-APP01, CL01 -Name Before-Faults -Confirm:$false`.
   Because Part A replaced SRV-APP01's disk, also remove the extra disk/ISO if they are still attached after the revert
   (`Get-VMDvdDrive -VMName SRV-APP01 | Remove-VMDvdDrive`) and delete `D:\VMs\SRV-APP01-new.vhdx` if no longer used.
2. **Manual reset of Part B:** apply the fixes in section 11 (they are the reset).
3. **Backup data:** on DC01 `Remove-SmbShare -Name BMR -Force` and delete `E:\BMR`; on SRV-APP01 delete `C:\Restore` and `C:\AppData`.
4. Delete `C:\Windows\SoftwareDistribution.old` on SRV-APP01 after the client has reported successfully.
