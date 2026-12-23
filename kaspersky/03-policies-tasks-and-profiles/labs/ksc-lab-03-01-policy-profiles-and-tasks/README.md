# Lab 03-01 — KES Policy Inheritance, Locks, Profiles and Scheduled Tasks

**Scope:** Modern — KSC 15.1 for Windows, KES for Windows 12.x (management plug-in of the same version).

| Item | Value |
|---|---|
| Lab ID | `ksc-lab-03-01-policy-profiles-and-tasks` |
| Track / Module | Kaspersky — [03 Policies, Tasks and Profiles](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) — core implementation for this module |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | KSC 15.1 + KES for Windows with a learner-obtained Kaspersky trial licence; Windows Server and Windows 11 evaluations (free); Cisco IOSv — details in lab.yaml `requirements` |
| Exam mapping | Kaspersky official KSC administration training — policies, profiles, tasks (no public exam code) |
| Validation status | Static review — scripts reviewed, not executed on a hypervisor |

## 1. Objective

- Build a two-level policy hierarchy with locked security baseline settings.
- Create an out-of-office policy and understand when it activates.
- Create two policy profiles (`Developers` by AD group, `Kiosk` by tag) and verify which one applies to which device.
- Schedule update and scan tasks with randomized start.
- Add a narrow, documented scan exclusion.
- Diagnose a setting that a child policy cannot change and a profile that does not activate.

## 2. Scenario

All HQ workstations now run Network Agent and KES (Lab 02-01). The CISO
requires that protection components and the firewall cannot be switched off by
anyone below the security team. Developers complain that real-time scanning
slows their builds in `C:\Build\`. A reception PC (CL02) works as a kiosk and
must not accept USB storage. Everyone wants the scan to run at lunchtime, but
the storage team warns about load spikes.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Router between segments | Cisco IOSv 15.9 | 1 |
| DC01 | DC, DNS, AD groups for activation rules | Windows Server 2022/2025 | 1 |
| KSC01 | Administration Server (Labs 01-01, 02-01) | Windows Server 2022/2025 Desktop Experience | 1 |
| CL01 | Developer workstation, user `dev01` | Windows 11 Enterprise with Network Agent + KES | 1 |
| CL02 | Kiosk workstation, user `kiosk01` | Windows 11 Enterprise with Network Agent + KES | 1 |
| LAB-SW, LAB-CL | Segment switches | Hyper-V private virtual switch | 2 |

## 4. Topology

```mermaid
flowchart TB
    subgraph KSC["KSC01 10.0.100.20 — administration group tree"]
        MD["Managed devices<br/>KES Baseline (active) 🔒 FW, FTP, WTP, password<br/>KES Baseline - Out of office"]
        HQ["Workstations/HQ<br/>KES HQ Workstations (active, inherits)<br/>profiles: Developers (prio 1), Kiosk (prio 2)"]
        MD --> HQ
    end
    CL01["CL01 10.0.10.51<br/>owner dev01 ∈ GG-Developers"]
    CL02["CL02 10.0.10.52<br/>tag kiosk"]
    HQ --> CL01
    HQ --> CL02
    DC01["DC01 10.0.100.10<br/>GG-Developers, GG-Kiosk-Devices"] -. "AD data via polling" .-> KSC
    R1["R1 10.0.100.1 / 10.0.10.1"] --- CL01
    R1 --- CL02
    R1 --- KSC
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

Not applicable — two untagged segments routed by R1.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | Routing between segments |
| [scripts/New-KscLabPolicyTestObject.ps1](scripts/New-KscLabPolicyTestObject.ps1) | DC01 | Users `dev01`, `kiosk01`, groups `GG-Developers`, `GG-Kiosk-Devices` |
| [scripts/Test-KscPolicyApplication.ps1](scripts/Test-KscPolicyApplication.ps1) | CL01, CL02 | Agent, KES, Security Center and group-membership checks |

