# Module 10 — OSPF (Open Shortest Path First)

**Scope:** Exam — CCNA 200-301 v1.1 (single-area OSPFv2). OSPFv3 material is marked as supplementary.

OSPF is the link-state interior gateway protocol you will meet in almost every
enterprise network. This module explains how OSPFv2 routers discover each other,
build an identical link-state database (LSDB), run the SPF (Dijkstra) algorithm
and install loop-free best paths — and how to configure, verify and troubleshoot
single-area OSPF on Cisco IOS.

Prerequisites: [Module 04 — IPv4 and IPv6 Addressing](../04-ipv4-and-ipv6-addressing/README.md),
[Module 05 — Subnetting and VLSM](../05-subnetting-and-vlsm/README.md) and
[Module 09 — Static Routing](../09-static-routing/README.md).

## Learning Objectives

After this module you will be able to:

- Explain the difference between distance-vector and link-state routing and why OSPF converges quickly without loops.
- Describe the OSPF neighbor state machine (Down → Init → 2-Way → ExStart → Exchange → Loading → Full).
- List the parameters that must match for an adjacency to form (area, subnet/mask, hello/dead timers, authentication, stub flag, MTU for Full state, network type compatibility).
- Explain how the router ID is chosen and how DR/BDR election works on broadcast (multi-access) networks.
- Configure single-area OSPFv2 with `network` statements **and** with interface-level `ip ospf <pid> area <area>` commands.
- Tune OSPF with `auto-cost reference-bandwidth`, `ip ospf cost`, `ip ospf priority`, passive interfaces and `default-information originate`.
- Read `show ip ospf neighbor`, `show ip ospf interface`, `show ip ospf database` and `show ip route ospf` output.
- Troubleshoot adjacencies stuck in Init, 2-Way, ExStart/Exchange, and missing routes.

## Exam Mapping

| Blueprint (CCNA 200-301 v1.1) | Covered in |
|---|---|
| 3.1 Interpret the components of a routing table (protocol code, prefix, mask, next hop, AD, metric, gateway of last resort) | Key Concepts → Routing table entries |
| 3.2 Determine how a router makes a forwarding decision by default (longest match, AD, routing protocol metric) | Key Concepts → Route selection |
| 3.4 Configure and verify single area OSPFv2 | Whole module, Labs 10-01, 10-02 and 10-03 (troubleshooting) |
| 3.4.a Neighbor adjacencies | Neighbor states, adjacency requirements |
| 3.4.b Point-to-point | Network types, Lab 10-02 |
| 3.4.c Broadcast (DR/BDR selection) | DR/BDR election, Lab 10-01 |
| 3.4.d Router ID | Router ID selection |

> **CCNA v2.0 note:** Cisco announced that v2.0 of the exam goes live on
> 2027-02-03. Single-area OSPFv2 remains core routing content; confirm the final
> objective list on the official Cisco exam page before you book.

## Key Concepts

### Link-state routing in one paragraph

Every OSPF router describes its own links (interfaces, subnets, costs, neighbors)
in **Link-State Advertisements (LSAs)**. LSAs are flooded reliably to every router
in the area, so all routers in an area hold an identical **LSDB** — a complete map
of the area. Each router then runs **SPF** with itself as the root to compute a
shortest-path tree, and installs the best paths in the routing table. Because each
router computes paths from a full map rather than trusting a neighbor's distance,
OSPF does not need split horizon or hold-down timers to avoid loops.

| Property | OSPFv2 |
|---|---|
| Type | Link-state IGP, open standard (RFC 2328) |
| Transport | IP protocol **89** (not TCP/UDP) |
| Multicast | 224.0.0.5 (AllSPFRouters), 224.0.0.6 (AllDRouters) |
| Administrative distance | **110** |
| Metric | Cost = reference bandwidth / interface bandwidth (default reference 100 Mbps) |
| Default timers | Hello 10 s / Dead 40 s on broadcast and point-to-point; 30 s / 120 s on NBMA |
| Hierarchy | Areas; area 0 is the backbone. CCNA covers single-area (area 0) designs |

### OSPF packet types

| Type | Name | Purpose |
|---|---|---|
| 1 | Hello | Discover neighbors, elect DR/BDR, keepalive |
| 2 | DBD (Database Description) | Summary of LSDB headers during ExStart/Exchange |
| 3 | LSR (Link-State Request) | Ask for full LSAs that are missing or newer |
| 4 | LSU (Link-State Update) | Carries LSAs (flooding and replies to LSR) |
| 5 | LSAck | Acknowledges LSUs (reliable flooding) |

