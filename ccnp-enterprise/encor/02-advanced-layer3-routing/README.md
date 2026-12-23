# Module 02 — Advanced Layer 3 Routing Concepts

**Scope:** Exam — ENCOR 350-401 v1.2 (Architecture: hardware and software switching mechanisms — CEF, CAM, TCAM, FIB, RIB, adjacency table; Infrastructure: Layer 3 — routing concepts and policy-based routing; Infrastructure: IP services — NTP/PTP and NAT/PAT)

This module explains *how* a router or multilayer switch actually forwards a
packet once routing protocols have done their job: the split between the control
plane (RIB) and data plane (FIB, adjacency table), what CAM and TCAM are used
for, how administrative distance and metrics decide what enters the RIB, and how
policy-based routing (PBR) overrides destination-based forwarding. It also covers
two IP services that every routed edge depends on: time synchronization (NTP and
PTP) and network address translation (NAT/PAT).

## Learning Objectives

- Describe process switching, fast switching and Cisco Express Forwarding (CEF), and why CEF is the default.
- Explain the roles of the RIB, FIB, adjacency table, CAM and TCAM on routers and multilayer switches.
- Predict which route is installed using longest match, administrative distance and metric, in that order.
- Configure floating static routes and explain recursive and fully specified static routes.
- Explain equal-cost multipath (ECMP) and CEF per-destination load sharing.
- Configure and verify policy-based routing with route maps, `set ip next-hop verify-availability` and object tracking.
- Interpret NTP configurations (server, peer, master, authentication, access control, stratum) and PTP configurations (clock roles, domains, BMCA, delay mechanisms).
- Configure and verify static NAT, dynamic NAT, PAT (overload) and static port forwarding, and read the NAT translation table.
- Compare two-tier, three-tier, fabric and cloud enterprise designs and choose one against stated requirements.
- Explain high-availability techniques — redundancy, FHRP, BFD, SSO and NSF/graceful restart — and where each applies.

## Exam Mapping

| ENCOR v1.2 topic | Depth | Covered in |
|---|---|---|
| Architecture — describe hardware and software switching mechanisms (CEF, CAM, TCAM, FIB, RIB, adjacency tables) | Describe | Key Concepts → Forwarding architecture |
| Infrastructure / Layer 3 — compare routing concepts (path selection, metrics, load balancing) | Explain | Key Concepts → Route selection |
| Infrastructure / Layer 3 — describe policy-based routing (3.2.d) | Describe | Key Concepts → PBR; Labs 02-01, 02-02, 02-03 |
| Infrastructure / IP services — interpret network time protocol configurations such as NTP and PTP (3.3.a) | Interpret | Key Concepts → Time synchronization; Labs 02-04, 02-05, 02-06 |
| Infrastructure / IP services — configure NAT/PAT (3.3.b) | Configure | Key Concepts → NAT and PAT; Labs 02-04, 02-05, 02-06 |
| Architecture — high-level enterprise network design: 2-tier, 3-tier, fabric, cloud (1.1.a) | Explain / design | Key Concepts → Enterprise design; Labs 02-07, 02-08, 02-09 |
| Architecture — high-availability techniques: redundancy, FHRP, SSO (1.1.b) | Explain | Key Concepts → High-availability techniques; Labs 02-07, 02-09 (and [07-01](../07-first-hop-redundancy/labs/encor-lab-07-01-hsrp-vrrp-glbp/README.md)) |

> Objective wording follows the published ENCOR blueprint; v1.2 (live since
> 2026-03-19) removed wireless items, so numbering may differ — confirm on the
> official Cisco exam page. PBR *configuration* with tracking is beyond the
> "describe" level and is marked **Beyond the exam** where relevant; it is
> examined more deeply in ENARSI ([route maps](../../enarsi/04-route-maps-and-prefix-lists/README.md)).

## Key Concepts

### Control plane vs data plane

```mermaid
flowchart LR
    subgraph CP["Control plane (CPU)"]
        OSPF["OSPF LSDB"] --> RIB
        EIGRP["EIGRP topology"] --> RIB
        BGP["BGP table"] --> RIB
        STATIC["Static / connected"] --> RIB["RIB<br/>show ip route"]
        ARP["ARP / ND cache"] --> ADJ
    end
    subgraph DP["Data plane (CEF / ASIC)"]
        FIB["FIB<br/>show ip cef"]
        ADJ["Adjacency table<br/>show adjacency detail"]
    end
    RIB --> FIB
    FIB --> ADJ
    ADJ --> OUT["Rewrite L2 header,<br/>forward out interface"]
```

| Table | Built from | Holds | Where |
|---|---|---|---|
| RIB | Routing protocols, static, connected | Best routes per prefix, possibly recursive next hops | Control plane (software) |
| FIB | RIB, with recursion resolved | Prefix → adjacency, pre-computed | Data plane (software CEF or hardware TCAM) |
| Adjacency table | ARP / IPv6 ND / L2 info | Pre-built Layer 2 rewrite string per next hop | Data plane |
| CAM (MAC address table) | Source-MAC learning | Exact-match MAC → port/VLAN | Switch ASIC (binary CAM) |
| TCAM | FIB, ACLs, QoS policies | Value/mask/result entries with "don't care" bits | Switch/router ASIC (ternary CAM) |

### Switching methods

