# Project 04 — Enterprise Campus Network (Three-Tier)

| Item | Value |
|---|---|
| Project ID | `04-enterprise-campus-network` |
| Track | [Enterprise projects](../README.md) |
| Difficulty | Expert |
| Estimated time | 12 hours (build 7 h, failure drills 3 h, documentation 2 h) |
| Platforms | GNS3, EVE-NG, CML (CML-Free node limit is too small — use CML Personal Plus or split the lab) |
| Images | IOSv 15.9(3)M (ISP1, HQ-R1); IOSvL2 15.2 (12 switches); Windows Server 2022 (DC01); Ubuntu Server 24.04 (SRV-MON01, SRV-APP01); VPCS |
| Host RAM | About 17 GB: 2 x 512 MB IOSv, 12 x 768 MB IOSvL2 (9.2 GB), DC01 4 GB, 2 x 1 GB Linux, VPCS. Build one block at a time on smaller hosts |
| Validation status | Static review — not executed on an emulator |

A 2 000-user headquarters campus with two office buildings and a server room.
This project applies the classic **hierarchical three-tier model**: a pure Layer 3
core, a distribution pair per building block acting as the Layer 2/Layer 3
boundary and **OSPF area border router**, and Layer 2 access switches with the
full set of first-hop security features. Each block summarises to the core, so a
flapping VLAN in one building never causes SPF runs in another.

Prerequisites: [Project 02](../02-medium-enterprise-network/README.md),
[ENCOR 01 Advanced L2 switching](../../ccnp-enterprise/encor/01-advanced-layer2-switching/README.md),
[ENCOR 03 OSPF advanced](../../ccnp-enterprise/encor/03-ospf-advanced/README.md),
[ENARSI 01 Advanced OSPF](../../ccnp-enterprise/enarsi/01-advanced-ospf/README.md),
[ENARSI 09 Infrastructure services and security](../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/README.md).
Architecture background: [three-tier](../../docs/architecture/three-tier.md),
[enterprise campus](../../docs/architecture/enterprise-campus.md),
[OSPF areas](../../docs/architecture/ospf-areas.md).

## 1. Business Requirements

| ID | Requirement | Design answer |
|---|---|---|
| BR-01 | Two buildings and a server room must scale independently | One distribution pair per block ("building block" design) |
| BR-02 | Failure or change in one building must not disturb others | L3 boundary at distribution; OSPF area per block with `area range` summarisation |
| BR-03 | No single device or link failure may cut users off | Dual core, dual distribution per block, dual-homed access, full-mesh core ↔ distribution, L3 Po1 between cores |
| BR-04 | Sub-second gateway failover for voice | HSRP v2 timers 250/750 ms, tracking of both uplinks |
| BR-05 | Use both distribution switches | MST instance 1 (data) rooted on DSW-odd, instance 2 (voice) on DSW-even, HSRP aligned |
| BR-06 | Protect users from rogue DHCP servers, ARP spoofing and IP spoofing | DHCP snooping, Dynamic ARP Inspection, IP Source Guard on every access switch |
| BR-07 | Limit MAC flooding and broadcast storms | Port security (sticky, restrict), storm control 5 %, BPDU guard, root guard |
| BR-08 | Central AD/DNS/DHCP and monitoring in the server room | Server farm block: DC01, SRV-MON01, SRV-APP01 |
| BR-09 | Internet with one public address | HQ-R1 PAT, OSPF default origination |

## 2. Architecture

```mermaid
flowchart TB
    ISP(("ISP1"))
    R1["HQ-R1 · edge"]
    subgraph CORE["Core — area 0, L3 only"]
      C1["HQ-CORE1"]
      C2["HQ-CORE2"]
    end
    subgraph B1["Building A block — area 1 — 10.0.16.0/22"]
      D1["HQ-DSW1"]
      D2["HQ-DSW2"]
      A1["HQ-ASW1"]
      A2["HQ-ASW2"]
    end
    subgraph B2["Building B block — area 2 — 10.0.24.0/22"]
      D3["HQ-DSW3"]
      D4["HQ-DSW4"]
      A3["HQ-ASW3"]
      A4["HQ-ASW4"]
    end
    subgraph SF["Server farm block — area 3 — 10.0.100.0/23"]
      S1["HQ-SDSW1"]
      S2["HQ-SDSW2"]
    end
    ISP --- R1
    R1 --- C1 & C2
    C1 === C2
    C1 --- D1 & D2 & D3 & D4 & S1 & S2
    C2 --- D1 & D2 & D3 & D4 & S1 & S2
    D1 === D2
    D3 === D4
    S1 === S2
    D1 --- A1 & A2
    D2 --- A1 & A2
    D3 --- A3 & A4
    D4 --- A3 & A4
```

