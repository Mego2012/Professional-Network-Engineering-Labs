# Project 05 — Redundant Core Network

| Item | Value |
|---|---|
| Project ID | `05-redundant-core-network` |
| Track | [Enterprise projects](../README.md) |
| Difficulty | Expert |
| Estimated time | 10 hours (build 4 h, failure analysis 4 h, documentation 2 h) |
| Platforms | GNS3, EVE-NG, CML |
| Images | IOSv 15.9(3)M (ISP1, ISP2, HQ-R1, HQ-R2, HQ-CORE1/2 — cores need **5 NICs**); IOSvL2 15.2 (HQ-DSW1/2, HQ-ASW1/2); Ubuntu Server 24.04 (SRV-SVC01); VPCS |
| Host RAM | About 7 GB: 6 x 512 MB IOSv, 4 x 768 MB IOSvL2, 1 GB SRV-SVC01, VPCS |
| Validation status | Static review — not executed on an emulator |

This project is about **availability engineering**: a network in which every
device and every link has a partner, and in which the engineer can state — for
each possible failure — which mechanism detects it, which one repairs it, and how
long users notice. It combines a dual-homed Internet edge, a dual core, a
distribution pair, OSPF ECMP, BFD, SPF/LSA throttling, HSRP **and** VRRP with
object tracking, and IP SLA-tracked default routes.

Prerequisites: [Project 02](../02-medium-enterprise-network/README.md),
[Project 04](../04-enterprise-campus-network/README.md),
[ENCOR 07 First-hop redundancy](../../ccnp-enterprise/encor/07-first-hop-redundancy/README.md),
[ENARSI 01 Advanced OSPF](../../ccnp-enterprise/enarsi/01-advanced-ospf/README.md).

## 1. Business Requirements

| ID | Requirement | Design answer |
|---|---|---|
| BR-01 | Trading-floor availability target 99.99 %; no single point of failure between a user's access switch and the Internet | Two ISPs, two edge routers, two cores, two distribution switches, dual-homed access |
| BR-02 | Link failures repaired in under one second | BFD 250 ms x 3 on every routed link, OSPF SPF/LSA throttling, ECMP pre-installed paths |
| BR-03 | Gateway failure repaired in under one second | HSRP v2 / VRRP v2 with 250 ms timers |
| BR-04 | Gateway must move away from a distribution switch that has lost all its uplinks | `track 10 list boolean or` of both uplinks, decrement 20 |
| BR-05 | Internet traffic must fail over to ISP2 when ISP1 stops answering, not only when the cable goes down | IP SLA ICMP probe → `track 1` → tracked static default → OSPF default withdrawn |
| BR-06 | Both ISP links are paid for; primary/backup is acceptable | R1 default metric 10 (E1), R2 metric 30 (E1) |
| BR-07 | A device returning from reboot must not cause a second outage | `preempt delay minimum 60` on HSRP/VRRP, `delay up 10` on the SLA track |
| BR-08 | Documented failure analysis of every link and node | Section 9 |

## 2. Architecture

```mermaid
flowchart TB
    I1(("ISP1"))
    I2(("ISP2"))
    subgraph EDGE["Edge — dual-homed"]
      R1["HQ-R1 primary<br/>default E1 metric 10"]
      R2["HQ-R2 backup<br/>default E1 metric 30"]
    end
    subgraph CORE["Core — IOSv routers"]
      C1["HQ-CORE1"]
      C2["HQ-CORE2"]
    end
    subgraph DIST["Distribution"]
      D1["HQ-DSW1<br/>HSRP 10/99 active · VRRP 100 master"]
      D2["HQ-DSW2<br/>VRRP 20 master"]
    end
    subgraph ACC["Access"]
      A1["HQ-ASW1"]
      A2["HQ-ASW2"]
    end
    I1 --- R1
    I2 --- R2
    I1 -. peering .- I2
    R1 --- C1 & C2
    R2 --- C1 & C2
    C1 --- C2
    C1 --- D1 & D2
    C2 --- D1 & D2
    D1 === D2
    D1 --- A1 & A2
    D2 --- A1 & A2
```

