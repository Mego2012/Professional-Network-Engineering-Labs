# Module 05 — Route Redistribution

**Scope:** Exam — ENARSI 300-410 v1.1 (1.1 administrative distance, 1.3 loop prevention, 1.4 redistribution, 1.2 route maps)

Redistribution joins routing domains that cannot share one protocol: after a
merger, at a partner edge, or when BGP must feed an IGP. It is also the most
common source of routing loops and suboptimal paths in ENARSI tickets. This module
explains seed metrics, what actually gets redistributed, how administrative
distance and metric interact at multiple redistribution points, and how tags and
filters stop feedback loops. Background: [ENCOR 06 — Route Redistribution](../../encor/06-route-redistribution/README.md).

## Learning Objectives

- Configure redistribution between OSPF, EIGRP, BGP, static and connected sources with correct seed metrics.
- Explain which routes are redistributed (only routes in the RIB learned from the source protocol plus its connected networks).
- Predict suboptimal routing and loops at two-way, multi-point redistribution using AD and metric.
- Prevent feedback with route tags, route-map filters and distribute lists.
- Manipulate AD per protocol, per route type and per source to correct path choice.
- Troubleshoot missing redistributed routes (`subnets`, missing metric, BGP internal routes, `redistribute-internal`).

## Exam Mapping

| ENARSI v1.1 objective | Section |
|---|---|
| 1.1 Administrative distance | AD table, AD manipulation |
| 1.2 Route maps (tagging, filtering) | Tags and filters |
| 1.3 Loop prevention (filtering, tagging, split horizon, route poisoning) | Feedback loops |
| 1.4 Redistribution between any routing protocols or sources | Seed metrics, Configuration Reference |

## Key Concepts

### What gets redistributed

`redistribute X` on protocol Y takes routes that are **in the routing table and
learned via X**, plus networks of interfaces on which X is enabled. A route that X
knows but that lost to another protocol in the RIB (higher AD) is **not**
redistributed — the root of many "it's in the topology table but not redistributed" tickets.

### Seed metrics and defaults

| Into | Default seed metric | Notes |
|---|---|---|
| OSPF | 20 for most sources (E2); 1 for BGP | `subnets` required on IOS 15 classic (IOS-XE 16+ assumes it); `metric-type 1` for E1 |
| EIGRP | **Infinite** (route not advertised) unless metric given — except from another EIGRP AS or static/connected | `metric <bw-kbps> <delay-10µs> <rel> <load> <mtu>` or `default-metric` |
| BGP | MED = IGP metric; origin incomplete | OSPF into BGP takes only intra/inter-area by default; add `match internal external 1 external 2` |
| RIP | Infinite (16) | `metric 1–15` |
| IGP from BGP | iBGP-learned routes are **not** redistributed into IGPs by default | `bgp redistribute-internal` (dangerous) |

### Administrative distance

| Source | AD |
|---|---|
| Connected / static | 0 / 1 |
| EIGRP summary | 5 |
| eBGP | 20 |
| EIGRP internal | 90 |
| OSPF (all types) | 110 |
| IS-IS | 115 |
| RIP | 120 |
| EIGRP external | 170 |
| iBGP / BGP local | 200 |

AD is compared only between *different* sources for the *same* prefix length; the
longest match always wins first.

### Suboptimal routing and loops at two redistribution points

```mermaid
flowchart LR
    subgraph OSPF["OSPF domain"]
        R1
    end
    subgraph EIGRP["EIGRP AS 100"]
        R4["R4<br/>external 10.44.0.0/16"]
    end
    R1 --- R2["R2 boundary"]
    R1 --- R3["R3 boundary"]
    R2 --- R4
    R3 --- R4
```

1. R4 redistributes a static/connected prefix 10.44.0.0/16 into EIGRP → **D EX, AD 170** at R2 and R3.
2. R3 redistributes it into OSPF → R2 also learns it as **O E2, AD 110** via R1.
3. R2 prefers AD 110: traffic from R2 to 10.44.0.0/16 travels R2 → R1 → R3 → R4 instead of R2 → R4 (suboptimal). If R3 likewise prefers R2's E2 copy, the two boundary routers point at each other — a **loop** — until timers or SPF break it, then it repeats (route flapping).
4. A second feedback loop exists for OSPF-originated prefixes: R2 puts them into EIGRP as externals; R3 learns those and, if it also redistributes EIGRP into OSPF, re-injects them into OSPF with a different metric.

### Prevention toolkit

| Tool | How | Pros / cons |
|---|---|---|
| Route tags | Set a tag when redistributing (e.g. EIGRP→OSPF tag 90, OSPF→EIGRP tag 110); deny that tag on the reverse redistribution | Scales to any number of boundary routers; the standard answer |
| Inbound filter by tag | `distribute-list route-map` in EIGRP/OSPF to not even install routes that originated in the other domain via the other boundary | Strongest; prevents suboptimal paths too |
| AD manipulation | `distance ospf external 175`, `distance eigrp 90 105`, or per-source `distance 175 0.0.0.0 255.255.255.255 ACL` | Fixes preference; can create new problems for routes that only exist as externals |
| Prefix filters | Prefix lists on each redistribution | Simple but static |
| One-way redistribution + default | Redistribute only in one direction, inject a default in the other | Simplest and safest when acceptable |
| Summarization | Summaries at the boundary | Reduces leakage, can hide failures |