| Layer | Devices | Function | Protocols |
|---|---|---|---|
| Edge | HQ-R1 | Internet, PAT, default route | OSPF ASBR, NAT |
| Core | HQ-CORE1/2 | High-speed transport between blocks; no hosts, no VLANs, no policy | OSPF area 0, L3 LACP Po1, ECMP |
| Distribution | HQ-DSW1–4, HQ-SDSW1/2 | L2/L3 boundary, gateways, summarisation, policy | OSPF ABR, HSRP v2, MST, L2 Po1 |
| Access | HQ-ASW1–4 | Port density, first-hop security | MST, DHCP snooping, DAI, IPSG, port security |

### Design decisions

| Topic | Decision | Reason |
|---|---|---|
| VLAN numbering | Blocks of four aligned VLAN IDs (16–19, 24–27) instead of the generic 10/20/40/99 | `10.0.<vlan>.0/24` then aligns to a /22 per block, so one `area range` summarises the whole block. A documented, deliberate extension of the [addressing standard](../../docs/conventions/ADDRESSING-STANDARD.md) |
| Per-block management VLAN | 19 (block 1), 27 (block 2) | VLAN 99 cannot span blocks once the L3 boundary is at distribution |
| STP | MST, one region `CORP-CAMPUS` rev 1, 2 instances | Two STP instances instead of one per VLAN; identical mapping on every switch (unused VLANs in the mapping are harmless) |
| Distribution interconnect | L2 Po1 trunk + OSPF adjacency on the management SVI (area N) | Gives the pair a routed path inside the block if one switch loses both core uplinks |
| Core | IOSvL2 with routed ports only (`no switchport`) | Mirrors real campus cores (Catalyst 9500/9600) |
| Summarisation | `area 1 range 10.0.16.0 255.255.252.0`, `area 2 range 10.0.24.0 255.255.252.0`, `area 3 range 10.0.100.0 255.255.254.0` | Core and other blocks see 3 inter-area prefixes instead of 10; ABRs install a Null0 discard route |
| Option 82 | `no ip dhcp snooping information option` on access | The distribution relay would otherwise drop requests carrying option 82 with giaddr 0.0.0.0 |

## 3. Physical Topology