| Method | How the forwarding decision is made | Notes |
|---|---|---|
| Process switching | CPU looks up the RIB for every packet | Slow; used for packets punted to the CPU (TTL expiry, packets to the router, unsupported features) |
| Fast switching | First packet process-switched, result cached per destination | Historical; cache invalidation caused instability |
| CEF | FIB and adjacency table built *before* traffic arrives | Default on IOS/IOS-XE; implemented in hardware on Catalyst switches |

CEF special adjacencies: **glean** (directly connected subnet, ARP entry missing —
packet punted to trigger ARP), **punt** (send to CPU), **drop**, **discard**
(e.g. Null0) and **null**.

**CAM vs TCAM.** A CAM performs an exact match and returns a result in one
lookup — ideal for MAC addresses. A TCAM stores each entry as value + mask, so
a single lookup returns the first matching entry for longest-prefix match, ACLs
and QoS classification at line rate. TCAM space is finite and partitioned by
SDM templates on Catalyst switches (`show sdm prefer`).

### Route selection

A router decides what to install in the RIB and what to forward with three
different rules — learn which applies when:

1. **Longest prefix match** (forwarding time): the most specific matching FIB entry wins, regardless of protocol.
2. **Administrative distance** (RIB installation): if two sources offer the *same prefix and length*, the lower AD wins.
3. **Metric** (within one protocol): the protocol picks its best path; equal metrics give ECMP.

| Source | Default AD |
|---|---|
| Connected | 0 |
| Static (to next hop or interface) | 1 |
| EIGRP summary | 5 |
| eBGP | 20 |
| EIGRP internal | 90 |
| OSPF | 110 |
| IS-IS | 115 |
| RIP | 120 |
| EIGRP external | 170 |
| iBGP | 200 |
| Unknown / unusable | 255 |

A **floating static route** has an AD higher than the dynamic protocol (e.g.
`ip route 10.0.100.0 255.255.255.0 10.255.2.2 250`) so it only enters the RIB
when the dynamic route disappears.

Static route forms:

- **Recursive** (`ip route P M 10.255.1.2`): the next hop must itself be resolved.
- **Directly attached** (`ip route P M Gi0/1`): only safe on point-to-point links; on Ethernet it relies on proxy ARP.
- **Fully specified** (`ip route P M Gi0/1 10.255.1.2`): recommended on multi-access links.

### ECMP and CEF load sharing

When a protocol installs several equal-cost paths (OSPF and EIGRP default 4,
configurable with `maximum-paths`), CEF shares load **per destination** by
default: a hash of source and destination IP (plus a per-router universal ID)
maps each flow to one path, keeping packets in order. Per-packet load sharing
(`ip load-share per-packet`) causes reordering and is rarely appropriate.
EIGRP additionally supports **unequal-cost** load sharing with `variance` (see
[Module 04](../04-eigrp/README.md)).

### Policy-based routing

PBR forwards packets based on criteria other than the destination address — the
source subnet, protocol, port, DSCP or packet length. A route map is applied
**inbound** on the interface where packets arrive (`ip policy route-map`); it does
not affect locally generated traffic unless `ip local policy route-map` is set.

```mermaid
flowchart TD
    P["Packet arrives on interface<br/>with ip policy route-map"] --> M{"Matches a permit<br/>sequence?"}
    M -- No --> N["Normal destination-based<br/>forwarding (FIB)"]
    M -- Yes --> S{"set ip next-hop<br/>reachable / tracked up?"}
    S -- Yes --> F["Forward to policy next hop"]
    S -- No --> N
```

| `set` clause | Behaviour |
|---|---|
| `set ip next-hop A.B.C.D` | Use this next hop if it is directly connected (in the adjacency table); otherwise fall back to normal routing |
| `set ip next-hop verify-availability A.B.C.D <seq> track <n>` | Use the next hop only while the tracked object is up |
| `set ip default next-hop A.B.C.D` | Only if the RIB has **no** explicit route (default route does not count) |
| `set interface Gi0/2` | Point-to-point interfaces; avoid on Ethernet |
| `set ip next-hop recursive A.B.C.D` | Next hop need not be directly connected |

A `deny` sequence or no match means "route normally" — PBR never drops traffic by itself.

### Time synchronization: NTP

Logs, certificates, AAA accounting, NetFlow records and IP SLA statistics are only useful when every
device agrees on the time. **NTP** (RFC 5905, UDP port 123) distributes UTC from reference clocks
through a hierarchy of **strata**:

| Stratum | Meaning |
|---|---|
| 0 | Reference clock (GNSS receiver, atomic clock) — not on the network itself |
| 1 | Server directly attached to a stratum 0 source |
| 2–15 | Each hop away from stratum 1 adds one |
| 16 | Unsynchronized — clients must not use it |

A client polls several servers, filters samples (offset, delay, dispersion, jitter), discards
"falsetickers" and selects a **system peer** (`*` in `show ntp associations`). Poll interval grows
from 64 s to 1024 s as the clock stabilises, which is why a new client can take minutes to synchronise.

```mermaid
flowchart TB
    GPS["Stratum 0<br/>GNSS reference"] --> S1["Stratum 1<br/>time server"]
    S1 --> CORE1["Core switch 1<br/>stratum 2"]
    S1 --> CORE2["Core switch 2<br/>stratum 2"]
    CORE1 <-. "ntp peer (symmetric active)" .-> CORE2
    CORE1 --> EDGE["Edge routers / access switches<br/>stratum 3 (clients)"]
    CORE2 --> EDGE
```

