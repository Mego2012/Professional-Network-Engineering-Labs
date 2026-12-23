# Lab 03-02 — Nested Group Policies, Network Agent Policy and Task Orchestration with Custom Packages and Device Selections

**Scope:** Modern — KSC 15.1 for Windows, KES for Windows 12.x, Network Agent 15.x. Web Console names are used; the MMC console offers the same settings. Option names (especially schedule types) differ slightly between builds — confirm in the help for your version: <https://support.kaspersky.com/KSC/15.1/en-US/>.

| Item | Value |
|---|---|
| Lab ID | `ksc-lab-03-02-nested-policies-and-task-orchestration` |
| Track / Module | Kaspersky — [03 Policies, Tasks and Profiles](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — deeper hierarchy, second application policy and operational task design |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | KSC 15.1 + KES for Windows with a learner-obtained Kaspersky trial licence; a free MSI (for example 7-Zip); Windows Server and Windows 11 evaluations (free); Cisco IOSv — details in section 3 |
| Exam mapping | Kaspersky official KSC administration training — policies and tasks (no public exam code) |
| Validation status | Static review — script reviewed, not executed against a real KSC installation |

## 1. Objective

- Add a third policy level (`Workstations/HQ/Finance`) and predict, then prove, the effective value of each setting from locks and inheritance.
- Show what happens when a child policy turns off *Inherit settings from parent policy* while the parent forces inheritance.
- Create Network Agent policies per group (synchronization interval, network polling by the agent) and see them applied with `klnagchk`.
- Build a custom installation package from an MSI and deploy it with an *Install application remotely* task, including restart behaviour and retry of failed devices.
- Orchestrate tasks: KES update started when the repository receives updates, a scan chained after the update, a run-time window, and a task targeting a **device selection** instead of a group.

## 2. Scenario

CL02 is repurposed from kiosk to Finance. Finance has stricter rules: full
scans every week outside business hours, no possibility to change anything
locally, and agents that report more often so the SOC sees problems quickly.
Finance also needs a file archiver that IT installs centrally — the first
third-party deployment through KSC. Operations complain that scans sometimes
start before the device has fresh databases; they want the scan to start
only after a successful update, and devices with outdated databases fixed
automatically.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Router between segments | Cisco IOSv 15.9 | 1 |
| DC01 | DC and DNS | Windows Server 2022/2025 | 1 |
| KSC01 | Administration Server (Labs 01-01 to 03-01) | Windows Server 2022/2025 Desktop Experience | 1 |
| CL01 | HQ workstation (Network Agent + KES) | Windows 11 Enterprise | 1 |
| CL02 | Finance workstation (Network Agent + KES) | Windows 11 Enterprise | 1 |
| LAB-SW, LAB-CL | Segment switches | Hyper-V private virtual switch | 2 |

Software and licences: KSC 15.1 and KES for Windows from the official Kaspersky
website (where available in your country) with your own **trial licence**; a
freely redistributable MSI such as the 7-Zip x64 MSI from <https://www.7-zip.org/>
copied to `C:\Packages\7zip\` on KSC01; Windows evaluations (free).

## 4. Topology

```mermaid
flowchart TB
    subgraph KSC["KSC01 10.0.100.20 - group and policy tree"]
        ROOT["Managed devices<br/>KES Baseline (locks, force inheritance)<br/>Network Agent policy: sync 15 min"]
        HQ["Workstations/HQ<br/>KES HQ Workstations (inherits)"]
        FIN["Workstations/HQ/Finance<br/>KES Finance (inherits + stricter)<br/>Network Agent policy: sync 5 min"]
        ROOT --> HQ --> FIN
    end
    R1["R1 IOSv Gi0/0 10.0.100.1 | Gi0/1 10.0.10.1"]
    CL01["CL01 10.0.10.51 in Workstations/HQ"]
    CL02["CL02 10.0.10.52 in Workstations/HQ/Finance"]
    KSC ---|"10.0.100.0/24 Gi0/0"| R1
    R1 ---|"10.0.10.0/24 Gi0/1"| CL01
    R1 ---|"10.0.10.0/24 Gi0/1"| CL02
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS | Description |
|---|---|---|---|---|---|
| R1 | GigabitEthernet0/0 | 10.0.100.1/24 | — | — | Server segment |
| R1 | GigabitEthernet0/1 | 10.0.10.1/24 | — | — | Client segment |
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 | DC, DNS |
| KSC01 | Ethernet | 10.0.100.20/24 | 10.0.100.1 | 10.0.100.10 | Administration Server |
| CL01 | Ethernet | 10.0.10.51/24 | 10.0.10.1 | 10.0.100.10 | HQ workstation |
| CL02 | Ethernet | 10.0.10.52/24 | 10.0.10.1 | 10.0.100.10 | Finance workstation |

## 6. VLAN Table

Not applicable — two untagged virtual switches routed by R1 (VLAN 100 SERVERS and VLAN 10 USERS in a physical design).

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | Routing between the segments |
| [scripts/Get-KscTaskEvidence.ps1](scripts/Get-KscTaskEvidence.ps1) | CL01, CL02 | Agent sync interval from klnagchk, installed application, MsiInstaller events, pending reboot |

## 8. Implementation Steps

### Task 1 — Prediction worksheet

Before changing anything, fill this table on paper for CL02 after it moves to
Finance. You will check it in Task 3.

| Setting | KES Baseline (root) | KES HQ Workstations | KES Finance (planned) | Your prediction for CL02 |
|---|---|---|---|---|
| Web Threat Protection | On, locked | inherited | Off (attempt) | ? |
| Virus scan schedule | unlocked | default | Weekly Sat 02:00 | ? |
| Password protection of KES interface | On, locked | inherited | — | ? |
| Device Control → removable drives | not set | not set | Block, locked | ? |

### Task 2 — Finance group and policy

1. Remove the `kiosk` tag from CL02 (Lab 03-01). Create group `Workstations/HQ/Finance`, move CL02 into it.
2. Create the KES for Windows policy `KES Finance` in the Finance group, state **Active**, *Inherit settings from parent policy* = on.
3. In `KES Finance`: Device Control **on**, removable drives **Block**, lock; virus scan schedule weekly Saturday 02:00 (if the schedule is a task setting in your build, do it in Task 5 instead); try to switch Web Threat Protection off and note what the console allows.
4. Experiment: clear *Inherit settings from parent policy* in `KES Finance`. Observe that because `KES Baseline` uses **Force inheritance of settings in child policies**, the option cannot be cleared (or the locked settings stay enforced). Record the exact behaviour of your build. Restore the option.

### Task 3 — Check the effective policy

1. Force synchronization of CL02.
2. Device properties → *Applications → Kaspersky Endpoint Security* → *Policies / Policy profiles*: confirm `KES Finance` is the effective policy. Compare each line of the worksheet.
3. On CL02 open the KES interface: Device Control settings are greyed out (locked); Web Threat Protection is on.

### Task 4 — Network Agent policies

1. At *Managed devices* open (or create) the **Network Agent** policy: *Connectivity / Network* section, synchronization interval 15 minutes; lock it. Keep *Use UDP port* on (port 15000).
2. In the Finance group create a Network Agent policy `NA Finance`, synchronization interval **5 minutes**. If the root lock prevents the change, unlock it at the root (it is a reporting frequency, not a security control) and document the decision.
3. On CL01 and CL02 run:

```powershell
.\Get-KscTaskEvidence.ps1 | Format-List
```

`SyncIntervalMinutes` shows 15 on CL01 and 5 on CL02 once the policies are applied.

### Task 5 — Custom installation package and remote installation

1. *Discovery & deployment → Deployment & assignment → Installation packages → Add → Create an installation package for a specified executable file*: select `C:\Packages\7zip\7z<version>-x64.msi`, command-line parameters `/qn /norestart` (silent MSI install), name `7-Zip x64 (lab)`.
2. *Assets (Devices) → Tasks → Add*: *Kaspersky Security Center* → **Install application remotely**, package `7-Zip x64 (lab)`, target group `Workstations/HQ/Finance`, *Using Network Agent* (the devices are already managed: no admin share or SSH needed), restart: *Do not restart the device*, schedule **Immediately** with *Run missed tasks*.
3. Watch the task results. On CL02:

```powershell
.\Get-KscTaskEvidence.ps1 -ApplicationName '7-Zip*' | Format-List
```

4. Create a second installation task with the same package that targets only CL01 (*Assign task to specific devices*). Shut CL01 down, start the task, then turn CL01 on: the task runs when the device comes back (*Run missed tasks*). Use the *Restart failed* / *Restart the task on failed devices* action for devices whose result is *Failed*.

### Task 6 — Task orchestration

| Task | Type | Target | Schedule |
|---|---|---|---|
| `Update - all workstations` | KES *Update* | Group `Workstations` | **After the Administration Server has retrieved updates** (repository trigger); randomize start |
| `Full scan - Finance` | KES *Virus scan* (full) | Group `Workstations/HQ/Finance` | **Upon completing another task** → `Update - all workstations`, only if it completed successfully (if offered); *Stop the task if it runs longer than* 4 h |
| `Update - outdated databases` | KES *Update* | **Device selection** `Databases older than 3 days` | Every 2 hours |

1. Create the device selection: *Assets (Devices) → Device selections → Add*: condition on anti-virus database release date / databases outdated by more than 3 days (condition names depend on the build).
2. Create the three tasks. For the third task choose *Assign task to a device selection* as the target.
3. Run `Download updates to the Administration Server repository` manually and watch the chain: update task starts, then the Finance full scan starts on CL02 after the update completes.

## 9. Verification

| Command / view (where) | Proves |
|---|---|
| Device properties → KES → *Policies* (KSC01) | CL02 effective policy `KES Finance`; CL01 `KES HQ Workstations` |
| KES interface (CL02) | Device Control locked; Web Threat Protection on |
| `Get-KscTaskEvidence.ps1` (CL01, CL02) | `SyncIntervalMinutes` 15 / 5; 7-Zip installed on CL02; MsiInstaller 1033 with status 0; no pending reboot |
| Task `Install application remotely` → *Results* | CL02 *Completed*; CL01 completed after power-on |
| Task history of `Full scan - Finance` | Start time follows the end of `Update - all workstations` |
| Device selection `Databases older than 3 days` | Lists only devices with stale databases (empty after the update) |

## 10. Expected Output

Representative output; wording differs between versions and languages.

```text
PS C:\Lab> .\Get-KscTaskEvidence.ps1 -ApplicationName '7-Zip*' | Format-List
ComputerName         : CL02
AgentServer          : KSC01.corp.example.com
SyncIntervalMinutes  : 5
InstalledApplication : 7-Zip 24.09 (x64 edition) 24.09.00.0 (installed 20261223)
MsiEvents            : 2026-12-23 10:42 [1033] Windows Installer installed the product. Product Name: 7-Zip 24.09 (x64 edition). ... Installation success or error status: 0.
                       2026-12-23 10:42 [11707] Product: 7-Zip 24.09 (x64 edition) -- Installation completed successfully.
PendingReboot        : none
```

| Worksheet line (CL02) | Effective value |
|---|---|
| Web Threat Protection | On — locked at the root, the Finance policy cannot switch it off |
| Virus scan schedule | Finance value (unlocked at the root) |
| Password protection | On — inherited and locked |
| Removable drives | Block — set and locked in `KES Finance` |

## 11. Troubleshooting Scenarios

### Fault A — Installation task "completed" but the application is missing

- **Break it:** Recreate the package with command-line parameters `/qb` and the *Restart the device* option off, then add an MSI property that the installer does not accept (for example `INSTALLDIR=Z:\NoSuchDrive`).
- **Symptoms:** Task result *Failed* or an MSI error code in the device result; `Get-KscTaskEvidence.ps1` shows `not installed` and an MsiInstaller 1033 with a non-zero status or 11708.
- **Diagnose:** Task results per device (error text includes the installer exit code); MsiInstaller events on CL02; run the same command locally with `msiexec /i <file> /qn /l*v C:\Temp\msi.log` to reproduce.
- **Root cause:** KSC only runs the package; the vendor installer's parameters decide success.
- **Fix:** Use the vendor-documented silent parameters (`/qn /norestart` for MSI), test locally first, recreate the package and restart the task on failed devices.

### Fault B — Finance agents still synchronize every 15 minutes

- **Break it:** Leave the synchronization interval **locked** in the root Network Agent policy before creating `NA Finance`.
- **Symptoms:** `NA Finance` shows 5 minutes in the console, but `SyncIntervalMinutes` on CL02 stays 15.
- **Diagnose:** Open `NA Finance`: the setting is inherited and locked from the parent; the value typed earlier is ignored (or cannot be saved).
- **Root cause:** Locked settings of a parent policy override child policies of the same application.
- **Fix:** Unlock the setting at the root (documented decision), set it in `NA Finance`, force synchronization.

### Fault C — Chained scan never starts

- **Break it:** Point the `Full scan - Finance` trigger to a task that targets a different group (for example an update task for `Workstations/HQ` only, excluding the Finance subgroup scope), or to a task that fails.
- **Symptoms:** The update runs, the scan never starts on CL02.
- **Diagnose:** Scan task properties → *Schedule*: source task and the "only if successful" condition; source task results for CL02.
- **Root cause:** The chained trigger fires per device only when the source task completed on that device (with the configured result).
- **Fix:** Chain to a task that includes the Finance devices, or use a fixed schedule with a time window.

## 12. Final Solution

- Policy tree: `KES Baseline` (root, locks, force inheritance) → `KES HQ Workstations` → `KES Finance` (Device Control block, locked; weekly scan). Network Agent policies: root 15 minutes, Finance 5 minutes.
- Custom package `7-Zip x64 (lab)` deployed to Finance with an *Install application remotely* task via Network Agent, missed runs enabled.
- Tasks: repository-triggered KES update for `Workstations`, Finance full scan chained after the update with a 4-hour limit, and an every-2-hours update for the device selection `Databases older than 3 days`.
- R1 routes the segments ([R1.cfg](configs/final/R1.cfg)).

## 13. Lessons Learned

- Predict effective settings before you open the device properties. Locks flow down; unlocked settings can be overridden at each level.
- Every application has its own policy chain: a KES policy does not configure Network Agent.
- KSC is a reliable delivery mechanism for third-party installers, not a packaging tool: test silent parameters locally.
- Event-driven schedules (after repository update, after another task) avoid scanning with stale databases; device selections let tasks fix exceptions automatically.

## 14. Cleanup and Reset

1. Revert KSC01, CL01 and CL02 to the `ksc-lab-03-01-final` checkpoint (or the pre-lab checkpoint).
2. Without checkpoints: delete the tasks `Update - all workstations`, `Full scan - Finance`, `Update - outdated databases` and both 7-Zip installation tasks; delete the device selection and the package `7-Zip x64 (lab)`; uninstall 7-Zip from CL02 (*Uninstall application remotely* or `msiexec /x`).
3. Delete `KES Finance` and `NA Finance`, move CL02 back to `Workstations/HQ` and delete the Finance group; restore the root Network Agent policy (policy *Revision history → Roll back*).
4. Re-add the `kiosk` tag to CL02 if you continue with Lab 03-03, which starts from the Lab 03-01 state.