```mermaid
flowchart TB
    ISP1["ISP1"]
    R1["HQ-R1<br/>Lo0 10.0.0.1"]
    C1["HQ-CORE1<br/>Lo0 10.0.0.2"]
    C2["HQ-CORE2<br/>Lo0 10.0.0.3"]
    D1["HQ-DSW1 .11"]
    D2["HQ-DSW2 .12"]
    D3["HQ-DSW3 .13"]
    D4["HQ-DSW4 .14"]
    S1["HQ-SDSW1 .21"]
    S2["HQ-SDSW2 .22"]
    A1["HQ-ASW1"]
    A2["HQ-ASW2"]
    A3["HQ-ASW3"]
    A4["HQ-ASW4"]
    DC01["DC01"]
    APP["SRV-APP01"]
    MON["SRV-MON01"]
    H1["B1-PC1 / B1-PRN1"]
    H2["B1-PC2"]
    H3["B2-PC1"]
    H4["B2-PC2 / B2-PHONE1"]

    ISP1 -- "Gi0/0 — 203.0.113.0/30 — Gi0/0" --- R1
    R1 -- "Gi0/1 — .0/30 — Gi0/0" --- C1
    R1 -- "Gi0/2 — .4/30 — Gi0/0" --- C2
    C1 == "Po1 Gi0/1-2 — .8/30 — Po1 Gi0/1-2" === C2
    C1 -- "Gi0/3 — .12/30 — Gi0/0" --- D1
    C1 -- "Gi1/0 — .16/30 — Gi0/0" --- D2
    C2 -- "Gi0/3 — .20/30 — Gi0/1" --- D1
    C2 -- "Gi1/0 — .24/30 — Gi0/1" --- D2
    C1 -- "Gi1/1 — .28/30 — Gi0/0" --- D3
    C1 -- "Gi1/2 — .32/30 — Gi0/0" --- D4
    C2 -- "Gi1/1 — .36/30 — Gi0/1" --- D3
    C2 -- "Gi1/2 — .40/30 — Gi0/1" --- D4
    C1 -- "Gi1/3 — .44/30 — Gi0/0" --- S1
    C1 -- "Gi2/0 — .48/30 — Gi0/0" --- S2
    C2 -- "Gi1/3 — .52/30 — Gi0/1" --- S1
    C2 -- "Gi2/0 — .56/30 — Gi0/1" --- S2
    D1 == "Po1 Gi0/2-3 trunk 16-19" === D2
    D3 == "Po1 Gi0/2-3 trunk 24-27" === D4
    S1 == "Po1 Gi0/2-3 trunk 100,101" === S2
    D1 -- "Gi1/0 — Gi0/0" --- A1
    D2 -- "Gi1/0 — Gi0/1" --- A1
    D1 -- "Gi1/1 — Gi0/0" --- A2
    D2 -- "Gi1/1 — Gi0/1" --- A2
    D3 -- "Gi1/0 — Gi0/0" --- A3
    D4 -- "Gi1/0 — Gi0/1" --- A3
    D3 -- "Gi1/1 — Gi0/0" --- A4
    D4 -- "Gi1/1 — Gi0/1" --- A4
    S1 -- "Gi1/0 VLAN 100" --- DC01
    S1 -- "Gi1/1 VLAN 101" --- APP
    S2 -- "Gi1/0 VLAN 100" --- MON
    A1 -- "Gi1/0 VLAN 16+17 · Gi1/1 VLAN 18" --- H1
    A2 -- "Gi1/0 VLAN 16+17" --- H2
    A3 -- "Gi1/0 VLAN 24+25" --- H3
    A4 -- "Gi1/0 VLAN 24+25 · Gi1/1 VLAN 25" --- H4
```

(All `.x/30` labels are in 10.255.0.0/24.) The full cabling list, 40 links, is in
[lab.yaml](lab.yaml) and matches this diagram one for one.

## 4. Logical Topology

```mermaid
flowchart LR
    subgraph A0["Area 0"]
      R1["HQ-R1 ASBR<br/>O*E2 0/0"]
      C1["HQ-CORE1"]
      C2["HQ-CORE2"]
    end
    subgraph A1["Area 1 (ABRs DSW1/DSW2)"]
      V16["16 USERS-B1 10.0.16.0/24"]
      V17["17 VOICE-B1 10.0.17.0/24"]
      V18["18 PRINTERS-B1 10.0.18.0/24"]
      V19["19 MGMT-B1 10.0.19.0/24<br/>OSPF transit DSW1-DSW2"]
    end
    subgraph A2["Area 2 (ABRs DSW3/DSW4)"]
      V24["24 USERS-B2 10.0.24.0/24"]
      V25["25 VOICE-B2 10.0.25.0/24"]
      V26["26 PRINTERS-B2 10.0.26.0/24"]
      V27["27 MGMT-B2 10.0.27.0/24<br/>OSPF transit DSW3-DSW4"]
    end
    subgraph A3["Area 3 (ABRs SDSW1/SDSW2)"]
      V100["100 SERVERS 10.0.100.0/24"]
      V101["101 APP 10.0.101.0/24"]
    end
    A1 -- "summary 10.0.16.0/22" --> A0
    A2 -- "summary 10.0.24.0/22" --> A0
    A3 -- "summary 10.0.100.0/23" --> A0
```

MST and HSRP alignment (HSRP group number = VLAN ID, VIP = .1):

