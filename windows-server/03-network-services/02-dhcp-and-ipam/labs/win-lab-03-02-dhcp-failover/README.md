# Lab 03-02 — DHCP Failover with Cisco Relay and IPAM

| Item | Value |
|---|---|
| Lab ID | `win-lab-03-02-dhcp-failover` |
| Track / Module | Windows Server — [03-02 DHCP and IPAM](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) — install, authorize, first scope, failover pair, relay and IPAM |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox (Cisco CSR1000v or IOSv as the relay router) |
| Requirements | Windows Server 2022/2025 evaluation (180-day, free) x4; Windows 11 Enterprise evaluation (90-day, free); Cisco CSR1000v/Catalyst 8000v 17.x or IOSv 15.9 (CML licence or own image); 7 nodes exceed CML-Free — details in section 3 |
| Exam mapping | Modern: AZ-802 networking (DHCP, IPAM) — confirm on learn.microsoft.com; Legacy: MCSA 70-741 "Implement DHCP", "Implement IPAM" |
| Scope | Modern — Windows Server 2022/2025 |
| Validation status | Static review — scripts and router config checked by repository linters, not executed |

## 1. Objective

- Install DHCP on two member servers, create the DHCP security groups and authorize both in AD.
- Build a user scope for VLAN 10 with exclusions, a printer reservation, scope option 003 and server options 006/015 on both servers.
- Create a 50/50 load-balance failover relationship protected by a shared secret entered at a secure prompt.
- Relay client broadcasts from VLAN 10 to both servers with `ip helper-address` on a Cisco router.
- Configure secure DNS dynamic updates with a dedicated credential.
- Provision IPAM with the GPO method and bring both DHCP servers to *Managed* state.

## 2. Scenario

Users on floor 1 (VLAN 10, 10.0.10.0/24) currently depend on a single DHCP
server; when it was patched last month nobody could log on. The infrastructure
team must add a second server in an active/active pair, keep printers on fixed
addresses, register client names securely in DNS and give the network team
visibility of address utilisation through IPAM.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC + DNS for `corp.example.com` | Windows Server 2022/2025 | 2 / 4 GB | 1 |
| SRV-DHCP01 | DHCP failover partner A | Windows Server 2022/2025 Core or Desktop | 2 / 2 GB | 1 |
| SRV-DHCP02 | DHCP failover partner B | Windows Server 2022/2025 | 2 / 2 GB | 1 |
| SRV-IPAM01 | IPAM server (member server, not a DC) | Windows Server 2022/2025 Desktop Experience | 2 / 4 GB | 1 |
| R1 | Inter-VLAN router and DHCP relay | Cisco CSR1000v 17.x (supported on Hyper-V/VMware) or IOSv 15.9 in GNS3/EVE-NG bridged to the host | 1 / 4 GB | 1 |
| CL01 | DHCP client, VLAN 10 | Windows 11 | 2 / 4 GB | 1 |

**Requirements (lab.yaml `requirements`):**

- Windows Server 2022 or 2025 evaluation (180-day, free from the Microsoft Evaluation Center) or licensed media, 4 VMs (IPAM needs Desktop Experience)
- Windows 11 Enterprise evaluation (90-day, free) or Windows 11 Pro/Enterprise licence
- Cisco CSR1000v / Catalyst 8000v 17.x or IOSv 15.9 as relay router (CML reference platform image or own licensed image; CML-Free substitutes IOL-XE)
- Hypervisor or emulator: Hyper-V, VMware Workstation, VirtualBox, GNS3 2.2 (free) or CML 2.x (7 nodes exceed the CML-Free 5-node limit)

This topology has 7 nodes and therefore needs CML (paid tier), GNS3, EVE-NG or a plain hypervisor; it does not fit CML-Free.

## 4. Topology

