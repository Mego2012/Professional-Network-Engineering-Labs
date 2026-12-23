# Module 01 — Advanced OSPF Troubleshooting

**Scope:** Exam — ENARSI 300-410 v1.1 (1.10 Troubleshoot OSPFv2/v3; also 1.3 loop prevention, 1.5 summarization, 1.8 BFD)

ENARSI does not ask you to *build* OSPF; it asks you to find out why OSPF is not
doing what the design says. This module revisits OSPF internals only as far as
they explain failure modes: adjacency formation, LSA flooding, area types, the
virtual link, summarization and filtering, and OSPFv3 address families.
Prerequisite theory: [ENCOR 03 — OSPF Advanced](../../encor/03-ospf-advanced/README.md).

## Learning Objectives

After this module you can:

- Walk the OSPF neighbor state machine and name the exact parameter that stops a neighbor in each state.
- Troubleshoot authentication (plain, MD5, HMAC-SHA key chains) at interface, area and virtual-link level.
- Explain how network-type mismatches produce FULL adjacencies but missing routes.
- Identify router types (internal, backbone, ABR, ASBR) and area types (backbone, normal, transit, stub, totally stubby, NSSA) from `show ip ospf` output.
- Configure and troubleshoot a virtual link, including its authentication inheritance from area 0.
- Use `area range`, `summary-address`, `area filter-list`, `distribute-list in` and the `not-advertise` option, and predict which of them change the LSDB versus only the RIB.
- Troubleshoot OSPFv3 with IPv4 and IPv6 address families.
- Explain OSPF path preference (O → O IA → O E1/N1 → O E2/N2) and forwarding-address behaviour.
- Describe Bidirectional Forwarding Detection (modes, timers, detection time, clients) and verify BFD sessions for OSPF.

## Exam Mapping

| ENARSI v1.1 objective | Covered in |
|---|---|
| 1.10.a Address families (OSPFv2, OSPFv3 AF) | Key Concepts — OSPFv3 |
| 1.10.b Neighbor relationship and authentication | Adjacency state machine, Authentication |
| 1.10.c Network types, area types, router types, virtual link | Network types, Areas, Virtual link |
| 1.10.d Path preference | Path selection |
| 1.3 Loop prevention (filtering) | Filtering |
| 1.5 Summarization | Summarization |
| 1.8 Bidirectional Forwarding Detection | Bidirectional Forwarding Detection (BFD); labs 01-02 and 01-03 |

Confirm the current objective list on the official Cisco exam page before booking.

## Key Concepts

### Adjacency state machine and where it breaks

```mermaid
stateDiagram-v2
    [*] --> Down
    Down --> Init: Hello received
    Init --> TwoWay: own RID seen in neighbor's Hello
    TwoWay --> ExStart: DR/BDR elected, or point-to-point
    ExStart --> Exchange: master/slave and initial DD seq agreed
    Exchange --> Loading: DBD summaries exchanged
    Loading --> Full: LSR/LSU complete
    Full --> [*]
```

| Stuck in / symptom | Typical cause | Proof |
|---|---|---|
| No neighbor at all | ACL dropping 224.0.0.5/6 or protocol 89, interface passive, wrong area, subnet mismatch, auth mismatch, hello/dead mismatch, stub-flag mismatch | `debug ip ospf hello`, `debug ip ospf adj` |
| INIT | One-way multicast (ACL or NBMA without `neighbor`), our Hello not reaching peer | `show ip ospf neighbor` on both ends |
| 2-WAY | Normal between two DROTHERs; abnormal on a link where both have priority 0 | `show ip ospf interface` (priority, DR) |
| EXSTART / EXCHANGE | MTU mismatch (DBD packets rejected), duplicate router ID | `debug ip ospf adj` → "Nbr has larger interface MTU" |
| LOADING | Corrupted/oversized LSU, LSR not answered | `show ip ospf request-list` |
| FULL but routes missing | Network-type mismatch, `distribute-list in`, forwarding address unreachable, type-5 into stub area | `show ip ospf database`, `show ip route ospf` |