Mechanism map — which protocol handles which failure:

| Failure class | Detection | Repair | Target time |
|---|---|---|---|
| Routed link (any /30) | BFD (750 ms) or link down | OSPF: ECMP partner path already in FIB; SPF after 50 ms | < 1 s |
| Core/edge node | BFD on all its neighbours | OSPF, ECMP | < 1 s |
| Distribution node | HSRP/VRRP hello loss (750 ms), RSTP link down on access uplinks | FHRP failover, RSTP alternate port | < 1 s |
| Distribution isolated from core | `track 10` (both uplinks down) | FHRP priority drop → peer takes over | < 1 s |
| ISP1 path failure | IP SLA (2 s probes, `delay down 4`) | Static default withdrawn → R2's E1 default wins | ~6–8 s |
| Access uplink | Link down | RSTP alternate → root port | < 1 s |

Design decisions:

| Topic | Choice | Reason |
|---|---|---|
| Core platform | IOSv routers | Reliable BFD support in the emulator; real designs use Catalyst 9500 routed ports |
| BFD on IOSvL2 distribution | Configured, with fallback | IOSvL2 builds vary in BFD support. If `bfd interval` is rejected, use `ip ospf dead-interval minimal hello-multiplier 4` on the uplinks (sub-second hellos) |
| Default route type | E1 with different seed metrics | E1 adds internal cost, so each core picks the nearest working edge if metrics were equal; here R1 is preferred everywhere as long as it originates |
| HSRP **and** VRRP | Both, on different VLANs | Teaches both; VRRP is the multi-vendor standard (RFC 5798 for v3; IOS classic VRRP is v2) |
| No BGP | Static + IP SLA | Provider-independent addressing and BGP are covered in [Project 06](../06-bgp-multihomed-enterprise/README.md) |
| NAT | PAT per edge to its own ISP address | Return traffic always comes back to the edge that translated it — no asymmetric NAT state |

## 3. Physical Topology

```mermaid
flowchart TB
    ISP1["ISP1<br/>Lo0 192.0.2.100 · Lo1 192.0.2.53"]
    ISP2["ISP2"]
    R1["HQ-R1 Lo0 10.0.0.1"]
    R2["HQ-R2 Lo0 10.0.0.2"]
    C1["HQ-CORE1 Lo0 10.0.0.3"]
    C2["HQ-CORE2 Lo0 10.0.0.4"]
    D1["HQ-DSW1 Lo0 10.0.0.11"]
    D2["HQ-DSW2 Lo0 10.0.0.12"]
    A1["HQ-ASW1 10.0.99.11"]
    A2["HQ-ASW2 10.0.99.12"]
    PC1["PC1"]
    PH1["PHONE1"]
    PC2["PC2"]
    SVC["SRV-SVC01 10.0.100.20"]

    ISP1 -- "Gi0/0 — 203.0.113.0/30 — Gi0/0" --- R1
    ISP2 -- "Gi0/0 — 198.51.100.0/30 — Gi0/0" --- R2
    ISP1 -- "Gi0/1 — 192.0.2.0/30 — Gi0/1" --- ISP2
    R1 -- "Gi0/1 — 10.255.0.0/30 — Gi0/0" --- C1
    R1 -- "Gi0/2 — 10.255.0.4/30 — Gi0/0" --- C2
    R2 -- "Gi0/1 — 10.255.0.8/30 — Gi0/1" --- C1
    R2 -- "Gi0/2 — 10.255.0.12/30 — Gi0/1" --- C2
    C1 -- "Gi0/2 — 10.255.0.16/30 — Gi0/2" --- C2
    C1 -- "Gi0/3 — 10.255.0.20/30 — Gi0/0" --- D1
    C1 -- "Gi0/4 — 10.255.0.24/30 — Gi0/0" --- D2
    C2 -- "Gi0/3 — 10.255.0.28/30 — Gi0/1" --- D1
    C2 -- "Gi0/4 — 10.255.0.32/30 — Gi0/1" --- D2
    D1 == "Po1 Gi0/2-3 — trunk 10,20,99,100" === D2
    D1 -- "Gi1/0 — Gi0/0" --- A1
    D2 -- "Gi1/0 — Gi0/1" --- A1
    D1 -- "Gi1/1 — Gi0/0" --- A2
    D2 -- "Gi1/1 — Gi0/1" --- A2
    A1 -- "Gi1/0 VLAN 10 / voice 20" --- PC1
    A1 -- "Gi1/1 VLAN 20" --- PH1
    A2 -- "Gi1/0 VLAN 10 / voice 20" --- PC2
    A2 -- "Gi1/1 VLAN 100" --- SVC
```