| Block | MST instance 0+1 root (4096) / HSRP active for | MST instance 2 root (4096) / HSRP active for |
|---|---|---|
| Block 1 | HQ-DSW1 — VLAN 16, 18, 19 | HQ-DSW2 — VLAN 17 |
| Block 2 | HQ-DSW3 — VLAN 24, 26, 27 | HQ-DSW4 — VLAN 25 |
| Server farm | HQ-SDSW1 — VLAN 100 | HQ-SDSW2 — VLAN 101 |

MST region on every switch: `name CORP-CAMPUS`, `revision 1`,
`instance 1 vlan 16,18,19,24,26,27,100`, `instance 2 vlan 17,25,101`. Access switches
use priority 61440 for all instances.

## 5. Addressing Plan

### 5.1 VLANs and gateways

| VLAN | Name | Subnet | VIP | DSW-odd | DSW-even | DHCP (DC01) | Security on access |
|---|---|---|---|---|---|---|---|
| 16 | USERS-B1 | 10.0.16.0/24 | .1 | .2 (DSW1) | .3 (DSW2) | .50–.254 | snooping, DAI, IPSG |
| 17 | VOICE-B1 | 10.0.17.0/24 | .1 | .2 | .3 | .50–.254 | snooping, DAI, IPSG |
| 18 | PRINTERS-B1 | 10.0.18.0/24 | .1 | .2 | .3 | .50–.254, B1-PRN1 = .50 | snooping, DAI, IPSG |
| 19 | MGMT-B1 | 10.0.19.0/24 | .1 | .2 | .3 | static | — |
| 24 | USERS-B2 | 10.0.24.0/24 | .1 | .2 (DSW3) | .3 (DSW4) | .50–.254 | snooping, DAI, IPSG |
| 25 | VOICE-B2 | 10.0.25.0/24 | .1 | .2 | .3 | .50–.254 | snooping, DAI, IPSG |
| 26 | PRINTERS-B2 | 10.0.26.0/24 | .1 | .2 | .3 | .50–.254 | snooping, DAI, IPSG |
| 27 | MGMT-B2 | 10.0.27.0/24 | .1 | .2 | .3 | static | — |
| 100 | SERVERS | 10.0.100.0/24 | .1 | .2 (SDSW1) | .3 (SDSW2) | static | — |
| 101 | APP | 10.0.101.0/24 | .1 | .2 | .3 | static | — |
| 666 | BLACKHOLE | — | | | | | unused ports |
| 999 | NATIVE-UNUSED | — | | | | | native VLAN on trunks |

### 5.2 Loopbacks and management

| Device | Loopback0 | Management |
|---|---|---|
| HQ-R1 | 10.0.0.1/32 | Lo0 |
| HQ-CORE1 / HQ-CORE2 | 10.0.0.2/32 / 10.0.0.3/32 | Lo0 |
| HQ-DSW1 / DSW2 / DSW3 / DSW4 | 10.0.0.11 / .12 / .13 / .14 /32 | Lo0 |
| HQ-SDSW1 / SDSW2 | 10.0.0.21 / .22 /32 | Lo0 |
| HQ-ASW1 / HQ-ASW2 | — | Vlan19 10.0.19.11 / .12, gw 10.0.19.1 |
| HQ-ASW3 / HQ-ASW4 | — | Vlan27 10.0.27.13 / .14, gw 10.0.27.1 |

### 5.3 Servers

| Server | VLAN | Address | Gateway |
|---|---|---|---|
| DC01 | 100 | 10.0.100.10/24 | 10.0.100.1 |
| SRV-MON01 | 100 | 10.0.100.20/24 | 10.0.100.1 |
| SRV-APP01 | 101 | 10.0.101.10/24 | 10.0.101.1 |

### 5.4 Point-to-point links (10.255.0.0/24, /30)