```mermaid
flowchart LR
    subgraph V100["vSwitch LAB-TRUNK — VLAN 100 servers 10.0.100.0/24"]
        DC01["DC01<br/>10.0.100.10"]
        D1["SRV-DHCP01<br/>10.0.100.21"]
        D2["SRV-DHCP02<br/>10.0.100.22"]
        IPAM["SRV-IPAM01<br/>10.0.100.25"]
    end
    subgraph V10["vSwitch LAB-TRUNK — VLAN 10 users 10.0.10.0/24"]
        CL01["CL01<br/>DHCP client"]
    end
    R1["R1 (CSR1000v)<br/>Gi1 10.0.100.1/24<br/>Gi2 10.0.10.1/24<br/>helper .21 / .22"]
    V100 --- |"Gi1 — VLAN 100"| R1
    R1 --- |"Gi2 — VLAN 10"| V10
    D1 <-. "failover TCP 647" .-> D2
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | Description |
|---|---|---|---|---|
| R1 | GigabitEthernet1 | 10.0.100.1/24 | — | Server VLAN 100 gateway |
| R1 | GigabitEthernet2 | 10.0.10.1/24 | — | User VLAN 10 gateway, DHCP relay |
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | DC, DNS |
| SRV-DHCP01 | Ethernet | 10.0.100.21/24 | 10.0.100.1 | DHCP partner A |
| SRV-DHCP02 | Ethernet | 10.0.100.22/24 | 10.0.100.1 | DHCP partner B |
| SRV-IPAM01 | Ethernet | 10.0.100.25/24 | 10.0.100.1 | IPAM |
| CL01 | Ethernet | DHCP (10.0.10.50–10.0.10.254) | 10.0.10.1 (option 003) | Client |
| PRN-FLOOR1 | — | 10.0.10.60 (reservation, MAC 00-15-5D-0A-0A-60) | 10.0.10.1 | Printer (simulated) |

Scope `VLAN10-USERS`: 10.0.10.1–10.0.10.254, exclusion 10.0.10.1–10.0.10.49, lease 8 days.

## 6. VLAN Table

| Hyper-V vSwitch | VLAN | Subnet | Members | Mode |
|---|---|---|---|---|
| LAB-TRUNK (Private) | 100 | 10.0.100.0/24 | DC01, SRV-DHCP01, SRV-DHCP02, SRV-IPAM01, R1 vNIC 1 | `Set-VMNetworkAdapterVlan -Access -VlanId 100` |
| LAB-TRUNK (Private) | 10 | 10.0.10.0/24 | CL01, R1 vNIC 2 | `Set-VMNetworkAdapterVlan -Access -VlanId 10` |

R1 uses two access-mode vNICs (one per VLAN) so no 802.1Q subinterfaces are needed. On VMware/VirtualBox use two LAN segments / internal networks (`LAB-100`, `LAB-10`).

## 7. Configuration Files

| File | Device | Purpose |
|---|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | Interfaces, dual `ip helper-address`, restricted UDP forwarding |
| [scripts/Install-DhcpLabServer.ps1](scripts/Install-DhcpLabServer.ps1) | SRV-DHCP01, SRV-DHCP02 | Role, security groups, AD authorization, server options, DNS credential |
| [scripts/New-DhcpLabScopeFailover.ps1](scripts/New-DhcpLabScopeFailover.ps1) | SRV-DHCP01 | Scope, exclusion, options, reservation, failover relationship |
| [scripts/Initialize-IpamLab.ps1](scripts/Initialize-IpamLab.ps1) | SRV-IPAM01 | IPAM feature, GPO provisioning, discovery |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Network.** Create `LAB-TRUNK`, attach VMs with the VLAN IDs above, import the CSR1000v VHDX and paste [R1.cfg](configs/final/R1.cfg). From DC01, `Test-NetConnection 10.0.10.1` must succeed.

**Task 2 — Service account for DNS updates (DC01).**

```powershell
New-ADUser -Name 'svc-dhcpdns' -SamAccountName 'svc-dhcpdns' -Path 'OU=Service Accounts,DC=corp,DC=example,DC=com' `
    -AccountPassword (Read-Host -AsSecureString 'svc-dhcpdns password') -Enabled $true -PasswordNeverExpires $true
```