How to **interpret** an IOS/IOS XE NTP configuration:

| Line | What it means |
|---|---|
| `ntp server 10.0.0.1 prefer` | Client mode towards 10.0.0.1; `prefer` breaks ties in its favour |
| `ntp peer 10.0.0.3` | Symmetric active mode: the two devices can synchronise each other (redundant core pair) |
| `ntp master 3` | The device trusts its own (undisciplined) clock and serves it at stratum 3 — use only in labs or as a last resort with a high stratum |
| `ntp source Loopback0` | NTP packets are sourced from Lo0 — must be reachable and permitted on the server |
| `ntp authenticate` + `ntp authentication-key 1 md5 <key>` + `ntp trusted-key 1` + `ntp server … key 1` | The client only synchronises to servers that sign packets with a trusted key; all three parts are required on the client |
| `ntp access-group peer 10` / `serve-only 20` / `serve 30` / `query-only 40` | ACL-based control of who may synchronise **this** device (`peer`), be served by it (`serve-only`), etc. If any access-group is configured, unlisted sources are denied for that type |
| `ntp update-calendar` | Copy NTP time into the hardware calendar periodically |
| `clock timezone` / `clock summer-time` | Display only — NTP always carries UTC |
| `service timestamps log datetime msec localtime show-timezone` | Log messages carry a real date/time (meaningful only once NTP is synchronised) |

Verification: `show ntp associations [detail]` (`*` sys.peer, `+` candidate, `-` outlyer, `x` falseticker, `~` configured),
`show ntp status` (`Clock is synchronized, stratum N, reference is …`), `show clock detail` (time source NTP).

### Time synchronization: PTP

**PTP** (IEEE 1588-2008, "PTPv2") gives sub-microsecond accuracy, which NTP cannot, because it timestamps
in hardware at the port and corrects for the time a packet spends inside each switch. It is used for
audio/video (AES67, SMPTE 2110), industrial automation, mobile backhaul and financial trading.

| Element | Meaning |
|---|---|
| Grandmaster (GM) | Best clock in the domain, selected by the **Best Master Clock Algorithm (BMCA)** using priority1, clock class, accuracy, variance, priority2 and clock identity (lower wins) |
| Ordinary clock (OC) | End device with one PTP port (GM or slave) |
| Boundary clock (BC) | Switch that is slave on one port and master on its others; it terminates and regenerates PTP |
| Transparent clock (TC) | Switch that forwards PTP messages and adds the residence time to the correction field (end-to-end or peer-to-peer TC) |
| Domain | Number 0–255 (`ptp domain`) — clocks only interact within the same domain |
| Messages | Announce (BMCA), Sync + Follow_Up (time from master), Delay_Req/Delay_Resp (end-to-end delay) or Pdelay_Req/Resp (peer-to-peer delay) |
| Transport | Layer 2 Ethernet (EtherType 0x88F7) or UDP/IPv4 ports 319 (event) and 320 (general) |

Representative Catalyst 9000 (IOS XE) PTP configuration and how to read it:

```text
ptp mode boundary delay-req      ! this switch is a boundary clock, end-to-end delay mechanism
ptp priority1 128                ! BMCA attributes advertised if this switch becomes master
ptp priority2 128
ptp domain 0
interface TenGigabitEthernet1/1/1
 ptp role primary                ! only on platforms/releases that support fixed port roles
```

Check with `show ptp clock`, `show ptp parent` (who is the GM and through which port), `show ptp port`
(per-port state: MASTER, SLAVE, PASSIVE) and the offset from master. PTP needs hardware support on every
switch in the path, so the ENCOR objective is to **interpret** such configurations; emulators do not
implement PTP, and Labs 02-05 and 02-06 use representative outputs for that part.

| | NTP | PTP |
|---|---|---|
| Typical accuracy | Milliseconds over a LAN/WAN | Sub-microsecond with hardware timestamping |
| Transport | UDP 123 | Ethernet 0x88F7 or UDP 319/320 |
| Hierarchy | Stratum, client-chosen servers | BMCA elects one grandmaster per domain |
| Switch role | Usually a client/server, software timestamps | Boundary or transparent clock in hardware |

### NAT and PAT

**NAT** (RFC 3022) rewrites IP addresses (and with PAT, ports) as packets cross from an `ip nat inside`
interface to an `ip nat outside` interface. IOS uses four address names:

| Term | Meaning | Example |
|---|---|---|
| Inside local | Inside host's address as seen inside | 10.1.10.11 |
| Inside global | The same host as seen from outside (after translation) | 203.0.113.2 |
| Outside global | Outside host's real address | 198.51.100.1 |
| Outside local | Outside host as seen from inside (differs only with outside NAT) | 198.51.100.1 |

| Type | Command pattern | Use |
|---|---|---|
| Static NAT | `ip nat inside source static 10.0.100.10 203.0.113.10` | One-to-one, permanent; reachable from outside (servers) |
| Static PAT (port forwarding) | `ip nat inside source static tcp 10.0.100.10 443 203.0.113.10 443` | Publish one service on a shared public address |
| Dynamic NAT | `ip nat pool P 203.0.113.16 203.0.113.23 netmask 255.255.255.248` + `ip nat inside source list ACL pool P` | One-to-one from a pool; fails when the pool is exhausted |
| PAT / overload | `ip nat inside source list ACL interface Gi0/1 overload` (or `pool P overload`) | Many-to-one using source ports; the usual Internet edge |