Parameters that **must match** in Hellos: area ID, subnet and mask (except on point-to-point/virtual links), hello and dead intervals, authentication type and key, stub/NSSA flags (E and N bits). Parameters that must match for full exchange but are not in Hellos: interface MTU (checked in DBD) and a compatible network type.

### Network types

| Type | Default on | DR/BDR | Hello/Dead | Neighbor discovery |
|---|---|---|---|---|
| broadcast | Ethernet | Yes | 10/40 | Multicast |
| point-to-point | Serial HDLC/PPP, GRE tunnel | No | 10/40 | Multicast |
| non-broadcast | Frame Relay physical | Yes | 30/120 | Manual `neighbor` |
| point-to-multipoint | — | No | 30/120 | Multicast, /32 host routes |
| point-to-multipoint non-broadcast | — | No | 30/120 | Manual `neighbor` |

Mixing **broadcast** and **point-to-point** on an Ethernet link is the classic ENARSI trap:
timers are identical so the adjacency reaches FULL, but the broadcast side
describes the link as a *transit network* (type-2 LSA, DR) while the
point-to-point side describes a *point-to-point link* in its type-1 LSA. SPF's
two-way connectivity check fails, so prefixes behind the link disappear.
Broadcast vs non-broadcast fails differently: timers differ (10/40 vs 30/120).

### Router and area types

| Router type | Definition | `show ip ospf` clue |
|---|---|---|
| Internal | All interfaces in one area | Single area listed |
| Backbone | At least one interface in area 0 | "Area BACKBONE(0)" |
| ABR | Interfaces in area 0 and another area | "It is an area border router" |
| ASBR | Redistributes external routes | "It is an autonomous system boundary router" |

| Area type | LSAs allowed inside | Default route | Command |
|---|---|---|---|
| Normal | 1,2,3,4,5 | Only if originated | — |
| Stub | 1,2,3 + default | ABR injects type-3 0/0 | `area 1 stub` |
| Totally stubby | 1,2 + default | ABR injects type-3 0/0 | `area 1 stub no-summary` (ABR) |
| NSSA | 1,2,3,7 | Not automatic | `area 1 nssa` |
| Totally NSSA | 1,2,7 + default | ABR injects 0/0 | `area 1 nssa no-summary` |
| Transit | Any normal area carrying a virtual link | — | Cannot be stub/NSSA |

Every router in a stub or NSSA area must agree on the flag; the mismatch shows as
"Hello from x.x.x.x with mismatched Stub/Transit area option bit".

### Virtual link

A virtual link repairs a discontiguous backbone or connects an area that has no
physical attachment to area 0. It is a point-to-point *area 0* adjacency tunnelled
through a **transit area** between two ABRs, identified by **router IDs**, not IP
addresses:

```mermaid
flowchart LR
    R1["R1<br/>area 0"] --- R2["R2 ABR<br/>RID 10.0.0.2"]
    R2 -- "area 1 (transit)" --- R3["R3 ABR<br/>RID 10.0.0.3"]
    R3 -- "area 2" --- R4["R4"]
    R2 -.virtual link (area 0).- R3
```

Rules that matter for troubleshooting:

- Configure `area <transit> virtual-link <peer-RID>` on **both** ABRs.
- The transit area must be a normal area (not stub/NSSA) and the peer RID must be reachable inside it via intra-area routes.
- The virtual link belongs to area 0, so `area 0 authentication message-digest` applies to it; you must also supply the key on the virtual-link command, or it fails authentication even though the physical transit link is fine.
- Hellos on virtual links are not periodic after FULL (DoNotAge LSAs); `show ip ospf virtual-links` shows state.
- If the router ID changes (for example a new loopback and a reload), the virtual link breaks: always pin `router-id`.

### Summarization

