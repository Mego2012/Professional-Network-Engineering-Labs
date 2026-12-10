# Lab 03-02-02 — Multi-Scope DHCP Design with Policies, Superscope, Reservations and DHCPv6 Relay

| Item | Value |
|---|---|
| Lab ID | `win-lab-03-02-02-dhcp-multiscope-policies-ipv6` |
| Track / Module | Windows Server — [03-02 DHCP and IPAM](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — real-world multi-subnet design with Cisco relay, policies and IPv6 |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | GNS3, EVE-NG, CML (not CML-Free: 7 nodes), Hyper-V/VMware for the Windows VMs bridged to the emulator |
| Requirements | Windows Server 2022/2025 evaluation (180-day, free) x2; Windows 11 Enterprise evaluation (90-day, free); Cisco IOSv 15.9 (CML licence or own image); VPCS (free) — details in section 3 |
| Exam mapping | Modern: AZ-802 DHCP role, scopes and reservations (confirm on learn.microsoft.com); Legacy: MCSA 70-741 "Implement DHCP" |
| Scope | Modern — Windows Server 2022/2025, Cisco IOS 15.9 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Design one DHCP server for four IPv4 subnets behind a Cisco relay and explain how the relay agent address (`giaddr`) selects the scope.
- Grow a full user subnet without renumbering: secondary address on the router plus a DHCP **superscope** (multinet).
- Hand different settings to different device types in the same subnet with **DHCP policies** (vendor class, MAC OUI) and a custom option 150.
- Reserve printer addresses by MAC, enable DNS **name protection** and conflict detection.
- Deliver stateful **DHCPv6** through `ipv6 dhcp relay destination` with RA M/O flags, and verify addresses and options on Windows 11.

## 2. Scenario

Floor 1 at Corp Example has grown: the USERS subnet 10.0.10.0/24 is at 95 % utilisation, IP phones arrive next week
and expect their TFTP server in option 150, printers must keep fixed addresses without static configuration, and the
network team is rolling out IPv6 with central address assignment (no SLAAC) so that every address is logged.
Corporate Windows laptops should keep long leases and register in DNS; personal devices on the same VLAN get short leases.
All of this must run on one DHCP server (failover is added in lab 03-02-03) with R1 as relay.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS (IPv4 + IPv6) | Windows Server 2022/2025 | 2 / 4 GB | 1 |
| SRV-DHCP01 | DHCPv4 + DHCPv6 server | Windows Server 2022/2025 | 2 / 2 GB | 1 |
| R1 | Router, DHCPv4/DHCPv6 relay | Cisco IOSv 15.9 | 1 / 512 MB | 1 |
| CL01 | Domain client in USERS | Windows 11 Pro/Enterprise | 2 / 4 GB | 1 |
| PH01 | Simulated IP phone | VPCS (CML: Alpine) | — | 1 |
| PRN01 | Simulated printer | VPCS (CML: Alpine) | — | 1 |
| LAB-SW | Server segment | Hyper-V private switch / GNS3 Ethernet switch | — | 1 |

Prerequisite: DC01 is a DC for `corp.example.com` with an IPv6 address `2001:db8:0:100::10/64`. SRV-DHCP01 is a
domain member with `2001:db8:0:100::21/64` and `10.0.100.21/24` (gateway 10.0.100.1 / 2001:db8:0:100::1).

**Requirements (lab.yaml `requirements`):**

- Windows Server 2022 or 2025 evaluation (180-day, free from the Microsoft Evaluation Center) or licensed media, 2 VMs
- Windows 11 Enterprise evaluation (90-day, free) or Windows 11 Pro/Enterprise licence
- Cisco IOSv 15.9 (CML reference platform image or own licensed image; CML-Free substitutes IOL-XE)
- VPCS (free, built into GNS3); CML uses Alpine Linux nodes (`udhcpc`)
- Emulator: GNS3 2.2 (free), EVE-NG Community (free) or CML 2.x — **7 nodes exceed the CML-Free 5-node limit**

VPCS MAC addresses start with `00:50:79:66:68` — this is what the "phone" policy matches. On CML Alpine nodes, change the
policy to the OUI of those nodes (`ip link show eth0`).

## 4. Topology

```mermaid
flowchart LR
    subgraph SRV["LAB-SW — 10.0.100.0/24, 2001:db8:0:100::/64"]
        DC01["DC01<br/>Ethernet 10.0.100.10<br/>2001:db8:0:100::10"]
        DHCP["SRV-DHCP01<br/>Ethernet 10.0.100.21<br/>2001:db8:0:100::21"]
    end
    R1["R1 (IOSv)<br/>Gi0/0 10.0.100.1"]
    CL01["CL01<br/>USERS 10.0.10.0/24 + 10.0.11.0/24<br/>2001:db8:0:10::/64"]
    PH01["PH01 (VPCS)<br/>VOICE 10.0.20.0/24"]
    PRN01["PRN01 (VPCS)<br/>PRINTERS 10.0.40.0/24"]
    R1 -- "Gi0/0" --- SRV
    R1 -- "Gi0/1 10.0.10.1 / sec 10.0.11.1<br/>2001:db8:0:10::1, helper + v6 relay" --- CL01
    R1 -- "Gi0/2 10.0.20.1, helper" --- PH01
    R1 -- "Gi0/3 10.0.40.1, helper" --- PRN01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | Description |
|---|---|---|---|---|
| R1 | Gi0/0 | 10.0.100.1/24 | 2001:db8:0:100::1/64 | Servers |
| R1 | Gi0/1 | 10.0.10.1/24, secondary 10.0.11.1/24 | 2001:db8:0:10::1/64 | USERS, helper 10.0.100.21, v6 relay 2001:db8:0:100::21 |
| R1 | Gi0/2 | 10.0.20.1/24 | — | VOICE, helper 10.0.100.21 |
| R1 | Gi0/3 | 10.0.40.1/24 | — | PRINTERS, helper 10.0.100.21 |
| DC01 | Ethernet | 10.0.100.10/24 | 2001:db8:0:100::10/64 | DNS for v4 and v6 |
| SRV-DHCP01 | Ethernet | 10.0.100.21/24 | 2001:db8:0:100::21/64 | DHCP |
| CL01 | Ethernet | DHCP (10.0.10.50–.254 / 10.0.11.10–.254) | DHCPv6 (`::1000`–`::1fff`) | Client |
| PH01 | eth0 | DHCP, policy range 10.0.20.100–.199 | — | Phone |
| PRN01 | eth0 | Reservation 10.0.40.20 | — | Printer |

Scope design:

| Scope | Range | Exclusions | Lease | Options | Policies |
|---|---|---|---|---|---|
| USERS-A 10.0.10.0/24 | .1–.254 | .1–.49 | 1 day | 003 = 10.0.10.1 | `Corp-Windows`: 8-day lease, 015 corp.example.com |
| USERS-B 10.0.11.0/24 | .1–.254 | .1–.9 | 1 day | 003 = 10.0.11.1 | `Corp-Windows` |
| Superscope `USERS-FLOOR1` | A + B | — | — | — | — |
| VOICE 10.0.20.0/24 | .10–.250 | — | 8 days | 003 = 10.0.20.1 | `IP-Phones` (MAC `005079*`): range .100–.199, option 150 = 10.0.100.60 |
| PRINTERS 10.0.40.0/24 | .10–.100 | — | 30 days | 003 = 10.0.40.1 | — (reservations) |
| v6 USERS 2001:db8:0:10::/64 | whole prefix | `::1`–`::fff`, `::2000`–`::ffff:ffff:ffff:ffff` | preferred 4 h / valid 8 h | DNS 2001:db8:0:100::10, search list corp.example.com | — |

Server options (all scopes): 006 = 10.0.100.10, 015 = corp.example.com.

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | R1 port |
|---|---|---|---|---|
| 100 | SERVERS | 10.0.100.0/24, 2001:db8:0:100::/64 | 10.0.100.1 | Gi0/0 |
| 10 | USERS | 10.0.10.0/24 + 10.0.11.0/24, 2001:db8:0:10::/64 | 10.0.10.1 / 10.0.11.1 | Gi0/1 |
| 20 | VOICE | 10.0.20.0/24 | 10.0.20.1 | Gi0/2 |
| 40 | PRINTERS | 10.0.40.0/24 | 10.0.40.1 | Gi0/3 |

Each VLAN is a routed port on R1 in this lab (no trunk) to keep the node count low; in production these would be SVIs or subinterfaces.

## 7. Configuration Files

| File | Device | Purpose |
|---|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | Interfaces, secondary address, helpers, RA flags, DHCPv6 relay |
| [scripts/New-DhcpLabMultiScope.ps1](scripts/New-DhcpLabMultiScope.ps1) | SRV-DHCP01 | Option 150 definition, scopes, superscope, policies, reservation, DNS settings, DHCPv6 scope |
| [scripts/Test-DhcpLabClient.ps1](scripts/Test-DhcpLabClient.ps1) | CL01 | Renew v4/v6 and check address, gateway, options and DNS registration |

## 8. Implementation Steps

**Task 1 — Router.** Paste [R1.cfg](configs/final/R1.cfg) and replace the `CHANGE_ME_LAB_ONLY` placeholders on the device.
Note why the `no ip forward-protocol udp …` lines are there: `ip helper-address` relays eight UDP services by default (TFTP, DNS,
Time, NetBIOS, TACACS…), not only DHCP.

**Task 2 — DHCP server.** On SRV-DHCP01 (role installed and authorized as in lab 03-02; otherwise `Install-WindowsFeature DHCP -IncludeManagementTools` and `Add-DhcpServerInDC`):

```powershell
.\New-DhcpLabMultiScope.ps1 -PrinterMac '00-50-79-66-68-02' -WhatIf
.\New-DhcpLabMultiScope.ps1 -PrinterMac '00-50-79-66-68-02'
```

Read the PRN01 MAC with `show ip` in VPCS first. The script, in order:

1. Defines vendor-neutral option **150 (TFTP server)** as a multi-valued IPv4 option (`Add-DhcpServerv4OptionDefinition`) — it does not exist by default.
2. Sets server options 006/015 and conflict detection (`Set-DhcpServerSetting -ConflictDetectionAttempts 2`).
3. Creates USERS-A and USERS-B and binds them in the superscope `USERS-FLOOR1`. The relay always uses the **primary** address
   (10.0.10.1) as giaddr; without the superscope the server would only ever offer from USERS-A.
4. Creates policy `Corp-Windows` on both USERS scopes with condition `-VendorClass 'EQ,Microsoft Windows 2000 Options'` (Windows clients send
   vendor class `MSFT 5.0`, which maps to that built-in class) — 8-day lease and option 015. Other devices keep the 1-day scope lease.
5. Creates VOICE with policy `IP-Phones` (`-MacAddress 'EQ,005079*'`), an IP range inside the scope for that policy and option 150 on the policy.
6. Creates PRINTERS and the reservation for PRN01.
7. Enables DNS **name protection** (DHCID records) and `DynamicUpdates Always` on the USERS scopes.
8. Creates the stateful DHCPv6 scope for `2001:db8:0:10::/64` with exclusions and options 23/24 (DNS servers / domain search list).

**Task 3 — Clients.**

```text
PH01> ip dhcp
PH01> show ip            ! expect 10.0.20.1xx, GATEWAY 10.0.20.1
PRN01> ip dhcp           ! expect 10.0.40.20
```

```powershell
# CL01
.\Test-DhcpLabClient.ps1
```

**Task 4 — Exhaust USERS-A to prove the superscope.** On SRV-DHCP01 temporarily add an exclusion that leaves no free address in USERS-A:
`Add-DhcpServerv4ExclusionRange -ScopeId 10.0.10.0 -StartRange 10.0.10.50 -EndRange 10.0.10.254`, then on CL01 `ipconfig /release; ipconfig /renew`.
CL01 now gets 10.0.11.x with gateway 10.0.11.1 (still on the same wire). Remove the exclusion afterwards
(`Remove-DhcpServerv4ExclusionRange -ScopeId 10.0.10.0 -StartRange 10.0.10.50 -EndRange 10.0.10.254`).

**Task 5 — Observe the relay.** On R1 `debug ip dhcp server packet` is for the IOS DHCP server, not the relay; use
`show ip interface GigabitEthernet0/1 | include Helper` and `show ipv6 dhcp interface GigabitEthernet0/1`, and on the server the audit log
`C:\Windows\System32\dhcp\DhcpSrvLog-<Day>.log` (event IDs 10 = new lease, 11 = renew).

## 9. Verification

| Check | Command | Proves |
|---|---|---|
| Scopes and superscope | `Get-DhcpServerv4Scope; Get-DhcpServerv4Superscope` | Four scopes, USERS-A/B in `USERS-FLOOR1` |
| Policies | `Get-DhcpServerv4Policy -ScopeId 10.0.20.0; Get-DhcpServerv4PolicyIPRange -ScopeId 10.0.20.0 -Name IP-Phones` | Phone policy, condition and range |
| Option 150 on policy | `Get-DhcpServerv4OptionValue -ScopeId 10.0.20.0 -PolicyName IP-Phones` | 150 = 10.0.100.60 |
| Leases | `Get-DhcpServerv4Lease -ScopeId 10.0.20.0`, `-ScopeId 10.0.40.0` | PH01 in .100–.199, PRN01 = .20 (Reservation) |
| Windows policy applied | `Get-DhcpServerv4Lease -ScopeId 10.0.10.0 \| Select IPAddress,HostName,PolicyName,LeaseExpiryTime` | CL01 lease from `Corp-Windows`, ~8 days |
| DHCPv6 | `Get-DhcpServerv6Lease -Prefix 2001:db8:0:10::`; on CL01 `ipconfig /all` | Address in `::1000`–`::1fff`, DHCPv6 IAID/DUID shown |
| Relay | `show ip interface Gi0/1 \| include Helper`; `show ipv6 dhcp interface Gi0/1` | Helper 10.0.100.21; relay destination 2001:db8:0:100::21 |
| RA flags | `show ipv6 interface Gi0/1 \| include managed\|other` | M and O flags set |
| Name protection | `Get-DhcpServerv4DnsSetting -ScopeId 10.0.10.0` | `NameProtection True` |

## 10. Expected Output

Representative output; MACs, lease times and DUIDs will differ.

```text
PS C:\> Get-DhcpServerv4Superscope

SuperscopeName  ScopeId
--------------  -------
USERS-FLOOR1    {10.0.10.0, 10.0.11.0}

PS C:\> Get-DhcpServerv4Lease -ScopeId 10.0.20.0 | Format-Table IPAddress,ClientId,PolicyName,AddressState

IPAddress    ClientId           PolicyName AddressState
---------    --------           ---------- ------------
10.0.20.100  00-50-79-66-68-01  IP-Phones  Active
```

```text
R1# show ipv6 dhcp interface GigabitEthernet0/1
GigabitEthernet0/1 is in relay mode
  Relay destinations:
    2001:DB8:0:100::21
```

```text
PS C:\> .\Test-DhcpLabClient.ps1

Check                 Result Detail
-----                 ------ ------
IPv4 from DHCP        Pass   10.0.10.50 / gw 10.0.10.1
IPv4 lease length     Pass   8 days (Corp-Windows policy)
DNS suffix            Pass   corp.example.com
IPv6 from DHCPv6      Pass   2001:db8:0:10::1000 (Dhcp)
IPv6 DNS server       Pass   2001:db8:0:100::10
```

```text
PH01> show ip
NAME        : PH01[1]
IP/MASK     : 10.0.20.100/24
GATEWAY     : 10.0.20.1
DHCP SERVER : 10.0.100.21
```

## 11. Troubleshooting Scenarios

**Fault A — Secondary subnet without a superscope**

- *Break it:* `Remove-DhcpServerv4Superscope -SuperscopeName USERS-FLOOR1 -Force` (scopes stay) and keep the exhaustion exclusion from Task 4.
- *Symptoms:* CL01 gets APIPA 169.254.x.x after `ipconfig /renew`; USERS-B shows free addresses.
- *Diagnose:* `Get-DhcpServerv4ScopeStatistics` (USERS-A 100 % in use); the server audit log shows *"scope full"* style entries (event code 14 —
  *a lease request could not be satisfied because the scope's address pool was exhausted*) for giaddr 10.0.10.1.
- *Root cause:* the server selects the scope from giaddr (10.0.10.1, the primary address). Only a superscope lets it offer from another scope on the same wire.
- *Fix:* `Add-DhcpServerv4Superscope -SuperscopeName USERS-FLOOR1 -ScopeId 10.0.10.0,10.0.11.0`.

**Fault B — Phone policy never matches**

- *Break it:* `Set-DhcpServerv4Policy -ScopeId 10.0.20.0 -Name IP-Phones -MacAddress 'EQ,00155D*'` (Hyper-V OUI instead of the phones').
- *Symptoms:* PH01 gets an address from .10–.99/.200–.250 and no option 150; phones would not find their TFTP server.
- *Diagnose:* `Get-DhcpServerv4Lease -ScopeId 10.0.20.0` → `PolicyName` empty; compare `Get-DhcpServerv4Policy -ScopeId 10.0.20.0 | Select Name,MacAddress` with the client MAC.
- *Fix:* restore `EQ,005079*`. Policies are evaluated in processing order; the first match wins, so also check `ProcessingOrder` when several policies exist.

**Fault C — `ip helper-address` missing on one interface**

- *Break it:* `interface GigabitEthernet0/3` / `no ip helper-address 10.0.100.21`.
- *Symptoms:* PRN01 `ip dhcp` → *"Can't find dhcp server"*; other VLANs work.
- *Diagnose:* `show ip interface Gi0/3 | include Helper` shows *Helper address is not set*; no DISCOVER reaches the server (no audit log line for the reservation MAC).
- *Fix:* re-add the helper. A reservation does not help a client whose broadcast never leaves its VLAN.

**Fault D — DHCPv6 clients fall back to SLAAC or get nothing**

- *Break it:* `interface GigabitEthernet0/1` / `no ipv6 nd managed-config-flag` and `no ipv6 nd prefix 2001:DB8:0:10::/64 no-autoconfig`.
- *Symptoms:* CL01 shows an EUI-64/random `2001:db8:0:10:…` address of type *Public* from SLAAC, no DHCPv6 lease; `Get-DhcpServerv6Lease` is empty.
- *Diagnose:* `show ipv6 interface Gi0/1` (no "hosts use DHCP to obtain routable addresses"); on CL01 `Get-NetIPAddress -AddressFamily IPv6 | Select IPAddress,PrefixOrigin`
  (`RouterAdvertisement` instead of `Dhcp`).
- *Root cause:* hosts start stateful DHCPv6 only when the RA sets M; the A flag in the prefix information lets them build SLAAC addresses.
- *Fix:* restore both interface commands; on CL01 `ipconfig /renew6`.

## 12. Final Solution

- **R1:** [configs/final/R1.cfg](configs/final/R1.cfg).
- **SRV-DHCP01:** [New-DhcpLabMultiScope.ps1](scripts/New-DhcpLabMultiScope.ps1) — option 150 definition; server options 006/015; scopes USERS-A, USERS-B (superscope USERS-FLOOR1), VOICE, PRINTERS;
  policies `Corp-Windows` and `IP-Phones`; reservation PRN01 = 10.0.40.20; name protection; DHCPv6 scope `2001:db8:0:10::/64`.
- **Clients:** CL01 passes [Test-DhcpLabClient.ps1](scripts/Test-DhcpLabClient.ps1); PH01 in .100–.199 with option 150; PRN01 = 10.0.40.20.

## 13. Lessons Learned

- The relay's giaddr selects the scope; a secondary subnet needs a superscope (or the relay agent's link-selection suboption, which Windows supports but IOS relay does not insert by default).
- Policies let one scope serve device classes differently. Match on what the client really sends (vendor class, MAC OUI, user class, FQDN) and verify with `PolicyName` in the lease table.
- Custom options such as 150 must be defined before they can be set.
- Stateful DHCPv6 is controlled by the router's RA (M/O flags and the A flag of the prefix), not by the DHCP server.
- Name protection prevents a non-Windows device from hijacking an existing DNS name through DHCP updates.

References: Microsoft Learn — [DHCP policies](https://learn.microsoft.com/windows-server/networking/technologies/dhcp/dhcp-policies),
[DhcpServer module](https://learn.microsoft.com/powershell/module/dhcpserver/); Cisco — IPv6 DHCP relay configuration guide for IOS 15.

## 14. Cleanup and Reset

1. **SRV-DHCP01:** `Remove-DhcpServerv4Superscope -SuperscopeName USERS-FLOOR1 -Force`;
   `'10.0.10.0','10.0.11.0','10.0.20.0','10.0.40.0' | ForEach-Object { Remove-DhcpServerv4Scope -ScopeId $_ -Force }`;
   `Remove-DhcpServerv6Scope -Prefix 2001:db8:0:10:: -Force`; `Remove-DhcpServerv4OptionDefinition -OptionId 150`;
   reset conflict detection with `Set-DhcpServerSetting -ConflictDetectionAttempts 0`. Or revert checkpoint `pre-lab-03-02-02`.
2. **R1:** `write erase`, `reload` (answer *no* to save) — or keep it for lab 03-02-03, which reuses the relay.
3. **Clients:** CL01 `ipconfig /release`, `ipconfig /release6`; VPCS `clear ip`.
4. **DNS:** remove the client records registered during the lab (`Get-DnsServerResourceRecord -ZoneName corp.example.com -Name cl01` …) only if you also delete CL01.
5. **Emulator project.** GNS3: delete in `python3 tools/gns3_launcher.py` or rebuild with
   `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace --push-configs`. CML/EVE-NG: stop, wipe and delete the lab.
