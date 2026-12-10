# Lab 04-02-03 — DFSR Backlog and Recovery Hunt: Dirty Shutdown, Conflicts and Preserved Files, Filters, Temporary Attribute, Read-Only Drift and Resync

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-02-03-dfsr-backlog-recovery` |
| Track / Module | Windows Server — [04-02 DFS Namespaces and Replication](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — six DFSR faults and the standard recovery procedures |
| Difficulty | Expert |
| Estimated time | 200 minutes |
| Platforms | GNS3, EVE-NG, CML (fits CML-Free: 5 nodes), Hyper-V or VMware Workstation (needed for the hard power-off) |
| Requirements | Windows Server 2022/2025 evaluation (180-day, free) x3; Windows 11 Enterprise evaluation (90-day, free); hypervisor with checkpoints and hard power-off — details in section 3 |
| Exam mapping | Modern: AZ-802 "Implement and configure DFS", "Troubleshoot storage" (confirm on learn.microsoft.com); Legacy: MCSA 70-740/70-741 "Implement DFS" |
| Scope | Modern — Windows Server 2022/2025 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Read DFSR health from evidence: backlog in **both** directions, replicated-folder state in WMI, and the DFS Replication event log.
- Recover a member after a **dirty shutdown** (2213) with `ResumeReplication`.
- Find changes that never replicate: disabled one-way connection, **Temporary** file attribute, an over-broad **file filter**, an accidental **read-only** membership.
- Understand **conflict resolution** (last writer wins, loser in `ConflictAndDeleted`, event 4412) and recover the right version with `Get-DfsrPreservedFiles` / `Restore-DfsrPreservedFiles`.
- Perform a **non-authoritative resynchronisation** of a member (4114 → 4614 → 4604).

## 2. Scenario

`RG-Hunt` replicates `E:\Data` between SRV-FS01 (HQ, primary) and SRV-FS02. After a rough week:

1. SRV-FS02 lost power during a copy job; since then nothing new appears on either side for that member.
2. Changes made by branch users on SRV-FS02 never reach HQ, but HQ changes do reach the branch.
3. The nightly CSV reports in `Reports` exist only on SRV-FS01.
4. Excel workbooks are missing on SRV-FS02.
5. The CFO's budget figures were "overwritten by an older branch version".
6. After the other fixes, branch edits *still* disappear — and come back as the HQ version.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS | Windows Server 2022/2025 | 2 / 4 GB | 1 |
| SRV-FS01 | DFSR primary member | Windows Server 2022/2025 + 20 GB data disk (E:) | 2 / 4 GB | 1 |
| SRV-FS02 | DFSR member | Windows Server 2022/2025 + 20 GB data disk (E:) | 2 / 4 GB | 1 |
| CL01 | Client with RSAT DFS Management tools | Windows 11 Pro/Enterprise | 2 / 4 GB | 1 |
| LAB-SW | Segment | Hyper-V private switch / unmanaged switch | — | 1 |

**Requirements (lab.yaml `requirements`):**

- Windows Server 2022 or 2025 evaluation (180-day, free from the Microsoft Evaluation Center) or licensed media, 3 VMs.
- SRV-FS01 and SRV-FS02 each need a 20 GB data disk (E:).
- Windows 11 Enterprise evaluation (90-day, free) or Windows 11 Pro/Enterprise licence.
- Hypervisor with checkpoints and hard power-off (Hyper-V or VMware Workstation) for the dirty-shutdown fault.
- Emulator or hypervisor: GNS3 2.2 (free), EVE-NG Community (free), CML 2.x (5 nodes, fits CML-Free), Hyper-V or VMware Workstation.

## 4. Topology

```text
                  LAB-SW 10.0.100.0/24
   ┌─────────────┬───────┴──────┬──────────────┐
 DC01          SRV-FS01       SRV-FS02        CL01
 .10           .40 (primary)  .41             .50
               E:\Data  <== RG-Hunt (two-way) ==>  E:\Data
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | — | 127.0.0.1 |
| SRV-FS01 | Ethernet | 10.0.100.40/24 | — | 10.0.100.10 |
| SRV-FS02 | Ethernet | 10.0.100.41/24 | — | 10.0.100.10 |
| CL01 | Ethernet | 10.0.100.50/24 | — | 10.0.100.10 |