| Command | Where | Summarizes | LSA effect |
|---|---|---|---|
| `area <id> range <net> <mask>` | ABR | Type-1/2 networks of area `<id>` into type-3 for other areas | One type-3 instead of many; discard route to Null0 on the ABR |
| `area <id> range ... not-advertise` | ABR | Same, but suppresses the summary too | Filtering technique |
| `summary-address <net> <mask>` | ASBR (or NSSA ABR for 7→5) | Externals | One type-5 |

Per RFC 2328 the summary cost is the highest cost among its components; `area <id> range <net> <mask> cost <n>` sets it explicitly. Summaries are advertised only while at least one component exists. The automatically installed Null0 discard route prevents loops when a component disappears; `no discard-route internal` removes it (rarely wise).

### Filtering

| Tool | Where it acts | Changes LSDB? |
|---|---|---|
| `distribute-list <acl|prefix> in` (router ospf) | Between SPF result and RIB on **this router only** | No — neighbors still learn the LSA |
| `distribute-list out <protocol>` | ASBR, on redistribution | Yes (fewer type-5) |
| `area <id> filter-list prefix <name> in|out` | ABR, type-3 generation | Yes |
| `area <id> range ... not-advertise` | ABR | Yes |
| `summary-address ... not-advertise` | ASBR | Yes |
| Database filter (`ip ospf database-filter all out`) | Interface | Yes — dangerous, breaks LSDB sync |

`area X filter-list prefix P in` filters type-3 LSAs **entering** area X;
`out` filters type-3 LSAs generated **from** area X into other areas.

### Path selection

1. Intra-area (O) beats inter-area (O IA) regardless of cost.
2. Inter-area beats external.
3. E1/N1 (cost = external + internal) beats E2/N2.
4. Between two E2 routes with equal external metric, the lower forward cost to the ASBR wins.
5. RFC 3101: type-5 beats type-7 for the same prefix and metric type when costs tie.

Reference bandwidth defaults to 100 Mbps, so Fast, Gigabit and 10-Gigabit links all cost 1. Set `auto-cost reference-bandwidth 100000` identically on every router; a mismatch is not an adjacency error but produces asymmetric routing.

### Authentication

| Method | Interface command | Area-wide | Notes |
|---|---|---|---|
| Null (type 0) | `ip ospf authentication null` | default | |
| Plain text (type 1) | `ip ospf authentication` + `ip ospf authentication-key <key>` | `area X authentication` | Avoid |
| MD5 (type 2) | `ip ospf authentication message-digest` + `ip ospf message-digest-key <id> md5 <key>` | `area X authentication message-digest` | Key ID must match |
| HMAC-SHA (RFC 5709) | `ip ospf authentication key-chain <name>` | — | Key chain with `cryptographic-algorithm hmac-sha-256` (IOS 15.4(1)T+) |

The interface setting overrides the area setting. Debug messages distinguish
"Mismatched Authentication type" (one side has none) from "Mismatched
Authentication Key" (keys/key IDs differ).

### OSPFv3 address families

OSPFv3 runs over IPv6 link-local addresses and carries IPv4 and IPv6 in separate
instances (`address-family ipv4 unicast` / `ipv6 unicast`). The IPv4 AF still
needs IPv6 enabled on the interface. LSA types 8 (link) and 9 (intra-area prefix)
replace prefix information that OSPFv2 kept in type-1/2. Authentication uses IPsec
(`ospfv3 authentication ipsec spi ...`) or, on newer releases, RFC 7166 trailers.

### Bidirectional Forwarding Detection (BFD)

Routing-protocol hellos are a slow failure detector: OSPF's default dead interval is 40 s and EIGRP's hold time 15 s.
When the interface itself goes down the protocol reacts at once, but many failures leave the interface **up** — a
provider switch in the path, a frozen neighbor control plane, a one-way fibre or a virtual link in an emulator. BFD
(RFC 5880/5881) is a lightweight, protocol-independent liveness check that runs between two forwarding planes and tells
its *clients* (OSPF, EIGRP, BGP, IS-IS, HSRP, static routes) that the neighbor is gone. BFD does not discover neighbors;
the client asks BFD to open a session to a neighbor it already knows.