KSC policies are objects in the Administration Server database, not files; the
target settings are listed in Section 12. Export each finished policy
(*policy context menu → Export*) and keep the `.klp` file with your change
records.

## 8. Implementation Steps

### Task 1 — AD objects (DC01)

```powershell
.\New-KscLabPolicyTestObject.ps1 -WhatIf
.\New-KscLabPolicyTestObject.ps1
```

Log on to CL01 as `CORP\dev01` and to CL02 as `CORP\kiosk01`. Run AD polling in
KSC (Module 02) so the server knows the new groups and users.

### Task 2 — Baseline policy at *Managed devices*

1. Open (or create) the KES for Windows policy at *Managed devices*, rename it `KES Baseline`, state **Active**.
2. Close the lock and enable: File Threat Protection, Web Threat Protection, Mail Threat Protection, Network Threat Protection, Firewall, Behavior Detection, Exploit Prevention, Remediation Engine.
3. *General settings → Interface → Password protection*: enable, lock, set a strong password (lab value from your password manager; do not reuse).
4. Leave the virus-scan schedule **unlocked**.
5. Enable **Force inheritance of settings in child policies**.

### Task 3 — Out-of-office policy

Copy `KES Baseline` to `KES Baseline - Out of office`, set its state to
**Out-of-office policy**. In it, set the Firewall network type of unknown
networks to *Public* and block inbound connections except DHCP/DNS responses.
In the **Network Agent policy** configure the network location condition that
defines "in office" (for example, Administration Server reachable or DNS
suffix `corp.example.com`) — see the agent policy *Network* section of your version.

### Task 4 — Workstation policy and profiles

1. At `Workstations/HQ` create `KES HQ Workstations`; confirm *Inherit settings from parent policy* is on and greyed out.
2. Try to switch off Web Threat Protection: it is locked (inherited). Leave it.
3. Profile **Developers** (priority 1): activation rule *Device owner is a member of AD group* `CORP\GG-Developers`. In the profile add a scan exclusion: object `C:\Build\*`, components **File Threat Protection only**, comment `CHG-2026-114 build cache`.
4. Profile **Kiosk** (priority 2): activation rule *Device has tag* `kiosk`. In the profile enable Device Control and set *Removable drives* to **Block**.
5. Set CL01's owner to `dev01` if KSC has not recorded it (device properties → *General*), and add the tag `kiosk` to CL02 (device properties → *Tags*).

### Task 5 — Tasks

| Task | Target | Schedule |
|---|---|---|
| *Update* (KES) | Managed devices | After the Administration Server repository update; randomize 10 min |
| *Virus scan — critical areas* | Workstations/HQ | Daily 12:30; randomize 30 min; run missed tasks |

### Task 6 — Force synchronization and verify

Select CL01 and CL02 → *Force synchronization*. Then run the verification.

## 9. Verification

| Check | Expected |
|---|---|
| Console: CL01 → Applications → KES → active profiles | `Developers` |
| Console: CL02 → Applications → KES → active profiles | `Kiosk` |
| CL01 KES interface → settings | Firewall, Web Threat Protection greyed (locked by policy) |
| CL02: insert/attach a USB drive (or virtual removable disk) | Access blocked, event *Device blocked* in KSC |
| `.\Test-KscPolicyApplication.ps1` on CL01 as `dev01` | AgentConnected True, Service_avp Running, InProfileGroup True |
| Task results | Update: completed on all devices, start times spread over 10 min |

## 10. Expected Output

Representative output.

```text
PS C:\Lab> .\Test-KscPolicyApplication.ps1
Computer         : CL01
Service_klnagent : Running
Service_avp      : Running
AgentServer      : KSC01.corp.example.com
AgentConnected   : True
SecurityCenter   : Kaspersky Endpoint Security for Windows [enabled=True, upToDate=True]; Windows Defender [enabled=False, upToDate=True]
UserName         : CORP\dev01
InProfileGroup   : True
```

