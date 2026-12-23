# Lab 05-03 — Update and Patch Distribution Troubleshooting: Full Repository Disk, Task Scope, Unapproved Updates and a Competing WSUS GPO

**Scope:** Modern — KSC 15.1 for Windows, KES for Windows 12.x, Windows 11 clients. Builds on the design of [Lab 05-01](../ksc-lab-05-01-update-repository-and-patching/README.md). Task and section names follow the KSC 15.1 Web Console; confirm them for your build: <https://support.kaspersky.com/KSC/15.1/en-US/>.

| Item | Value |
|---|---|
| Lab ID | `ksc-lab-05-03-update-and-patch-troubleshooting` |
| Track / Module | Kaspersky — [05 Updates, Vulnerabilities and Patches](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — four faults along the update and patch chain plus early-warning design |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | KSC 15.1 + KES for Windows with a learner-obtained Kaspersky trial licence (Vulnerability and Patch Management tier); Internet access through NAT; Windows Server and Windows 11 evaluations (free); Cisco IOSv — details in section 3 |
| Exam mapping | Kaspersky official KSC administration training — updates, tasks, patch management (no public exam code) |
| Validation status | Static review — scripts reviewed, not executed against a real KSC installation |

## 1. Objective

- Draw the update chain (Kaspersky servers → repository → distribution point → KES update task → client) and the patch chain (vulnerability scan → approval → install task → Windows Update Agent → reboot), and test each link.
- Diagnose four faults from task results, events and device-side evidence: repository disk full, KES update task scope, unapproved updates, and a WSUS GPO competing with KSC.
- Fix each with the smallest change and explain the design rule that prevents it.
- Build early warning: a device selection for outdated databases, a notification for failed download tasks, and a scheduled report.

## 2. Scenario

Two weeks after the Lab 05-01 rollout the SOC dashboard shows red: CL02 (the
distribution point) has databases six days old, the last repository download
failed, and the monthly patch task reports *Completed* on the pilot device
although nothing was installed. In the same period the AD team restored an old
GPO backup "to fix printer settings". You get the incident and must restore
updates and patching today and prevent a repeat.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Router, PAT to the Internet | Cisco IOSv 15.9 | 1 |
| NAT1 | Internet access | GNS3 NAT cloud (or hypervisor NAT switch) | 1 |
| DC01 | DC, DNS with forwarders, GPOs | Windows Server 2022/2025 | 1 |
| KSC01 | Administration Server, repository on `D:\KLSHARE` | Windows Server 2022/2025 Desktop Experience | 1 |
| CL01 | Pilot patch client (`Workstations/Pilot`) | Windows 11 Enterprise | 1 |
| CL02 | Distribution point | Windows 11 Enterprise | 1 |
| LAB-SW, LAB-CL | Segment switches | Hyper-V private virtual switch | 2 |

Software and licences: as Lab 05-01 — KSC 15.1, KES for Windows from the
official Kaspersky website (where available), your own **trial licence** with
the Vulnerability and Patch Management tier, Windows evaluations (free),
Internet access through NAT. The repository drive `D:` of KSC01 should be small
(for example 60 GB) so the disk fault can be produced quickly.

## 4. Topology

```mermaid
flowchart LR
    NAT1(("NAT1 Internet<br/>Kaspersky update servers<br/>Microsoft Update"))
    subgraph SRV["LAB-SW servers 10.0.100.0/24"]
        DC01["DC01 10.0.100.10<br/>GPO: LAB-FAULT Legacy WSUS"]
        KSC01["KSC01 10.0.100.20<br/>repository D:\KLSHARE"]
    end
    R1["R1 IOSv<br/>Gi0/0 10.0.100.1 | Gi0/1 10.0.10.1<br/>Gi0/2 DHCP NAT outside"]
    subgraph CLI["LAB-CL clients 10.0.10.0/24"]
        CL01["CL01 .51 pilot"]
        CL02["CL02 .52 distribution point"]
    end
    SRV ---|"Gi0/0"| R1
    R1 ---|"Gi0/1"| CLI
    R1 ---|"Gi0/2"| NAT1
    KSC01 -. "1 download task" .-> NAT1
    CL02 -. "2 DP sync TCP 13000" .-> KSC01
    CL01 -. "3 update task from DP" .-> CL02
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| R1 | GigabitEthernet0/0 | 10.0.100.1/24 | — | — | Servers, NAT inside |
| R1 | GigabitEthernet0/1 | 10.0.10.1/24 | — | — | Clients, NAT inside |
| R1 | GigabitEthernet0/2 | DHCP from NAT1 | DHCP default route | — | NAT outside |
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 | DC, DNS, GPOs |
| KSC01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10 | Administration Server |
| CL01 | Ethernet | 10.0.10.51/24 | 10.0.10.1 | 10.0.100.10 | Pilot client |
| CL02 | Ethernet | 10.0.10.52/24 | 10.0.10.1 | 10.0.100.10 | Distribution point |

## 6. VLAN Table

Not applicable — two untagged virtual switches routed by R1 (VLAN 100 SERVERS and VLAN 10 USERS in a physical design).

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | Routing and PAT (same design as Lab 05-01) |
| [scripts/Invoke-KscUpdateFault.ps1](scripts/Invoke-KscUpdateFault.ps1) | KSC01 (`DiskFull`), DC01 (`WsusGpo`) | Injects/restores the server-side faults (`-WhatIf`) |
| [scripts/Get-KscPatchReadiness.ps1](scripts/Get-KscPatchReadiness.ps1) | CL01, CL02 | Services, AV up-to-date hint, Windows Update policy values and WSUS reachability, pending reboot, free space, recent hotfixes |

## 8. Implementation Steps

### Task 1 — Healthy baseline

1. Start from the `ksc-lab-05-01-final` state: download task, KES update task, DP CL02, pilot patch task.
2. Record evidence: repository last update time (Administration Server properties / *Repositories → Updates*), result of *Download updates to the Administration Server repository*, the update task's device list, and on CL01/CL02:

```powershell
.\Get-KscPatchReadiness.ps1 | Format-List
```

3. Checkpoint all VMs as `updates-healthy`.

### Task 2 — Inject the faults (instructor, or before reading section 11)

| # | Where | Injection |
|---|---|---|
| F1 | KSC01 | `.\Invoke-KscUpdateFault.ps1 -Fault DiskFull -LeaveFreeGB 1`, then run the download task |
| F2 | KSC console | Edit the KES *Update* task: change its scope from `Managed devices` to `Workstations/Pilot` only (CL02 is not in it) |
| F3 | KSC console | Revoke approval of the updates approved in Lab 05-01 (set them to *Undefined*) and keep the patch task on *approved updates only*; publish a new cumulative update approval need by running *Find vulnerabilities and required updates* |
| F4 | DC01 | `.\Invoke-KscUpdateFault.ps1 -Fault WsusGpo`, then `gpupdate /force` on CL01 and CL02 |

### Task 3 — Walk the update chain

1. **Repository:** download task results and events on KSC01; free space of `D:` (`Get-Volume D`).
2. **Distribution point:** CL02 repository state (DP properties) and its own database date.
3. **Task scope:** the KES *Update* task → *Assignment / Devices*: is every device that should update in scope?
4. **Client:** `Get-KscPatchReadiness.ps1` (`AntiVirus ... upToDate=False` is a hint; confirm the database date in KSC).

Write for each link: OK / broken, evidence, fix.

### Task 4 — Walk the patch chain

1. *Software updates* list: approval state of the updates the pilot needs.
2. Patch task settings: *Install approved updates only*? severity filter? reboot behaviour?
3. Client: `Get-KscPatchReadiness.ps1` → `WUServer`, `UseWUServer`, `WUServerReachable`, `PendingReboot`; `gpresult /r /scope computer` lists the GPO that sets them.

### Task 5 — Fix and confirm

Apply the fixes (section 11), then:

1. Run the download task, wait for the DP to synchronize, run the *Update* task for `Managed devices`.
2. Run *Find vulnerabilities and required updates*, approve the required updates for the pilot, run the patch task on `Workstations/Pilot`, allow the reboot.
3. Rerun `Get-KscPatchReadiness.ps1` on both clients and compare with the Task 1 baseline.

### Task 6 — Early warning

1. Device selection `KES databases older than 2 days` (condition on database release date) and add a dashboard widget or event-based notification for it.
2. Notification on *Task failed* for the download task (Administration Server properties → *Notification* / task notification settings → email or *run executable*), and a threshold on disk space for the server drive in your monitoring (the `Test-KscServerHealth.ps1` script from Lab 06-01 checks disks).
3. Scheduled weekly report: *Report on usage of anti-virus databases* (or *Report on versions of anti-virus databases*) and *Report on software updates*.

## 9. Verification

| Command / view (where) | Proves |
|---|---|
| Download task results; repository last update (KSC01) | Repository downloads again; `D:` has free space |
| DP properties (CL02) | DP repository current |
| KES *Update* task device list | Scope `Managed devices` includes CL01 and CL02 |
| `Get-KscPatchReadiness.ps1` (CL01, CL02) | `upToDate=True` hint; no `WUServer`/`UseWUServer` from the lab GPO; no pending reboot after the patch round |
| Patch task results (`Workstations/Pilot`) | Approved updates installed on CL01; `Get-HotFix` lists them |
| Device selection `KES databases older than 2 days` | Empty after the fix |
| `gpresult /r /scope computer` (CL01) | `LAB-FAULT Legacy WSUS` no longer applied |

## 10. Expected Output

Representative output during the faults; names and numbers vary.

```text
PS C:\Lab> .\Get-KscPatchReadiness.ps1 | Format-List      # CL02 with F2 and F4 active
ComputerName      : CL02
Service_klnagent  : Running (Automatic)
Service_avp       : Running (Automatic)
Service_wuauserv  : Running (Manual)
AntiVirus         : Kaspersky Endpoint Security for Windows [enabled=True, upToDate=False]
WUServer          : http://wsus.corp.example.com:8530
UseWUServer       : 1
NoAutoUpdate      :
WUServerReachable : False
PendingReboot     : none
SystemDriveFreeGB : 38.7
RecentHotfixes    : KB50xxxxx 2026-12-02, ...
```

```text
PS C:\Lab> Get-Volume -DriveLetter D      # KSC01 with F1 active
DriveLetter FriendlyName FileSystemType DriveType HealthStatus OperationalStatus SizeRemaining  Size
----------- ------------ -------------- --------- ------------ ----------------- -------------  ----
D           Data         NTFS           Fixed     Healthy      OK                   1023.9 MB 59.98 GB
```

## 11. Troubleshooting Scenarios

### F1 — Repository download fails: disk full

- **Symptoms:** *Download updates to the Administration Server repository* fails; repository date frozen; all clients age together.
- **Diagnose:** Task result / event text mentions disk space or write errors; `Get-Volume D` shows ~1 GB free; `Get-ChildItem D:\ -File | Sort-Object Length -Descending | Select-Object -First 5` finds the placeholder.
- **Root cause:** The shared folder drive has no space for new updates (in production: old installation packages, backups written to the same drive, uncleaned retired packages).
- **Fix:** `.\Invoke-KscUpdateFault.ps1 -Fault DiskFull -Restore`; rerun the download task. Monitor free space on the shared-folder drive and keep backups elsewhere.

### F2 — DP and other devices not updated: task scope

- **Symptoms:** CL01 (Pilot) is current, CL02 is outdated — and so are all other devices the DP serves, because the DP's own KES is outdated even though its repository may be current.
- **Diagnose:** *Update* task → devices: only `Workstations/Pilot`; device selection of outdated databases lists everything outside Pilot.
- **Root cause:** Task scope narrowed during a pilot and never restored.
- **Fix:** Scope the update task to `Managed devices` (or create per-group tasks deliberately). Review task scopes after every pilot.

### F3 — Patch task "completed" but nothing installed: approval

- **Symptoms:** Patch task status *Completed* on CL01; `RecentHotfixes` unchanged; vulnerabilities still open.
- **Diagnose:** Patch task settings: *Install approved updates only*; *Software updates* list: required updates *Undefined*.
- **Root cause:** Nothing approved → nothing to install; the task did exactly what it was told.
- **Fix:** Approve the updates for the pilot (or create an approval rule for Critical updates after a test period); rerun. Watch the task's per-device details, not only its status.

### F4 — Competing Windows Update source: leftover WSUS GPO

- **Symptoms:** Windows updates fail or never download on clients; `WUServer` points to a host that does not exist; KSC patch installation reports Windows Update errors.
- **Diagnose:** `Get-KscPatchReadiness.ps1` → `WUServer`, `UseWUServer 1`, `WUServerReachable False`; `gpresult` names `LAB-FAULT Legacy WSUS`.
- **Root cause:** Two systems claim Windows Update ownership (see Lab 05-01 Task 7). The GPO forces clients to a dead WSUS.
- **Fix:** `.\Invoke-KscUpdateFault.ps1 -Fault WsusGpo -Restore` on DC01, `gpupdate /force` on clients, `Restart-Service wuauserv`; document the single owner of Windows Update.

## 12. Final Solution

- Repository drive with free space and monitoring; download task succeeding every hour.
- KES *Update* task scoped to `Managed devices`; DP CL02 and all clients current.
- Required updates approved for the pilot; the patch task installs them with a controlled reboot.
- No WSUS GPO for KSC-managed devices; KSC is the documented owner of Windows Update.
- Early warning: device selection `KES databases older than 2 days`, failure notification on the download task, weekly database and update reports.
- R1 as in Lab 05-01 ([R1.cfg](configs/final/R1.cfg)).

## 13. Lessons Learned

- Troubleshoot updates as a chain; a single broken link (disk, scope, approval, policy) looks like "KSC does not update".
- "Completed" is not "installed": read per-device task details.
- Pilot scopes and temporary GPOs are the most common long-term faults; review them on a schedule.
- One owner per function (Windows Update: KSC **or** WSUS/WUfB).
- Build detection for the failure you just fixed: selections, notifications, reports.

## 14. Cleanup and Reset

1. Revert all VMs to `updates-healthy`, or restore manually: `.\Invoke-KscUpdateFault.ps1 -Fault DiskFull -Restore` on KSC01 and `.\Invoke-KscUpdateFault.ps1 -Fault WsusGpo -Restore` on DC01, then `gpupdate /force` on the clients.
2. Restore the update task scope and update approvals as in Lab 05-01.
3. Delete the device selection, notification and scheduled reports created in Task 6 if you do not keep them.
4. Updates installed on CL01 stay installed; revert CL01's checkpoint to remove them.
