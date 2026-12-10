# Lab 04-03-03 — iSCSI Multi-Fault Troubleshooting: Missing LUNs and Failed Paths

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-03-03-iscsi-path-troubleshooting` |
| Track / Module | Windows Server — [04-03 iSCSI Storage](../../README.md) |
| Level | Advanced (lab.yaml `level: advanced`) — multi-fault troubleshooting of a multipath deployment |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2022/2025 evaluation (free, 180 days); any desktop/server hypervisor; final state of [Lab 04-03](../win-lab-04-03-iscsi-mpio/README.md) on both nodes; no nested virtualization; not CML-Free compatible (Windows images) |
| Exam mapping | Modern: AZ-802 5.3.i iSCSI, 7.2.h troubleshoot storage, 7.2.a troubleshoot connectivity — confirm on learn.microsoft.com; Legacy: MCSA 70-740 "Implement server storage" |
| Scope | Modern — Windows Server 2022/2025 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Work from symptoms to root cause on a multipath iSCSI deployment that has several simultaneous faults.
- Separate *discovery*, *login*, *LUN presentation* and *path* problems using the iSCSI and MPIO cmdlets, `mpclaim`, `Test-NetConnection` and the iScsiPrt/mpio events.
- Diagnose initiator IQN/ACL mismatches, listener bindings, host firewall blocks, missing LUN mappings and a wrong MPIO load-balance policy.
- Restore full redundancy (two Active/Optimized paths per LUN, both LUNs on both nodes) and prove it with a path-failure test.
- Write a short incident record (symptom, evidence, root cause, fix, prevention) for each fault.

## 2. Scenario

After a "storage hardening" change window on SRV-ISCSI01 the cluster team opens three tickets:
(1) *SRV-CLN02 cannot see any shared disk*, (2) *the witness disk disappeared from both nodes*,
(3) *storage on SRV-CLN01 is slow and the monitoring shows only one path*. The change record is
incomplete. You are the escalation engineer: find every fault, fix it without data loss, and
explain how each one would have been prevented.

## 3. Required Devices

| Device | Role | Image | NICs | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS | Windows Server 2022/2025 (evaluation) | 1 | 1 |
| SRV-ISCSI01 | iSCSI target (`cluster-target`, LUNs Data1 + Witness) | Windows Server 2022/2025 + E: data disk | 3 | 1 |
| SRV-CLN01 | Initiator, MPIO Round Robin | Windows Server 2022/2025 | 3 | 1 |
| SRV-CLN02 | Initiator, MPIO Round Robin | Windows Server 2022/2025 | 3 | 1 |
| LAB-TRUNK | Hyper-V private switch, VLANs 100/110/111 | Hyper-V private virtual switch | — | 1 |

**Starting state:** complete [Lab 04-03](../win-lab-04-03-iscsi-mpio/README.md) on SRV-CLN01 **and** SRV-CLN02
(both IQNs in the ACL, both nodes with two RR sessions). Do **not** bring the disks online on SRV-CLN02.
Then shut down the four VMs and take a checkpoint named `Multipath-OK` (`Checkpoint-VM -Name SRV-ISCSI01, SRV-CLN01, SRV-CLN02 -SnapshotName Multipath-OK`).
Five nodes; no nested virtualization.

## 4. Topology

```mermaid
flowchart LR
    subgraph T["SRV-ISCSI01 — cluster-target<br/>LUN0 Data1 40 GB, LUN1 Witness 1 GB"]
        TA["iSCSI-A 10.0.110.50"]
        TB["iSCSI-B 10.0.111.50"]
        T0["Mgmt 10.0.100.50 (no listener)"]
    end
    subgraph N1["SRV-CLN01"]
        A1["iSCSI-A 10.0.110.71"]
        B1["iSCSI-B 10.0.111.71"]
    end
    subgraph N2["SRV-CLN02"]
        A2["iSCSI-A 10.0.110.72"]
        B2["iSCSI-B 10.0.111.72"]
    end
    A1 === |"VLAN 110 path A"| TA
    B1 === |"VLAN 111 path B"| TB
    A2 === |"VLAN 110 path A"| TA
    B2 === |"VLAN 111 path B"| TB
    DC01["DC01 10.0.100.10"] --- |"VLAN 100"| T0