| Subnet | A side | B side |
|---|---|---|
| 10.255.0.0/30 | HQ-R1 Gi0/1 .1 | HQ-CORE1 Gi0/0 .2 |
| 10.255.0.4/30 | HQ-R1 Gi0/2 .5 | HQ-CORE2 Gi0/0 .6 |
| 10.255.0.8/30 | HQ-CORE1 Po1 .9 | HQ-CORE2 Po1 .10 |
| 10.255.0.12/30 | HQ-CORE1 Gi0/3 .13 | HQ-DSW1 Gi0/0 .14 |
| 10.255.0.16/30 | HQ-CORE1 Gi1/0 .17 | HQ-DSW2 Gi0/0 .18 |
| 10.255.0.20/30 | HQ-CORE2 Gi0/3 .21 | HQ-DSW1 Gi0/1 .22 |
| 10.255.0.24/30 | HQ-CORE2 Gi1/0 .25 | HQ-DSW2 Gi0/1 .26 |
| 10.255.0.28/30 | HQ-CORE1 Gi1/1 .29 | HQ-DSW3 Gi0/0 .30 |
| 10.255.0.32/30 | HQ-CORE1 Gi1/2 .33 | HQ-DSW4 Gi0/0 .34 |
| 10.255.0.36/30 | HQ-CORE2 Gi1/1 .37 | HQ-DSW3 Gi0/1 .38 |
| 10.255.0.40/30 | HQ-CORE2 Gi1/2 .41 | HQ-DSW4 Gi0/1 .42 |
| 10.255.0.44/30 | HQ-CORE1 Gi1/3 .45 | HQ-SDSW1 Gi0/0 .46 |
| 10.255.0.48/30 | HQ-CORE1 Gi2/0 .49 | HQ-SDSW2 Gi0/0 .50 |
| 10.255.0.52/30 | HQ-CORE2 Gi1/3 .53 | HQ-SDSW1 Gi0/1 .54 |
| 10.255.0.56/30 | HQ-CORE2 Gi2/0 .57 | HQ-SDSW2 Gi0/1 .58 |
| 203.0.113.0/30 | ISP1 Gi0/0 .1 | HQ-R1 Gi0/0 .2 |

ISP1 also hosts 198.51.100.1/32 (web, NTP master) and 198.51.100.53/32 (DNS).

## 6. Device Configurations

| Device | File |
|---|---|
| ISP1, HQ-R1 | [ISP1.cfg](configs/ISP1.cfg), [HQ-R1.cfg](configs/HQ-R1.cfg) |
| Core | [HQ-CORE1.cfg](configs/HQ-CORE1.cfg), [HQ-CORE2.cfg](configs/HQ-CORE2.cfg) |
| Block 1 | [HQ-DSW1.cfg](configs/HQ-DSW1.cfg), [HQ-DSW2.cfg](configs/HQ-DSW2.cfg), [HQ-ASW1.cfg](configs/HQ-ASW1.cfg), [HQ-ASW2.cfg](configs/HQ-ASW2.cfg) |
| Block 2 | [HQ-DSW3.cfg](configs/HQ-DSW3.cfg), [HQ-DSW4.cfg](configs/HQ-DSW4.cfg), [HQ-ASW3.cfg](configs/HQ-ASW3.cfg), [HQ-ASW4.cfg](configs/HQ-ASW4.cfg) |
| Server farm | [HQ-SDSW1.cfg](configs/HQ-SDSW1.cfg), [HQ-SDSW2.cfg](configs/HQ-SDSW2.cfg) |

### 6.1 Distribution ABR (HQ-DSW1, excerpt)

```text
track 11 interface GigabitEthernet0/0 line-protocol
track 12 interface GigabitEthernet0/1 line-protocol
track 10 list boolean or            ! up while at least one core uplink is up
 object 11
 object 12
!
interface Vlan16
 ip address 10.0.16.2 255.255.255.0
 ip helper-address 10.0.100.10
 standby 16 ip 10.0.16.1
 standby 16 priority 110
 standby 16 preempt delay minimum 60
 standby 16 timers msec 250 msec 750
 standby 16 track 10 decrement 20
!
router ospf 1
 area 1 range 10.0.16.0 255.255.252.0
 passive-interface default
 no passive-interface GigabitEthernet0/0
 no passive-interface GigabitEthernet0/1
 no passive-interface Vlan19           ! intra-block adjacency to HQ-DSW2
 network 10.0.0.11 0.0.0.0 area 0
 network 10.255.0.0 0.0.0.255 area 0
 network 10.0.16.0 0.0.3.255 area 1
```

