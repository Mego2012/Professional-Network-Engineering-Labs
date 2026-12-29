# Lab 02-04-04 — Branch AD Triage: DC Locator and DNS, Time Hierarchy, RPC Replication, SYSVOL Not Shared and a Broken Secure Channel

| Item | Value |
|---|---|
| Lab ID | `win-lab-02-04-04-dc-connectivity-time-and-replication-triage` |
| Track / Module | Windows Server — [02-04 FSMO and Replication](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — five tickets with measurable closure |
| Difficulty | Intermediate |
| Estimated time | 160 minutes |
| Platforms | Hyper-V, VMware Workstation or VirtualBox (two segments) |
| Requirements | End state of [win-lab-02-04-sites-fsmo-replication](../win-lab-02-04-sites-fsmo-replication/README.md) + BR1-CL01 — section 3 |
| Exam mapping | AZ-802 7.2.a, 7.2.d, 7.3.d, 7.3.e, 7.3.g (confirm on learn.microsoft.com) |
| Scope | Modern — Windows Server 2025 AD DS |
| Validation status | Static review — not executed on a hypervisor; outputs are representative |

## 1. Objective

- Apply a fixed triage order for AD problems: **network → DNS → DC locator → time → replication → SYSVOL/Netlogon → secure channel**.
- Use `nltest`, `w32tm`, `repadmin`, `dcdiag` and `Test-ComputerSecureChannel` and interpret their output.
- Fix each problem at the source and prove it with one measurable check.

### Success criteria (measurable)

| # | Ticket | Closed when |
|---|---|---|
| S1 | Locator | `nltest /dsgetdc:corp.example.com` on BR1-CL01 returns BR1-DC01 with *Dc Site Name: BR1* |
| S2 | Time | `w32tm /query /source` on BR1-DC01 shows an HQ DC; `w32tm /stripchart /computer:DC01 /samples:3 /dataonly` offset < 1 s |
| S3 | Replication | `repadmin /replsummary` shows 0 failures; `repadmin /showrepl BR1-DC01` no 1722 |
| S4 | SYSVOL | `net share` on BR1-DC01 lists SYSVOL and NETLOGON; `dcdiag /test:netlogons /s:BR1-DC01` passes |
| S5 | Secure channel | `Test-ComputerSecureChannel` on BR1-CL01 = True without rejoining (same SID) |

## 2. Scenario

Monday morning at branch BR1: users cannot log on, a few that can get no Group Policy, and the HQ monitoring shows
replication errors for BR1-DC01. Someone "tidied up" the branch over the weekend. Five tickets, one triage routine.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| DC01, DC02 | HQ DCs (DC01 = PDC emulator) | Windows Server 2025 evaluation | 2 |
| BR1-DC01 | Branch DC/DNS/GC | Windows Server 2025 evaluation (Server Core) | 1 |
| RTR01 | RRAS LAN router | Windows Server 2025 evaluation (Server Core) | 1 |
| BR1-CL01 | Branch client | Windows 11 Enterprise evaluation | 1 |

**Requirements (lab.yaml `requirements`):**

- End state of win-lab-02-04-sites-fsmo-replication (sites HQ and BR1, DC01, DC02, BR1-DC01, RTR01).
- Windows 11 Enterprise evaluation (free) as BR1-CL01, joined in site BR1, DNS 10.1.100.10.
- Hypervisor: Hyper-V, VMware Workstation or VirtualBox with two isolated segments. Checkpoint all VMs before task 2.

## 4. Topology

```mermaid
flowchart LR
    subgraph HQ["Site HQ 10.0.100.0/24"]
      DC1["DC01 .10 PDC"]
      DC2["DC02 .11"]
    end
    subgraph BR1["Site BR1 10.1.100.0/24"]
      BDC["BR1-DC01 .10"]
      CL["BR1-CL01 .50"]
    end
    HQ --- R["RTR01 10.0.100.1 | 10.1.100.1"] --- BR1
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 10.0.100.11, 127.0.0.1 |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.1 | 10.0.100.10, 127.0.0.1 |
| RTR01 | HQ / BR1 | 10.0.100.1/24, 10.1.100.1/24 | — | 10.0.100.10 |
| BR1-DC01 | Ethernet | 10.1.100.10/24 | 10.1.100.1 | 10.0.100.10, 127.0.0.1 |
| BR1-CL01 | Ethernet | 10.1.100.50/24 | 10.1.100.1 | 10.1.100.10, 10.0.100.10 |

## 6. VLAN Table

| Segment | Subnet | AD site |
|---|---|---|
| LAB-SW | 10.0.100.0/24 | HQ |
| BR1-SW | 10.1.100.0/24 | BR1 |

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Invoke-LabBranchTicket.ps1](scripts/Invoke-LabBranchTicket.ps1) | BR1-DC01 | **Answer key** — five ticket injections; `-WhatIf` |

## 8. Implementation Steps

### Task 1 — Healthy reference

Record on a clean state: `nltest /dsgetdc:corp.example.com` (BR1-CL01), `w32tm /query /source` and `/status`
(BR1-DC01), `repadmin /replsummary`, `dcdiag /s:BR1-DC01 /q`, `net share` (BR1-DC01), `Test-ComputerSecureChannel`
(BR1-CL01).

### Task 2 — Injection (partner)

`.\Invoke-LabBranchTicket.ps1 -Ticket T1,T2,T3,T4,T5` on BR1-DC01 (T5 prompts for a throwaway lab password). Restart
the Netlogon service on BR1-DC01 so T4 takes effect.

### Task 3 — Triage in order

| Step | Commands | What it tells you |
|---|---|---|
| Network | `Test-NetConnection 10.0.100.10 -Port 135`; `Test-NetConnection BR1-DC01 -Port 389`; `Get-NetFirewallRule -Enabled True -Action Block -Direction Inbound` | Reachability of RPC endpoint mapper, LDAP, dynamic RPC |
| DNS | `Get-DnsClientServerAddress`; `Resolve-DnsName _ldap._tcp.BR1._sites.dc._msdcs.corp.example.com -Type SRV` | Client uses AD-integrated DNS? SRV records present? |
| Locator | `nltest /dsgetdc:corp.example.com /force`; `nltest /dsgetsite` | Which DC and site the client finds |
| Time | `w32tm /query /source`, `/status`, `/configuration`; `w32tm /monitor` | Source, offset, hierarchy (`NT5DS` vs `NTP`) |
| Replication | `repadmin /replsummary`; `repadmin /showrepl BR1-DC01`; `repadmin /queue` | Error codes (1722 RPC unavailable, 8524 DNS, -2146893022 target principal / time) |
| SYSVOL/Netlogon | `net share`; `dcdiag /test:netlogons /test:sysvolcheck /s:BR1-DC01`; `Get-ItemProperty HKLM:\SYSTEM\CurrentControlSet\Services\Netlogon\Parameters` | Shares withdrawn? `SysvolReady`? DFSR state |
| Secure channel | `Test-ComputerSecureChannel -Verbose`; `nltest /sc_query:corp.example.com`; System log Netlogon 3210/5722 | Trust broken? |

Note the interaction: T2 (7-minute skew) alone also breaks Kerberos between BR1-DC01 and HQ, so replication errors
may show several codes. Fix time before you judge replication.

### Task 4 — Fix and close

Close each ticket with its S-check. Use `repadmin /syncall BR1-DC01 /AdeP` and `w32tm /resync /rediscover` after fixes.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| S1 | `nltest /dsgetdc:corp.example.com` | DC: `\\BR1-DC01`, Dc Site Name: BR1 |
| S2 | `w32tm /query /source` | `DC01.corp.example.com` (or another HQ DC) |
| S3 | `repadmin /replsummary` | `0 / n` failures |
| S4 | `net share` | SYSVOL, NETLOGON |
| S5 | `Test-ComputerSecureChannel` | True |

## 10. Expected Output

```text
PS> nltest /dsgetdc:corp.example.com          # during T1
Getting DC name failed: Status = 1355 0x54b ERROR_NO_SUCH_DOMAIN

PS> w32tm /query /source                       # during T2
time.example.com

PS> repadmin /showrepl BR1-DC01                # during T3 (excerpt)
HQ\DC01 via RPC
    DSA object GUID: 3f1c...
    Last attempt @ 2026-12-29 08:15:02 failed, result 1722 (0x6ba):
        The RPC server is unavailable.

PS> Test-ComputerSecureChannel -Verbose        # during T5 on BR1-CL01
VERBOSE: The secure channel between the local computer and the domain corp.example.com is broken.
False
```

## 11. Troubleshooting Scenarios

<details><summary>Answer key</summary>

| Ticket | Root cause | Fix | Prevention |
|---|---|---|---|
| T1 | Client DNS points to a non-AD resolver (192.0.2.53) → no SRV records → locator fails (1355) | Set DNS to 10.1.100.10, 10.0.100.10 (DHCP option 006 in production) | Never point domain members to external DNS; use forwarders on DCs |
| T2 | BR1-DC01 uses a manual NTP peer that does not exist; clock 7 min ahead → Kerberos skew | `w32tm /config /syncfromflags:domhier /update`, `Restart-Service w32time`, `w32tm /resync /rediscover` | Only the forest-root PDC emulator uses external NTP |
| T3 | Local firewall blocks dynamic RPC from HQ → 1722 | Remove `LAB-Block-RPC-HQ` | Firewall changes on DCs only by GPO; document RPC ranges if restricted |
| T4 | `SysvolReady = 0` → Netlogon withdraws SYSVOL/NETLOGON shares; branch clients get no GPOs/scripts | Set `SysvolReady = 1`, restart Netlogon; confirm DFSR replicated SYSVOL (event 4604 after an initial sync) | Monitor shares with `dcdiag /test:netlogons` |
| T5 | Computer account password changed in AD only → 3210 on member, trust failure | Local admin on BR1-CL01: `Test-ComputerSecureChannel -Repair -Credential (Get-Credential)` | Do not *Reset Account* without a plan; avoid old checkpoints of members |

</details>

## 12. Final Solution

BR1-CL01 uses branch and HQ DNS and finds BR1-DC01; BR1-DC01 follows the domain time hierarchy; the RPC block is
removed and replication is clean; SYSVOL/NETLOGON are shared again; BR1-CL01's secure channel is repaired without
rejoin. S1–S5 met.

## 13. Lessons Learned

- A fixed triage order prevents chasing symptoms (replication errors caused by time, logon errors caused by DNS).
- Most AD outages are DNS, time or network.
- Secure channel problems are repaired, not rejoined.

## 14. Cleanup and Reset

```powershell
# BR1-DC01
Remove-NetFirewallRule -Name LAB-Block-RPC-HQ -ErrorAction SilentlyContinue
Set-ItemProperty HKLM:\SYSTEM\CurrentControlSet\Services\Netlogon\Parameters -Name SysvolReady -Value 1; Restart-Service Netlogon
w32tm /config /syncfromflags:domhier /update; Restart-Service w32time; w32tm /resync /rediscover
```

On BR1-CL01 set DNS back and repair the secure channel, or revert all VMs to the checkpoint from section 3.