Order of operations on IOS: for traffic **inside → outside**, routing happens **before** translation
(so the route lookup uses the inside local destination); for **outside → inside**, translation happens
**before** routing (so the router routes on the translated inside local address). Inbound ACLs on the
outside interface are checked before NAT and must therefore permit the **inside global** address.

```mermaid
sequenceDiagram
    participant PC as PC1 10.1.10.11
    participant R as R1 (inside Gi0/0, outside Gi0/1 203.0.113.2)
    participant S as Server 198.51.100.1
    PC->>R: src 10.1.10.11:51000 dst 198.51.100.1:443
    Note over R: route, then PAT: inside local 10.1.10.11:51000 → inside global 203.0.113.2:51000
    R->>S: src 203.0.113.2:51000 dst 198.51.100.1:443
    S->>R: src 198.51.100.1:443 dst 203.0.113.2:51000
    Note over R: translate back, then route to 10.1.10.11
    R->>PC: src 198.51.100.1:443 dst 10.1.10.11:51000
```

Key behaviours: dynamic entries time out (`ip nat translation timeout`, default 86 400 s; TCP/UDP/ICMP have their own timers);
`clear ip nat translation *` removes dynamic entries only; the outside network must have a route to the inside global
addresses (pool or static) — PAT on the interface address needs nothing extra; NAT breaks protocols that embed addresses
unless an ALG handles them, and it hides many hosts behind one address, which complicates logging (use `ip nat log translations syslog`).
NVI (`ip nat enable`) is an alternative model that removes the inside/outside distinction; this module uses the classic model.

### Enterprise design: tiered, fabric and cloud (1.1.a) and high availability (1.1.b)

Routing design starts with **where the Layer 2 / Layer 3 boundary sits** and **how failures are
contained**. ENCOR expects you to compare four high-level designs and the high-availability (HA)
techniques that go with them.

#### Hierarchical (tiered) campus

| Layer | Job | Typical features |
|---|---|---|
| **Access** | Connect endpoints; enforce edge policy | Port security/802.1X, PoE, QoS trust boundary, voice VLAN |
| **Distribution** | Aggregate access switches; policy and summarization boundary; L2/L3 boundary in classic designs | FHRP or routed access, route summarization, ACLs, STP root |
| **Core** | Fast, simple transport between distribution blocks, WAN, DC and Internet edge | L3 only, ECMP, no policy, no STP, high-speed links |

```mermaid
flowchart TB
    subgraph Three-tier
      C1["Core 1"] === C2["Core 2"]
      C1 --- D1["Dist block A"] & D2["Dist block B"] & D3["Dist block C"]
      C2 --- D1 & D2 & D3
    end
    subgraph Two-tier ["Two-tier (collapsed core)"]
      CC1["Core/Dist 1"] === CC2["Core/Dist 2"]
      CC1 --- A1["Access"] & A2["Access"]
      CC2 --- A1 & A2
    end
```

- **Two-tier / collapsed core**: core and distribution are the same pair of switches. Right for a
  single building or small campus; fewer boxes and hops. It stops scaling when you add buildings:
  connecting *n* distribution pairs to each other without a core needs a full mesh of
  *n(n−1)/2* block-to-block connections (each normally two or four links), while a core needs
  only *2n* uplink pairs.
- **Three-tier**: adds a dedicated core once there are roughly three or more distribution blocks,
  or when the WAN/DC/Internet edges must attach to something independent of any one building.
- **Layer 2 access** (VLANs trunked to the distribution, FHRP gateway, STP) versus **routed
  access** (the access switch is the gateway, L3 point-to-point uplinks, ECMP, no STP between
  tiers): routed access converges faster (IGP + ECMP, sub-second with BFD/fast hellos), removes
  STP blocking and FHRP, and contains broadcast domains to one switch — but a VLAN can no longer
  span closets, which is what fabric overlays restore.
- **Design rules**: summarize at the distribution boundary (each block is a separate failure
  domain / OSPF area), keep the core free of policy, use redundant *triangles* not squares,
  dual-home every lower tier to two upper-tier devices.

#### Fabric

A **fabric** separates an **underlay** (a simple routed network, ideally routed access with
ECMP and an IGP such as IS-IS) from an **overlay** (VXLAN tunnels with a control plane such as LISP
or BGP EVPN). It delivers what tiered L3 designs lose — any subnet anywhere, host mobility, an
anycast gateway on every access switch — without stretching STP, plus segmentation (VNs/VRFs and
SGTs) independent of topology. SD-Access ([Module 12](../12-sd-access/README.md)) is Cisco's campus
fabric; the physical topology is still hierarchical, the *logic* moves into the overlay.

#### Cloud

Cloud designs extend the enterprise to IaaS/SaaS: the "edge" becomes an **Internet or
co-location edge** with IPsec or private circuits (e.g. Direct Connect / ExpressRoute style
services) to provider virtual network gateways, usually with **BGP** for dynamic routing and two
tunnels or circuits per gateway for redundancy. Design concerns: duplicate tunnels to separate
provider endpoints, BGP path preference (local preference / AS-path prepending / MED) to make the
primary deterministic, MTU/MSS for IPsec overhead, and security/visibility now at the cloud edge.
SD-WAN Cloud OnRamp ([Module 11](../11-sd-wan-architecture/README.md)) automates the same pattern.