Fast convergence on core and distribution: `timers throttle spf 50 200 5000`,
`timers throttle lsa 50 200 5000`, `timers lsa arrival 100`, point-to-point network
type on all /30 links, `maximum-paths 4`.

### 6.2 Access security (HQ-ASW1, excerpt)

```text
ip dhcp snooping vlan 16,17,18
no ip dhcp snooping information option
ip dhcp snooping
ip arp inspection vlan 16,17,18
ip arp inspection validate src-mac dst-mac ip
!
interface GigabitEthernet0/0                 ! uplinks are trusted
 ip dhcp snooping trust
 ip arp inspection trust
!
interface GigabitEthernet1/0
 switchport port-security maximum 3
 switchport port-security violation restrict
 storm-control broadcast level 5.00
 ip verify source                           ! IP Source Guard from the snooping table
 ip dhcp snooping limit rate 15
 spanning-tree bpduguard enable
```

Order of deployment matters: enable DHCP snooping and let clients renew **before**
enabling DAI and IP Source Guard, otherwise hosts without a binding are cut off.

## 7. Server Configurations

| Server | OS | Services | Build |
|---|---|---|---|
| DC01 | Windows Server 2022 | AD DS, DNS (forwarder 198.51.100.53), DHCP — 6 scopes (VLAN 16–18, 24–26), printer reservation | [servers/Install-DC01.ps1](servers/Install-DC01.ps1) |
| SRV-MON01 | Ubuntu 24.04 | rsyslog (senders 10.0.0.0/24 loopbacks, 10.0.19.0/24 and 10.0.27.0/24 access SVIs), chrony, SNMPv3 tools/trap receiver | [servers/setup-srv-mon01.sh](servers/setup-srv-mon01.sh) |
| SRV-APP01 | Ubuntu 24.04 | Line-of-business web app (nginx); static 10.0.101.10/24 gw 10.0.101.1, DNS 10.0.100.10 | Manual: `apt install nginx`, netplan as in the SRV-MON01 script with the APP address |

DHCP note: because the access switches do not insert option 82, the relayed
requests arrive at DC01 with giaddr = distribution SVI (.2 or .3), and DC01 answers
both copies; the scopes include the full /24 so both giaddr values match.
DHCP snooping on the access switch sees the OFFER/ACK on the trusted uplink and
builds the binding used by DAI and IP Source Guard.

## 8. Implementation Procedure

1. **Plan resources.** 14 IOS nodes + 3 servers. On a 16 GB host, build the core,
   block 1 and the server block first; add block 2 later.
2. **Edge and core:** paste ISP1, HQ-R1, HQ-CORE1, HQ-CORE2. Verify
   `show etherchannel summary` (Po1 `RU` — routed, in use), `show ip ospf neighbor`.
3. **Server block:** paste HQ-SDSW1/2; build DC01 and SRV-MON01. Verify
   `show standby brief`, `show spanning-tree mst`, `show ip ospf border-routers` on a core.
4. **Block 1:** paste HQ-DSW1/2 then HQ-ASW1/2. Verify `show spanning-tree mst 1`
   (DSW1 root), `show ip route 10.0.16.0 255.255.252.0 longer-prefixes` on HQ-CORE1 →
   only `O IA 10.0.16.0/22` with two next hops.
5. **Security bring-up:** VPCS `ip dhcp` on B1-PC1; on HQ-ASW1 `show ip dhcp snooping binding`,
   then `show ip arp inspection statistics`, `show ip verify source`.
6. **Block 2:** repeat for DSW3/4, ASW3/4.
7. **End-to-end:** B1-PC1 ping B2-PC1, 10.0.101.10 and 198.51.100.1; traceroute shows
   ASW (L2) → DSW1 → CORE → DSW3 → host.
8. **Failure drills** (section 9), then the test plan.

## 9. Failure Scenarios

Every link and node class is covered; convergence figures are expectations for
real hardware (IOSvL2 timings in an emulator are slower and less predictable).