### Tags in each protocol

- OSPF: tag carried in type-5/7 LSAs; `set tag` in route-map on `redistribute`; displayed in `show ip route` ("Tag 90") and LSDB.
- EIGRP: tag carried for **external** routes (classic) and also internal with named mode `set tag` via route-map; `show ip eigrp topology` shows "Administrator tag".
- BGP: no tag attribute; when redistributing BGP into an IGP, `set tag` derives from a route-map (or `set automatic-tag`), and communities play the tag role inside BGP.

## Configuration Reference

```text
! Boundary router: mutual OSPF <-> EIGRP with tags
route-map EIGRP-TO-OSPF deny 10
 match tag 110                          ! came from OSPF originally: do not return it
route-map EIGRP-TO-OSPF permit 20
 set tag 90
!
route-map OSPF-TO-EIGRP deny 10
 match tag 90                           ! came from EIGRP originally
route-map OSPF-TO-EIGRP permit 20
 set tag 110
!
router ospf 1
 redistribute eigrp 100 subnets route-map EIGRP-TO-OSPF
 distance ospf external 175             ! prefer EIGRP-native D EX (170) over OSPF E2 copies
!
router eigrp 100
 redistribute ospf 1 metric 1000000 10 255 1 1500 route-map OSPF-TO-EIGRP
 distribute-list route-map BLOCK-OSPF-ORIGIN in
!
route-map BLOCK-OSPF-ORIGIN deny 10
 match tag 110                          ! never install OSPF-origin routes via EIGRP
route-map BLOCK-OSPF-ORIGIN permit 20
!
! BGP into OSPF at the partner edge
router ospf 1
 redistribute bgp 65001 subnets route-map BGP-TO-OSPF
route-map BGP-TO-OSPF permit 10
 match ip address prefix-list PARTNER
 set tag 200
 set metric-type type-1
!
! OSPF into BGP including externals
router bgp 65001
 address-family ipv4
  redistribute ospf 1 match internal external 1 external 2 route-map OSPF-TO-BGP
```

## Verification Commands

| Command | Look for |
|---|---|
| `show ip route 10.44.0.0` | Source protocol, AD/metric, `Tag`, "Redistributing via eigrp 100", next hop (suboptimal?) |
| `show ip ospf database external 10.44.0.0` | Advertising router (which ASBR), metric type, tag, forwarding address |
| `show ip eigrp topology 10.1.1.0/24` | External data: originating router, external protocol, external metric, Administrator tag |
| `show ip protocols` | Redistribution statements, distances, distribute lists |
| `show route-map` | Per-clause match counts for redistribution route maps |
| `debug ip routing` | Route flapping between sources (repeated add/delete) — lab only |
| `traceroute` from both boundary routers | Detect loops (repeating hops) and suboptimal paths |

## Troubleshooting

| Symptom | Command | Representative output | Root cause | Fix |
|---|---|---|---|---|
| Only classful networks appear in OSPF | `show ip ospf database external` | Only 10.0.0.0 listed | `redistribute eigrp 100` without `subnets` (IOS 15) | Add `subnets` |
| OSPF routes missing in EIGRP | `show ip eigrp topology` on neighbor | No D EX entries | No seed metric → infinite | `metric ...` or `default-metric` |
| BGP routes not in OSPF | `show ip route bgp` on ASBR | `B` routes are iBGP (AD 200) | iBGP routes excluded | Redistribute on the eBGP router or `bgp redistribute-internal` with filters |
| OSPF externals missing in BGP | `show ip bgp` | Only O and O IA prefixes | Default excludes externals | `match internal external 1 external 2` |
| Traffic hairpins R2 → R1 → R3 → R4 | `show ip route 10.44.0.0` on R2 | `O E2 ... via 10.255.12.1` | EIGRP external (170) loses to OSPF (110) | `distance ospf external 175` on boundary routers, plus tag filtering |
| Route flaps every few seconds | `show ip route` repeatedly / `debug ip routing` | `RT: del 10.44.0.0 via ..., add 10.44.0.0 ...` | Feedback loop between boundary routers | Tag-and-deny on both redistributions |
| Prefix exists in EIGRP topology but not redistributed into OSPF | `show ip route 10.4.1.0` | Known via OSPF E2 (AD 110) | Not in RIB as EIGRP → cannot be redistributed | Fix AD so EIGRP wins, or redistribute elsewhere |
| E1 vs E2 path asymmetric | `show ip route` | E2 with equal metric everywhere | Seed type E2 ignores internal cost | `metric-type 1` |
| Redistributed default not propagated | `show ip ospf database external 0.0.0.0` | Missing | `redistribute` never redistributes a default into OSPF | `default-information originate [always]` |

## Knowledge Check