| Design | Best fit | Main strengths | Main costs / limits |
|---|---|---|---|
| Two-tier | One building, up to ~2 distribution blocks | Simple, cheap, few hops | Does not scale to many blocks |
| Three-tier | Large multi-building campus | Scalable, isolates failure domains, clean edge attachment | More devices, more links |
| Fabric | Mobility, segmentation, automation at scale | Any subnet anywhere, no STP, policy follows user | Controller/licensing, overlay skills, MTU |
| Cloud | Workloads in IaaS/SaaS | Elastic, no hardware | Internet dependence, tunnel/BGP design, shared responsibility |

#### High-availability techniques

| Technique | Protects against | Layer |
|---|---|---|
| **Redundant links and devices** (dual-homed triangles, EtherChannel, ECMP) | Link or box failure | Physical / L2 / L3 |
| **FHRP** (HSRP, VRRP, GLBP — [Module 07](../07-first-hop-redundancy/README.md)) | Loss of the default gateway in L2 access | L3 gateway |
| **Fast detection** (BFD, fast IGP hellos, UDLD) | Slow failure detection | L2/L3 |
| **SSO** (Stateful Switchover) | Active supervisor/route processor failure: the standby takes over with synchronized L2/L3 state | Control plane inside one chassis or StackWise Virtual pair |
| **NSF** / graceful restart (IETF/Cisco) | Neighbours tearing down routes during an SSO switchover: forwarding continues on the existing FIB while the control plane restarts | Routing protocols (OSPF, EIGRP, BGP, IS-IS) |
| **StackWise / StackWise Virtual / VSS** | Two switches as one logical device: multichassis EtherChannel, no FHRP, no STP blocking | Distribution / core |

SSO and NSF are a pair: SSO keeps the *box* forwarding through a supervisor failover, NSF-aware
neighbours keep their routes to it. Do not combine NSF/SSO with very aggressive IGP or BFD timers
on the same adjacency — the neighbour may declare the peer dead before graceful restart completes.

### Beyond the exam

- **CEF polarisation:** with the same hash on every hop, flows can all choose the
  same link downstream; IOS adds a per-router universal ID to the hash to avoid this.
- **PBR in hardware:** Catalyst switches program PBR into TCAM; check the SDM
  template and `show platform` resources, and avoid `set interface` there.
- **IPv6 PBR:** `ipv6 policy route-map` with `match ipv6 address` and `set ipv6 next-hop`.
- **Route recursion loops:** a static route whose next hop resolves through itself is rejected; recursive routing through a GRE tunnel causes `%TUN-5-RECURDOWN` (see [Module 08](../08-vrf-gre-and-ipsec/README.md)).

## Configuration Reference

Floating static route (AD 250) behind OSPF:

```text
ip route 10.0.100.0 255.255.255.0 GigabitEthernet0/2 10.255.2.2 250 name BACKUP-VIA-R3
```

ECMP tuning:

```text
router ospf 1
 maximum-paths 4
ip cef load-sharing algorithm universal
```

PBR with tracked next hop (IOS 15.x / IOS-XE):

```text
ip sla 1
 icmp-echo 10.255.2.2 source-interface GigabitEthernet0/2
 frequency 5
ip sla schedule 1 life forever start-time now
track 1 ip sla 1 reachability
!
ip access-list extended ACL-GUEST
 permit ip 10.1.20.0 0.0.0.255 any
route-map PBR-GUEST permit 10
 match ip address ACL-GUEST
 set ip next-hop verify-availability 10.255.2.2 1 track 1
!
interface GigabitEthernet0/3
 ip policy route-map PBR-GUEST
```

NTP client with authentication, sourced from a loopback (IOS / IOS XE):

```text
ntp authentication-key 1 hmac-sha2-256 CHANGE_ME_LAB_ONLY   ! IOS XE 17.x; older IOS: md5
ntp authenticate
ntp trusted-key 1
ntp source Loopback0
ntp server 10.0.0.1 key 1 prefer
ntp server 10.0.0.2 key 1
ntp update-calendar
service timestamps log datetime msec localtime show-timezone
```

NTP server that only serves the campus and only synchronises to its upstream:

```text
access-list 10 permit 203.0.113.1
access-list 20 permit 10.0.0.0 0.255.255.255
ntp access-group peer 10
ntp access-group serve-only 20
ntp server 203.0.113.1
```

Internet edge NAT: PAT for users, static NAT for a server, port forwarding for one service:

```text
interface GigabitEthernet0/0
 ip nat inside
interface GigabitEthernet0/1
 ip nat outside
ip access-list standard ACL-NAT-USERS
 permit 10.1.0.0 0.0.255.255
ip nat inside source list ACL-NAT-USERS interface GigabitEthernet0/1 overload
ip nat inside source static 10.0.100.10 203.0.113.10
ip nat inside source static tcp 10.0.100.20 443 203.0.113.2 8443 extendable
```

## Verification Commands

