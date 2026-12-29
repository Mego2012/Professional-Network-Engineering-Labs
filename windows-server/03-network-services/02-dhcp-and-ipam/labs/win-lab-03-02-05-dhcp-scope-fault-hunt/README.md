# Lab 03-02-05 — DHCP Scope Fault Hunt: Exclusions and Conflicts, Option Precedence, Pool Exhaustion, Filters, Reservations and Policies

| Item | Value |
|---|---|
| Lab ID | `win-lab-03-02-05-dhcp-scope-fault-hunt` |
| Track / Module | Windows Server — [03-02 DHCP and IPAM](../../README.md) |
| Level | Advanced (lab.yaml `level: advanced`) — six layered faults, evidence-driven |
| Difficulty | Expert |
| Estimated time | 150 minutes |
| Platforms | Hyper-V, VMware Workstation, VirtualBox, GNS3 (via tools/gns3_lab.py, self-built Windows images) |
| Requirements | Windows Server 2022/2025 evaluation ×3 (DC01, DHCP01, SRV-NAS01), Windows 11 Enterprise evaluation ×2 |
| Exam mapping | Modern AZ-802 4.2.c DHCP scopes — confirm on learn.microsoft.com |
| Scope | Modern — Windows Server 2022/2025 DHCP |
| Validation status | Static review — not executed by the authors; outputs are representative |

## 1. Objective

- Read a scope's full state: range, exclusions, lease duration, statistics, leases (including `BAD_ADDRESS`), reservations, filters and policies.
- Apply **option precedence**: reservation → policy → scope → server.
- Recognise address conflicts and use **exclusions** and **conflict detection** correctly.
- Detect and fix **pool exhaustion** caused by long leases and stale entries.
- Fix allow/deny **link-layer filters**, mistyped **reservations** and an unwanted **policy**, proving each with client evidence.

## 2. Scenario

The HQ user segment has had a bad week: the NAS keeps dropping off, the admin workstation no longer gets its reserved
address, new laptops get nothing, and Windows machines can't find internal servers by short name. All changes were made
"quickly" on DHCP01 by different people.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | AD DS + DNS | Windows Server 2022/2025 | 2 / 4 GB | 1 |
| DHCP01 | DHCP server (authorized) | Windows Server 2022/2025 | 2 / 2 GB | 1 |
| SRV-NAS01 | Static device 10.0.100.105 | Windows Server 2022/2025 (or any static host) | 1 / 1 GB | 1 |
| CL01 | Admin workstation (reserved) | Windows 11 Enterprise | 2 / 4 GB | 1 |
| CL02 | New laptop | Windows 11 Enterprise | 2 / 4 GB | 1 |

Give CL01 and CL02 fixed MAC addresses in the hypervisor (for example 00-15-5D-00-64-32 and -33) so reservations and filters are predictable.

## 4. Topology

```mermaid
flowchart LR
    D["DC01 10.0.100.10"] --- SW["LAB-SW 10.0.100.0/24"]
    H["DHCP01 10.0.100.21<br/>USERS .100–.199<br/>exclusion .100–.109"] --- SW
    N["SRV-NAS01 10.0.100.105 (static)"] --- SW
    C1["CL01 reserved .120"] --- SW
    C2["CL02 dynamic"] --- SW
```

## 5. IP Addressing Table

| Device / object | IPv4 | Notes |
|---|---|---|
| DC01 | 10.0.100.10/24 | DNS |
| DHCP01 | 10.0.100.21/24 | — |
| SRV-NAS01 | 10.0.100.105/24 | Static, inside the exclusion |
| Scope USERS | 10.0.100.100–199, exclusion .100–.109 | Lease 8 h |
| Server options | 003 10.0.100.1, 006 10.0.100.10, 015 corp.example.com | No scope-level overrides in the baseline |
| CL01 | 10.0.100.120 | Reservation by MAC |
| CL02 | dynamic | — |

## 6. VLAN Table

| VLAN | Subnet | Notes |
|---|---|---|
| 100 | 10.0.100.0/24 | Single segment, no relay |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/New-DhcpScopeHuntBaseline.ps1](scripts/New-DhcpScopeHuntBaseline.ps1) | DHCP01 | Healthy scope (rebuilds it) |
| [scripts/Get-LabDhcpClientReport.ps1](scripts/Get-LabDhcpClientReport.ps1) | CL01, CL02 | Release/renew and show what the client received |
| [scripts/Invoke-DhcpScopeFaults.ps1](scripts/Invoke-DhcpScopeFaults.ps1) | DHCP01 | Injects faults 1–6 (do not read before solving) |

## 8. Implementation Steps

**Task 1 — Baseline.** `.\New-DhcpScopeHuntBaseline.ps1 -Cl01Mac 00-15-5D-00-64-32`. On both clients run
`.\Get-LabDhcpClientReport.ps1` and save the output. CL01 must have 10.0.100.120, CL02 an address in .110–.199 (not .120).
Checkpoint all VMs.

**Task 2 — Inject.** `.\Invoke-DhcpScopeFaults.ps1 -Cl01Mac 00-15-5D-00-64-32 -Cl02Mac 00-15-5D-00-64-33`.

**Task 3 — Hunt.** Evidence commands on DHCP01:

```powershell
Get-DhcpServerv4Scope | Format-List *
Get-DhcpServerv4ExclusionRange
Get-DhcpServerv4ScopeStatistics | Format-Table ScopeId, Free, InUse, Reserved, PercentageInUse
Get-DhcpServerv4Lease -ScopeId 10.0.100.0 | Sort-Object IPAddress | Format-Table IPAddress, ClientId, HostName, AddressState, LeaseExpiryTime
Get-DhcpServerv4OptionValue -All; Get-DhcpServerv4OptionValue -ScopeId 10.0.100.0 -All
Get-DhcpServerv4Reservation -ScopeId 10.0.100.0
Get-DhcpServerv4FilterList; Get-DhcpServerv4Filter
Get-DhcpServerv4Policy -ScopeId 10.0.100.0; Get-DhcpServerv4OptionValue -ScopeId 10.0.100.0 -PolicyName LAB-Windows
Get-DhcpServerSetting | Format-List ConflictDetectionAttempts
Get-WinEvent -LogName 'Microsoft-Windows-Dhcp-Server/FilterNotifications' -MaxEvents 10
```

Client evidence: `Get-LabDhcpClientReport.ps1`, System log on the client (Dhcp-Client and Tcpip duplicate address events).
Record symptom → evidence → cause → fix per fault.

## 9. Verification

| # | Criterion | Measure |
|---|---|---|
| 1 | Exclusion .100–.109 present; conflict detection 1–2 attempts; no `BAD_ADDRESS` or active lease in .100–.109 | Exclusions; lease table |
| 2 | Clients receive gateway 10.0.100.1 | Client report |
| 3 | Scope `PercentageInUse` < 20 %; no `old-kiosk-*` leases; lease duration 8 h | Scope statistics; lease table |
| 4 | Filter lists disabled (or CL02 explicitly allowed) and CL02 gets an address | `Get-DhcpServerv4FilterList`; client report |
| 5 | CL01 receives 10.0.100.120 via the reservation with its correct MAC | Client report; reservation |
| 6 | Windows clients receive DNS suffix corp.example.com; policy LAB-Windows removed | Client report; `Get-DhcpServerv4Policy` |

## 10. Expected Output

Representative output during the faults.

```text
PS DHCP01> Get-DhcpServerv4ScopeStatistics | ft ScopeId, Free, InUse, Reserved, PercentageInUse
ScopeId     Free InUse Reserved PercentageInUse
-------     ---- ----- -------- ---------------
10.0.100.0  10   90    1        90

PS DHCP01> Get-DhcpServerv4OptionValue -ScopeId 10.0.100.0 | ft OptionId, Name, Value
OptionId Name   Value
-------- ----   -----
51       Lease  {2592000}
3        Router {10.0.100.254}

PS CL02> .\Get-LabDhcpClientReport.ps1
MAC          : 00-15-5D-00-64-33
IPv4         : 169.254.18.77
DhcpServer   : 255.255.255.255
Apipa        : True
```

## 11. Troubleshooting Scenarios

<details><summary>Fault 4 — allow list blocks new devices (CL02 gets APIPA)</summary>

`Get-DhcpServerv4FilterList` shows `Allow True`; only CL01's MAC is on the allow list, so every other client is silently ignored (FilterNotifications log). Disable the allow list or add approved MACs; allow lists are an admission-control decision, not a quick fix.

</details>

<details><summary>Fault 3 — pool exhausted by stale 30-day leases</summary>

After CL02 is allowed it still struggles: 90 % in use, dozens of `old-kiosk-*` leases from unknown MACs, lease duration 30 days. Remove the stale leases (`Get-DhcpServerv4Lease … | ? HostName -like 'old-kiosk-*' | Remove-DhcpServerv4Lease`), set 8 h back. Long leases on a busy client segment exhaust pools.

</details>

<details><summary>Fault 1 — exclusion removed, conflict detection off</summary>

With the pool full, new clients get .100–.109 — including .105, which SRV-NAS01 uses statically. The client detects the duplicate and declines; leases marked `BAD_ADDRESS` appear, and the NAS drops off intermittently. Re-add exclusion .100–.109, set `ConflictDetectionAttempts` to 1 or 2, delete `BAD_ADDRESS` entries.

</details>

<details><summary>Fault 2 — wrong scope-level router</summary>

Clients get gateway 10.0.100.254: a scope-level option 003 overrides the correct server-level 10.0.100.1. Remove the scope value (`Remove-DhcpServerv4OptionValue -ScopeId 10.0.100.0 -OptionId 3`) or set it correctly.

</details>

<details><summary>Fault 5 — reservation with a mistyped MAC</summary>

CL01 gets a pool address: the reservation's ClientId differs from CL01's MAC in the last digit. Recreate it with the correct MAC; renew on CL01.

</details>

<details><summary>Fault 6 — vendor-class policy changes the DNS suffix</summary>

Windows clients receive `corp.example.org`: policy `LAB-Windows` (vendor class *Microsoft Windows 2000 Options*) sets option 015 and policies outrank scope and server options. Remove the policy (`Remove-DhcpServerv4Policy -ScopeId 10.0.100.0 -Name LAB-Windows`).

</details>

## 12. Final Solution

Re-running `New-DhcpScopeHuntBaseline.ps1` restores the healthy scope: USERS .100–.199, exclusion .100–.109, lease 8 h,
server options 003/006/015, no scope-level overrides, reservation CL01 → .120 with the correct MAC, conflict detection 1,
filters disabled, no policies.

## 13. Lessons Learned

- Scope statistics and the lease table answer most DHCP questions before you look at a client.
- Option precedence explains "some clients get X": reservation → policy → scope → server.
- Exclusions protect static devices; conflict detection is a safety net, not a substitute.
- Filters and policies are powerful and silent — document them and test with a client that should be affected and one that should not.

## 14. Cleanup and Reset

1. Revert to the Task 1 checkpoints, or re-run the baseline script.
2. To remove the lab: `Remove-DhcpServerv4Scope -ScopeId 10.0.100.0 -Force`, `Remove-DhcpServerv4Filter` for any added MACs, `Set-DhcpServerv4FilterList -Allow $false -Deny $false`.
3. Release the client leases and reset SRV-NAS01 if you changed it.