**Q1.** What is EIGRP's default seed metric for routes redistributed from OSPF?

<details><summary>Answer</summary>

Infinite: the routes are not advertised until a metric is set with `metric` or `default-metric`.

</details>

**Q2.** Why might a route visible in `show ip eigrp topology` not be redistributed into OSPF?

<details><summary>Answer</summary>

Redistribution takes routes from the RIB. If the prefix is installed via another source (lower AD), it is not an EIGRP route in the RIB.

</details>

**Q3.** What does the `subnets` keyword do on IOS 15 OSPF redistribution?

<details><summary>Answer</summary>

Allows non-classful subnets to be redistributed; without it only classful networks are imported.

</details>

**Q4.** At two-way redistribution with two boundary routers, why can EIGRP external routes be reached suboptimally?

<details><summary>Answer</summary>

EIGRP external AD (170) is worse than OSPF (110), so a boundary router prefers the OSPF E2 copy redistributed by the other boundary router.

</details>

**Q5.** Name two ways to fix Q4.

<details><summary>Answer</summary>

Raise OSPF external AD (`distance ospf external 175`) on the boundary routers, and/or filter re-entering routes by tag (deny routes tagged as originating in the other domain).

</details>

**Q6.** Which BGP routes are redistributed into an IGP by default?

<details><summary>Answer</summary>

Only eBGP-learned routes. iBGP routes need `bgp redistribute-internal`.

</details>

**Q7.** What OSPF seed metric does a route redistributed from BGP receive?

<details><summary>Answer</summary>

1 (E2). Other sources default to 20.

</details>

**Q8.** How do you make OSPF redistribution into BGP include external routes?

<details><summary>Answer</summary>

`redistribute ospf 1 match internal external 1 external 2`.

</details>

**Q9.** Why are route tags preferred over static prefix filters for loop prevention?

<details><summary>Answer</summary>

Tags follow the route automatically, so new prefixes are handled without changing filters, and they work with any number of boundary routers.

</details>

## Labs

| Lab | Level | Topic |
|---|---|---|
| [enarsi-lab-05-01-mutual-redistribution](labs/enarsi-lab-05-01-mutual-redistribution/README.md) | Fundamentals | OSPF ⇄ EIGRP at two points plus BGP into OSPF; tags, AD and filters |
| [enarsi-lab-05-02-dual-stack-redistribution-fault-hunt](labs/enarsi-lab-05-02-dual-stack-redistribution-fault-hunt/README.md) | Intermediate | IPv4/IPv6 OSPF ⇄ named EIGRP: seed metric, route-type match, `include-connected`, ASBR summaries |
| [enarsi-lab-05-03-two-point-redistribution-ad-tag-fault-hunt](labs/enarsi-lab-05-03-two-point-redistribution-ad-tag-fault-hunt/README.md) | Advanced | Two-point mutual redistribution: AD-driven suboptimal paths, missing tag feedback, seed metric, static sources |

Previous: [04 — Route Maps and Prefix Lists](../04-route-maps-and-prefix-lists/README.md) · Next: [06 — MPLS Fundamentals](../06-mpls-fundamentals/README.md)

### References

- Cisco, *Redistributing Routing Protocols* — https://www.cisco.com/c/en/us/support/docs/ip/enhanced-interior-gateway-routing-protocol-eigrp/8606-redist.html
- Cisco, *What Is Administrative Distance?* — https://www.cisco.com/c/en/us/support/docs/ip/border-gateway-protocol-bgp/15986-admin-distance.html
- RFC 2328 §A.4.5 (AS-external-LSA, tag and forwarding address): https://www.rfc-editor.org/rfc/rfc2328

## ملخص بالعربية

إعادة التوزيع (Redistribution) تنقل المسارات بين بروتوكولات التوجيه، لكنها تأخذ فقط المسارات الموجودة فعلاً في جدول التوجيه والمتعلَّمة من البروتوكول المصدر. لكل بروتوكول مقياس بدائي (Seed Metric): في EIGRP يكون لا نهائياً فيجب تحديد `metric`، وفي OSPF يكون 20 (و1 للمسارات القادمة من BGP) مع ضرورة الكلمة `subnets` في IOS 15. ولا يُعاد توزيع مسارات iBGP افتراضياً.

عند وجود نقطتي إعادة توزيع ثنائية الاتجاه تظهر مشكلتان: التوجيه غير الأمثل لأن مسافة EIGRP الخارجية (170) أسوأ من OSPF (110)، وحلقات التوجيه عندما تعود المسارات إلى نطاقها الأصلي. الحل القياسي هو وسم المسارات (Route Tags) عند إعادة التوزيع ورفض المسارات التي تحمل وسم النطاق الآخر في الاتجاه المعاكس، مع تعديل المسافة الإدارية مثل `distance ospf external 175`، واستخدام فلاتر دخول بالوسم لمنع تثبيت المسارات العائدة. وأبسط الحلول عند الإمكان: إعادة توزيع في اتجاه واحد مع مسار افتراضي في الاتجاه الآخر.
