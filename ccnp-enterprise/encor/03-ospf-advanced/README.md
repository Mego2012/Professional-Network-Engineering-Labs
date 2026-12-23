# Module 03 — OSPF Advanced (Multi-Area OSPFv2 and OSPFv3)

**Scope:** Exam — ENCOR 350-401 v1.2 (Infrastructure: Layer 3 — compare EIGRP and OSPF concepts including area types; configure simple OSPFv2/v3 environments with multiple normal areas, summarization and filtering)

Building on the single-area OSPF of [CCNA 10](../../../ccna/10-ospf/README.md),
this module covers multi-area design, the LSA types that make it work, special
area types (stub, totally stubby, NSSA), inter-area and external summarization,
filtering, network types and OSPFv3. Deeper troubleshooting (virtual links,
LSA throttling, prefix suppression) is in
[ENARSI 01 — Advanced OSPF](../../enarsi/01-advanced-ospf/README.md).

## Learning Objectives

- Explain why OSPF uses areas and how ABRs and ASBRs connect them.
- Identify LSA types 1, 2, 3, 4, 5 and 7, who originates each and how far each floods.
- Configure stub, totally stubby, NSSA and totally NSSA areas and predict each area's routing table.
- Configure inter-area summarization (`area range`) and external summarization (`summary-address`).
- Filter inter-area routes with `area filter-list` and locally with `distribute-list in`.
- Configure and verify OSPF network types (broadcast, point-to-point), passive interfaces and neighbour adjacency requirements.
- Configure OSPFv3 with the address-family model.

## Exam Mapping

| ENCOR v1.2 topic (Infrastructure → Layer 3) | Covered in |
|---|---|
| Compare EIGRP and OSPF: link state, path selection, metrics, area types | Key Concepts → Areas, LSAs, area types |
| Configure simple OSPFv2/v3: multiple normal areas, summarization, filtering | Configuration Reference; Lab 03-01 |
| Neighbour adjacency, point-to-point and broadcast network types, passive interface | Key Concepts → Adjacency and network types |

> Objective wording follows the published ENCOR blueprint; v1.2 (live since
> 2026-03-19) removed wireless items, so numbering may differ — confirm on the
> official Cisco exam page. Stub/NSSA configuration goes slightly beyond "simple
> OSPF" but area types are explicitly part of the comparison objective.

## Key Concepts

### Why areas

A single area floods every topology change to every router and forces each one
to run SPF over the whole LSDB. Areas contain flooding: routers inside an area
know the full topology of that area only; other areas are seen as summarized
distance-vector-like Type 3 LSAs. All non-backbone areas must attach to **area 0**
(or reach it through a virtual link), which prevents inter-area loops.

| Router role | Definition |
|---|---|
| Internal router | All interfaces in one area |
| Backbone router | At least one interface in area 0 |
| ABR | Interfaces in area 0 and at least one other area; keeps one LSDB per area |
| ASBR | Redistributes external routes into OSPF |

### LSA types

| Type | Name | Originated by | Flooding scope | Content |
|---|---|---|---|---|
| 1 | Router | Every router | Area | Router's links and costs |
| 2 | Network | DR on a broadcast/NBMA segment | Area | Routers attached to the segment |
| 3 | Summary | ABR | Into other areas | Inter-area prefixes (`O IA`) |
| 4 | ASBR summary | ABR | Into other areas | How to reach an ASBR in another area |
| 5 | AS external | ASBR | Whole domain except stub/NSSA areas | External prefixes (`O E1/E2`) |
| 7 | NSSA external | ASBR inside an NSSA | NSSA only; ABR translates to Type 5 | External prefixes (`O N1/N2`) |

```mermaid
flowchart LR
    subgraph A10["Area 10 — totally stubby"]
        R3["R3<br/>sees LSA 1, 3 (default only)"]
    end
    subgraph A0["Area 0 — backbone"]
        R1["R1 ASBR<br/>originates LSA 5"]
        R2["R2 ABR"]
        R4["R4 ABR / NSSA translator"]
    end
    subgraph A20["Area 20 — NSSA"]
        R5["R5 ASBR<br/>originates LSA 7"]
    end
    R3 --- R2
    R2 --- R1
    R1 --- R4
    R4 --- R5
    R5 -. "LSA 7" .-> R4
    R4 -. "translated LSA 5" .-> R1
```

