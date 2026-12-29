# Lab 04-05-05 — Storage Replica Server-to-Server: Test-SRTopology, Synchronous Partnership, Planned Reversal and Teardown

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-05-05-storage-replica-server-to-server` |
| Track / Module | Windows Server — [04-05 Failover Clustering](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) |
| Difficulty | Beginner |
| Estimated time | 120 minutes |
| Platforms | Hyper-V, VMware Workstation or VirtualBox (3 VMs) |
| Requirements | Windows Server 2025 Datacenter evaluation x3; data and log VHDX — section 3 |
| Exam mapping | AZ-802 5.3.d (confirm on learn.microsoft.com); legacy 70-740 |
| Scope | Modern — Windows Server 2025 Storage Replica |
| Validation status | Static review — not executed on a hypervisor; outputs are representative |

## 1. Objective

- List the prerequisites of Storage Replica (edition, volumes, log, network ports) and check them before you start.
- Measure the workload and network with `Test-SRTopology` and read its recommendations.
- Create a synchronous server-to-server partnership restricted to a replication network, and follow initial synchronisation.
- Reverse the replication direction for a planned move and explain why the destination is not readable.
- Remove the partnership and replication groups without losing data.

## 2. Scenario

A small company runs its accounting data on SRV-SR01 (`D:`). The auditors want a second copy in the server room on the
other floor with zero data loss. Both rooms are connected by a dedicated 10 GbE link (here: `REP-SW`). You implement
Storage Replica, then practise moving production to SRV-SR02 for a planned power shutdown.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS | Windows Server 2025 Datacenter evaluation | 2 / 4 GB | 1 |
| SRV-SR01 | Source | Windows Server 2025 Datacenter + D: 20 GB + L: 10 GB | 2 / 4 GB | 1 |
| SRV-SR02 | Destination | Windows Server 2025 Datacenter + D: 20 GB + L: 10 GB | 2 / 4 GB | 1 |

**Requirements (lab.yaml `requirements`):**

- Windows Server 2025 Datacenter evaluation (180-day, free) x3. Standard edition also works here (one partnership, one group, volumes up to 2 TB).
- Per replica server: 20 GB data and 10 GB log VHDX, initialised GPT, same size on both servers.
- Hypervisor with two virtual switches (LAN and replication).

## 4. Topology

```mermaid
flowchart LR
    DC["DC01 10.0.100.10"] --- LAN["LAN-SW 10.0.100.0/24"]
    LAN --- S1["SRV-SR01 .91<br/>RG01: D: data · L: log"]
    LAN --- S2["SRV-SR02 .92<br/>RG02: D: data · L: log"]
    S1 == "REP-SW 10.0.140.0/24<br/>SMB 3 TCP 445 · synchronous" ==> S2
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway / DNS |
|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | — / 127.0.0.1 |
| SRV-SR01 | LAN / REP | 10.0.100.91/24 / 10.0.140.91/24 | — / 10.0.100.10 (REP: none) |
| SRV-SR02 | LAN / REP | 10.0.100.92/24 / 10.0.140.92/24 | — / 10.0.100.10 (REP: none) |

## 6. VLAN Table

| Segment | Subnet | Purpose |
|---|---|---|
| LAN-SW | 10.0.100.0/24 | Management, AD, clients |
| REP-SW | 10.0.140.0/24 | Storage Replica traffic only (network constraint) |

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/New-LabSRPartnership.ps1](scripts/New-LabSRPartnership.ps1) | SRV-SR01 | Size checks, `New-SRPartnership`, `Set-SRNetworkConstraint`, replica state; `-WhatIf` |

## 8. Implementation Steps

### Task 1 — Prerequisites (both servers)

```powershell
Install-WindowsFeature Storage-Replica -IncludeManagementTools -Restart
Get-Disk | Where-Object PartitionStyle -eq 'RAW' | Initialize-Disk -PartitionStyle GPT -PassThru |
  ForEach-Object { if ($_.Size -gt 15GB) { $l='D' } else { $l='L' }; New-Partition $_.Number -UseMaximumSize -DriveLetter $l | Format-Volume -FileSystem NTFS -NewFileSystemLabel "SR-$l" }
Get-Volume D, L | Select-Object DriveLetter, FileSystemLabel, Size
Get-NetFirewallRule -DisplayGroup 'Storage Replica' | Select-Object DisplayName, Enabled
```

Put sample data on SRV-SR01 `D:` (for example 2 GB with `fsutil file createnew`) — the destination `D:` must not hold
anything you need: it will be overwritten.

### Task 2 — Measure first

```powershell
# SRV-SR01 - generate some write load on D: meanwhile (copy files) so the report has data
Test-SRTopology -SourceComputerName SRV-SR01 -SourceVolumeName D: -SourceLogVolumeName L: `
  -DestinationComputerName SRV-SR02 -DestinationVolumeName D: -DestinationLogVolumeName L: `
  -DurationInMinutes 10 -ResultPath C:\Temp
```