The 22 cables are listed in [lab.yaml](lab.yaml) in the same order. In GNS3 set the
IOSv template for HQ-CORE1/2 to 5 adapters (Gi0/0–Gi0/4); in CML/EVE-NG raise the
interface count on those two nodes.

## 4. Logical Topology

```mermaid
flowchart LR
    subgraph A0["OSPF area 0 — MD5, BFD, p2p, throttle 50/200/5000"]
      R1["HQ-R1<br/>O*E1 0/0 metric 10"]
      R2["HQ-R2<br/>O*E1 0/0 metric 30"]
      C1["HQ-CORE1"]
      C2["HQ-CORE2"]
      D1["HQ-DSW1"]
      D2["HQ-DSW2"]
      R1 --- C1 & C2
      R2 --- C1 & C2
      C1 --- C2
      C1 --- D1 & D2
      C2 --- D1 & D2
      D1 -- "Vlan99 transit" --- D2
    end
    subgraph GW["First-hop redundancy (VIP .1, DSW1 .2, DSW2 .3)"]
      H10["VLAN 10 USERS — HSRP 10 — active DSW1"]
      V20["VLAN 20 VOICE — VRRP 20 — master DSW2"]
      H99["VLAN 99 MGMT — HSRP 99 — active DSW1"]
      V100["VLAN 100 SERVERS — VRRP 100 — master DSW1"]
    end
    D1 -.-> GW
    D2 -.-> GW
```

ECMP view from HQ-DSW1 (expected): `0.0.0.0/0` via 10.255.0.21 (CORE1) **and**
10.255.0.29 (CORE2); both cores reach HQ-R1 directly. From HQ-CORE1: 10.0.10.0/24 via
DSW1 and DSW2 (both have the SVI up).

Rapid PVST+ roots match the gateway role: HQ-DSW1 root (4096) for 10, 99, 100;
HQ-DSW2 root for 20. Access switches use 61440.

## 5. Addressing Plan

### 5.1 VLANs

| VLAN | Name | Subnet | VIP | DSW1 | DSW2 | Protocol / owner | DHCP |
|---|---|---|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | .1 | .2 | .3 | HSRP 10, DSW1 110 | Kea .50–.254 |
| 20 | VOICE | 10.0.20.0/24 | .1 | .2 | .3 | VRRP 20, DSW2 110 | Kea .50–.254 |
| 99 | MGMT | 10.0.99.0/24 | .1 | .2 | .3 | HSRP 99, DSW1 110 (also OSPF transit) | static |
| 100 | SERVERS | 10.0.100.0/24 | .1 | .2 | .3 | VRRP 100, DSW1 110 | static |
| 666 / 999 | BLACKHOLE / NATIVE-UNUSED | — | | | | | |

### 5.2 Loopbacks and hosts

| Device | Address |
|---|---|
| HQ-R1 / HQ-R2 Lo0 | 10.0.0.1/32 / 10.0.0.2/32 |
| HQ-CORE1 / HQ-CORE2 Lo0 | 10.0.0.3/32 / 10.0.0.4/32 |
| HQ-DSW1 / HQ-DSW2 Lo0 | 10.0.0.11/32 / 10.0.0.12/32 |
| HQ-ASW1 / HQ-ASW2 Vlan99 | 10.0.99.11/24 / 10.0.99.12/24, gw 10.0.99.1 |
| SRV-SVC01 | 10.0.100.20/24, gw 10.0.100.1 |
| PC1, PC2, PHONE1 | DHCP |