**E1 vs E2.** E2 (default) keeps the external metric constant everywhere; E1 adds
the internal cost to the ASBR. With equal E2 metrics, the tie breaker is the
forward metric to the ASBR. Path preference order: intra-area (O) > inter-area
(O IA) > E1/N1 > E2/N2, regardless of cost.

### Special area types

| Area type | Type 3 | Type 4 | Type 5 | Type 7 | Default route | Config (all routers in area) |
|---|---|---|---|---|---|---|
| Normal | Yes | Yes | Yes | No | Only if originated | — |
| Stub | Yes | No | No | No | ABR injects Type 3 default | `area X stub` |
| Totally stubby | Default only | No | No | No | ABR injects Type 3 default | `area X stub` + ABR `area X stub no-summary` |
| NSSA | Yes | No | No | Yes | **Not automatic** — `area X nssa default-information-originate` on ABR | `area X nssa` |
| Totally NSSA | Default only | No | No | Yes | ABR injects Type 3 default | ABR `area X nssa no-summary` |

The stub flag is carried in Hello packets (E-bit / N-bit): routers disagreeing
on the area type never become neighbours. Area 0 can never be a stub.

### Summarization

- **Inter-area** on an ABR: `area 10 range 10.10.0.0 255.255.0.0` replaces
  component Type 3 LSAs with one summary while at least one component exists.
  The ABR installs a discard route to Null0 to prevent loops.
- **External** on an ASBR (or the NSSA translator ABR): `summary-address 172.31.0.0 255.255.0.0`.
- Summaries can only be made where LSAs are generated — not inside an area.

### Filtering

| Tool | Where | Effect |
|---|---|---|
| `area X range ... not-advertise` | ABR | Suppress a range from Type 3 generation |
| `area X filter-list prefix NAME in/out` | ABR | Filter Type 3 LSAs into/out of area X |
| `distribute-list prefix NAME in` | Any router | Keep routes out of the local RIB only; LSDB unchanged, so downstream routers still compute them |
| `summary-address ... not-advertise` | ASBR | Suppress externals |

### Adjacency and network types

Neighbours must agree on: area ID, subnet and mask (broadcast), Hello/Dead
timers, authentication, stub flags, and MTU (for the DBD exchange; a mismatch
leaves the adjacency stuck in EXSTART/EXCHANGE). Router IDs must be unique.

| Network type | DR/BDR | Hello/Dead | Typical use |
|---|---|---|---|
| Broadcast | Yes | 10/40 | Ethernet LANs (default) |
| Point-to-point | No | 10/40 | Ethernet links between two routers, GRE tunnels |
| Non-broadcast | Yes, static neighbours | 30/120 | Legacy Frame Relay |
| Point-to-multipoint | No | 30/120 | Hub-and-spoke, DMVPN |

Setting `ip ospf network point-to-point` on two-router Ethernet links removes
DR/BDR election and the Type 2 LSA, and speeds up adjacency. Loopbacks are
advertised as /32 unless set to point-to-point.

`passive-interface` stops sending Hellos (no adjacency) but still advertises the
subnet — use it on every user-facing interface.

### OSPFv3

OSPFv3 (RFC 5340) runs over IPv6 link-local addresses, uses interface
configuration instead of `network` statements, and with the address-family
model (`router ospfv3`) can carry IPv4 and IPv6. LSA names change (Type 8 Link
LSA, Type 9 Intra-Area-Prefix LSA) because prefixes are no longer stored in
Router/Network LSAs. Router ID is still a 32-bit value and must be set manually
on IPv6-only routers.

### Beyond the exam

- **Virtual links** (`area 10 virtual-link 10.0.0.2`) repair a partitioned
  backbone or attach a distant area; treat them as a temporary fix.
- **LSA and SPF throttling** (`timers throttle spf`, `timers throttle lsa`) and
  **incremental SPF** for faster convergence.
- **Forwarding address** in Type 5/7 LSAs and why it must be reachable.
- **Prefix suppression** to hide transit links from the RIB.

## Configuration Reference

```text
router ospf 1
 router-id 10.0.0.2
 auto-cost reference-bandwidth 100000          ! 100 Gbps reference, same on all routers
 area 10 stub no-summary                       ! ABR: totally stubby area 10
 area 10 range 10.10.0.0 255.255.0.0           ! inter-area summary
 passive-interface default
 no passive-interface GigabitEthernet0/1
 no passive-interface GigabitEthernet0/2
 network 10.0.0.2 0.0.0.0 area 0
 network 10.255.1.0 0.0.0.3 area 0
 network 10.255.10.0 0.0.0.3 area 10
!
interface GigabitEthernet0/1
 ip ospf network point-to-point
```