The account needs no group memberships: a normal user can create records in a secure zone and becomes their owner.

**Task 3 — Install and authorize both DHCP servers.** Run on each server (Enterprise Admin rights are needed for authorization):

```powershell
.\Install-DhcpLabServer.ps1 -DnsServer 10.0.100.10 -DnsDomain corp.example.com -WhatIf
.\Install-DhcpLabServer.ps1 -DnsServer 10.0.100.10 -DnsDomain corp.example.com
```

The script prompts for the `CORP\svc-dhcpdns` credential with `Get-Credential`.

**Task 4 — Scope and failover (SRV-DHCP01 only).** The failover cmdlet creates the scope on the partner for you.

```powershell
.\New-DhcpLabScopeFailover.ps1 -PartnerServer srv-dhcp02.corp.example.com -WhatIf
.\New-DhcpLabScopeFailover.ps1 -PartnerServer srv-dhcp02.corp.example.com
```

You are prompted for the shared secret with `Read-Host -AsSecureString`; it is converted to the string the cmdlet requires only in memory and zeroed afterwards.

**Task 5 — Client test.** On CL01: `ipconfig /release`, `ipconfig /renew`, `ipconfig /all`. Then stop the DHCP service on SRV-DHCP01 and renew again — SRV-DHCP02 must answer.

**Task 6 — IPAM.**

```powershell
# On SRV-IPAM01 (Domain Admin — the GPO step creates GPOs in the domain)
.\Initialize-IpamLab.ps1 -Domain corp.example.com -GpoPrefix IPAM -WhatIf
.\Initialize-IpamLab.ps1 -Domain corp.example.com -GpoPrefix IPAM
```

`Invoke-IpamGpoProvisioning` creates the GPOs `IPAM_DHCP`, `IPAM_DNS` and `IPAM_DC_NPS`, linked at the domain but security-filtered so that they apply to no server yet. The script then runs server discovery and sets the DHCP and DNS servers to *Managed*, which adds their computer accounts to the GPO security filters. Run `gpupdate /force` on SRV-DHCP01/02 and DC01, then refresh *Server Inventory* in the IPAM console.

## 9. Verification

| Check | Command | Proves |
|---|---|---|
| Authorization | `Get-DhcpServerInDC` | Both servers authorized |
| Scope | `Get-DhcpServerv4Scope -ComputerName srv-dhcp02` | Scope replicated to partner |
| Options | `Get-DhcpServerv4OptionValue -ScopeId 10.0.10.0 -All` | 003 = 10.0.10.1, 006/015 present |
| Failover | `Get-DhcpServerv4Failover` | State Normal, LoadBalance 50/50, MCLT 1 h |
| Relay | `show ip interface GigabitEthernet2 \| include Helper` | Both helpers configured |
| Lease | `Get-DhcpServerv4Lease -ScopeId 10.0.10.0` on both servers | CL01 lease visible on both (replicated) |
| DNS registration | `Resolve-DnsName cl01.corp.example.com`; `Resolve-DnsName <lease-ip>` | A and PTR registered |
| IPAM | `Get-IpamServerInventory` | DHCP servers Managed, access Unblocked |

## 10. Expected Output

Representative output.

```text
PS C:\> Get-DhcpServerv4Failover

Name                  : DHCP01-DHCP02
PartnerServer         : srv-dhcp02.corp.example.com
Mode                  : LoadBalance
LoadBalancePercent    : 50
ServerRole            :
ReservePercent        :
MaxClientLeadTime     : 01:00:00
StateSwitchInterval   : 00:30:00
State                 : Normal
ScopeId               : {10.0.10.0}
AutoStateTransition   : True
EnableAuth            : True
```

```text
R1# show ip interface GigabitEthernet2 | include Helper|Internet address
  Internet address is 10.0.10.1/24
  Helper addresses are 10.0.100.21
                       10.0.100.22
```