### Neighbor state machine

```mermaid
stateDiagram-v2
    [*] --> Down
    Down --> Init: Hello received
    Init --> TwoWay: Own RID seen in neighbor's Hello
    TwoWay --> ExStart: Adjacency required (DR/BDR or P2P)
    TwoWay --> TwoWay: DROTHER to DROTHER stays 2-Way (normal)
    ExStart --> Exchange: Master/slave chosen
    Exchange --> Loading: DBDs exchanged, LSRs pending
    Loading --> Full: All LSAs received
    Exchange --> Full: Nothing missing
    Full --> Down: Dead timer expires
```

- **Init** — a Hello arrived but our router ID is not yet listed in it (one-way).
  Persistent Init usually means traffic flows in only one direction (ACL, unidirectional link).
- **2-Way** — bidirectional communication. On a broadcast segment, two DROTHERs
  stop here **by design**; they become Full only with the DR and BDR.
- **ExStart/Exchange** — master/slave negotiation and DBD exchange. A router that
  is stuck here almost always has an **MTU mismatch** with its neighbor.
- **Full** — LSDBs are synchronized.

### Adjacency requirements

Two routers form an adjacency only if the following match on the shared link:

| Must match | Command that controls it | Symptom if not |
|---|---|---|
| Area ID | `network ... area X` / `ip ospf 1 area X` | No neighbor; `%OSPF-4-ERRRCV ... mismatched area ID` with debug |
| Subnet and mask (broadcast/NBMA) | `ip address` | No neighbor; Hellos ignored |
| Hello and dead intervals | `ip ospf hello-interval`, `ip ospf dead-interval` | No neighbor |
| Authentication type and key | `ip ospf authentication`, `ip ospf message-digest-key` | No neighbor |
| Stub area flag | `area X stub` | No neighbor |
| Unique router IDs | `router-id` | `%OSPF-4-DUP_RTRID_NBR` |
| IP MTU (for Full) | `ip mtu` | Stuck in ExStart/Exchange |
| Compatible network type | `ip ospf network` | Adjacency forms but routes are missing or flap |

The process ID (`router ospf 1`) is **locally significant** and does not need to match.

### Router ID selection

The 32-bit router ID (RID) uniquely identifies a router in the OSPF domain. It is
chosen once, when the process starts, in this order:

1. The `router-id` command under `router ospf`.
2. The highest IPv4 address on an **up/up loopback** interface.
3. The highest IPv4 address on any other **up/up** interface.