NSSA ABR with default and filtering:

```text
ip prefix-list FILTER-TO-AREA20 seq 5 deny 10.255.10.0/30
ip prefix-list FILTER-TO-AREA20 seq 10 permit 0.0.0.0/0 le 32
router ospf 1
 area 20 nssa default-information-originate
 area 20 filter-list prefix FILTER-TO-AREA20 in
```

ASBR external summary:

```text
router ospf 1
 redistribute static subnets
 summary-address 172.31.0.0 255.255.0.0
```

OSPFv3 address-family (IOS 15.x / IOS-XE):

```text
ipv6 unicast-routing
router ospfv3 1
 router-id 10.0.0.2
 address-family ipv6 unicast
  area 10 range 2001:db8:10::/48
interface GigabitEthernet0/1
 ipv6 address 2001:db8:ffff:1::2/64
 ospfv3 1 ipv6 area 0
```

## Verification Commands

| Command | What to look for |
|---|---|
| `show ip ospf neighbor` | FULL (or 2WAY/DROTHER between non-DRs); stuck EXSTART = MTU |
| `show ip ospf interface brief` | Area, cost, state (DR/BDR/P2P), neighbour count per interface |
| `show ip ospf` | ABR/ASBR role, area types, "It is an area border router" |
| `show ip ospf database` | LSA types per area; absence of Type 5 in stub/NSSA |
| `show ip ospf database external` / `nssa-external` | Externals, forwarding address, metric type |
| `show ip ospf border-routers` | Paths to ABRs and ASBRs |
| `show ip route ospf` | `O`, `O IA`, `O E2`, `O N2` codes; default route in stub areas |
| `show ip ospf summary-address` | External summaries on ASBR |
| `show ospfv3 neighbor` / `show ospfv3 database` | OSPFv3 equivalents |

## Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| No neighbour at all | Area ID, subnet, timers, authentication or stub flag mismatch; passive interface | `debug ip ospf hello`; `show ip ospf interface` |
| Stuck in EXSTART/EXCHANGE | MTU mismatch | `show interface` MTU; `ip mtu` or `ip ospf mtu-ignore` |
| Neighbours stay 2WAY | Normal between DROTHERs on broadcast | Not a fault |
| Area 20 routers cannot reach externals | NSSA has no automatic default | `area 20 nssa default-information-originate` on ABR |
| Summary not seen | `area range` configured on a non-ABR or wrong area number | `show ip ospf` on the ABR |
| Route in LSDB but not in RIB | `distribute-list in`, or forwarding address unreachable | `show ip ospf database`, `show ip protocols` |
| Duplicate router ID messages | Copied configs | `%OSPF-4-DUP_RTRID_NBR`; set unique `router-id`, `clear ip ospf process` |

## Knowledge Check

**Q1.** Which LSA types are blocked from entering a totally stubby area?

<details><summary>Answer</summary>

Types 3 (except the default), 4 and 5. Only Type 1/2 inside the area and the ABR's Type 3 default route are present.

</details>

**Q2.** Who translates Type 7 LSAs into Type 5, and when?

<details><summary>Answer</summary>

The NSSA ABR (the one with the highest router ID if there are several), when the P-bit is set in the Type 7 LSA.

</details>

**Q3.** Why does an NSSA not automatically receive a default route?

<details><summary>Answer</summary>

Because a plain NSSA still receives Type 3 inter-area routes; the ABR must be told to inject a Type 7 default with `area X nssa default-information-originate`. A totally NSSA (`no-summary`) does get a Type 3 default automatically.

</details>

**Q4.** Two routers on Ethernet are stuck in EXSTART. What is the most likely cause?

<details><summary>Answer</summary>

An MTU mismatch: the DBD packets from the side with the larger MTU are rejected.

</details>

**Q5.** Where can `area 10 range` be configured, and what does it summarize?

<details><summary>Answer</summary>

On an ABR attached to area 10. It summarizes intra-area routes of area 10 into a single Type 3 LSA advertised to other areas.

</details>

**Q6.** What is the difference between `area filter-list` and `distribute-list in` in OSPF?

<details><summary>Answer</summary>