## 6. VLAN Table

| VLAN | Name | Subnet | Members |
|---|---|---|---|
| — (untagged) | LAB | 10.0.100.0/24 | All four VMs on LAB-SW |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Initialize-DfsrHuntBaseline.ps1](scripts/Initialize-DfsrHuntBaseline.ps1) | SRV-FS01 | Features, shares, `RG-Hunt`, memberships, seed data |
| [scripts/Invoke-DfsrHuntFault.ps1](scripts/Invoke-DfsrHuntFault.ps1) | SRV-FS01 | Faults 2–6 — **answer key, do not read before the hunt** (fault 1 is a host power-off) |
| [scripts/Get-DfsrHuntEvidence.ps1](scripts/Get-DfsrHuntEvidence.ps1) | SRV-FS01, SRV-FS02 or CL01 | Read-only: backlog, configuration, WMI state, event counts, Temporary files, preserved files |
| [scripts/Restore-DfsrHuntMember.ps1](scripts/Restore-DfsrHuntMember.ps1) | The affected member | `Resume`, `RestoreConflicts`, `Resync` recovery actions |

## 8. Implementation Steps

### 8.1 Baseline

1. Build DC01, join SRV-FS01, SRV-FS02 and CL01; bring the data disks online as `E:`.
2. On SRV-FS01: `.\Initialize-DfsrHuntBaseline.ps1 -WhatIf`, then without `-WhatIf`.
3. Wait for **4104** on SRV-FS02. Run `.\Get-DfsrHuntEvidence.ps1` — backlog 0 both ways, state 4 (Normal) on both members.
4. Checkpoint all VMs as `baseline`.

### 8.2 Faults (instructor or partner)

1. On SRV-FS01: `.\Invoke-DfsrHuntFault.ps1 -Fault All`.
2. Fault 1: start a large copy to `\\SRV-FS02\Data` and hard power-off SRV-FS02 on the host (`Stop-VM -Name SRV-FS02 -TurnOff`), then start it again.
3. Checkpoint as `faulted`.

### 8.3 Hunt

1. `.\Get-DfsrHuntEvidence.ps1` — note the backlog direction, the WMI state of SRV-FS02 and the event IDs that appear.
2. Fix the member that is **not replicating at all** first (2213, state not Normal): `.\Restore-DfsrHuntMember.ps1 -Action Resume` on SRV-FS02.
3. Then work on **partial** replication: connections, filters, Temporary attribute, read-only flag.
4. Last, the **data** problem: the budget conflict. Find the 4412 event, list preserved copies, restore to a separate folder and put the correct version back.
5. If SRV-FS02's database is still inconsistent, run a non-authoritative resync (`-Action Resync -ResyncStep Disable`, wait for 4114, then `-ResyncStep Enable`).

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Backlog | `Get-DfsrBacklog -GroupName RG-Hunt -FolderName Data -SourceComputerName SRV-FS02 -DestinationComputerName SRV-FS01` (and reverse) | 0 both ways |
| State | `Get-CimInstance -Namespace root\MicrosoftDFS -ClassName DfsrReplicatedFolderInfo` on both | `State 4` |
| Connections | `Get-DfsrConnection -GroupName RG-Hunt` | Both directions `Enabled True` |
| Filter | `Get-DfsReplicatedFolder -GroupName RG-Hunt` | `~*, *.bak, *.tmp` only |
| Membership | `Get-DfsrMembership -GroupName RG-Hunt` | SRV-FS02 `ReadOnly False` |
| Temporary files | `Get-DfsrHuntEvidence.ps1` | `Files with Temporary attribute: 0` |
| Budget | `Get-Content \\SRV-FS02\Data\Finance\budget.txt` | The HQ (CFO) version |
| Propagation | Create a file on SRV-FS02, check SRV-FS01 | Arrives within a minute |

## 10. Expected Output

Evidence while faults are active (illustrative, abbreviated):

```text
== Backlog
SRV-FS01 -> SRV-FS02: 0 file(s)
SRV-FS02 -> SRV-FS01: 12 file(s) branch01.txt, branch02.txt, ...

SourceComputerName DestinationComputerName Enabled
------------------ ----------------------- -------
SRV-FS01           SRV-FS02                   True
SRV-FS02           SRV-FS01                  False

== SRV-FS02
ReplicationGroupName ReplicatedFolderName State
-------------------- -------------------- -----
RG-Hunt              Data                     5

EventId Count
------- -----
2213        1
4412        1
```