Changing the RID later requires `clear ip ospf process` (disruptive). Best practice
is to configure `router-id` explicitly and to match it to Loopback0
(`10.0.0.<n>` in this academy's [addressing standard](../../docs/conventions/ADDRESSING-STANDARD.md)).

### Network types

| Network type | Default on | DR/BDR? | Hello/Dead | Neighbor discovery |
|---|---|---|---|---|
| Broadcast | Ethernet | Yes | 10/40 | Multicast 224.0.0.5 |
| Point-to-point | Serial (HDLC/PPP), GRE tunnels | No | 10/40 | Multicast 224.0.0.5 |
| Non-broadcast (NBMA) | Frame Relay main interfaces | Yes | 30/120 | Static `neighbor` |
| Point-to-multipoint | Manual | No | 30/120 | Multicast |
| Loopback | Loopbacks | n/a | n/a | Advertised as /32 host route unless `ip ospf network point-to-point` |

On a router-to-router Ethernet link with only two devices, configuring
`ip ospf network point-to-point` on **both** ends removes the DR/BDR election,
skips the 40 s wait timer and creates a smaller Type 1 LSA. Lab 10-02 does exactly this.

### DR/BDR election

On a broadcast segment with *n* routers, a full mesh of adjacencies would need
n(n−1)/2 adjacencies. Instead, OSPF elects a **Designated Router (DR)** and a
**Backup DR (BDR)**. Every other router (DROTHER) forms Full adjacencies only
with the DR and BDR, sends updates to 224.0.0.6, and the DR re-floods them to
224.0.0.5. The DR also originates the **Type 2 (network) LSA** for the segment.

Election rules:

1. Highest **interface priority** (`ip ospf priority 0-255`, default 1) wins.
2. Tie → highest **router ID** wins.
3. Priority **0** = never DR or BDR.
4. The election is **non-preemptive**. A new router with higher priority does not
   take over until the current DR fails (or the OSPF process is cleared).

```mermaid
flowchart TB
    subgraph SEG["Broadcast segment 10.0.123.0/24"]
        R1["R1 — priority 255<br/>RID 10.0.0.1<br/>DR"]
        R2["R2 — priority 100<br/>RID 10.0.0.2<br/>BDR"]
        R3["R3 — priority 0<br/>RID 10.0.0.3<br/>DROTHER"]
    end
    R3 -- "LSU to 224.0.0.6" --> R1
    R3 -- "LSU to 224.0.0.6" --> R2
    R1 -- "re-flood to 224.0.0.5" --> R3
    R2 -. "Full (monitors DR)" .- R1
```

### LSA types relevant to CCNA

| LSA | Name | Originated by | Scope | Describes |
|---|---|---|---|---|
| 1 | Router | Every router | Area | The router's links, costs and attached subnets |
| 2 | Network | DR | Area | Routers attached to a broadcast segment |
| 3 | Summary | ABR | Between areas | Inter-area prefixes (shown for awareness) |
| 5 | AS External | ASBR | Whole domain | External routes, e.g. a redistributed default (`O*E2`) |

### Cost and the reference bandwidth

`cost = reference-bandwidth / interface bandwidth`, rounded down, minimum 1. With the
default reference of 100 Mbps, FastEthernet, GigabitEthernet and 10 GigabitEthernet
all get cost **1**, so OSPF cannot tell them apart. Set the same higher reference
on **every** router:

| Interface | Bandwidth | Cost (ref 100 Mbps) | Cost (ref 10 000 Mbps) |
|---|---|---|---|
| Serial T1 | 1.544 Mbps | 64 | 6476 |
| FastEthernet | 100 Mbps | 1 | 100 |
| GigabitEthernet | 1 Gbps | 1 | 10 |
| 10 GigabitEthernet | 10 Gbps | 1 | 1 |

Ways to influence path selection, in order of preference: `ip ospf cost <n>` on the
interface (explicit), `auto-cost reference-bandwidth <Mbps>` (global, consistent),
or `bandwidth <kbps>` (also affects EIGRP and QoS — use with care).

### Routing table entries and route selection

```text
O*E2  0.0.0.0/0 [110/1] via 10.0.123.1, 00:05:12, GigabitEthernet0/0
O     10.0.30.0/24 [110/20] via 10.0.123.3, 00:05:12, GigabitEthernet0/0
```

| Field | Meaning |
|---|---|
| `O` | Intra-area OSPF route (`O IA` inter-area, `O E1/E2` external, `*` candidate default) |
| `10.0.30.0/24` | Destination prefix and mask |
| `[110/20]` | Administrative distance / metric (total cost) |
| `via 10.0.123.3` | Next-hop address |
| `00:05:12` | Age of the route |
| `GigabitEthernet0/0` | Exit interface |

The router chooses a forwarding entry by **longest prefix match** first. When it
learns the *same* prefix from different sources it installs the one with the lowest
**administrative distance** (connected 0, static 1, eBGP 20, EIGRP 90, OSPF 110,
RIP 120). Within OSPF, the lowest total **cost** wins; equal costs are load-shared
(default up to 4 paths, `maximum-paths` up to 16 or more depending on platform).

### Default route injection

An edge router with a static default route advertises it into OSPF with
`default-information originate`. The route appears as `O*E2` (Type 5 LSA, metric 1
by default). Adding the `always` keyword advertises the default even when the
router has no default route itself — convenient, but it can black-hole traffic
if the uplink fails.

### Passive interfaces

`passive-interface` stops sending Hellos (so no neighbor can form) but **still
advertises** the connected subnet. Use it on every LAN facing end hosts: it reduces
noise and stops a rogue device from injecting routes. A common pattern is
`passive-interface default` followed by `no passive-interface` on transit links.

### OSPFv3 (supplementary)

OSPFv3 (RFC 5340) carries IPv6 prefixes. It uses link-local addresses for neighbor
communication, FF02::5 and FF02::6 as multicast groups, and still needs a 32-bit
router ID (configure it manually on IPv6-only routers). Configuration is
interface-based: `ipv6 unicast-routing`, `ipv6 router ospf 1`, `router-id`, then
`ipv6 ospf 1 area 0` on each interface. Lab 10-02 runs it alongside OSPFv2.

## Configuration Reference

### Classic network statements

```text
router ospf 1
 router-id 10.0.0.1                         ! explicit, stable RID
 auto-cost reference-bandwidth 10000        ! 10 Gbps reference — set on ALL routers
 passive-interface default                  ! no Hellos anywhere...
 no passive-interface GigabitEthernet0/0    ! ...except on the transit link
 network 10.0.0.1 0.0.0.0 area 0            ! wildcard 0.0.0.0 = exactly this interface
 network 10.0.123.0 0.0.0.255 area 0        ! any interface in 10.0.123.0/24
 default-information originate              ! advertise our static default as O*E2
!
ip route 0.0.0.0 0.0.0.0 203.0.113.1
```

The `network` command matches **interfaces** (by their primary address) using a
wildcard mask, enables OSPF on them and places them in the area. It does not
directly specify which prefixes are advertised.

### Interface-level configuration

```text
interface GigabitEthernet0/1
 ip ospf 1 area 0                           ! enables OSPF on this interface only
 ip ospf network point-to-point             ! no DR/BDR on a 2-router link
 ip ospf cost 100                           ! overrides the calculated cost
!
interface GigabitEthernet0/0
 ip ospf priority 255                       ! prefer as DR (0 = never DR/BDR)
 ip ospf hello-interval 5                   ! must match neighbors
 ip ospf dead-interval 20
```

### MD5 authentication (awareness)

```text
interface GigabitEthernet0/0
 ip ospf authentication message-digest
 ip ospf message-digest-key 1 md5 CHANGE_ME_LAB_ONLY
```

### OSPFv3 for IPv6

```text
ipv6 unicast-routing
ipv6 router ospf 1
 router-id 10.0.0.1
 passive-interface GigabitEthernet0/2
!
interface GigabitEthernet0/0
 ipv6 address 2001:db8:ffff:12::1/64
 ipv6 ospf 1 area 0
 ipv6 ospf network point-to-point
```

### Operational commands

```text
clear ip ospf process          ! restarts OSPF — needed after a router-id change
show ip protocols              ! RID, networks, passive interfaces, reference bandwidth
```

## Verification Commands

| Command | What to look for |
|---|---|
| `show ip ospf neighbor` | Neighbor RID, priority, state (`FULL/DR`, `FULL/BDR`, `2WAY/DROTHER`, `FULL/ -` on point-to-point), dead time counting down, neighbor address and interface |
| `show ip ospf interface brief` | Interfaces in OSPF, area, cost, state (DR/BDR/DROTH/P2P/LOOP), neighbor count (Nbrs F/C) |
| `show ip ospf interface Gi0/0` | Network type, cost, priority, DR and BDR IDs, timers, "No Hellos (Passive interface)" |
| `show ip protocols` | Router ID, process ID, networks/interfaces, passive interfaces, AD, `Reference bandwidth unit is 10000 mbps` |
| `show ip route ospf` | `O` and `O*E2` routes, `[110/cost]`, ECMP next hops |
| `show ip ospf database` | Type 1 (Router), Type 2 (Net) and Type 5 (external) LSAs; same LSDB on every router in the area |
| `show ip ospf` | RID, SPF statistics, number of areas, "It is an autonomous system boundary router" when originating a default |
| `debug ip ospf adj` | Adjacency events and mismatch reasons (lab use only) |

## Troubleshooting

```mermaid
flowchart TD
    A["Missing OSPF route"] --> B{"show ip ospf neighbor<br/>shows the neighbor?"}
    B -- No --> C{"Interface up/up and<br/>enabled in OSPF?"}
    C -- No --> C1["Fix L1/L2, add network or ip ospf area"]
    C -- Yes --> D{"Passive interface?"}
    D -- Yes --> D1["no passive-interface on transit link"]
    D -- No --> E["Compare area, subnet/mask, timers,<br/>authentication, ACL blocking proto 89"]
    B -- Yes --> F{"State?"}
    F -- "INIT" --> F1["One-way: ACL or unidirectional link"]
    F -- "EXSTART/EXCHANGE" --> F2["MTU mismatch — show interface / ip mtu"]
    F -- "2WAY" --> F3["Normal between DROTHERs; check priorities if both should be Full"]
    F -- "FULL" --> G{"Prefix in show ip ospf database?"}
    G -- No --> G1["Originator not advertising — network statement/interface missing"]
    G -- Yes --> H["Better route from lower AD, or longer prefix elsewhere — check show ip route x.x.x.x"]
```

| Symptom | Likely cause | Check / fix |
|---|---|---|
| No neighbor at all | Area or subnet mismatch, passive interface, ACL dropping protocol 89 | `show ip ospf interface`, `show ip protocols`, `show access-lists` |
| Neighbor stuck in INIT | Hellos only flow one way | ACLs, L2 issues, `debug ip ospf hello` |
| Stuck in EXSTART/EXCHANGE | MTU mismatch | `show interface` MTU, `ip mtu` or `ip ospf mtu-ignore` (workaround) |
| `%OSPF-4-DUP_RTRID_NBR` | Two routers share a RID (often cloned configs) | Change `router-id`, `clear ip ospf process` |
| Unexpected DR | Election is non-preemptive | Set priorities, then `clear ip ospf process` on the current DR |
| Traffic takes slow path | Default reference bandwidth (all Gi links cost 1) | `auto-cost reference-bandwidth` on all routers or `ip ospf cost` |
| Default route not learned | No static default on ASBR, missing `default-information originate` | `show ip route 0.0.0.0`, `show ip ospf database external` |
| Route present but traffic uses a static | Static route AD 1 beats OSPF AD 110 | Remove the static or make it a floating static (`ip route ... 120`) |

## Knowledge Check

**Q1.** Which IP protocol number does OSPF use, and what are its two IPv4 multicast addresses?

<details><summary>Answer</summary>

IP protocol 89. 224.0.0.5 reaches all OSPF routers; 224.0.0.6 reaches the DR and BDR.

</details>

**Q2.** A router has `router-id` unconfigured, Loopback0 10.0.0.9 and Gi0/0 192.168.50.1. What is its RID?

<details><summary>Answer</summary>

10.0.0.9. An up/up loopback address is preferred over a physical interface even if the physical address is numerically higher.

</details>

**Q3.** Three routers share an Ethernet segment. R3 shows R2 as `2WAY/DROTHER`. Is this a problem?

<details><summary>Answer</summary>

No. DROTHERs only become Full with the DR and BDR. Two DROTHERs remain in 2-Way, which is normal and reduces the number of adjacencies.

</details>

**Q4.** Two neighbors are stuck in EXSTART. What is the most likely cause?

<details><summary>Answer</summary>

An IP MTU mismatch. DBD packets from the side with the larger MTU are rejected by the other side. Make the MTUs match (preferred) or use `ip ospf mtu-ignore`.

</details>

**Q5.** With the default reference bandwidth, what is the OSPF cost of a GigabitEthernet interface, and why is that a problem?

<details><summary>Answer</summary>

1 (100 Mbps / 1000 Mbps rounds up to the minimum of 1). FastEthernet, GigabitEthernet and faster links all get cost 1, so OSPF cannot prefer the faster path. Raise `auto-cost reference-bandwidth` consistently on all routers.

</details>

**Q6.** A new router with priority 200 joins a segment where the DR has priority 100. Does it become DR immediately?

<details><summary>Answer</summary>

No. DR election is non-preemptive. It becomes DR only after the current DR and BDR fail, or the OSPF process on them is cleared.

</details>

**Q7.** What does `passive-interface GigabitEthernet0/1` do to the subnet on that interface?

<details><summary>Answer</summary>

The subnet is still advertised in the router LSA; only Hellos are suppressed, so no neighbor can form on that interface.

</details>

**Q8.** How does a route injected with `default-information originate` appear on other routers?

<details><summary>Answer</summary>

As `O*E2 0.0.0.0/0 [110/1]` — an external Type 2 route (Type 5 LSA) flagged as the candidate default route.

</details>

**Q9.** A router learns 10.1.1.0/24 via OSPF and 10.1.1.0/25 via a static route. Which entry forwards traffic to 10.1.1.10?

<details><summary>Answer</summary>

The static /25, because longest prefix match is evaluated before administrative distance. AD only breaks ties between identical prefixes.

</details>

**Q10.** Which command makes an Ethernet link between two routers skip the DR/BDR election?

<details><summary>Answer</summary>

`ip ospf network point-to-point` configured on both ends of the link.

</details>

## Labs

| Lab | Level | Purpose | Difficulty |
|---|---|---|---|
| [ccna-lab-10-01-single-area-ospfv2](labs/ccna-lab-10-01-single-area-ospfv2/README.md) | Fundamentals | Single-area OSPFv2 on a broadcast segment: priorities, router IDs, passive interfaces, ECMP and cost tuning, `default-information originate` | Intermediate |
| [ccna-lab-10-02-ospf-p2p-and-ospfv3](labs/ccna-lab-10-02-ospf-p2p-and-ospfv3/README.md) | Intermediate | Interface-level OSPF, point-to-point network type, timers, dual-stack OSPFv2/OSPFv3 | Intermediate |
| [ccna-lab-10-03-ospf-troubleshooting](labs/ccna-lab-10-03-ospf-troubleshooting/README.md) | Advanced | Five-fault area 0 hunt: hello-timer and network-type mismatch, DR priority, reference bandwidth, missing default route | Advanced |
| [ccna-lab-10-04-ospf-router-id-conflicts](labs/ccna-lab-10-04-ospf-router-id-conflicts/README.md) | Advanced | Predict router IDs from the selection rules, sticky RID and `clear ip ospf process`, adjacent vs non-adjacent duplicate RIDs, OSPFv3 on an IPv6-only router, RID standard rollout | Advanced |

Related: troubleshooting practice in [Module 16](../16-network-troubleshooting/README.md);
advanced multi-area OSPF in [ENCOR 03 — OSPF Advanced](../../ccnp-enterprise/encor/03-ospf-advanced/README.md).

### References

- RFC 2328 — OSPF Version 2: <https://www.rfc-editor.org/rfc/rfc2328>
- RFC 5340 — OSPF for IPv6: <https://www.rfc-editor.org/rfc/rfc5340>
- Cisco IOS IP Routing: OSPF Configuration Guide: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/iproute_ospf/configuration/xe-16/iro-xe-16-book.html>
- Cisco CCNA 200-301 exam topics: <https://learningnetwork.cisco.com/s/ccna-exam-topics>

## ملخص بالعربية

بروتوكول OSPF هو بروتوكول توجيه داخلي من نوع Link-State. كل راوتر يصف وصلاته في
رسائل LSA، وتُنشر هذه الرسائل لكل الراوترات في نفس المنطقة (Area) حتى تمتلك جميعها
قاعدة بيانات LSDB متطابقة، ثم يشغّل كل راوتر خوارزمية SPF ليحسب أقصر مسار خالٍ من الحلقات.

- **العلاقة بين الجيران (Adjacency):** تمر بالحالات Down ثم Init ثم 2-Way ثم ExStart ثم Exchange ثم Loading ثم Full.
  يجب أن تتطابق المنطقة، والشبكة الفرعية والقناع، ومؤقتات Hello/Dead، والمصادقة، كما يجب تطابق MTU للوصول إلى Full.
- **Router ID:** يُختار من أمر `router-id` أولاً، ثم أعلى عنوان Loopback، ثم أعلى عنوان على واجهة فعّالة. يُفضّل ضبطه يدوياً.
- **DR/BDR:** على الشبكات من نوع Broadcast يُنتخب DR وBDR حسب أعلى `ip ospf priority` ثم أعلى Router ID، والقيمة 0 تمنع الراوتر من الترشح. الانتخاب غير استباقي (non-preemptive).
- **التكلفة (Cost):** تساوي Reference Bandwidth مقسومة على سرعة الواجهة. القيمة الافتراضية 100 Mbps تجعل كل الواجهات السريعة بتكلفة 1، لذا نستخدم `auto-cost reference-bandwidth` على كل الراوترات أو `ip ospf cost`.
- **Passive Interface:** يوقف إرسال Hello لكنه يستمر في الإعلان عن الشبكة، ويُستخدم على شبكات المستخدمين.
- **المسار الافتراضي:** الأمر `default-information originate` يعلن المسار الافتراضي فيظهر عند الآخرين كـ `O*E2`.
- **نوع الشبكة Point-to-Point:** على وصلة بين راوترين فقط يلغي انتخاب DR/BDR ويسرّع التقارب.
- **أوامر التحقق الأساسية:** `show ip ospf neighbor` و`show ip ospf interface brief` و`show ip route ospf` و`show ip ospf database`.
