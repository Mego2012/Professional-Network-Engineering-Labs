# TS-NET-015 — Phones get no address and PCs get an address but cannot leave their subnet

| Item | Value |
|---|---|
| Domain | IP services (DHCP) |
| Difficulty | Intermediate |
| Devices | R1 (central DHCP server, IOSv), DSW1 (Layer 3 distribution), ASW1 (access) — IOSvL2 |
| Related module | [CCNA 12 — IP Services: DHCP, DNS, NAT, NTP](../../../ccna/12-ip-services-dhcp-dns-nat-ntp/) |
| Validation status | Static review — not executed on an emulator |

## Scenario

```mermaid
flowchart LR
    D["Desks: PC (VLAN 10) + IP phone (VLAN 20)"] --- |"Gi0/1-3"| ASW1["ASW1"]
    ASW1 -- "Gi0/0 ⇄ Gi0/1 trunk 10,20,99" --- DSW1["DSW1<br/>Vlan10 10.0.10.1<br/>Vlan20 10.0.20.1<br/>DHCP relay"]
    DSW1 -- "Gi0/0 10.255.0.2/30 ⇄ Gi0/0 10.255.0.1" --- R1["R1 DHCP server<br/>pools USERS, VOICE"]
```

> **Ticket #6455:** "After last night's rebuild of DSW1, desk phones show *No IP
> address*. PCs get an address but cannot open anything — not even the file server."

## Symptoms

| Works | Does not work |
|---|---|
| PCs receive 10.0.10.x leases with DNS 10.0.100.10 | Phones (VLAN 20) never receive a lease |
| PCs ping other PCs in VLAN 10 | PCs cannot reach anything outside 10.0.10.0/24 (servers, R1) |
| | `ipconfig` on a PC shows Default Gateway **10.0.10.254** |

Two symptoms, two VLANs, two different stages of DHCP: phones fail at *getting* a
lease; PCs get a lease with *wrong content*.

## Diagnostic Commands

**1. Client view (PC).**

```text
C:\> ipconfig /all | findstr /C:"IPv4" /C:"Gateway" /C:"DHCP Server"
   IPv4 Address. . . . . . . . . . . : 10.0.10.21(Preferred)
   Default Gateway . . . . . . . . . : 10.0.10.254
   DHCP Server . . . . . . . . . . . : 10.255.0.1
C:\> arp -a | findstr 10.0.10.254
C:\>                                  (no ARP entry — nobody owns .254)
```

**2. Server statistics on R1.**

```text
R1# show ip dhcp pool
Pool USERS :
 Current index        IP address range                    Leased addresses
 10.0.10.22           10.0.10.1        - 10.0.10.254       2
Pool VOICE :
 Current index        IP address range                    Leased addresses
 10.0.20.1            10.0.20.1        - 10.0.20.254       0

R1# show ip dhcp server statistics | include DISCOVER|OFFER
 DHCPDISCOVER           4
 DHCPOFFER              4
```

VOICE has **zero** leases — no discover from VLAN 20 ever reached R1.

**3. Relay configuration on DSW1.**

```text
DSW1# show ip interface Vlan10 | include Helper
  Helper address is 10.255.0.1
DSW1# show ip interface Vlan20 | include Helper
  Helper address is not set
```

**4. Pool content on R1.**

```text
R1# show running-config | section ip dhcp pool USERS
ip dhcp pool USERS
 network 10.0.10.0 255.255.255.0
 default-router 10.0.10.254
 dns-server 10.0.100.10 10.0.100.11
 domain-name corp.example.com
 lease 1
```

The pool hands out .254, but the SVI gateway is 10.0.10.1.

## Root Cause Analysis

- DHCPDISCOVER is a broadcast; it does not cross a Layer 3 boundary unless the SVI
  relays it (`ip helper-address`), inserting `giaddr` = SVI address so the server
  picks the matching pool. Vlan20 has no helper → phones' discovers are dropped at
  DSW1.
- Vlan10 relays correctly, but the USERS pool advertises a default router that
  does not exist → hosts can only talk on-link.

**Root cause:** (1) missing `ip helper-address 10.255.0.1` on DSW1 interface
Vlan20, lost during the rebuild; (2) `default-router 10.0.10.254` in R1 pool USERS
(old HSRP-VIP convention) instead of 10.0.10.1.

## Correction

DSW1 ([`fixed/DSW1.cfg`](fixed/DSW1.cfg)) and R1 ([`fixed/R1.cfg`](fixed/R1.cfg));
broken versions in [`broken/`](broken/):

```diff
 ! DSW1
 interface Vlan20
  ip address 10.0.20.1 255.255.255.0
+ ip helper-address 10.255.0.1
 ! R1
 ip dhcp pool USERS
- default-router 10.0.10.254
+ default-router 10.0.10.1
```

Existing PC leases keep the wrong gateway until renewal: run `ipconfig /renew` or
wait for renewal (lease is 1 day, T1 = 12 h).

## Verification

```text
R1# show ip dhcp binding | include 10.0.20.
10.0.20.21      0100.e0b0.f12a.02       Dec 02 2026 07:40 AM    Automatic  Active     GigabitEthernet0/0

R1# debug ip dhcp server packet
DHCPD: DHCPDISCOVER received from client 0100.e0b0.f12a.02 through relay 10.0.20.1.
DHCPD: Sending DHCPOFFER to client 0100.e0b0.f12a.02 (10.0.20.21).
R1# undebug all

C:\> ipconfig /renew & ipconfig | findstr Gateway
   Default Gateway . . . . . . . . . : 10.0.10.1
C:\> ping 10.0.100.10
Reply from 10.0.100.10: bytes=32 time=1ms TTL=126
```

## Lessons Learned

- Every client SVI needs its helper(s); include them in the SVI template and audit
  with `show ip interface | include line protocol|Helper`.
- Generate DHCP pools from the same IPAM data as the SVIs so the gateway always
  matches.
- Troubleshoot DHCP as DORA: did the discover reach the server (server stats,
  relay), and is the offer's content correct (client `ipconfig /all`)?