### 5.3 Point-to-point links

| Subnet | A side | B side |
|---|---|---|
| 10.255.0.0/30 | HQ-R1 Gi0/1 .1 | HQ-CORE1 Gi0/0 .2 |
| 10.255.0.4/30 | HQ-R1 Gi0/2 .5 | HQ-CORE2 Gi0/0 .6 |
| 10.255.0.8/30 | HQ-R2 Gi0/1 .9 | HQ-CORE1 Gi0/1 .10 |
| 10.255.0.12/30 | HQ-R2 Gi0/2 .13 | HQ-CORE2 Gi0/1 .14 |
| 10.255.0.16/30 | HQ-CORE1 Gi0/2 .17 | HQ-CORE2 Gi0/2 .18 |
| 10.255.0.20/30 | HQ-CORE1 Gi0/3 .21 | HQ-DSW1 Gi0/0 .22 |
| 10.255.0.24/30 | HQ-CORE1 Gi0/4 .25 | HQ-DSW2 Gi0/0 .26 |
| 10.255.0.28/30 | HQ-CORE2 Gi0/3 .29 | HQ-DSW1 Gi0/1 .30 |
| 10.255.0.32/30 | HQ-CORE2 Gi0/4 .33 | HQ-DSW2 Gi0/1 .34 |
| 203.0.113.0/30 | ISP1 Gi0/0 .1 | HQ-R1 Gi0/0 .2 |
| 198.51.100.0/30 | ISP2 Gi0/0 .1 | HQ-R2 Gi0/0 .2 |
| 192.0.2.0/30 | ISP1 Gi0/1 .1 | ISP2 Gi0/1 .2 |
| 192.0.2.100/32, 192.0.2.53/32 | ISP1 Lo0 (web, NTP master) | ISP1 Lo1 (DNS) |

## 6. Device Configurations

| Device | File | Highlights |
|---|---|---|
| ISP1 / ISP2 | [ISP1.cfg](configs/ISP1.cfg), [ISP2.cfg](configs/ISP2.cfg) | Peering, statics for each other's customers, DNS/NTP |
| HQ-R1 / HQ-R2 | [HQ-R1.cfg](configs/HQ-R1.cfg), [HQ-R2.cfg](configs/HQ-R2.cfg) | IP SLA, track, tracked static default, `default-information originate metric 10/30 metric-type 1`, PAT, BFD |
| HQ-CORE1 / HQ-CORE2 | [HQ-CORE1.cfg](configs/HQ-CORE1.cfg), [HQ-CORE2.cfg](configs/HQ-CORE2.cfg) | 5 BFD-enabled p2p links, ECMP, throttling |
| HQ-DSW1 / HQ-DSW2 | [HQ-DSW1.cfg](configs/HQ-DSW1.cfg), [HQ-DSW2.cfg](configs/HQ-DSW2.cfg) | HSRP + VRRP, track list, Po1, BFD uplinks, helper to SRV-SVC01 |
| HQ-ASW1 / HQ-ASW2 | [HQ-ASW1.cfg](configs/HQ-ASW1.cfg), [HQ-ASW2.cfg](configs/HQ-ASW2.cfg) | Dual uplinks, port security, BPDU guard |

### 6.1 Fast convergence building blocks

```text
interface GigabitEthernet0/3
 ip ospf network point-to-point             ! no DR/BDR election, no 40 s wait timer
 bfd interval 250 min_rx 250 multiplier 3   ! failure detected in 750 ms
!
router ospf 1
 bfd all-interfaces                         ! OSPF registers with BFD on every interface with bfd timers
 timers throttle spf 50 200 5000            ! first SPF 50 ms after a change, back off under churn
 timers throttle lsa 50 200 5000
 timers lsa arrival 100
 maximum-paths 4                            ! keep ECMP partners installed
```