```text
C:\> ipconfig /all   (CL01, abbreviated)
   DHCP Enabled. . . . . . . . . . . : Yes
   IPv4 Address. . . . . . . . . . . : 10.0.10.50(Preferred)
   Lease Obtained. . . . . . . . . . : Saturday, 28 November 2026 10:02:11
   Lease Expires . . . . . . . . . . : Sunday, 6 December 2026 10:02:11
   Default Gateway . . . . . . . . . : 10.0.10.1
   DHCP Server . . . . . . . . . . . : 10.0.100.21
   DNS Servers . . . . . . . . . . . : 10.0.100.10
   Connection-specific DNS Suffix  . : corp.example.com
```

## 11. Troubleshooting Scenarios

**Fault A — DHCP server not authorized**

- *Break it:* `Remove-DhcpServerInDC -DnsName srv-dhcp02.corp.example.com -IPAddress 10.0.100.22`, restart the service, then stop the service on SRV-DHCP01.
- *Symptoms:* CL01 falls back to APIPA (169.254.x.x) on renew; with both servers running, roughly half of new clients are slow to obtain an address (only DHCP01 answers its hash bucket immediately, the rest after a retry delay).
- *Diagnose:* `Get-DhcpServerInDC` lists only one server; on SRV-DHCP02 `Get-WinEvent -LogName System | Where-Object Id -eq 1046` — "The DHCP/BINL service on the local machine, belonging to the Windows Administrative domain corp.example.com, has determined that it is not authorized to start."
- *Root cause:* AD authorization removed; the service refuses to lease.
- *Fix:* `Add-DhcpServerInDC -DnsName srv-dhcp02.corp.example.com -IPAddress 10.0.100.22`; `Restart-Service DHCPServer`.

**Fault B — Scope option 003 (router) missing**

- *Break it:* `Remove-DhcpServerv4OptionValue -ScopeId 10.0.10.0 -OptionId 3` on SRV-DHCP01, then `Invoke-DhcpServerv4FailoverReplication -Name DHCP01-DHCP02 -Force`.
- *Symptoms:* CL01 gets 10.0.10.x and can ping 10.0.10.1, but cannot reach DC01 (10.0.100.10); domain logon fails with "no logon servers"; `ipconfig` shows an empty Default Gateway.
- *Diagnose:* `Get-DhcpServerv4OptionValue -ScopeId 10.0.10.0 -All` — no OptionId 3; `route print` on CL01 has no 0.0.0.0 route.
- *Root cause:* router option deleted and replicated to the partner.
- *Fix:* `Set-DhcpServerv4OptionValue -ScopeId 10.0.10.0 -Router 10.0.10.1`, replicate, `ipconfig /renew` on clients.

**Fault C — Relay points to only one server**

- *Break it:* on R1 `interface GigabitEthernet2` → `no ip helper-address 10.0.100.22`; stop DHCP on SRV-DHCP01.
- *Symptoms:* clients in VLAN 10 fail although SRV-DHCP02 is healthy and failover is in COMMUNICATION INTERRUPTED.
- *Diagnose:* `show ip interface Gi2`; `Get-DhcpServerv4Failover` on DHCP02 shows CommunicationInterrupted; packet capture on DHCP02 shows no DISCOVER.
- *Fix:* re-add the helper. Explain why: failover only helps if both servers *receive* the broadcast.

**Fault D — Failover partner unreachable (TCP 647 blocked)**

- *Break it:* on SRV-DHCP02 `New-NetFirewallRule -DisplayName 'Block DHCP failover' -Direction Inbound -Protocol TCP -LocalPort 647 -Action Block`.
- *Symptoms:* state changes to *CommunicationInterrupted*; after the 30-minute switchover interval both servers enter *PartnerDown* and leases diverge.
- *Diagnose:* `Test-NetConnection srv-dhcp02 -Port 647`; DHCP Server Operational log events 20252/20253.
- *Fix:* remove the block rule; the relationship moves through RECOVER to NORMAL.