Open the HTML report in `C:\Temp`: it lists passed/failed requirements, measured IOPS, recommended log size and
round-trip latency between the servers. Synchronous replication is only sensible when latency is low (single-digit ms).

### Task 3 — Create the partnership

```powershell
.\New-LabSRPartnership.ps1 -WhatIf
.\New-LabSRPartnership.ps1
while ($true) { (Get-SRGroup -ComputerName SRV-SR02).Replicas | Select-Object ReplicationStatus, NumOfBytesRemaining; Start-Sleep 15 }
```

Status moves from `InitialBlockCopy` to `ContinuouslyReplicating`. On SRV-SR02 `D:` is now inaccessible — open it in
Explorer and note the message. Events: `Get-WinEvent -LogName Microsoft-Windows-StorageReplica/Admin -MaxEvents 20`.

### Task 4 — Planned reversal

```powershell
# SRV-SR01: stop writing (stop the application/share), then
Set-SRPartnership -NewSourceComputerName SRV-SR02 -SourceRGName RG02 -DestinationComputerName SRV-SR01 -DestinationRGName RG01
Get-SRPartnership
```

SRV-SR02 `D:` becomes readable with all data; SRV-SR01 `D:` becomes the destination. Reverse again after the "power
shutdown" to return to the original direction.

### Task 5 — Teardown

```powershell
Get-SRPartnership | Remove-SRPartnership -Confirm:$false
Get-SRGroup | Remove-SRGroup -Confirm:$false                     # on each server
Invoke-Command -ComputerName SRV-SR02 { Get-SRGroup | Remove-SRGroup -Confirm:$false }
```

After removal both `D:` volumes are normal volumes; the former destination keeps the last replicated data.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Feature | `Get-WindowsFeature Storage-Replica` | Installed on both |
| Partnership | `Get-SRPartnership` | RG01 → RG02 |
| State | `(Get-SRGroup -ComputerName SRV-SR02).Replicas` | `ContinuouslyReplicating`, `NumOfBytesRemaining 0`, mode Synchronous |
| Network constraint | `Get-SRNetworkConstraint` | Interfaces on 10.0.140.x |
| Destination | `Get-Volume D` on SRV-SR02 | No file system details / not accessible while it is destination |
| Reversal | `Get-SRPartnership` after task 4 | RG02 → RG01 |

## 10. Expected Output

```text
PS> (Get-SRGroup -ComputerName SRV-SR02).Replicas | Select DataVolume, ReplicationMode, ReplicationStatus, NumOfBytesRemaining
DataVolume ReplicationMode ReplicationStatus        NumOfBytesRemaining
---------- --------------- -----------------        -------------------
D:\        Synchronous     ContinuouslyReplicating                    0
```

## 11. Troubleshooting Scenarios

| # | How to break it | Symptom | Diagnose | Root cause | Fix |
|---|---|---|---|---|---|
| 1 | Create SRV-SR02 `D:` 1 GB smaller | `New-SRPartnership` fails (the script stops earlier) | `Get-Partition -DriveLetter D` on both | Data volumes must match in size | Resize/recreate the destination partition to the exact size |
| 2 | Disable the *Storage Replica* firewall rules on SRV-SR02 and block TCP 445 | `Test-SRTopology` / partnership creation fails with connectivity errors | `Test-NetConnection SRV-SR02 -Port 445`; firewall rules | SMB/WS-MAN blocked | Re-enable the rule group |
| 3 | Pull the REP-SW adapter of SRV-SR02 | Writes on SRV-SR01 pause/slow (synchronous), then status changes | `Get-SRGroup` replica status; StorageReplica Admin log | Replication link down with network constraint | Restore the link; replication resynchronises from the log |

## 12. Final Solution

Storage Replica installed on both servers; RG01 (SRV-SR01 `D:` + `L:`) replicates synchronously to RG02 (SRV-SR02
`D:` + `L:`) over 10.0.140.0/24 only; a planned reversal and return were performed; the teardown procedure is known.

## 13. Lessons Learned

- Measure with `Test-SRTopology` before choosing synchronous mode.
- Data volumes must be identical in size; logs belong on fast storage.
- A destination volume is not a readable copy — use a test failover or reverse the partnership to read it.
- Synchronous replication protects data, not availability: failover is a planned or manual action in server-to-server.

## 14. Cleanup and Reset

Run task 5 if a partnership still exists, then on both servers:

```powershell
Uninstall-WindowsFeature Storage-Replica -Restart       # optional
Remove-Partition -DriveLetter D, L -Confirm:$false       # lab data/log disks only
```

Or revert all three VMs to their pre-lab checkpoints and delete the extra VHDX files.