### 6.2 Dual-homed edge (HQ-R1)

```text
ip sla 1
 icmp-echo 203.0.113.1 source-interface GigabitEthernet0/0
 threshold 500
 timeout 500
 frequency 2
ip sla schedule 1 life forever start-time now
track 1 ip sla 1 reachability
 delay down 4 up 10                         ! 2 lost probes to fail, 10 s stable to recover
ip route 0.0.0.0 0.0.0.0 203.0.113.1 track 1
router ospf 1
 default-information originate metric 10 metric-type 1
```

Because there is no `always` keyword, HQ-R1 originates the default only while the
tracked static is in its RIB. HQ-R2 does the same with metric 30, so the network
always prefers ISP1 and moves to ISP2 within ~6–8 s of the probe failing.
To detect failures *beyond* the ISP's first hop, point the probe at a stable remote
target (e.g. 192.0.2.100) and add a host route for that target via the ISP next hop.

### 6.3 Gateways with tracking (HQ-DSW2, VLAN 20)

```text
track 10 list boolean or
 object 11                                  ! Gi0/0 to CORE1
 object 12                                  ! Gi0/1 to CORE2
interface Vlan20
 vrrp 20 ip 10.0.20.1
 vrrp 20 priority 110
 vrrp 20 timers advertise msec 250
 vrrp 20 timers learn
 vrrp 20 preempt delay minimum 60
 vrrp 20 track 10 decrement 20
```

Losing **one** uplink does not move the gateway (ECMP absorbs it). Losing **both**
drops the priority to 90 and the peer (100) takes over.

## 7. Server Configurations

There is no Windows server in this project; the infrastructure services run on one
Linux appliance-style host, built by [servers/setup-srv-svc01.sh](servers/setup-srv-svc01.sh).

| Service | Software | Configuration |
|---|---|---|
| DHCP | ISC Kea DHCPv4 | Subnets 10.0.10.0/24 and 10.0.20.0/24, pools .50–.254, routers .1 (FHRP VIP), DNS 192.0.2.53, NTP 10.0.0.1/10.0.0.2, 8 h lease; relayed by both DSWs (giaddr .2/.3) |
| Syslog | rsyslog | UDP/TCP 514, senders 10.0.0.0/24 (loopbacks) and 10.0.99.0/24 (access), file per host |
| NTP client | chrony | 10.0.0.1 (prefer), 10.0.0.2 — both edges sync to their ISP |
| SNMP | net-snmp tools | SNMPv3 user `snmpmon` authPriv; passphrases entered interactively, stored root-only |

The server itself is a single point of failure for **new** DHCP leases (existing
leases last 8 h). Production would add a Kea HA pair (`libdhcp_ha.so`
hot-standby); out of scope here and recorded in the change log.

## 8. Implementation Procedure

1. **Build** the topology; set 5 NICs on the core routers.
2. **ISPs:** paste ISP1, ISP2; `ping 198.51.100.1 source 203.0.113.1` from ISP1 must work via the peering.
3. **Edges and cores:** paste HQ-R1, HQ-R2, HQ-CORE1, HQ-CORE2. Verify
   `show ip ospf neighbor` (cores: 4 neighbours each before DSWs), `show bfd neighbors`
   (state Up), `show ip sla statistics 1` (return code OK), `show track 1`.
4. **Distribution:** paste HQ-DSW1/2. If IOSvL2 rejects `bfd interval`, apply the
   fallback from section 2 and note it in section 12.
5. **Access:** paste HQ-ASW1/2.
6. **Server:** run `setup-srv-svc01.sh --dry-run`, then for real; `ip dhcp` on PC1, PHONE1, PC2.
7. **Baseline:** record `show ip route 0.0.0.0` on HQ-DSW1 (two ECMP paths, O*E1),
   `show standby brief`, `show vrrp brief`, `show spanning-tree root`.
8. **Failure analysis:** run every row of section 9 with a continuous ping from PC1
   to 192.0.2.100 (`ping 192.0.2.100 -t` on VPCS) and count lost packets.