`area filter-list` on an ABR stops Type 3 LSAs being generated into or out of an area, so downstream routers never learn them. `distribute-list in` only stops the local router installing routes in its RIB; the LSDB is unchanged.

</details>

**Q7.** Which route is preferred: O IA with cost 50 or O E1 with cost 10?

<details><summary>Answer</summary>

O IA. OSPF prefers intra-area, then inter-area, then E1/N1, then E2/N2, regardless of metric.

</details>

**Q8.** What does `ip ospf network point-to-point` change on an Ethernet link?

<details><summary>Answer</summary>

No DR/BDR election and no Type 2 LSA; the adjacency forms faster and the link is modelled as point-to-point in the Type 1 LSA.

</details>

**Q9.** Which addresses does OSPFv3 use as the source of its packets and as next hops?

<details><summary>Answer</summary>

IPv6 link-local addresses.

</details>

**Q10.** What is a Type 4 LSA used for?

<details><summary>Answer</summary>

It tells routers in other areas how to reach an ASBR (the ASBR's router ID and the ABR's cost to it), so they can compute paths to Type 5 externals.

</details>

## Labs

| Lab | Level | Scope | Topics |
|---|---|---|---|
| [encor-lab-03-02-ospfv2-v3-multi-area-basics](labs/encor-lab-03-02-ospfv2-v3-multi-area-basics/README.md) | Fundamentals | Exam | Dual-stack OSPFv2 and classic OSPFv3 in three normal areas, router IDs, DR/BDR vs point-to-point, passive interfaces, LSA types |
| [encor-lab-03-03-ospfv3-af-summarization-filtering](labs/encor-lab-03-03-ospfv3-af-summarization-filtering/README.md) | Intermediate | Exam | OSPFv3 address families, `area range` summarization and not-advertise, route-map redistribution, distribute-list RIB filtering, cost-based path preference |
| [encor-lab-03-01-multi-area-ospf-stub-nssa](labs/encor-lab-03-01-multi-area-ospf-stub-nssa/README.md) | Advanced | Exam | Three areas, totally stubby and NSSA, inter-area and external summarization, filter-list, LSA analysis, network types |

## References

- RFC 2328, *OSPF Version 2* — <https://www.rfc-editor.org/rfc/rfc2328>
- RFC 3101, *The OSPF Not-So-Stubby Area (NSSA) Option* — <https://www.rfc-editor.org/rfc/rfc3101>
- RFC 5340, *OSPF for IPv6* — <https://www.rfc-editor.org/rfc/rfc5340>
- Cisco, *IP Routing: OSPF Configuration Guide* — <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/iproute_ospf/configuration/xe-16/iro-xe-16-book.html>

## ملخص بالعربية

يشرح هذا الموديول OSPF متعدد المناطق. تُستخدم المناطق لتقليل انتشار التغييرات وحجم
قاعدة البيانات، ويجب أن ترتبط كل منطقة بالمنطقة 0. الراوتر ABR يربط المنطقة 0 بمنطقة
أخرى، والراوتر ASBR يُدخل مسارات خارجية.

أنواع الـ LSA: النوع 1 (Router) والنوع 2 (Network من الـ DR) داخل المنطقة، النوع 3
(Summary) بين المناطق، النوع 4 للوصول إلى الـ ASBR، النوع 5 للمسارات الخارجية، والنوع 7
للمسارات الخارجية داخل منطقة NSSA ويُترجم إلى النوع 5 عند الـ ABR.

المنطقة stub تمنع النوعين 4 و 5 وتحصل على مسار افتراضي، و totally stubby تمنع النوع 3
أيضاً (عدا الافتراضي)، و NSSA تسمح بوجود ASBR داخلها عبر النوع 7 لكنها لا تحصل على مسار
افتراضي تلقائياً. التلخيص بين المناطق يتم بالأمر `area range` على الـ ABR، والتلخيص
الخارجي بالأمر `summary-address` على الـ ASBR. الفلترة بالأمر `area filter-list` تمنع
توليد LSA من النوع 3، بينما `distribute-list in` تمنع التثبيت في جدول التوجيه المحلي فقط.

لتكوين الجوار يجب تطابق رقم المنطقة والشبكة والمؤقتات والمصادقة ونوع المنطقة والـ MTU.
نوع الشبكة point-to-point يلغي انتخاب الـ DR على روابط الإيثرنت بين راوترين.