```text
PS C:\Lab> .\Test-KscPolicyApplication.ps1 -ProfileGroup 'CORP\GG-Developers'   # on CL02 as kiosk01
...
InProfileGroup   : False
WARNING: Current user is not in CORP\GG-Developers (token). A profile using this group will not activate for this owner.
```

## 11. Troubleshooting Scenarios

### Fault A — Child policy cannot relax a setting

- **Break it:** in `KES HQ Workstations` try to disable Web Threat Protection for a performance test and save.
- **Symptoms:** the setting is greyed; or (if you briefly unlocked it in the baseline and locked it again) devices keep the baseline value.
- **Diagnose:** open the setting's lock in the child policy — it shows *inherited, locked in parent*; check `Force inheritance of settings in child policies` in `KES Baseline`.
- **Root cause:** locked setting in the parent policy with forced inheritance.
- **Fix:** none needed if the design is correct; if an exception is truly required, change the parent policy or use a profile **in the parent policy** with a narrow activation rule, and document the risk.

### Fault B — Developers profile not active

- **Break it:** remove `dev01` from `GG-Developers` and add `dev01` to an OU-based rule instead, or set the profile activation rule to *Device in OU* `OU=Developers,...` (which does not exist).
- **Symptoms:** builds slow again on CL01; console shows no active profile for CL01.
- **Diagnose:** CL01 properties → active profiles (none); profile → activation rules (condition wrong); `.\Test-KscPolicyApplication.ps1` → `InProfileGroup False`; on DC01 `Get-ADPrincipalGroupMembership dev01`.
- **Root cause:** the activation rule does not match the device's reported data.
- **Fix:** correct the rule to *owner member of* `CORP\GG-Developers`, re-add membership, let `dev01` log off/on, run AD polling, force synchronization. Ticket: [TS-KSC-003](../../../../troubleshooting/kaspersky/TS-KSC-003-policy-settings-not-applied/README.md).

### Fault C (optional) — Policy inactive

Set `KES HQ Workstations` to *Inactive*: devices fall back to the parent's
locked settings only, and unlocked defaults change. The device properties
show the parent policy as applied.

## 12. Final Solution

| Object | Final state |
|---|---|
| `KES Baseline` (Managed devices) | Active; protection components, firewall, password protection locked; force inheritance on |
| `KES Baseline - Out of office` | Out-of-office; stricter firewall |
| `KES HQ Workstations` (Workstations/HQ) | Active; inherits; scan schedule set locally |
| Profile `Developers` | Priority 1; owner ∈ `CORP\GG-Developers`; exclusion `C:\Build\*` for File Threat Protection only |
| Profile `Kiosk` | Priority 2; tag `kiosk`; removable drives blocked |
| Tasks | Update after repository update (randomized 10 min); critical-areas scan 12:30 (randomized 30 min) |

Supporting scripts: [scripts/](scripts/), router: [R1.cfg](configs/final/R1.cfg).

## 13. Lessons Learned

- Lock what must never change at the highest level; leave operations settings open for lower groups.
- Profiles beat duplicate policies: one policy, several activation-rule-driven variations, one place to audit.
- Activation rules depend on data the server has about the device (owner, tags, AD); stale data is the usual reason a profile does not activate.
- Narrow exclusions (path + component + comment with change number) keep the protection gap small and reviewable.
- Randomize task start times; protection should not become an outage generator.

## 14. Cleanup and Reset

1. Revert KSC01, DC01, CL01 and CL02 to the `ksc-lab-02-01-final` checkpoint, or continue with the next lab.
2. Without checkpoints: in KSC delete the HQ workstation policy, its `Developers` and `Kiosk` profiles, the out-of-office policy and the update/scan tasks created here; unlock settings in the baseline policy or restore it from the policy revision history (*Revision history → Roll back*).
3. Remove the `Kiosk` tag from CL02 and the lab AD groups `GG-Developers` and `GG-Kiosk-Devices` (`Remove-ADGroup`), then force synchronization on both clients.
4. Delete the test folder and objects created by `New-KscLabPolicyTestObject.ps1` on CL01.