## 9. Failure Scenarios

Complete failure analysis. "Loss" is the expected interruption for PC1 → Internet
traffic on real hardware; emulators are slower.

### 9.1 Every link

| # | Link | Detection | Repair / new path | Gateway change | Expected loss |
|---|---|---|---|---|---|
| L1 | ISP1 ↔ HQ-R1 | IP SLA fails (≈ 4–6 s) or link down | Tracked static removed; R1 stops originating; O*E1 metric 30 from R2 wins; PAT now 198.51.100.2 | none | 6–8 s; existing NAT sessions reset |
| L2 | ISP2 ↔ HQ-R2 | IP SLA on R2 | R2 stops originating; no traffic impact (backup) | none | 0 |
| L3 | ISP1 ↔ ISP2 peering | n/a (provider) | Only traffic between the two ISPs affected; with R1 primary, no impact | none | 0 |
| L4 | HQ-R1 ↔ HQ-CORE1 | BFD 750 ms | CORE1 reaches R1 via CORE2 (cost + 1 hop) or uses R2 if cheaper; E1 metric decides | none | < 1 s |
| L5 | HQ-R1 ↔ HQ-CORE2 | BFD | Symmetric to L4 | none | < 1 s |
| L6 | HQ-R2 ↔ HQ-CORE1 | BFD | Backup path only | none | 0 |
| L7 | HQ-R2 ↔ HQ-CORE2 | BFD | Backup path only | none | 0 |
| L8 | HQ-CORE1 ↔ HQ-CORE2 | BFD | Not on any best path in steady state (full mesh to edge and distribution); only adjacency lost | none | 0 |
| L9 | HQ-CORE1 ↔ HQ-DSW1 | BFD | DSW1 keeps ECMP partner via CORE2 (already in FIB) | none (track 10 still up) | < 1 s, typically < 250 ms |
| L10 | HQ-CORE1 ↔ HQ-DSW2 | BFD | DSW2 via CORE2 | none | < 1 s |
| L11 | HQ-CORE2 ↔ HQ-DSW1 | BFD | DSW1 via CORE1 | none | < 1 s |
| L12 | HQ-CORE2 ↔ HQ-DSW2 | BFD | DSW2 via CORE1 | none | < 1 s |
| L13 | One Po1 member | LACP | Po1 stays up on the other member | none | 0 |
| L14 | Both Po1 members | Link down | Superior BPDUs now reach the non-root DSW through the access switches, so root guard puts those downlinks *root-inconsistent*; access switches keep forwarding on their root port, so every VLAN still reaches its active/master gateway. On the non-root DSW the SVIs of those VLANs lose all forwarding ports and go down (autostate), so OSPF withdraws them there; the Vlan99 OSPF transit is lost | Split-brain avoided by autostate (the peer SVI is down, not dual-active) | < 1 s |
| L15 | HQ-DSW1 ↔ HQ-ASW1 | Link down | RSTP: ASW1 Gi0/1 alternate → root port | none (ASW1 now reaches DSW1 via DSW2 + Po1) | < 1 s |
| L16 | HQ-DSW2 ↔ HQ-ASW1 | Link down | Blocking port for VLAN 10/99/100 lost; VLAN 20 root port moves to Gi0/0 | none | < 1 s for VLAN 20 |
| L17 | HQ-DSW1 ↔ HQ-ASW2 | Link down | As L15 for ASW2 (SRV-SVC01 reachable through DSW2) | none | < 1 s |
| L18 | HQ-DSW2 ↔ HQ-ASW2 | Link down | As L16 | none | < 1 s for VLAN 20 |
| L19 | Host links (PC1, PHONE1, PC2, SRV-SVC01) | Link down | Single-attached by design (NIC teaming out of scope) | n/a | host down |

### 9.2 Every node