```

## 5. IP Addressing Table

| Device | Mgmt (VLAN 100) | iSCSI-A (VLAN 110) | iSCSI-B (VLAN 111) | IQN |
|---|---|---|---|---|
| DC01 | 10.0.100.10/24 | — | — | — |
| SRV-ISCSI01 | 10.0.100.50/24 | 10.0.110.50/24 | 10.0.111.50/24 | `iqn.1991-05.com.microsoft:srv-iscsi01-cluster-target-target` |
| SRV-CLN01 | 10.0.100.71/24 | 10.0.110.71/24 | 10.0.111.71/24 | `iqn.1991-05.com.microsoft:srv-cln01.corp.example.com` |
| SRV-CLN02 | 10.0.100.72/24 | 10.0.110.72/24 | 10.0.111.72/24 | `iqn.1991-05.com.microsoft:srv-cln02.corp.example.com` |

Storage NICs have no gateway and do not register in DNS.

## 6. VLAN Table

| Hyper-V vSwitch | VLAN | Subnet | Purpose |
|---|---|---|---|
| LAB-TRUNK (Private) | 100 | 10.0.100.0/24 | Management, AD |
| LAB-TRUNK (Private) | 110 | 10.0.110.0/24 | Storage path A |
| LAB-TRUNK (Private) | 111 | 10.0.111.0/24 | Storage path B |

The VLAN design is unchanged from Lab 04-03; none of the injected faults is a VLAN fault (that one is covered in Lab 04-03 Fault C).

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Invoke-LabIscsiFault.ps1](scripts/Invoke-LabIscsiFault.ps1) | SRV-ISCSI01 (`-Fault TargetAll`), SRV-CLN01 (`-Fault MpioPolicy`) | Injects the faults — run it without reading it if you want a blind exercise |
| [scripts/Get-LabIscsiDiagnostics.ps1](scripts/Get-LabIscsiDiagnostics.ps1) | Target and each initiator | Read-only evidence collection (portals, ACLs, sessions, MPIO, firewall, events) |
| Target/initiator build scripts | — | Reused from [Lab 04-03 scripts](../win-lab-04-03-iscsi-mpio/README.md#7-configuration-files) |

## 8. Implementation Steps

**Task 1 — Baseline evidence (before faults).** On SRV-ISCSI01, SRV-CLN01 and SRV-CLN02 run
`.\Get-LabIscsiDiagnostics.ps1 -ReportPath C:\Reports\iscsi-before.txt`. Keep these files; comparing "known good" with "broken" is the fastest technique.

**Task 2 — Inject the faults.**

```powershell
# SRV-ISCSI01
.\Invoke-LabIscsiFault.ps1 -Fault TargetAll -WhatIf
.\Invoke-LabIscsiFault.ps1 -Fault TargetAll -Confirm:$false
# SRV-CLN01
.\Invoke-LabIscsiFault.ps1 -Fault MpioPolicy -Confirm:$false
```

Then restart SRV-CLN01 and SRV-CLN02 so every session has to log in again.

**Task 3 — Reproduce the tickets.** On each node run `Get-Disk | Where-Object BusType -eq iSCSI`, `mpclaim -s -d` and
`Get-IscsiSession`. Write down what each node sees (number of disks, number of paths per disk, LB policy).

**Task 4 — Isolate by layer.** For each node and each path, answer in order:

1. *Network:* `Test-NetConnection 10.0.110.50 -Port 3260` and `Test-NetConnection 10.0.111.50 -Port 3260`.
2. *Listener:* on the target `Get-IscsiTargetServerSetting | Select-Object -ExpandProperty Portals`.
3. *Discovery/ACL:* `Update-IscsiTarget; Get-IscsiTarget` on the initiator vs `(Get-IscsiServerTarget cluster-target).InitiatorIds` and `(Get-InitiatorPort).NodeAddress`.
4. *LUN presentation:* `(Get-IscsiServerTarget cluster-target).LunMappings` vs `Get-IscsiVirtualDisk`.
5. *Multipath:* `mpclaim -s -d <n>` (paths, states, policy), `Get-MSDSMGlobalDefaultLoadBalancePolicy`.
6. *Events:* `Get-LabIscsiDiagnostics.ps1 -Hours 1` (iScsiPrt events 1, 7, 20, 39, 70; mpio events 16/17 for path failures).

**Task 5 — Fix one fault at a time** and re-run the diagnostics after each change (so you can attribute each improvement). The reference fixes are in section 12.

**Task 6 — Prove redundancy.** On both nodes `mpclaim -s -d` must show two LUNs with two Active/Optimized paths and RR. On the lab host
`Disconnect-VMNetworkAdapter -VMName SRV-CLN02 -Name iSCSI-A`, check that I/O continues on path B, then reconnect.

**Task 7 — Incident record.** For each fault write: symptom, evidence (command + output line), root cause, fix, prevention.

## 9. Verification

| Check | Command (where) | Expected after repair |
|---|---|---|
| Listener | `Get-IscsiTargetServerSetting \| Select-Object -ExpandProperty Portals` (target) | 10.0.110.50 and 10.0.111.50 Enabled; 10.0.100.50 disabled |
| ACL | `(Get-IscsiServerTarget cluster-target).InitiatorIds` (target) | Exactly the two real IQNs |
| LUNs | `(Get-IscsiServerTarget cluster-target).LunMappings` (target) | Data1 and Witness mapped |
| Firewall | `Get-NetFirewallRule -Direction Inbound -Action Block -Enabled True` (target) | No rule touching TCP 3260 |
| Sessions | `Get-IscsiSession \| Measure-Object` (each node) | 2 persistent sessions |
| Paths | `mpclaim -s -d 0`, `mpclaim -s -d 1` (each node) | 2 paths Active/Optimized, Round Robin |
| Disks | `Get-Disk \| Where-Object BusType -eq iSCSI` (each node) | 2 disks (not 0, not 4) |

## 10. Expected Output

Representative output **during** the fault phase on SRV-CLN01 (path A listener disabled, FOO policy, witness unmapped):

```text
C:\> mpclaim -s -d

