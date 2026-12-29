# Lab 03-02-04 — DHCP High Availability Operations: Hot Standby Failover, Reserve Pool, MCLT, Replication and Partner-Down Decisions

| Item | Value |
|---|---|
| Lab ID | `win-lab-03-02-04-dhcp-hot-standby-failover-operations` |
| Track / Module | Windows Server — [03-02 DHCP and IPAM](../../README.md) |
| Level | Intermediate (lab.yaml `level: intermediate`) — design comparison, operations and four injected faults |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | Hyper-V, VMware Workstation, VirtualBox, GNS3 (via tools/gns3_lab.py, self-built Windows images) |
| Requirements | Windows Server 2022/2025 evaluation ×3 (DC01, DHCP01, DHCP02), Windows 11 Enterprise evaluation ×2 |
| Exam mapping | Modern AZ-802 4.2.e DHCP high availability — confirm on learn.microsoft.com |
| Scope | Modern — Windows Server 2022/2025 DHCP |
| Validation status | Static review — not executed by the authors; outputs are representative |

## 1. Objective

- Choose between **load balance**, **hot standby**, **split scope** and a **clustered DHCP role**, and justify the choice.
- Configure hot standby with **reserve percent**, **MCLT**, **automatic state switchover** and a shared secret.
- Keep partners consistent: what replicates automatically (leases) and what does not (scope options, reservations, policies changed later).
- Read failover states (`Normal`, `CommunicationInterrupted`, `PartnerDown`, `Recover…`) and decide when to force **partner down**.
- Repair four faults and meet measurable criteria.

## 2. Scenario

HQ wants DHCP to survive a server failure. The second server is in another rack and should only take over when needed,
so the team picks hot standby. Six weeks later, an engineer changed DNS options, a camera reservation exists on one
server only, DHCP02's clock was "fixed" by hand, and on Monday DHCP01 does not start after patching.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | AD DS + DNS | Windows Server 2022/2025 | 2 / 4 GB | 1 |
| DHCP01 | Active server | Windows Server 2022/2025 | 2 / 2 GB | 1 |
| DHCP02 | Standby server | Windows Server 2022/2025 | 2 / 2 GB | 1 |
| CL01, CL02 | DHCP clients | Windows 11 Enterprise | 2 / 4 GB | 2 |

Install the DHCP role on both servers, authorize them (`Add-DhcpServerInDC`) and finish post-install
(`Add-DhcpServerSecurityGroup`, restart service). If you completed the fundamentals lab, delete its failover
relationship first — the mode cannot be changed in place.

## 4. Topology

```mermaid
flowchart LR
    C1["CL01"] --- SW["LAB-SW 10.0.100.0/24"]
    C2["CL02"] --- SW
    A["DHCP01 10.0.100.21<br/>ACTIVE: 90 % of free pool"] --- SW
    S["DHCP02 10.0.100.22<br/>STANDBY: 10 % reserve"] --- SW
    D["DC01 10.0.100.10"] --- SW
    A <-. "failover TCP 647<br/>MCLT 1 h, switchover 30 min" .-> S
```

## 5. IP Addressing Table

| Device / object | IPv4 | Notes |
|---|---|---|
| DC01 | 10.0.100.10/24 | DNS |
| DHCP01 / DHCP02 | 10.0.100.21 / .22 | Static |
| Scope USERS | 10.0.100.100–199 /24 | Lease 8 h, router 10.0.100.1, DNS 10.0.100.10, .11 |
| Reservation PRN-HQ01 | 10.0.100.150 | MAC 00-15-5D-00-64-96 (example) |
| CL01, CL02 | from the scope | — |

## 6. VLAN Table

| VLAN | Subnet | Notes |
|---|---|---|
| 100 | 10.0.100.0/24 | Servers and clients share the segment, so no relay is needed |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/New-DhcpHotStandbyLab.ps1](scripts/New-DhcpHotStandbyLab.ps1) | DHCP01 | Scope, options, reservation, hot-standby relationship (secret prompted) |
| [scripts/Invoke-DhcpFailoverOpsFaults.ps1](scripts/Invoke-DhcpFailoverOpsFaults.ps1) | DHCP01 | Injects faults 1–4 (do not read before solving) |

## 8. Implementation Steps

**Task 1 — Design table.** Before building, fill in: mode | who answers normally | address split | survives site loss? |
needs shared storage? | Windows feature — for load balance, hot standby, split scope (80/20 with delay) and a DHCP role on
a failover cluster.

**Task 2 — Build.**

```powershell
.\New-DhcpHotStandbyLab.ps1 -WhatIf
.\New-DhcpHotStandbyLab.ps1
Get-DhcpServerv4Failover -ComputerName DHCP02 | Format-List Name, Mode, ServerRole, State
Get-DhcpServerv4ScopeStatistics -ComputerName DHCP01, DHCP02 | Format-Table PSComputerName, ScopeId, Free, InUse, Reserved
```

**Task 3 — Normal behaviour.** On CL01 `ipconfig /release; ipconfig /renew; ipconfig /all` — the DHCP server is 10.0.100.21.
On DHCP02 `Get-DhcpServerv4Lease -ScopeId 10.0.100.0` shows the lease too (lease replication).