| # | Node | Detection | Repair | Expected loss |
|---|---|---|---|---|
| N1 | ISP1 | IP SLA on R1 | As L1 | 6–8 s |
| N2 | ISP2 | IP SLA on R2 | Backup withdrawn | 0 |
| N3 | HQ-R1 | BFD on both cores | Default from R1 disappears with the LSAs (router LSA unreachable); R2's default used | ≈ 1 s + NAT session reset |
| N4 | HQ-R2 | BFD | Backup lost | 0 |
| N5 | HQ-CORE1 | BFD on R1, R2, CORE2, DSW1, DSW2 | All traffic via CORE2 (ECMP partner) | < 1 s |
| N6 | HQ-CORE2 | BFD | All traffic via CORE1 | < 1 s |
| N7 | HQ-DSW1 | HSRP/VRRP hello loss (750 ms); RSTP link-down on access uplinks | DSW2 active for 10, 99 and master for 100; access root ports move to DSW2 | < 1 s |
| N8 | HQ-DSW2 | VRRP 20 hello loss | DSW1 master for VLAN 20 | < 1 s for voice |
| N9 | HQ-ASW1 / HQ-ASW2 | — | Single access switch per user group; users on it are down (accepted; access switch stacking would remove it) | until repaired |
| N10 | SRV-SVC01 | Kea unavailable | No impact on forwarding; new DHCP clients fail, logs not collected | service only |

### 9.3 Compound and return-to-service cases

| # | Scenario | Expected behaviour | Verification |
|---|---|---|---|
| C1 | HQ-DSW1 loses both core uplinks (L9 + L11) | `track 10` down → HSRP 10/99 and VRRP 100 priority 90 → DSW2 takes over; traffic already arriving at DSW1 is routed over Vlan99 to DSW2 | `show track 10`, `show standby brief`, `show vrrp brief` |
| C2 | HQ-DSW1 returns after reload | Preempt waits 60 s so OSPF/BFD/STP are fully up before DSW1 reclaims the gateway | `show standby` — "preemption delayed" |
| C3 | ISP1 returns | `delay up 10` keeps R2 in charge until the probe has succeeded for 10 s; then R1 originates again and traffic moves back | `show track 1`, `show ip route 0.0.0.0` on DSW1 |

## 10. Troubleshooting

| Symptom | Diagnostic | Root cause | Fix |
|---|---|---|---|
| `show bfd neighbors` empty | `show bfd neighbors details`, `show run \| s router ospf` | `bfd all-interfaces` missing or no `bfd interval` on interface; IOSvL2 build without BFD | Add commands / use fast hellos fallback |
| BFD flaps under load in the emulator | `show bfd neighbors details` (received intervals), CPU | Virtual CPU starvation; 250 ms too aggressive for the host | Raise to `bfd interval 500 min_rx 500 multiplier 3` and note the change |
| No ECMP on DSW | `show ip route 0.0.0.0`, `show ip ospf interface brief` | Different costs (reference bandwidth not identical on every router) | Same `auto-cost reference-bandwidth` everywhere |
| Failover to ISP2 never happens | `show ip sla statistics 1`, `show track 1`, `show ip route static` | Probe sourced from wrong interface or `always` keyword on R1 | Correct probe; remove `always` |
| Traffic still leaves via R1 after ISP1 failure | `show ip ospf database external 0.0.0.0` | Stale LSA, or R1 static default not tracked | Track the static route |
| Both DSWs VRRP master | `show vrrp brief`, `show etherchannel summary`, `debug vrrp` | Po1 down and VLAN path broken, or authentication mismatch | Restore Po1; align key-string |
| Gateway flaps after DSW reload | `show logging \| i HSRP\|VRRP` | No preempt delay | `preempt delay minimum 60` |

## 11. Testing and Validation