| # | Failure | Expected behaviour | Verification |
|---|---|---|---|
| F1 | HQ-CORE1 power off | All distribution switches lose one uplink; OSPF (dead 40 s unless link-down is detected — physical loss is detected immediately on real hardware) reconverges via HQ-CORE2; HQ-R1 uses Gi0/2. No HSRP change (track 10 stays up) | `show ip route 10.0.24.0` on DSW1: single path via 10.255.0.21 |
| F2 | HQ-DSW1 ↔ HQ-CORE1 link | ECMP path removed; no HSRP change; summary still advertised by both ABRs | `show ip ospf neighbor` on DSW1 (one fewer) |
| F3 | Both core uplinks of HQ-DSW1 down | Track 10 goes down → HSRP priority 90 → HQ-DSW2 active for 16, 18, 19 within 750 ms. Traffic still arriving at DSW1 (MST root) is routed via the Vlan19 adjacency to DSW2 | `show track 10`, `show standby brief` on DSW2 |
| F4 | HQ-DSW1 power off | MST: ASW1/ASW2 alternate ports to DSW2 become root ports (rapid, via proposal/agreement); HSRP: DSW2 active after 750 ms; DSW2 also becomes MST root for instance 0/1 (secondary priority 8192) | `show spanning-tree mst 1` on ASW1, continuous ping loss ≤ 1 s |
| F5 | One member of the DSW1–DSW2 Po1 | Po1 stays up on the other member; nothing else changes | `show etherchannel summary` |
| F6 | HQ-ASW1 uplink Gi0/0 | Instance 1 root port moves to Gi0/1 (towards DSW2), instance 1 traffic now crosses DSW2 → Po1 → DSW1 (still HSRP active) | `show spanning-tree mst 1 interface Gi0/1` |
| F7 | Rogue DHCP server on B1-PC2 port | OFFERs dropped on the untrusted port; `%DHCP_SNOOPING-5-DHCP_SNOOPING_UNTRUSTED_PORT` logged | `show ip dhcp snooping statistics` |
| F8 | ARP spoofing from B1-PC1 (gratuitous ARP for 10.0.16.1) | DAI drops the ARP (no binding for that IP/MAC) | `show ip arp inspection statistics vlan 16`, `%SW_DAI-4-DHCP_SNOOPING_DENY` |
| F9 | HQ-R1 or ISP link down | Default route withdrawn; Internet unreachable, all internal routing unaffected | `show ip route 0.0.0.0` on any DSW |
| F10 | Block 2 VLAN 26 flaps repeatedly | Area 2 ABRs run SPF; the core and block 1 see no change because 10.0.24.0/22 stays advertised | `show ip ospf statistics` on DSW1 — SPF count unchanged |

## 10. Troubleshooting

| Symptom | Diagnostic | Root cause | Fix |
|---|---|---|---|
| Hosts get no DHCP after enabling snooping | `show ip dhcp snooping statistics`, `debug ip dhcp snooping packet` | Uplink not trusted, or option 82 inserted and dropped at the relay | `ip dhcp snooping trust` on uplinks; `no ip dhcp snooping information option` |
| A host with a static IP loses connectivity | `show ip arp inspection statistics`, `show ip verify source` | No snooping binding for static hosts | DHCP reservation instead, or `ip source binding` + `arp access-list` |
| MST region boundary — every port shows `Bound(RSTP)` / `Boundary` | `show spanning-tree mst configuration digest` | Region name, revision or VLAN mapping differs | Copy the exact MST block to every switch |
| Core sees /24s from block 1 | `show ip ospf database summary` on HQ-CORE1 | `area range` missing or wrong mask on one ABR | Fix range on both ABRs |
| Traffic to a non-existent host in 10.0.17.x loops | `show ip route 10.0.17.200` on DSW1 | Expected: summary creates Null0 discard on ABR — check that it exists | `show ip route 10.0.16.0 255.255.252.0` shows Null0 |
| HSRP dual-active in block 2 | `show standby vlan 25`, `show etherchannel summary` | Po1 down or VLAN missing from Po1 allowed list | Restore Po1 / allowed list |
| Port err-disabled after phone move | `show interfaces status err-disabled`, `show port-security` | Port security sticky MAC | `clear port-security sticky interface`; `errdisable recovery cause psecure-violation` |