| Command | What to look for |
|---|---|
| `show ip route 10.0.100.0` | Source, AD/metric `[110/3]`, all next hops, "traffic share count" |
| `show ip cef 10.0.100.0/24 detail` | FIB entry, recursive resolution, next hops and output interfaces |
| `show ip cef exact-route 10.1.10.11 10.0.100.10` | Which ECMP path a specific flow uses |
| `show adjacency detail` | Rewrite MAC string and packet counters per adjacency |
| `show ip cef switching statistics` | Reasons for packets punted or dropped by CEF |
| `show route-map PBR-GUEST` | Policy routing matches (packets/bytes) per sequence |
| `show ip policy` | Which interfaces have PBR applied |
| `show track 1` / `show ip sla statistics 1` | Tracking state and SLA results |
| `debug ip policy` (lab only, with ACL) | "policy match", "policy routed" or "policy rejected -- normal forwarding" |
| `show ntp associations` / `show ntp associations detail` | `*` system peer, stratum (`st`), reach (377 = last 8 polls answered), offset/delay; `authenticated` in detail |
| `show ntp status` | `Clock is synchronized`, own stratum, reference, offset |
| `show clock detail` | `Time source is NTP` (or user configuration/hardware calendar) |
| `show ptp clock` / `show ptp parent` / `show ptp port` | PTP mode, domain, grandmaster identity, port states (platforms with PTP hardware) |
| `show ip nat translations [verbose]` | Inside local/global and outside local/global per entry, protocol and ports, timers |
| `show ip nat statistics` | Inside/outside interfaces, hits/misses, pool usage, expired translations |
| `debug ip nat [detailed]` (lab only) | `NAT: s=10.1.10.11->203.0.113.2, d=198.51.100.1` rewrites per packet |

## Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Static route in config but not in RIB | Next hop unresolved, or a better-AD route exists | `show ip route <next-hop>`; `show ip route <prefix>` |
| Floating static never takes over | AD not higher than *all* other sources, or the primary route is still present via another path | Compare `[AD/metric]` values |
| Traffic uses only one of two equal paths | Per-destination CEF hashing with few flows | `show ip cef exact-route` for several source/destination pairs |
| PBR counters stay at zero | Policy applied outbound or on the wrong interface; ACL does not match | `show ip policy`; apply `ip policy` on the ingress interface |
| PBR matches but packets follow normal routing | Next hop not directly connected, or tracked object down | `show track`; `show adjacency`; `debug ip policy` |
| Locally generated pings ignore PBR | PBR applies to transit traffic only | `ip local policy route-map` if required |
| High CPU, packets punted | Glean/punt adjacencies, ACL logging, TTL expiry | `show ip cef switching statistics`, `show processes cpu sorted` |
| NTP never synchronises (`.INIT.`, reach 0) | Server unreachable, UDP 123 filtered, wrong `ntp source`, server denied by `ntp access-group` | `ping` the server from the NTP source; `show ntp associations detail`; ACL counters |
| NTP reach is 377 but clock not synchronized | Authentication mismatch (key number/string or missing `trusted-key`), or server stratum 16 | `show ntp associations detail` → `unauthenticated` / `insane`; `show ntp status` |
| PTP port stuck in LISTENING / wrong grandmaster | Domain mismatch, a better (lower) priority1 clock elsewhere, non-PTP switch in the path | `show ptp parent`, `show ptp port`, compare domain and priority1 |
| NAT table empty, inside users have no Internet | `ip nat inside/outside` missing or reversed, ACL does not match, no `overload` with a small pool | `show ip nat statistics`; `show access-lists`; `debug ip nat` |
| Static NAT server unreachable from outside | Upstream has no route to the inside global, inbound ACL permits the inside local instead of the inside global | `show ip route` on the ISP; ACL hit counts |

## Knowledge Check

**Q1.** A router has `10.0.0.0/8` via OSPF and `10.0.100.0/24` via a static route with AD 250. Which is used for a packet to 10.0.100.5?

<details><summary>Answer</summary>

The static /24. Longest prefix match is applied first at forwarding time; AD only compares routes for the *same* prefix and length.

</details>

**Q2.** What is the difference between the RIB and the FIB?

<details><summary>Answer</summary>

The RIB is the control-plane routing table with possibly recursive next hops. The FIB is derived from it with recursion resolved and is used by CEF/hardware to forward packets, linked to pre-built adjacencies.

</details>

**Q3.** Why is TCAM used for ACLs and longest-prefix lookups instead of a binary CAM?

<details><summary>Answer</summary>