**Task 4 — Replication of configuration.** Change the lease duration on DHCP01 and compare both servers; then
`Invoke-DhcpServerv4FailoverReplication -Name HQ-HotStandby -Force` and compare again.

**Task 5 — Faults.** Checkpoint all VMs, run `.\Invoke-DhcpFailoverOpsFaults.ps1` on DHCP01. Tickets:
T1 "some laptops get 10.0.100.12 as DNS server, others don't", T2 "the camera gets a random address", T3 "DHCP02 logs
failover errors", T4 "DHCP01 is down after patching — new users can't get addresses after a while".

Evidence: `Get-DhcpServerv4OptionValue -ScopeId 10.0.100.0 -ComputerName DHCP01, DHCP02`,
`Get-DhcpServerv4Reservation -ComputerName …`, `Get-DhcpServerv4Failover`, *Microsoft-Windows-DHCP Server Events/Admin*
and *…/Operational* logs, `w32tm /query /status`, `Get-DhcpServerv4ScopeStatistics`.

## 9. Verification

| # | Criterion | Measure |
|---|---|---|
| 1 | Hot standby relationship: DHCP01 Active, DHCP02 Standby, reserve 10 %, MCLT 1 h, switchover 30 min | `Get-DhcpServerv4Failover` on both |
| 2 | Scope options identical on both servers | `Get-DhcpServerv4OptionValue` comparison |
| 3 | Both reservations exist on both servers | `Get-DhcpServerv4Reservation` |
| 4 | Clocks within 1 minute; W32Time running on both | `w32tm /stripchart /computer:DHCP01 /samples:3` from DHCP02 |
| 5 | During the DHCP01 outage CL02 still obtained a lease from DHCP02; after recovery state returns to Normal | Lease table; `Get-DhcpServerv4Failover` |

## 10. Expected Output

Representative output.

```text
PS> Get-DhcpServerv4Failover -ComputerName DHCP02 | fl Name, Mode, ServerRole, ReservePercent, State
Name           : HQ-HotStandby
Mode           : HotStandby
ServerRole     : Standby
ReservePercent : 10
State          : CommunicationInterrupted

PS> Compare-Object (Get-DhcpServerv4OptionValue -ScopeId 10.0.100.0 -ComputerName DHCP01 | ? OptionId -eq 6).Value `
                   (Get-DhcpServerv4OptionValue -ScopeId 10.0.100.0 -ComputerName DHCP02 | ? OptionId -eq 6).Value
InputObject SideIndicator
----------- -------------
10.0.100.11 =>
10.0.100.12 <=
```

## 11. Troubleshooting Scenarios

<details><summary>T1 — options differ (fault 1)</summary>

DNS option on DHCP01 is 10.0.100.10, .12; DHCP02 still has .10, .11. Option changes are not replicated automatically. Decide the correct value (10.0.100.12 does not exist), set it on DHCP01 and run `Invoke-DhcpServerv4FailoverReplication -Name HQ-HotStandby`. Make "replicate after change" part of the change procedure.

</details>

<details><summary>T2 — reservation only on DHCP02 (fault 2)</summary>

CAM-HQ01 exists only on the standby, so while DHCP01 answers, the camera gets a pool address. Create it on the active server and replicate (or replicate from DHCP02 — replication copies from the server where you run it to the partner, so pick the right direction).

</details>

<details><summary>T3 — clock skew (fault 3)</summary>

DHCP Server event logs on DHCP02 report that the time difference with the partner exceeds the allowed one minute; failover messages are rejected. W32Time is disabled and the clock is 4 minutes ahead. Re-enable W32Time (domain hierarchy), `w32tm /resync /rediscover`.

</details>

<details><summary>T4 — active server down (fault 4)</summary>

DHCP02 state is CommunicationInterrupted: it renews existing leases and serves new clients only from its 10 % reserve; after the state switchover interval (30 min) it moves to PartnerDown automatically and, after MCLT, may use the whole pool. If the outage is confirmed and long, an administrator can force it earlier: `Set-DhcpServerv4Failover -ComputerName DHCP02 -Name HQ-HotStandby -PartnerDown`. Then repair DHCP01 (service startup Automatic, start). The relationship goes through recovery back to Normal.

</details>

## 12. Final Solution

Hot standby HQ-HotStandby: DHCP01 Active, DHCP02 Standby, reserve 10 %, MCLT 1 h, auto switchover 30 min, shared secret
on both. Options DNS 10.0.100.10, .11 on both; reservations PRN-HQ01 and CAM-HQ01 on both; W32Time running; DHCP01
service Automatic and running; state Normal.

## 13. Lessons Learned

- Hot standby suits active/passive sites; load balance suits two equal servers; split scope is legacy without lease sync.
- Leases replicate; configuration does not — replicate after every change.
- Failover is time-sensitive: keep partners within one minute.
- `CommunicationInterrupted` is a safe state; forcing `PartnerDown` is a decision, not a reflex.

## 14. Cleanup and Reset

1. Revert to the Task 5 checkpoints, or fix all faults (section 12).
2. To remove the lab: `Remove-DhcpServerv4Failover -Name HQ-HotStandby` on DHCP01, then `Remove-DhcpServerv4Scope -ScopeId 10.0.100.0 -Force` on both servers.
3. Release the clients' leases (`ipconfig /release`).