Preserved copies of the budget file:

```text
Path                          PreservedName                                         PreservedReason PreservedTime
----                          -------------                                         --------------- -------------
E:\Data\Finance\budget.txt    budget-{6F1A...}-v1043.txt                            LostConflict    12/01/2026 10:14:52
```

## 11. Troubleshooting Scenarios

| # | Symptom | Evidence | Root cause | Fix |
|---|---|---|---|---|
| 1 | SRV-FS02 replicates nothing after the power loss | Event **2213**; WMI state not 4; backlog grows both ways | Dirty shutdown; auto-recovery disabled (`StopReplicationOnAutoRecovery` = 1, the default) | `Restore-DfsrHuntMember.ps1 -Action Resume` (WMI `ResumeReplication`), expect 2214 |
| 2 | Branch → HQ changes stuck, HQ → branch fine | Backlog only SRV-FS02 → SRV-FS01; connection `Enabled False` | One direction disabled | `Set-DfsrConnection ... -DisableConnection $false`, `Update-DfsrConfigurationFromAD` |
| 3 | `Reports\*.csv` never replicate, no backlog | Files carry the Temporary attribute (`Get-DfsrHuntEvidence.ps1`, `fsutil usn readdata`) | DFSR skips files marked Temporary | Clear the attribute (`$i.Attributes = $i.Attributes -band -bnot [IO.FileAttributes]::Temporary`) and fix the application that sets it |
| 4 | `*.xlsx` missing on SRV-FS02, no backlog | `FileNameToExclude` contains `*.xlsx` | Over-broad filter | Restore `~*, *.bak, *.tmp` |
| 5 | Branch edits revert to the HQ version | SRV-FS02 membership `ReadOnly True` | Read-only replica discards local changes | `Set-DfsrMembership ... -ReadOnly $false`; recover lost edits from `PreExisting`/`ConflictAndDeleted` |
| 6 | Wrong budget version everywhere | Event **4412** on the member whose copy lost; preserved copy with reason `LostConflict` | Simultaneous edits; last writer wins | `Restore-DfsrHuntMember.ps1 -Action RestoreConflicts -FileName budget.txt`, copy the correct version back |

If a member's database is damaged beyond `Resume` (repeated 2213 or 2104), use the non-authoritative resync. An **authoritative** restore (`-PrimaryMember $true` after disabling all memberships) is only for the case where every member is wrong and one copy must win.

## 12. Final Solution

Equal to the `baseline` checkpoint: two-way `RG-Hunt`, SRV-FS01 primary, both memberships enabled and writeable, filter `~*, *.bak, *.tmp`, no Temporary files in `Reports`, the CFO budget version on both members, backlog 0 and state 4 (Normal) on both members.

## 13. Lessons Learned

- Always check backlog in **both** directions; a one-way problem hides behind a "healthy" opposite direction.
- No backlog plus missing files means DFSR never considered them: filters, Temporary attribute, or read-only membership.
- Dirty shutdowns are expected on virtual servers without clean shutdown; monitor 2213 and decide whether to set auto-recovery.
- Conflicts are not data loss: the losing copy is in `ConflictAndDeleted` until the quota purges it — size that quota and act quickly.
- Restore preserved files to a separate folder first, then copy back; restoring in place can start another conflict cycle.
- Non-authoritative resync (disable → 4114 → enable → 4614/4604) is the standard repair for a single bad member.

## 14. Cleanup and Reset

1. **Checkpoints (fastest).** Revert DC01, SRV-FS01, SRV-FS02 and CL01 to `baseline` (or to the pre-lab checkpoint to remove everything).
2. **Without checkpoints.** `Remove-DfsReplicationGroup -GroupName RG-Hunt -RemoveReplicatedFolders -Force`; `Update-DfsrConfigurationFromAD -ComputerName SRV-FS01,SRV-FS02`;
   wait for event 4010 on both members, then `Remove-SmbShare -Name Data -Force` and delete `E:\Data`, `E:\DfsrRestore` on both servers.
3. **Host.** Detach and delete the data VHDX files if they were created for this lab.