| Item | Behaviour |
|---|---|
| Transport | UDP 3784 for single-hop control packets (RFC 5881), UDP 4784 for multihop (RFC 5883), UDP 3785 for echo packets |
| Modes | **Asynchronous** (both ends send control packets) — always used; **echo** (packets looped back by the neighbor's forwarding plane) — enabled by default on IOS single-hop sessions, needs `no ip redirects` on the interface and is refused when uRPF would drop the looped packet |
| Timers | `bfd interval <tx-ms> min_rx <rx-ms> multiplier <n>`; each side transmits at the slower of its own interval and the peer's `min_rx` |
| Detection time | Negotiated receive interval × the **remote** multiplier — 300 ms × 3 ≈ 0.9 s in this module's labs |
| States | AdminDown → Down → Init → Up; a session needs a client **and** interval configuration on both ends |
| Clients | OSPFv2 `ip ospf bfd` or `bfd all-interfaces`; OSPFv3 `ospfv3 bfd`; EIGRP named mode `af-interface … bfd`; BGP `neighbor … fall-over bfd` |
| Multihop | iBGP between loopbacks needs `bfd-template multi-hop` plus `bfd map`; single-hop sessions use the connected address |

Troubleshooting BFD is a short checklist: is there a session at all (`show bfd neighbors` — empty means a missing client or interval on one side),
which clients are registered (`show bfd neighbors details` lists "Registered protocols"), do ACLs or CoPP drop UDP 3784/3785, and are the timers
realistic for the platform? Virtual routers with 50 ms timers flap under CPU load; 300 ms × 3 is a safe lab value. OSPFv3 runs its BFD
sessions over the IPv6 link-local addresses for both address families, so they appear under "IPv6 Sessions". BFD reports a failure only —
it never brings a neighbor up — and a flapping BFD session flaps the routing adjacency, which is why production designs add BFD dampening.

## Configuration Reference

```text
router ospf 1
 router-id 10.0.0.2                          ! always pin the RID
 auto-cost reference-bandwidth 100000        ! same on every router
 passive-interface default
 no passive-interface GigabitEthernet0/0
 area 0 authentication message-digest
 area 1 virtual-link 10.0.0.3 message-digest-key 1 md5 CHANGE_ME_LAB_ONLY
 area 2 range 10.2.0.0 255.255.252.0          ! ABR summary
 area 2 filter-list prefix NO-LABNET out      ! type-3 filter on ABR
 distribute-list prefix NO-TEST in            ! local RIB filter only
!
interface GigabitEthernet0/0
 ip ospf 1 area 0
 ip ospf message-digest-key 1 md5 CHANGE_ME_LAB_ONLY
 ip ospf network point-to-point               ! match on both ends
 ip mtu 1500
!
key chain OSPF-KC
 key 1
  key-string CHANGE_ME_LAB_ONLY
  cryptographic-algorithm hmac-sha-256
interface GigabitEthernet0/1
 ip ospf authentication key-chain OSPF-KC
!
router ospfv3 1
 router-id 10.0.0.2
 address-family ipv6 unicast
  area 2 range 2001:db8:2::/48
 address-family ipv4 unicast
interface GigabitEthernet0/0
 ipv6 enable
 ospfv3 1 ipv6 area 0
 ospfv3 1 ipv4 area 0
```

## Verification Commands

| Command | Look for |
|---|---|
| `show ip ospf neighbor` | State, DR/BDR role, dead timer counting down |
| `show ip ospf interface brief` | Area, cost, state (DR/BDR/P2P), neighbor count per interface |
| `show ip ospf interface Gi0/0` | Network type, timers, MTU-relevant output, "Message digest authentication enabled" |
| `show ip ospf` | Router type (ABR/ASBR), area types, SPF counts, reference bandwidth |
| `show ip ospf virtual-links` | "Virtual Link OSPF_VL0 to router x is up", transit area, adjacency FULL |
| `show ip ospf database` / `... summary <prefix>` | Whether an LSA exists (filter on ABR vs local RIB filter) |
| `show ip ospf border-routers` | Path to ABRs/ASBRs (needed for type-3/5 resolution) |
| `show ip route ospf` | O / O IA / O E1 / O E2 codes, metrics, Null0 discard route for ranges |
| `show ip ospf statistics` | SPF runs (instability) |
| `debug ip ospf adj` / `hello` | Exact mismatch reason; use with a conditional debug or on a lab only |
| `show ospfv3 neighbor`, `show ospfv3 database` | OSPFv3 equivalents per AF |

## Troubleshooting

Work bottom-up: Layer 1/2 → IP subnet → OSPF enabled on interface → Hello parameters → DBD/MTU → LSDB content → RIB installation.

```mermaid
flowchart TD
    A[Route missing] --> B{Neighbor FULL?}
    B -- No --> C{Neighbor listed at all?}
    C -- No --> D[Check: passive, area, subnet, timers, auth, stub flag, ACL]
    C -- "Yes, EXSTART/EXCHANGE" --> E[Check MTU / duplicate RID]
    B -- Yes --> F{LSA in database?}
    F -- No --> G[Check originator, ABR filter-list / range not-advertise, area type]
    F -- Yes --> H{In RIB?}
    H -- No --> I[Check distribute-list in, network type mismatch, forwarding address, better AD source]
    H -- Yes --> J[Check path: cost, ref-bandwidth, E1 vs E2]
```

| Symptom | Command | Representative output | Root cause | Fix |
|---|---|---|---|---|
| No neighbor, log silent | `debug ip ospf adj` | `OSPF-1 ADJ Gi0/0: Rcv pkt from 10.255.12.2 : Mismatched Authentication type. Input packet specified type 0, we use type 2` | One side lacks MD5 | Enable `area 0 authentication message-digest` and the key on both |
| No neighbor | `debug ip ospf hello` | `Mismatched hello parameters from 10.255.34.2 ... Dead R 20 C 40, Hello R 5 C 10` | Timer mismatch | Match `ip ospf hello-interval`/`dead-interval` |
| No neighbor | `show log` | `%OSPF-4-ERRRCV: Received invalid packet: mismatched area ID from backbone area` | Area mismatch | Put both interfaces in the same area |
| Stuck EXSTART | `show ip ospf neighbor` | `10.0.0.3  1  EXSTART/DR  00:00:36  10.255.23.2  Gi0/1` | MTU mismatch | Match `ip mtu` (or `ip ospf mtu-ignore` as a workaround only) |
| FULL, prefixes missing | `show ip ospf interface Gi0/1 \| i Network Type` | `Network Type POINT_TO_POINT` on one side, `BROADCAST` on the other | Network type mismatch | Configure the same type on both ends |
| Area 2 unreachable from area 0 | `show ip ospf virtual-links` | `Virtual Link OSPF_VL0 to router 10.0.0.3 is down` | VL configured on one ABR only, wrong RID, or missing VL key | Configure on both ABRs with RIDs and key |
| Prefix still in neighbor's table | `show ip ospf database summary 10.2.99.0` | LSA present on downstream routers | Used `distribute-list in`, which is local only | Filter on the ABR with `area filter-list` |
| Many /24s instead of one summary | `show ip ospf database summary` | 10.2.2.0 and 10.2.3.0 listed separately | `area range` mask too long, or configured on a non-ABR / wrong area ID | Correct `area 2 range 10.2.0.0 255.255.252.0` on the ABR |
| `%OSPF-4-DUP_RTRID_NBR` | `show ip ospf` | Two routers with RID 10.0.0.1 | Cloned configs | Unique `router-id`, `clear ip ospf process` |
| Default route missing in stub area | `show ip ospf database summary 0.0.0.0` | No LSA | Area not configured as stub on ABR | `area X stub` on ABR (default injected automatically) |

## Knowledge Check

**Q1.** Two routers are stuck in EXSTART. Hellos match. What is the most likely cause?

<details><summary>Answer</summary>

An interface MTU mismatch: the router with the smaller MTU rejects DBD packets from the larger one. A duplicate router ID can also cause this.

</details>

**Q2.** One end of a GigabitEthernet link is `point-to-point`, the other `broadcast`. What do you observe?

<details><summary>Answer</summary>

The adjacency reaches FULL (timers are both 10/40), but routes over the link are missing or inconsistent because the type-1/type-2 LSAs fail the SPF two-way check.

</details>

**Q3.** Which identifier is used in `area 1 virtual-link x.x.x.x`?

<details><summary>Answer</summary>

The router ID of the remote ABR, not an interface IP address.

</details>

**Q4.** A virtual link is down although the transit link is FULL and area 0 uses MD5. Why?

<details><summary>Answer</summary>

The virtual link is part of area 0 and inherits MD5 authentication; without `message-digest-key` on the virtual-link command it fails authentication.

</details>

**Q5.** You add `distribute-list prefix X in` on R1 to block 10.2.99.0/24. Downstream R5 still has the route. Why?

<details><summary>Answer</summary>

`distribute-list in` filters only between the OSPF database and R1's RIB. The LSA is still flooded. Use `area filter-list` on the ABR (or `area range ... not-advertise`).

</details>

**Q6.** Which LSA types exist in a totally stubby area?

<details><summary>Answer</summary>

Types 1 and 2, plus a type-3 default route injected by the ABR.

</details>

**Q7.** Can a virtual link transit a stub area?

<details><summary>Answer</summary>

No. The transit area must be a normal (non-stub, non-NSSA) area.

</details>

**Q8.** An E1 route with total cost 40 and an O IA route with cost 200 exist for the same prefix. Which is installed?

<details><summary>Answer</summary>

The O IA route. Route type is compared before cost: intra-area, then inter-area, then E1, then E2.

</details>

**Q9.** What is the purpose of the Null0 route created by `area range`?

<details><summary>Answer</summary>

It is a discard route that prevents routing loops for addresses inside the summary that have no more-specific route.

</details>

**Q10.** In OSPFv3, why must IPv6 be enabled on an interface that only carries the IPv4 address family?

<details><summary>Answer</summary>

OSPFv3 packets are always sent from the IPv6 link-local address, whatever address family they carry.

</details>

**Q11.** BFD is configured with `bfd interval 300 min_rx 300 multiplier 3` on both ends and `ospfv3 bfd` on one end only. What does `show bfd neighbors` show, and how fast is a silent link failure detected?

<details><summary>Answer</summary>

No session is established: BFD needs a registered client and an interval on **both** ends. OSPF therefore detects the failure only when the dead interval expires (40 s by default) instead of after about 0.9 s (300 ms × 3).

</details>

## Labs

| Lab | Level | Topic |
|---|---|---|
| [enarsi-lab-01-02-ospfv3-af-network-area-types-bfd](labs/enarsi-lab-01-02-ospfv3-af-network-area-types-bfd/README.md) | Fundamentals | Build OSPFv3 IPv4/IPv6 AFs: broadcast/P2P/P2MP/non-broadcast, NSSA and totally stubby areas, router types, authentication trailer, area range, N2/E2/E1 path preference, BFD measurement |
| [enarsi-lab-01-01-ospf-troubleshooting](labs/enarsi-lab-01-01-ospf-troubleshooting/README.md) | Intermediate | Eight injected OSPFv2 faults: auth, MTU, area, timers, network type, virtual link, summary/filter |
| [enarsi-lab-01-03-dual-stack-nssa-path-preference-fault-hunt](labs/enarsi-lab-01-03-dual-stack-nssa-path-preference-fault-hunt/README.md) | Advanced | Seven dual-stack OSPFv3 faults: per-AF area type, auth trailer, totally NSSA with two ABRs, translator and forwarding address, summary vs more-specific, floating static AD, BFD |

Next module: [02 — Advanced EIGRP](../02-advanced-eigrp/README.md).

### References

- Cisco, *IP Routing: OSPF Configuration Guide, Cisco IOS 15M&T* — https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/iproute_ospf/configuration/15-mt/iro-15-mt-book.html
- Cisco, *OSPF Neighbor Problems Explained* — https://www.cisco.com/c/en/us/support/docs/ip/open-shortest-path-first-ospf/13699-29.html
- RFC 2328 — OSPF Version 2: https://www.rfc-editor.org/rfc/rfc2328
- RFC 5340 — OSPF for IPv6: https://www.rfc-editor.org/rfc/rfc5340
- RFC 5709 — OSPFv2 HMAC-SHA Cryptographic Authentication: https://www.rfc-editor.org/rfc/rfc5709
- RFC 3101 — OSPF NSSA Option: https://www.rfc-editor.org/rfc/rfc3101
- RFC 5880 — Bidirectional Forwarding Detection (BFD): https://www.rfc-editor.org/rfc/rfc5880
- RFC 5881 — BFD for IPv4 and IPv6 (Single Hop): https://www.rfc-editor.org/rfc/rfc5881

## ملخص بالعربية

يركز امتحان ENARSI على **استكشاف أعطال** OSPF وليس مجرد إعداده. تمر علاقة الجوار بالحالات Down ثم Init ثم 2-Way ثم ExStart ثم Exchange ثم Loading وأخيراً Full، ولكل حالة توقف سبب نموذجي: عدم ظهور الجار يعني غالباً اختلاف رقم المنطقة (area) أو الشبكة الفرعية أو مؤقتات Hello/Dead أو نوع المصادقة أو علم المنطقة Stub أو وجود ACL أو واجهة passive. التوقف في ExStart/Exchange يشير غالباً إلى اختلاف قيمة MTU أو تكرار Router ID.

اختلاف نوع الشبكة (broadcast مقابل point-to-point) خطير لأنه يسمح بوصول الجوار إلى Full لكن المسارات تختفي بسبب فشل فحص الاتجاهين في خوارزمية SPF. الرابط الافتراضي virtual link يربط منطقة غير متصلة بالمنطقة 0 عبر منطقة عبور عادية، ويُعرَّف بـ Router ID للطرف الآخر، ويرث مصادقة المنطقة 0 لذلك يجب إضافة المفتاح عليه.

التلخيص يتم على ABR بالأمر `area range` وعلى ASBR بالأمر `summary-address`. أداة `distribute-list in` تمنع المسار من جدول التوجيه المحلي فقط ولا تمنع نشر LSA، بينما `area filter-list` على ABR تمنع إنشاء LSA من النوع 3. تفضيل المسارات: O ثم O IA ثم E1 ثم E2 بغض النظر عن التكلفة. وفي OSPFv3 تُحمل عائلتا العناوين IPv4 وIPv6 باستخدام عناوين link-local.

أما BFD فهو بروتوكول خفيف مستقل عن بروتوكولات التوجيه يكتشف انقطاع الجار خلال أقل من ثانية (مثلاً 300 ميلي ثانية × 3) عبر رسائل UDP على المنفذ 3784، ثم يُبلغ العميل مثل OSPF أو EIGRP أو BGP ليُسقط الجوار فوراً بدلاً من انتظار مؤقت Dead. لا تقوم الجلسة إلا إذا ضُبط `bfd interval` والعميل (مثل `ospfv3 bfd`) على الطرفين.
