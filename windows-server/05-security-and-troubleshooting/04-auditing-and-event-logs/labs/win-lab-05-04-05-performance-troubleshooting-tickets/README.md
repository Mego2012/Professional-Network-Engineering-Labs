# Lab 05-04-05 — Performance Troubleshooting Tickets: CPU Runaway, Memory Leak, Throttled Disk and Capped Network with WAC, PerfMon and Resource Monitor

| Item | Value |
|---|---|
| Lab ID | `win-lab-05-04-05-performance-troubleshooting-tickets` |
| Track / Module | Windows Server — [05-04 Auditing and Event Logs](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — four tickets with measurable closure |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | Hyper-V (two tickets are hypervisor settings) |
| Requirements | End state of [lab 05-04-04](../win-lab-05-04-04-performance-baseline-and-wac-monitoring/README.md) — section 3 |
| Exam mapping | AZ-802 7.1.c, 7.2.e (confirm on learn.microsoft.com) |
| Scope | Modern — Windows Server 2025, Windows Admin Center |
| Validation status | Static review — not executed on a hypervisor; outputs are representative |

## 1. Objective

- Work performance tickets with a fixed method: symptom → baseline comparison → resource → process or layer → fix → measure.
- Use WAC (Overview, Performance Monitor workspace, Processes, Scheduled tasks), Performance Monitor logs and Resource Monitor together.
- Distinguish **guest** causes (process, task) from **host** causes (VM limits) using counter patterns.

### Success criteria (measurable)

| # | Ticket | Closed when |
|---|---|---|
| S1 | CPU | `% Processor Time` average over 15 min within 10 points of the baseline; cause removed |
| S2 | Memory | `Available MBytes` stable for 15 min; leaking process identified by name and command line |
| S3 | Disk | diskspd 8K random on E: ≥ 5× the IOPS measured during the ticket, latency < 10 ms |
| S4 | Network | Copy of a 1 GB file to `\\DC01\Share` ≥ 50 MB/s (lab virtual switch) |

## 2. Scenario

After a weekend change window, the application team reports that SRV01 "is slow": intermittent CPU spikes, memory
warnings growing during the day, slow batch writes to E: and slow file transfers. Four tickets, one server.

## 3. Required Devices

Same as lab 05-04-04: DC01 (10.0.100.10, with share `\\DC01\Share`), SRV01 (10.0.100.20, data disk E:), MGMT01
(10.0.100.30, WAC).

**Requirements (lab.yaml `requirements`):**

- End state of lab 05-04-04 (`Lab-Baseline` running for at least 30 minutes of normal activity, WAC on MGMT01).
- Windows Server 2025 evaluation (180-day, free) x3; Hyper-V host access for tickets T3 and T4.
- diskspd (free) on SRV01 in `C:\Tools`.

## 4. Topology

```mermaid
flowchart LR
    H["Hyper-V host<br/>VM limits: IOPS · bandwidth"] -.-> S1
    WAC["MGMT01 WAC"] --> S1["SRV01 10.0.100.20"]
    S1 -->|"SMB copy"| DC["DC01 \\\\DC01\\Share"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS |
|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 127.0.0.1 |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.10 |
| MGMT01 | Ethernet | 10.0.100.30/24 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — one untagged segment.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Invoke-LabPerfTicket.ps1](scripts/Invoke-LabPerfTicket.ps1) | SRV01 (T1, T2; `-Remove`), host commands printed for T3, T4 | **Answer key** — ticket injection; `-WhatIf` |

## 8. Implementation Steps

### Task 1 — Reference numbers

Before injection, measure and write down: 15-minute averages of the four key counters (from `Lab-Baseline`), diskspd
on E: (`C:\Tools\diskspd.exe -c2G -d60 -r -w30 -t2 -o8 -b8K -L E:\t.dat`) and the time for copying a 1 GB file to
`\\DC01\Share` (`Measure-Command { Copy-Item E:\1g.bin \\DC01\Share\ }`).

### Task 2 — Injection (partner)

`.\Invoke-LabPerfTicket.ps1 -Ticket T1,T2` on SRV01 and the printed T3/T4 commands on the host. Wait 20 minutes.

### Task 3 — Work the tickets

| Ticket | Where to look first | Questions |
|---|---|---|
| CPU spikes | WAC Overview CPU chart (pattern every 10 min?); WAC Processes; `Get-CimInstance Win32_Process \| Select ProcessId, ParentProcessId, CommandLine` | Which process tree? Who starts it? (`Get-ScheduledTask \| Where State -eq Running`) |
| Memory | `\Memory\Available MBytes` trend; `\Process(*)\Private Bytes` sorted; Resource Monitor *Memory* | Which process grows linearly? What is its command line and owner? |
| Disk | `\LogicalDisk(E:)\Avg. Disk sec/Write`, `Disk Transfers/sec`; Resource Monitor *Disk* | High latency **with low IOPS and no busy process** → limit below the guest |
| Network | `\Network Interface(*)\Bytes Total/sec` flat at ~1.2 MB/s; `Output Queue Length`; `Get-NetAdapter \| Select LinkSpeed` | Flat ceiling regardless of the workload → shaping/limit outside the guest |

Fix each ticket, then run the measurement from task 1 again.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| S1 | `Get-Counter '\Processor(_Total)\% Processor Time' -SampleInterval 60 -MaxSamples 15` | Average ≈ baseline |
| S2 | `Get-Counter '\Memory\Available MBytes' -SampleInterval 60 -MaxSamples 15` | Stable |
| S3 | diskspd as in task 1 | IOPS ≥ 5× ticket value, latency < 10 ms |
| S4 | `Measure-Command { Copy-Item ... }` | ≥ 50 MB/s |

## 10. Expected Output

```text
PS> C:\Tools\diskspd.exe -c2G -d60 -r -w30 -t2 -o8 -b8K -L E:\t.dat      # during T3 (excerpt)
Total IO
thread |       bytes     |     I/Os     |    MiB/s   |  I/O per s |  AvgLat
-----------------------------------------------------------------------------
total:          24576000 |         3000 |       0.39 |      50.00 |  318.412

PS> Get-NetAdapter | Select Name, LinkSpeed                              # during T4 - the guest still reports 10 Gbps
Name     LinkSpeed
----     ---------
Ethernet 10 Gbps
```

## 11. Troubleshooting Scenarios

<details><summary>Answer key</summary>

| Ticket | Root cause | Evidence | Fix |
|---|---|---|---|
| T1 | Task *InventoryScan* starts every 10 min and spins one loop per core for 8 min | Saw-tooth CPU every 10 min in WAC; `powershell.exe` child jobs; task action runs `C:\ProgramData\LabTicket\InventoryScan.ps1` | Disable/remove the task; with a real inventory tool, schedule off-hours and limit priority |
| T2 | Task *ReportAgent* (at startup) leaks 50 MB / 20 s up to 2.5 GB | Linear `Private Bytes` growth of one `powershell.exe`; command line points to `ReportAgent.ps1` | Stop process, remove task; with a real product, open a vendor case with the PerfMon log as evidence |
| T3 | Host: `MaximumIOPS 50` on the data disk | ~50 IOPS ceiling, very high latency, guest queue builds, no guest process to blame | Host: `Set-VMHardDiskDrive -MaximumIOPS 0` (or a sized value); in clusters check Storage QoS policies |
| T4 | Host: `MaximumBandwidth 10 Mbit/s` on the vNIC | Throughput flat ≈ 1.2 MB/s, guest link speed still 10 Gbps | Host: `Set-VMNetworkAdapter -MaximumBandwidth 0` |

</details>

## 12. Final Solution

Both scheduled tasks removed (`-Remove`), host limits reset, measurements back to the task 1 reference. The ticket
notes list counter evidence, the guest-vs-host decision and the fix for each case (S1–S4).

## 13. Lessons Learned

- Patterns matter: periodic spikes point to schedules, linear growth to leaks, flat ceilings to limits.
- When no process explains the symptom, look one layer down (hypervisor, storage, network).
- Always re-measure against the same reference after the fix.

## 14. Cleanup and Reset

```powershell
# SRV01
.\Invoke-LabPerfTicket.ps1 -Remove
Remove-Item E:\t.dat, E:\1g.bin -ErrorAction SilentlyContinue
# Hyper-V host
Get-VMHardDiskDrive SRV01 | Set-VMHardDiskDrive -MaximumIOPS 0
Get-VMNetworkAdapter SRV01 | Set-VMNetworkAdapter -MaximumBandwidth 0
```

Or revert SRV01 to its checkpoint and reset the host settings.