| Test ID | Procedure | Expected result | Actual result |
|---|---|---|---|
| T01 | `show bfd neighbors` on HQ-CORE1 | 5 neighbours Up (R1, R2, CORE2, DSW1, DSW2) | To be recorded by learner |
| T02 | `show ip ospf neighbor` on HQ-CORE1 | 5 FULL, interface type P2P | To be recorded by learner |
| T03 | `show ip route 0.0.0.0` on HQ-DSW1 | O*E1 via 10.255.0.21 and 10.255.0.29 (ECMP) | To be recorded by learner |
| T04 | `show ip ospf database external` | Two type-5 LSAs for 0.0.0.0: adv-router 10.0.0.1 metric 10, 10.0.0.2 metric 30 | To be recorded by learner |
| T05 | `show standby brief` and `show vrrp brief` on DSW1 | Active 10, 99; Master 100; Backup 20 | To be recorded by learner |
| T06 | `show ip sla statistics 1` on HQ-R1 and HQ-R2 | Latest return code OK | To be recorded by learner |
| T07 | PC1 `ip dhcp`; ping 192.0.2.100 | Lease from SRV-SVC01; ping OK; NAT entry on HQ-R1 | To be recorded by learner |
| T08 | L9 with 100 ms pings from PC1 | ≤ 10 lost pings | To be recorded by learner |
| T09 | L1 (shut ISP1 Gi0/0) | Default via HQ-R2 after ~6–8 s; `show ip nat translations` on HQ-R2 | To be recorded by learner |
| T10 | C3 (no shut ISP1 Gi0/0) | Return to HQ-R1 after ≥ 10 s stable | To be recorded by learner |
| T11 | N5 (power off HQ-CORE1) | ≤ 1 s loss | To be recorded by learner |
| T12 | N7 (power off HQ-DSW1) | ≤ 1 s loss for PC1, DSW2 active/master | To be recorded by learner |
| T13 | C1 (shut both DSW1 uplinks) | DSW2 takes over 10, 99, 100 | To be recorded by learner |
| T14 | SRV-SVC01 `ls /var/log/network` after drills | Files for all devices with BFD/OSPF/HSRP/VRRP/TRACK messages | To be recorded by learner |

## 12. Final Documentation

### As-built summary

| Area | As built |
|---|---|
| Edge | HQ-R1 → ISP1 (primary, E1 10), HQ-R2 → ISP2 (backup, E1 30), IP SLA tracked statics, PAT per edge |
| Core | 2 x IOSv, full mesh to edges and distribution, BFD 250 x 3 |
| Distribution | 2 x IOSvL2, Po1 LACP, HSRP 10/99, VRRP 20/100, track list of both uplinks, preempt delay 60 s |
| Access | 2 x IOSvL2 dual-homed, Rapid PVST+, port security |
| Routing | OSPF area 0, MD5, p2p, ECMP (maximum-paths 4), SPF/LSA throttle 50/200/5000 |
| Services | SRV-SVC01: Kea DHCP, rsyslog, chrony, SNMPv3 tools |
| Residual single points of failure | Each access switch, each host NIC, SRV-SVC01 (services only) |

### Change log

| Version | Change |
|---|---|
| 1.0 | Initial build |
| 1.1 | (If needed) IOSvL2 BFD fallback to OSPF fast hellos on DSW uplinks |
| 1.2 | (Planned) Kea HA pair for DHCP; access switch stacks |
| 1.3 | (Planned) Replace static/IP SLA edge with eBGP — see [Project 06](../06-bgp-multihomed-enterprise/README.md) |

### Operational runbook

- **Before maintenance on a core:** `router ospf 1` → `max-metric router-lsa`
  (graceful drain), confirm traffic moved (`show interfaces | i rate`), then work;
  remove `max-metric` afterwards.
- **Before maintenance on a DSW:** lower FHRP priorities to 90 (or shut both uplinks to
  trigger tracking); verify the peer is active/master; after work wait for the 60 s
  preempt delay.
- **ISP failover test (quarterly):** shut HQ-R1 Gi0/0 in a change window, measure
  loss, restore, confirm return after 10 s.
- **Daily checks:** `show bfd neighbors` (all Up), `show track brief`,
  `show ip sla summary`, syslog for `%BFD`, `%OSPF-5-ADJCHG`, `%HSRP`, `%VRRP`, `%TRACK`.
