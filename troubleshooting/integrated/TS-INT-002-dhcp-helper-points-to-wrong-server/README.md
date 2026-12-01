# TS-INT-002 — Clients in VLAN 10 get no DHCP lease from the Windows DHCP server

| Item | Value |
|---|---|
| Domain | Integrated (Cisco DHCP relay ↔ Windows DHCP) |
| Difficulty | Intermediate |
| Systems | DSW1 (Layer 3 relay), ASW1 (access) — IOSvL2; DHCP01 (10.0.100.12), SRV-FS01 (10.0.100.21) |
| Related module | [Windows Server — DHCP and IPAM](../../../windows-server/03-network-services/02-dhcp-and-ipam/) |
| Validation status | Static review — not executed on an emulator or lab host |

## Scenario

```mermaid
flowchart LR
    PC["PC VLAN 10"] --> ASW1["ASW1"]
    PH["IP phone VLAN 20"] --> ASW1
    ASW1 -- "trunk 10,20,99" --> DSW1["DSW1<br/>Vlan10 10.0.10.1 helper ??<br/>Vlan20 10.0.20.1 helper 10.0.100.12"]
    DSW1 -- "Vlan100 10.0.100.1" --> DHCP["DHCP01 10.0.100.12<br/>scopes 10.0.10.0/24, 10.0.20.0/24"]
    DSW1 -. "VLAN 10 relays go here (fault)" .-> FS["SRV-FS01 10.0.100.21<br/>file server, no DHCP role"]
```

> **Ticket #8044:** "After the DSW1 config clean-up on Saturday, all PCs show a
> 169.254 address. Phones are fine."

## Symptoms

| Works | Does not work |
|---|---|
| Phones (VLAN 20) get 10.0.20.x leases from DHCP01 | PCs (VLAN 10) get 169.254.x.x (APIPA) |
| Statically addressed devices in VLAN 10 reach the servers | DHCP01 scope 10.0.10.0/24 shows no new leases or requests |
| DHCP01 service is authorized and running | |

DHCP works for one VLAN on the same server, so the server, authorization and routing
back to the relays are fine; the problem is specific to VLAN 10's path.

## Diagnostic Commands

**1. Client.**

```text
C:\> ipconfig /all | findstr /C:"Autoconfiguration" /C:"DHCP Enabled"
   DHCP Enabled. . . . . . . . . . . : Yes
   Autoconfiguration IPv4 Address. . : 169.254.112.40(Preferred)
```

**2. Relay configuration on DSW1 — compare the SVIs.**

```text
DSW1# show ip interface Vlan10 | include Helper
  Helper address is 10.0.100.21
DSW1# show ip interface Vlan20 | include Helper
  Helper address is 10.0.100.12
```

**3. Which host is 10.0.100.21?**

```text
PS C:\> Resolve-DnsName 10.0.100.21
Name                             Type   NameHost
21.100.0.10.in-addr.arpa         PTR    srv-fs01.corp.example.com
```

**4. DHCP01 statistics: no VLAN 10 discovers arrive.**

```text
PS C:\> Get-DhcpServerv4ScopeStatistics -ComputerName DHCP01
ScopeId    Free  InUse  PercentageInUse
10.0.10.0  180   0      0
10.0.20.0  210   20     8.7
PS C:\> Get-DhcpServerv4Statistics -ComputerName DHCP01 | Select Discovers, Offers, Requests, Acks
Discovers Offers Requests Acks
       41     41       41   41
```

**5. Where do the VLAN 10 discovers actually go? Capture on SRV-FS01.**

```text
PS C:\> pktmon filter add -p 67
PS C:\> pktmon start --capture ; Start-Sleep 20 ; pktmon stop
PS C:\> pktmon etl2txt PktMon.etl | Select-String '10.0.10.1'
... 10.0.10.1.67 > 10.0.100.21.67: UDP, length 308   (relayed DHCPDISCOVER, giaddr 10.0.10.1)
```

The file server receives the relayed requests and (having no DHCP role) ignores them.

## Root Cause Analysis

An IOS relay unicasts every DHCP broadcast received on the SVI to each configured
`ip helper-address`, setting `giaddr` to the SVI address so the server picks the
matching scope. During the clean-up the engineer re-typed the helper for Vlan10 using
the address of SRV-FS01 (10.0.100.21) instead of DHCP01 (10.0.100.12). Requests reach a
host that is not a DHCP server; DHCP01 never sees them; clients fall back to APIPA.

**Root cause:** wrong `ip helper-address` (10.0.100.21) on DSW1 interface Vlan10.

## Correction

DSW1 ([`fixed/DSW1.cfg`](fixed/DSW1.cfg); broken in [`broken/DSW1.cfg`](broken/DSW1.cfg)):

```diff
 interface Vlan10
  ip address 10.0.10.1 255.255.255.0
- ip helper-address 10.0.100.21
+ ip helper-address 10.0.100.12
```

`ip helper-address` lines are additive — remove the wrong one explicitly with
`no ip helper-address 10.0.100.21`.

## Verification

```text
DSW1# show ip interface Vlan10 | include Helper
  Helper address is 10.0.100.12

C:\> ipconfig /renew
   IPv4 Address. . . . . . . . . . . : 10.0.10.31
   Default Gateway . . . . . . . . . : 10.0.10.1
   DHCP Server . . . . . . . . . . . : 10.0.100.12
```

```powershell
Get-DhcpServerv4Lease -ComputerName DHCP01 -ScopeId 10.0.10.0 | Select IPAddress, HostName, AddressState
Get-DhcpServerv4ScopeStatistics -ComputerName DHCP01 -ScopeId 10.0.10.0   # InUse > 0
```

## Lessons Learned

- Generate helper addresses from a single variable (e.g. `DHCP_SERVERS`) in config
  templates; never retype server IPs.
- When DHCP fails for one VLAN but works for another on the same server, compare the
  relay configuration of the two SVIs first.
- Use two helpers (DHCP01 and a failover partner) with Windows DHCP failover for
  resilience.
- A packet capture on the server answers "did it arrive?" in seconds.