## 12. Final Solution

- R1: [configs/final/R1.cfg](configs/final/R1.cfg) — Gi1 10.0.100.1/24, Gi2 10.0.10.1/24 with helpers 10.0.100.21 and 10.0.100.22, UDP forwarding limited to DHCP.
- SRV-DHCP01/02: authorized, server options 006 = 10.0.100.10 and 015 = corp.example.com on both, DNS updates as `CORP\svc-dhcpdns` ([Install-DhcpLabServer.ps1](scripts/Install-DhcpLabServer.ps1)).
- Scope `VLAN10-USERS` 10.0.10.0/24, exclusion .1–.49, reservation PRN-FLOOR1 .60, option 003, load-balance failover `DHCP01-DHCP02` 50/50, MCLT 1 h, auto state transition 30 min ([New-DhcpLabScopeFailover.ps1](scripts/New-DhcpLabScopeFailover.ps1)).
- SRV-IPAM01: IPAM provisioned with prefix `IPAM`, domain discovery for `corp.example.com`, DHCP and DNS servers Managed ([Initialize-IpamLab.ps1](scripts/Initialize-IpamLab.ps1)).

## 13. Lessons Learned

- Authorization is the first thing to check when a domain DHCP server is silent — event 1046 says it explicitly.
- Failover replicates scope configuration and leases, not server options; build server options on both partners (or use scope options only).
- The relay must point at **both** partners; otherwise failover provides no redundancy for remote subnets.
- After any scope change on one partner, run `Invoke-DhcpServerv4FailoverReplication`; configuration drift is the most common failover issue.
- Use a dedicated DNS update credential so records survive a failover and are not owned by one computer account.
- IPAM's GPO provisioning only grants access; servers become manageable after they are marked *Managed* and the GPOs have applied.

> **ملاحظة:** الخيار 003 يُضبط على مستوى الـ scope لأن لكل شبكة فرعية بوابة مختلفة، بينما الخياران 006 و015 يمكن ضبطهما على مستوى الخادم لكن يجب تكرارهما يدوياً على الشريكين.

## 14. Cleanup and Reset

1. **Undo deliberate faults** from section 11 (authorization, option 003, relay list, TCP 647) or revert as below.
2. **Revert checkpoints.** Take `pre-lab-03-02` on SRV-DHCP01, SRV-DHCP02, SRV-IPAM01 and CL01 before Task 1 and restore them with
   `Restore-VMCheckpoint -VMName <vm> -Name 'pre-lab-03-02' -Confirm:$false`. DC01 holds AD objects created by the lab, so clean it
   with the commands below instead of reverting it alone.
3. **Remove the objects without checkpoints.** On SRV-DHCP01: `Remove-DhcpServerv4Failover -Name DHCP01-DHCP02 -Force`, then
   `Remove-DhcpServerv4Scope -ScopeId 10.0.10.0 -Force` on both servers. Unauthorize both servers in AD:
   `Remove-DhcpServerInDC -DnsName srv-dhcp01.corp.example.com -IPAddress 10.0.100.21` (and `srv-dhcp02` / 10.0.100.22).
   On DC01 remove the IPAM GPOs (`Get-GPO -All | Where-Object DisplayName -like 'IPAM_*' | Remove-GPO`) and the DNS update account
   created for DHCP if you no longer need it. Uninstall IPAM with `Uninstall-WindowsFeature IPAM` and drop its WID database by reverting SRV-IPAM01.
4. **Router.** On R1 `write erase` and `reload` (answer *no* to save), or paste a blank configuration for the next attempt.
5. **Client.** `ipconfig /release`; `ipconfig /flushdns`.
6. **Emulator project.** GNS3: delete the project in `python3 tools/gns3_launcher.py` or rebuild it with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace`. CML: stop, wipe and delete the lab.

> Labs 03-02-02 and 03-02-03 reuse DC01, SRV-DHCP01/02 and CL01; keep the AD authorization if you continue directly.