## 11. Testing and Validation

| Test ID | Procedure | Expected result | Actual result |
|---|---|---|---|
| T01 | `show ip ospf neighbor` on HQ-CORE1 | 8 FULL neighbours (R1, CORE2, DSW1–4, SDSW1–2) | To be recorded by learner |
| T02 | `show ip route ospf` on HQ-CORE1 | O IA 10.0.16.0/22, 10.0.24.0/22, 10.0.100.0/23 each with 2 next hops; O*E2 default | To be recorded by learner |
| T03 | `show ip route 10.0.16.0 255.255.252.0` on HQ-DSW1 | Null0 discard route (ABR summary) | To be recorded by learner |
| T04 | `show spanning-tree mst configuration digest` on all block 1 switches | Identical digest | To be recorded by learner |
| T05 | `show spanning-tree mst 1` / `mst 2` on HQ-ASW1 | Root = DSW1 for MST1, DSW2 for MST2 | To be recorded by learner |
| T06 | `show standby brief` on DSW1/DSW2 | Active per section 4 table | To be recorded by learner |
| T07 | B1-PC1 `ip dhcp`, `show ip dhcp snooping binding` on HQ-ASW1 | Binding with MAC, IP 10.0.16.50+, VLAN 16, Gi1/0 | To be recorded by learner |
| T08 | B1-PRN1 `ip dhcp` | 10.0.18.50 (reservation) | To be recorded by learner |
| T09 | Configure a static, unauthorised IP on B1-PC2 and ping the gateway | Dropped by IP Source Guard / DAI | To be recorded by learner |
| T10 | B1-PC1 → B2-PC1, SRV-APP01, 198.51.100.1 | All succeed | To be recorded by learner |
| T11 | F3 while pinging 10.0.16.1 from B1-PC1 every 100 ms | ≤ 1 s loss, DSW2 active | To be recorded by learner |
| T12 | F4, F7, F8, F10 | As in section 9 | To be recorded by learner |
| T13 | SRV-MON01 `/var/log/network/` | One file per switch, `%HSRP` and `%OSPF` events from drills present | To be recorded by learner |

## 12. Final Documentation

### As-built summary

| Area | As built |
|---|---|
| Hierarchy | 2 core, 3 distribution pairs (2 access blocks + server farm), 4 access |
| Routing | OSPF: area 0 core/uplinks/loopbacks, area 1/2/3 per block with `area range`; ECMP; SPF/LSA throttling |
| L2 | MST region CORP-CAMPUS rev 1 (instances 1, 2), L2 Po1 per pair, L3 Po1 core |
| FHRP | HSRP v2, 250/750 ms, preempt delay 60 s, track list (both uplinks) |
| Security | DHCP snooping, DAI, IPSG, port security, storm control, BPDU guard, root guard, OSPF/HSRP MD5, SNMPv3, SSH |
| Services | DC01 (AD/DNS/DHCP), SRV-MON01 (syslog/SNMP), SRV-APP01 (app), PAT at HQ-R1 |

### Change log

| Version | Change |
|---|---|
| 1.0 | Initial build: core, block 1, server block |
| 1.1 | Block 2 added — no change to core or block 1 configuration (proves modularity) |
| 1.2 | (Planned) 802.1X with NPS ([Windows NPS](../../windows-server/03-network-services/03-nps-radius-and-remote-access/README.md)) on access ports |

### Operational runbook

- **New access switch in block 1:** two trunks (one to each DSW, root guard on DSW
  side), copy the MST block exactly, management IP 10.0.19.13+, DHCP snooping/DAI
  globally, trust only the uplinks.
- **New block:** reserve the next aligned /22 (e.g. VLAN 32–35, 10.0.32.0/22), new
  area 4 with `area 4 range`, two new core ports per core.
- **Before maintenance on a DSW:** `standby <vlan> priority 90` or shut its
  uplinks (tracking), confirm the peer is active, then work.
- **Weekly:** `show ip dhcp snooping statistics`, `show ip arp inspection statistics`
  (rising drops can mean a misconfigured static host or an attack), `show port-security`.