MPIO Disk    System Disk  LB Policy    DSM Name
-------------------------------------------------------------------------------
MPIO Disk0   Disk 1       FOO          Microsoft DSM

C:\> mpclaim -s -d 0
MPIO Disk0: 01 Paths, Fail Over Only, Symmetric Access
    Path ID          State              SCSI Address      Weight
    ---------------------------------------------------------------------------
    0000000077030001 Active/Optimized   003|000|001|000   0
```

```text
PS C:\> Test-NetConnection 10.0.111.50 -Port 3260 | Select-Object RemoteAddress, TcpTestSucceeded
RemoteAddress TcpTestSucceeded
------------- ----------------
10.0.111.50              False
```

Representative output after repair:

```text
C:\> mpclaim -s -d 0
MPIO Disk0: 02 Paths, Round Robin, Symmetric Access
    0000000077030001 Active/Optimized   003|000|001|000   0
    0000000077030000 Active/Optimized   003|000|000|000   0
```

## 11. Troubleshooting Scenarios

Each injected fault is documented below (the learner should try to find them first).

**Fault 1 — SRV-CLN02 IQN mistyped in the ACL (ticket 1)**

- *Symptoms:* SRV-CLN02 has portals but `Get-IscsiTarget` returns nothing; no iSCSI disks; SRV-CLN01 is unaffected.
- *Diagnose:* `(Get-InitiatorPort).NodeAddress` on SRV-CLN02 = `...:srv-cln02.corp.example.com`; target ACL lists `...:srv-cln2.corp.example.com`.
- *Root cause:* the ACL was retyped by hand; `Set-IscsiServerTarget -InitiatorIds` *replaces* the list.
- *Fix:* `Set-IscsiServerTarget -TargetName cluster-target -InitiatorIds 'IQN:iqn.1991-05.com.microsoft:srv-cln01.corp.example.com','IQN:iqn.1991-05.com.microsoft:srv-cln02.corp.example.com'`, then on SRV-CLN02 `Update-IscsiTarget` and reconnect both paths (persistent logins reconnect at the next retry or reboot).

**Fault 2 — Listener disabled on path A**

- *Symptoms:* every node has only one session (path B was also broken, so after the reboot *no* session at all until Fault 3 is fixed); iScsiPrt event 1/7 for 10.0.110.50.
- *Diagnose:* `Test-NetConnection 10.0.110.50 -Port 3260` False while ping works; target portals show 10.0.110.50 *Enabled False*.
- *Fix:* `Set-IscsiTargetServerSetting -IP 10.0.110.50 -Enable $true`.

**Fault 3 — Host firewall blocks TCP 3260 on path B**

- *Symptoms:* ping 10.0.111.50 works, TCP 3260 fails; only path B affected.
- *Diagnose:* `Get-NetFirewallRule -Direction Inbound -Action Block -Enabled True | Get-NetFirewallAddressFilter`; rule *Storage hardening - block 3260* on 10.0.111.50. Block rules win over allow rules.
- *Fix:* `Remove-NetFirewallRule -DisplayName 'Storage hardening - block 3260'`.

**Fault 4 — Witness LUN not mapped (ticket 2)**

- *Symptoms:* both nodes log in but see only one iSCSI disk; `Get-IscsiVirtualDisk` on the target still lists `Witness.vhdx` (status *NotConnected*).
- *Diagnose:* `(Get-IscsiServerTarget cluster-target).LunMappings` lists only Data1.
- *Fix:* `Add-IscsiVirtualDiskTargetMapping -TargetName cluster-target -Path E:\iSCSI\Witness.vhdx -Lun 1`, then `Update-HostStorageCache` on the nodes.

**Fault 5 — MPIO policy Fail Over Only on SRV-CLN01 (ticket 3)**

- *Symptoms:* after the network faults are fixed SRV-CLN01 shows two paths but one is *Standby*; throughput is one link; SRV-CLN02 is Round Robin.
- *Diagnose:* `mpclaim -s -d <n>` shows FOO; `Get-MSDSMGlobalDefaultLoadBalancePolicy` = FOO (new disks will inherit it).
- *Fix:* `Set-MSDSMGlobalDefaultLoadBalancePolicy -Policy RR` and `mpclaim -l -d <n> 2` for each existing MPIO disk.

## 12. Final Solution

Target: listener on both storage IPs only, no TCP 3260 block rule, ACL with both real IQNs, LUN 0 Data1 and LUN 1 Witness mapped.
Initiators: two persistent sessions each, MSDSM global default and per-disk policy Round Robin, two MPIO disks with two Active/Optimized paths.
Build scripts: [Lab 04-03](../win-lab-04-03-iscsi-mpio/README.md#12-final-solution); evidence script: [Get-LabIscsiDiagnostics.ps1](scripts/Get-LabIscsiDiagnostics.ps1).

## 13. Lessons Learned

- Troubleshoot iSCSI in layers: network → listener → discovery/ACL → login (CHAP) → LUN mapping → multipath. Each layer has its own symptom.
- "No targets" is usually the ACL, "no disks but a session" is LUN mapping, "one path" is network/listener/firewall per path.
- `ping` success proves nothing about TCP 3260 — always test the port per path.
- `-InitiatorIds` replaces the list; script ACL changes and diff them, never retype IQNs.
- An MPIO policy is per disk; fixing the global default does not change existing disks.
- Keep a known-good diagnostics snapshot; comparing outputs is faster than reasoning from scratch.

## 14. Cleanup and Reset

1. **Revert** (fastest, also resets the faults): shut down the VMs and run on the lab host
   `Restore-VMCheckpoint -VMName SRV-ISCSI01, SRV-CLN01, SRV-CLN02 -Name Multipath-OK -Confirm:$false`.
2. **Manual reset:** apply the five fixes in section 11 and verify with section 9; delete `C:\Reports\iscsi-*.txt`.
3. To remove the whole iSCSI deployment, follow [Lab 04-03 section 14](../win-lab-04-03-iscsi-mpio/README.md#14-cleanup-and-reset), then delete the `Multipath-OK` checkpoints (`Remove-VMCheckpoint -VMName SRV-ISCSI01, SRV-CLN01, SRV-CLN02 -Name Multipath-OK`).
