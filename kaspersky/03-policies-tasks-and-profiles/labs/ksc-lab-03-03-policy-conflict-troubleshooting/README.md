# Lab 03-03 — Policy Conflict Hunt: Profile Priority, Inactive Policies, Out-of-Office Switching and Unlocked Settings

**Scope:** Modern — KSC 15.1 for Windows, KES for Windows 12.x, Network Agent 15.x. The exact names of connection-profile switching conditions and profile activation rules differ between builds; the lab names the concept and the section, check the field names in the help for your version: <https://support.kaspersky.com/KSC/15.1/en-US/>.

| Item | Value |
|---|---|
| Lab ID | `ksc-lab-03-03-policy-conflict-troubleshooting` |
| Track / Module | Kaspersky — [03 Policies, Tasks and Profiles](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — four-ticket conflict hunt across profiles, policy states, agent switching rules and locks |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | KSC 15.1 + KES for Windows with a learner-obtained Kaspersky trial licence; Windows Server and Windows 11 evaluations (free); optional USB storage; Cisco IOSv — details in section 3 |
| Exam mapping | Kaspersky official KSC administration training — policies, profiles and inheritance (no public exam code) |
| Validation status | Static review — script reviewed, not executed against a real KSC installation |

## 1. Objective

- Build an **effective-policy map** for each device: group, active policy, active profiles in priority order, out-of-office state, locks.
- Prove the map from the device side with `Test-KscEffectiveProtection.ps1` (EICAR in a normal and an excluded folder, removable-drive write, network-location facts, owner groups).
- Resolve four conflicts: profile priority, an inactive group policy, an out-of-office policy activated in the office, and a root lock opened "temporarily".
- Use a virus scan task and policy revision history to confirm and to roll back changes.

## 2. Scenario

Three tickets arrive on the same morning after a change window in which two
administrators edited policies:

1. *"The reception kiosk (CL02) accepts USB sticks again."*
2. *"Builds on CL01 are slow again and KES deleted a test file in C:\Build."*
3. *"CL01's firewall blocks the file share; it behaves as if it were at home."*

A fourth problem is found by the SOC: Web Threat Protection was switched off
on CL01 by its user. You must find the cause of each ticket, fix it with the
smallest change, and explain why the design allowed it.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Router between segments | Cisco IOSv 15.9 | 1 |
| DC01 | DC, DNS, groups `GG-Developers`, `GG-Kiosk-Devices` | Windows Server 2022/2025 | 1 |
| KSC01 | Administration Server with the policies of Lab 03-01 | Windows Server 2022/2025 Desktop Experience | 1 |
| CL01 | Developer workstation, owner `dev01` | Windows 11 Enterprise | 1 |
| CL02 | Kiosk workstation, tag `kiosk` | Windows 11 Enterprise | 1 |
| LAB-SW, LAB-CL | Segment switches | Hyper-V private virtual switch | 2 |

Software and licences: KSC 15.1 and KES for Windows from the official Kaspersky
website (where available) with your own **trial licence**; Windows evaluations
(free). Optional virtual/physical USB storage for CL02 (see Lab 04-01 for
hypervisor notes); without it, verify Device Control from the policy and events only.

## 4. Topology

```mermaid
flowchart TB
    subgraph KSC["KSC01 10.0.100.20 - starting policy design (Lab 03-01)"]
        ROOT["Managed devices<br/>KES Baseline (locks, force inheritance)<br/>KES Baseline - Out of office<br/>Network Agent policy: connection profiles"]
        HQ["Workstations/HQ<br/>KES HQ Workstations<br/>profiles: Developers (1), Kiosk (2)"]
        ROOT --> HQ
    end
    R1["R1 IOSv Gi0/0 10.0.100.1 | Gi0/1 10.0.10.1"]
    CL01["CL01 10.0.10.51 owner dev01"]
    CL02["CL02 10.0.10.52 tag kiosk"]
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
| CL01 | Ethernet | 10.0.10.51/24 | 10.0.10.1 | 10.0.100.10 | Developer PC |
| CL02 | Ethernet | 10.0.10.52/24 | 10.0.10.1 | 10.0.100.10 | Kiosk PC |

## 6. VLAN Table

Not applicable — two untagged virtual switches routed by R1 (VLAN 100 SERVERS and VLAN 10 USERS in a physical design).

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | Routing between the segments |
| [scripts/Test-KscEffectiveProtection.ps1](scripts/Test-KscEffectiveProtection.ps1) | CL01, CL02 | Device-side probes: EICAR normal vs excluded folder, removable write, location facts, owner groups (`-WhatIf`) |

## 8. Implementation Steps

### Task 1 — Baseline evidence (before the faults)

1. Start from the `ksc-lab-03-01-final` state. Force synchronization of CL01 and CL02.
2. Run the probes and save the output as the healthy baseline:

```powershell
.\Test-KscEffectiveProtection.ps1 | Format-List | Out-File C:\Lab\baseline-$env:COMPUTERNAME.txt
```

Expected: CL01 → EICAR detected in the normal folder, **not** detected in `C:\Build`; CL02 → removable write blocked.

3. Take a checkpoint `policy-healthy` of KSC01, CL01 and CL02.

### Task 2 — Instructor injects the faults

Perform these in the KSC console while the learner is away (or inject them
yourself and do not read section 11 until you have a diagnosis):

| # | Change (as made by the "other administrator") |
|---|---|
| F1 | In profile **Developers** enable Device Control with removable drives **Allow** ("developers need USB sticks"); set the **owner** of CL02 to `dev01` (device properties → *General*) |
| F2 | Set policy **KES HQ Workstations** to **Inactive** ("testing a new policy") |
| F3 | In the **Network Agent** policy → connection profiles / switching rules, change the "office" condition from DNS suffix `corp.example.com` to `corp.example.net` |
| F4 | In **KES Baseline** unlock *Web Threat Protection* ("temporarily for a test") and disable *Password protection*; on CL01 the user switches Web Threat Protection off in the KES interface |

Force synchronization of both clients after the changes.

### Task 3 — Effective-policy map

For each device, fill the map from the console only (device properties →
*Applications → Kaspersky Endpoint Security* → policies and profiles; Network
Agent → connection profile / out-of-office state; policy *Revision history*):

| Device | Group | Active KES policy | Active profiles (priority order) | Out-of-office? | Locks relevant to the ticket |
|---|---|---|---|---|---|
| CL01 | | | | | |
| CL02 | | | | | |

Use *Revision history* of each policy to find **who** changed **what** and **when**
(compare revisions). This is often faster than reading every setting.

### Task 4 — Device-side proof

```powershell
.\Test-KscEffectiveProtection.ps1 | Format-List      # on CL01 and CL02
```

Compare with the baselines from Task 1. Every difference must be explained by a
line in your map.

### Task 5 — Fix with the smallest change

Apply the fixes from your diagnosis (see section 11 for the reference
solution). Prefer reverting a single setting or using *Revision history →
Roll back* over rebuilding policies. Record each change.

### Task 6 — Confirm with a task

Run the *Virus scan — critical areas* task from Lab 03-01 on `Workstations/HQ`,
check its results, then repeat Task 4. Both devices must match the baseline.

## 9. Verification

| Command / view (where) | Proves |
|---|---|
| Effective-policy map (completed) | Each ticket is explained by a group, state, profile, switching rule or lock |
| Policy *Revision history* | The faulty revisions are identified and rolled back or corrected |
| `Test-KscEffectiveProtection.ps1` (CL01) | `EicarNormalFolder` detected, `EicarExcludedFolder` NOT detected, `DnsSuffix` corp.example.com, server reachable |
| `Test-KscEffectiveProtection.ps1` (CL02) | `RemovableWrite` blocked |
| Device properties → Network Agent (CL01) | Office connection profile active; out-of-office policy not active |
| KES interface (CL01) | Web Threat Protection on and greyed out (locked) |
| Virus scan task results | Completed on both devices with the restored settings |

## 10. Expected Output

Representative output during the faults; wording differs between versions and languages.

```text
PS C:\Lab> .\Test-KscEffectiveProtection.ps1 | Format-List      # CL01 with F2 and F3 active
ComputerName        : CL01
EicarNormalFolder   : Detected (removed)
EicarExcludedFolder : Detected (removed)
RemovableWrite      : no removable volume attached
DnsSuffix           : corp.example.com
PrimaryDnsSuffix    : corp.example.com
DefaultGateway      : 10.0.10.1
DhcpServer          : static address
ServerTcp13000      : True
LoggedOnUser        : CORP\dev01
ProfileGroups       : GG-Developers
Note                : KSC profile rules by device owner use the owner recorded in KSC, not necessarily the logged-on user.
```

```text
PS C:\Lab> .\Test-KscEffectiveProtection.ps1 -Probe Removable | Format-List   # CL02 with F1 active
ComputerName   : CL02
RemovableWrite : E: write ALLOWED
```

## 11. Troubleshooting Scenarios

### F1 — Kiosk accepts USB: profile priority

- **Symptoms:** `RemovableWrite : write ALLOWED` on CL02.
- **Diagnose:** Map shows two active profiles on CL02: Developers (owner `dev01` is in `GG-Developers`) and Kiosk (tag). Developers has priority 1 and now sets removable drives to Allow; the higher-priority profile wins for settings both profiles define.
- **Root cause:** Overlapping activation conditions plus a profile that touches a setting it did not own before.
- **Fix:** Move Kiosk above Developers (kiosk restrictions must win), and correct the owner of CL02. Optionally add *and device does not have tag kiosk* to the Developers activation rule.

### F2 — Exclusion lost: inactive group policy

- **Symptoms:** `EicarExcludedFolder : Detected` on CL01; builds slow.
- **Diagnose:** `KES HQ Workstations` state *Inactive*; CL01's effective policy is `KES Baseline` from the root; the Developers profile lives in the inactive policy, so it is gone too.
- **Root cause:** An inactive policy is ignored; devices fall back to the nearest active policy up the tree, without that policy's profiles.
- **Fix:** Set the policy back to **Active**. Test new policies as an inactive copy in a test group, not by deactivating the production one.

### F3 — Office PC on the out-of-office policy: switching rule

- **Symptoms:** CL01 behaves as out-of-office (Firewall treats networks as public, file share blocked); the probes show `DnsSuffix : corp.example.com` and the server reachable.
- **Diagnose:** Network Agent → active connection profile is the out-of-office one; the Network Agent policy revision history shows the condition changed to `corp.example.net`.
- **Root cause:** The out-of-office policy activates when Network Agent switches to an out-of-office connection profile; the switching rule no longer matches the real network.
- **Fix:** Correct the condition. Prefer conditions that are hard to fake and easy to test (DNS suffix plus reachability of an internal address) and test them with the probe output.

### F4 — User disabled a component: unlocked root setting

- **Symptoms:** KSC shows CL01 with a protection component disabled (device status warning); Web Threat Protection off in the KES interface.
- **Diagnose:** `KES Baseline` revision history: *Web Threat Protection* unlocked and password protection disabled; with the setting unlocked, local changes are allowed.
- **Root cause:** A "temporary" unlock at the top of the tree affects every device.
- **Fix:** Roll back `KES Baseline` to the previous revision (lock and password protection restored), force synchronization: the policy re-applies the locked value. Use a profile on a test group for temporary changes.

## 12. Final Solution

- Profiles in `KES HQ Workstations`: Kiosk priority 1, Developers priority 2 (Developers also excludes devices tagged `kiosk`); CL02 owner corrected.
- `KES HQ Workstations` active; Developers exclusion `C:\Build\*` effective on CL01.
- Network Agent office condition: DNS suffix `corp.example.com` (plus an internal reachability check if available); out-of-office policy active only outside the office.
- `KES Baseline` rolled back: Web Threat Protection locked on, password protection on.
- Device probes match the Task 1 baselines; the scan task completed on both devices. R1 routes the segments ([R1.cfg](configs/final/R1.cfg)).

## 13. Lessons Learned

- Effective policy = group + active policy up the tree + active profiles by priority + out-of-office state + locks. Write it down before changing anything.
- Profiles that can be active at the same time must not set the same setting differently, or their priority must reflect which one should win.
- Deactivating a policy is a change with blast radius: profiles and child-specific settings vanish.
- Policy *Revision history* is the audit trail and the fastest rollback.
- Device-side probes turn "it looks configured" into evidence.

## 14. Cleanup and Reset

1. Revert KSC01, CL01 and CL02 to the `policy-healthy` checkpoint, or apply the fixes from section 11.
2. Delete the test files and folder (`Remove-Item $env:PUBLIC\KesLabTest -Recurse -Force`) and empty `C:\Build` of test files on CL01; remove the EICAR detections from *Quarantine* in KSC if you do not want them in reports.
3. Detach the USB storage from CL02.
4. Keep the Lab 03-01 policy design as the base for Module 04, or delete it as described in Lab 03-01 section 14.