TCAM entries have a mask (don't-care bits), so one lookup can match ranges and prefixes and return the first/longest match. A binary CAM only does exact matches.

</details>

**Q4.** What is a glean adjacency?

<details><summary>Answer</summary>

A CEF adjacency for a directly connected subnet whose host has no ARP entry yet; packets are punted to the CPU to trigger ARP resolution.

</details>

**Q5.** What is the default AD of eBGP, iBGP and EIGRP external routes?

<details><summary>Answer</summary>

20, 200 and 170 respectively.

</details>

**Q6.** On which interface and in which direction is `ip policy route-map` applied?

<details><summary>Answer</summary>

Inbound, on the interface where the traffic to be policy-routed arrives. It does not apply to locally originated traffic unless `ip local policy` is configured.

</details>

**Q7.** What happens to traffic that matches a PBR `permit` sequence whose `set ip next-hop` is unreachable?

<details><summary>Answer</summary>

It falls back to normal destination-based forwarding. PBR does not drop traffic on its own.

</details>

**Q8.** How does `set ip default next-hop` differ from `set ip next-hop`?

<details><summary>Answer</summary>

`set ip default next-hop` is used only when the RIB has no explicit route for the destination (a default route is ignored for this decision); `set ip next-hop` takes priority over the RIB.

</details>

**Q9.** Why does CEF share load per destination by default rather than per packet?

<details><summary>Answer</summary>

Per-destination (per-flow) hashing keeps packets of the same flow on one path, avoiding reordering that hurts TCP and real-time traffic.

</details>

**Q10.** `show ntp associations` shows `~10.0.0.1  .INIT.  16  -  64  0`. What does it tell you?

<details><summary>Answer</summary>

The server is configured (`~`) but has never answered: reach is 0, reference `.INIT.` and stratum 16 mean no valid sample yet. Check reachability from the NTP source address, UDP 123 filters and the server's `ntp access-group`.

</details>

**Q11.** A router has `ntp master 3` and `ntp server 10.0.0.1`. 10.0.0.1 is stratum 2 and reachable. What stratum does the router use?

<details><summary>Answer</summary>

3 — it synchronises to 10.0.0.1 (stratum 2 + 1 = 3). `ntp master` is only a fallback: the local clock is treated as a stratum-3 source and is used if no better server is available.

</details>

**Q12.** What is the difference between a PTP boundary clock and a transparent clock?

<details><summary>Answer</summary>

A boundary clock synchronises to the master on one port and acts as master on its other ports (it terminates PTP). A transparent clock does not take part in BMCA; it forwards PTP event messages and adds the time they spent inside the switch to the correction field.

</details>

**Q13.** In `show ip nat translations`, what are the inside local and inside global addresses of a PAT entry `tcp 203.0.113.2:51000 10.1.10.11:51000 198.51.100.1:443 198.51.100.1:443`?

<details><summary>Answer</summary>

Inside global 203.0.113.2:51000 (first column), inside local 10.1.10.11:51000 (second). The last two are outside local and outside global — identical because no outside NAT is configured.

</details>

**Q14.** An inbound ACL on the outside interface permits TCP 443 to 10.0.100.10, the inside local address of a statically translated server. Why do connections fail?

<details><summary>Answer</summary>

On outside → inside traffic the ACL is evaluated before translation, so it sees the inside global destination (for example 203.0.113.10). The ACL must permit the inside global address.

</details>

**Q15.** A campus has six buildings, each with its own pair of distribution switches. Why is a dedicated core recommended instead of a collapsed core?

<details><summary>Answer</summary>

Without a core, the distribution pairs must be meshed: 6 × 5 / 2 = 15 block-to-block connections (60 links with 2 × 2 squares). A two-switch core needs only 4 × 6 = 24 uplinks, keeps each building a separate failure domain and gives the WAN/DC/Internet edges one place to attach.

</details>

**Q16.** What do SSO and NSF each contribute when the active supervisor of a core switch fails?

<details><summary>Answer</summary>

SSO lets the hot-standby supervisor take over with synchronized state while the hardware keeps forwarding on the existing FIB; NSF (graceful restart) makes NSF-aware neighbours keep their routes to the switch while its routing protocols re-converge, so no routing churn spreads through the network.

</details>

## Labs

| Lab | Level | Scope | Topics |
|---|---|---|---|
| [encor-lab-02-02-pbr-fundamentals](labs/encor-lab-02-02-pbr-fundamentals/README.md) | Fundamentals | Exam | Ingress PBR from ACL + route-map, local policy, `set ip next-hop` vs `set ip default next-hop` |
| [encor-lab-02-01-cef-ad-pbr](labs/encor-lab-02-01-cef-ad-pbr/README.md) | Intermediate | Exam | CEF/FIB/adjacency inspection, ECMP, floating static route, PBR with IP SLA tracking |
| [encor-lab-02-03-pbr-tracked-dual-stack-design](labs/encor-lab-02-03-pbr-tracked-dual-stack-design/README.md) | Advanced | Exam | Dual-stack PBR, deny exemptions, ordered tracked next hops, probe steering with local policy, four-fault repair |
| [encor-lab-02-04-ntp-and-nat-edge-basics](labs/encor-lab-02-04-ntp-and-nat-edge-basics/README.md) | Fundamentals | Exam | NTP client/server hierarchy and stratum, static NAT, PAT overload, reading the translation table |
| [encor-lab-02-05-ntp-auth-ptp-and-nat-services](labs/encor-lab-02-05-ntp-auth-ptp-and-nat-services/README.md) | Intermediate | Exam | NTP authentication, peers and access groups, Linux chrony client, PTP configuration interpretation, dynamic NAT pool, port forwarding |
| [encor-lab-02-06-time-and-nat-fault-hunt](labs/encor-lab-02-06-time-and-nat-fault-hunt/README.md) | Advanced | Exam | Multi-fault NTP and NAT ticket, PTP grandmaster/domain incident from representative outputs |
| [encor-lab-02-07-collapsed-core-two-tier-redundancy](labs/encor-lab-02-07-collapsed-core-two-tier-redundancy/README.md) | Fundamentals | Exam | Two-tier collapsed core, dual-homed access, STP root/HSRP alignment, failure measurement, two- vs three-tier link arithmetic (1.1.a, 1.1.b) |
| [encor-lab-02-08-three-tier-routed-access-design](labs/encor-lab-02-08-three-tier-routed-access-design/README.md) | Intermediate | Exam | Three-tier block with routed access, summarizing ABRs, totally stubby access area, ECMP, BFD/fast hellos, failure-domain proof (1.1.a) |
| [encor-lab-02-09-hybrid-cloud-edge-ha-design](labs/encor-lab-02-09-hybrid-cloud-edge-ha-design/README.md) | Advanced | Exam | Redundant IPsec/eBGP cloud edge with BFD, graceful restart, OSPF NSF, SSO interpretation, SPOF analysis and hybrid design record (1.1.a, 1.1.b) |

## References

- Cisco, *Cisco Express Forwarding Overview* — <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/ipswitch_cef/configuration/xe-16/isw-cef-xe-16-book.html>
- Cisco, *Policy-Based Routing* configuration guide — <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/iproute_pi/configuration/xe-16/iri-xe-16-book/iri-pbr.html>
- Cisco, *What Is Administrative Distance?* — <https://www.cisco.com/c/en/us/support/docs/ip/border-gateway-protocol-bgp/15986-admin-distance.html>
- RFC 2992, *Analysis of an Equal-Cost Multi-Path Algorithm* — <https://www.rfc-editor.org/rfc/rfc2992>
- RFC 5905, *Network Time Protocol Version 4* — <https://www.rfc-editor.org/rfc/rfc5905>
- RFC 8633, *Network Time Protocol Best Current Practices* — <https://www.rfc-editor.org/rfc/rfc8633>
- IEEE 1588-2019, *Precision Clock Synchronization Protocol* — <https://standards.ieee.org/ieee/1588/6825/>
- RFC 3022, *Traditional IP Network Address Translator* — <https://www.rfc-editor.org/rfc/rfc3022>
- Cisco, *IP Addressing: NAT Configuration Guide* — <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/ipaddr_nat/configuration/xe-16/nat-xe-16-book.html>

## ملخص بالعربية

يشرح هذا الموديول كيف يمرّر الراوتر الحزم فعلياً. مستوى التحكم (control plane) يبني جدول
التوجيه RIB من البروتوكولات والمسارات الثابتة، ثم يُشتق منه جدول FIB الذي تستخدمه تقنية
CEF مع جدول الـ adjacency الذي يحتوي ترويسة الطبقة الثانية الجاهزة. في المبدّلات تُخزَّن
جداول MAC في ذاكرة CAM (تطابق تام)، بينما تُخزَّن الـ FIB والـ ACL والـ QoS في ذاكرة TCAM
التي تدعم القيمة والقناع معاً.

اختيار المسار يتم بثلاث قواعد: أطول تطابق للبادئة (longest match) عند التمرير، ثم
المسافة الإدارية AD عند المقارنة بين مصادر مختلفة لنفس البادئة، ثم الـ metric داخل
البروتوكول نفسه. المسار الثابت العائم (floating static) له AD أعلى فلا يظهر إلا عند
اختفاء المسار الديناميكي.

التوجيه المبني على السياسة PBR يوجّه الحزم حسب المصدر أو البروتوكول بدلاً من الوجهة،
ويُطبَّق باتجاه الدخول على الواجهة عبر `ip policy route-map`. إذا لم يتطابق شيء أو كان
الـ next-hop غير متاح يعود الراوتر للتوجيه العادي، ويمكن ربطه بـ IP SLA و track للتحقق
من توفر المسار.

خدمات الـ IP في هذا الموديول: بروتوكول NTP يوزّع الوقت بالتوقيت العالمي UTC عبر طبقات stratum؛
كلما ابتعد الجهاز عن المصدر المرجعي زاد رقم الـ stratum، والقيمة 16 تعني جهازاً غير متزامن. نقرأ إعدادات
`ntp server` و`ntp peer` و`ntp master` والمصادقة `ntp authenticate` مع `ntp trusted-key`، ونتحقق بالأمر
`show ntp associations` حيث تشير `*` إلى الخادم المختار. أما PTP (IEEE 1588) فيعطي دقة أقل من الميكروثانية
بختم الوقت في العتاد، ويختار grandmaster واحداً لكل domain عبر خوارزمية BMCA، والمبدّل يكون boundary clock
أو transparent clock.

ترجمة العناوين NAT تغيّر عنوان المصدر عند العبور من واجهة `ip nat inside` إلى `ip nat outside`: الترجمة الثابتة
static للخوادم، والديناميكية من pool، والـ PAT (overload) لعدد كبير من المستخدمين خلف عنوان واحد باستخدام المنافذ.
نقرأ الجدول بالأمر `show ip nat translations` ونميّز inside local وinside global وoutside local وoutside global.

تصميم الشبكة المؤسسية يبدأ بتحديد مكان الحد بين الطبقة الثانية والثالثة: تصميم الطبقتين (collapsed core) يناسب
مبنى واحداً، وتصميم الطبقات الثلاث (access و distribution و core) يناسب الحرم متعدد المباني لأن الـ core ينمو
خطياً ويعزل كل مبنى كمجال أعطال مستقل. الـ routed access يجعل البوابة على محول الـ access ويلغي STP بين الطبقات،
وهو الـ underlay الذي يبنى عليه الـ fabric مثل SD-Access. أما الربط بالسحابة فيحتاج حافتين ونفقين IPsec و BGP مع
تفضيل واضح للمسار الأساسي. تقنيات الإتاحة العالية تشمل الروابط والأجهزة المكررة و FHRP و BFD و SSO مع NSF.
