# Module 06 — Route Redistribution

**Scope:** Supplementary — beyond the current ENCOR 350-401 v1.2 blueprint. Route redistribution is an ENARSI 300-410 v1.1 topic; the full exam treatment is in [ENARSI 05 — Route Redistribution](../../enarsi/05-route-redistribution/README.md).

This module is included in the ENCOR track because real enterprise networks
rarely run a single routing protocol, and the ENCOR topics on OSPF, EIGRP and
BGP (Modules [03](../03-ospf-advanced/README.md), [04](../04-eigrp/README.md)
and [05](../05-bgp/README.md)) make more sense once you know how domains are
joined. Treat it as a bridge to ENARSI: learn the mechanics and the loop
problem here, then study filtering and troubleshooting in depth there.

## Learning Objectives

- Explain why and where redistribution is used (migrations, mergers, partner connections, static/connected injection).
- Describe seed metrics and the default behaviour when redistributing into OSPF, EIGRP and BGP.
- Configure one-way and mutual redistribution between OSPF and EIGRP.
- Explain routing loops and suboptimal routing caused by multiple redistribution points, using administrative distance.
- Prevent feedback loops with route tags and route maps.
- Verify redistributed routes, their metric type and tags.

## Exam Mapping

| Topic | Exam | Covered in |
|---|---|---|
| Redistribution mechanics, seed metrics | ENARSI 300-410 v1.1 (not ENCOR v1.2) | Key Concepts |
| Mutual redistribution, tags, route maps | ENARSI 300-410 v1.1 | Configuration Reference; Lab 06-01 |
| Single-point redistribution, seed metrics, E1/E2, external summaries | ENARSI 300-410 v1.1 (1.2, 1.4, 1.5) | Lab 06-02 |
| OSPF ↔ BGP redistribution at the Internet edge, default route, aggregation | ENARSI 300-410 v1.1 (1.2, 1.4, 1.5, 1.11.e); eBGP neighbor part ENCOR v1.2 3.2.c | Lab 06-03 |
| AD and metric comparison of OSPF and EIGRP | ENCOR v1.2 Infrastructure / Layer 3 (concepts) | Key Concepts → AD problems |

> **Supplementary — not on the current ENCOR blueprint.** Confirm both exam
> blueprints on the official Cisco exam pages.

## Key Concepts

### What redistribution does

Redistribution takes routes that are **in the RIB** and owned by one source
(protocol, static or connected) and injects them into another routing protocol.
Two consequences follow:

1. Only routes that the source actually installed in the RIB are redistributed,
   plus the connected networks the source protocol is enabled on.
2. Metrics are not comparable between protocols, so the receiving protocol needs
   a **seed metric**.

### Seed metrics and defaults

| Into | Default seed metric | Notes |
|---|---|---|
| OSPF | 20 (E2); 1 for BGP-learned routes | Use `subnets` on classic IOS 15.x, otherwise only classful networks are taken; IOS-XE 16+ includes subnets by default |
| EIGRP | **Infinity** (routes not advertised) except from another EIGRP AS, static or connected | Always set `metric <bw> <delay> <rel> <load> <mtu>` or `default-metric` |
| BGP | IGP metric copied to MED | Origin code `?` (incomplete) |
| RIP | Infinity (16) | Set a metric |

OSPF externals are E2 by default (metric constant across the domain); `metric-type 1` makes them E1.

### The multiple-redistribution-point problem

```mermaid
flowchart LR
    subgraph OSPF["OSPF domain"]
        R1["R1<br/>10.0.10.0/24"]
    end
    subgraph EIGRP["EIGRP AS 100"]
        R4["R4<br/>10.4.1.0/24"]
    end
    R1 --- R2["R2<br/>redistributes both ways"]
    R1 --- R3["R3<br/>redistributes both ways"]
    R2 --- R4
    R3 --- R4
    R2 -. "10.0.10.0/24 into EIGRP" .-> R4
    R4 -. "back to R3 as EIGRP external" .-> R3
    R3 -. "into OSPF again (feedback)" .-> R1
```

With two routers redistributing in both directions, a route can leave its
domain at one boundary and come back in at the other. Whether this causes a loop
depends on administrative distance:

- An OSPF-internal prefix learned back at R3 as **EIGRP external (AD 170)** loses to the OSPF route (AD 110) — safe.
- An EIGRP-internal prefix learned at R2 as **OSPF E2 (AD 110)** from R3 loses to EIGRP internal (AD 90) — safe.
- But an **EIGRP external** prefix (AD 170) originated somewhere in the EIGRP domain can be learned at a boundary router as OSPF E2 (AD 110) through the other boundary router — OSPF wins, and traffic hairpins through the OSPF domain or loops. The same happens with static routes redistributed into EIGRP.

The robust fix is to **mark routes when they cross a boundary and refuse to
import marked routes back**, rather than relying on AD alone.

### Route tags

Both OSPF (external LSAs) and EIGRP (external routes) carry a 32-bit tag. A
common scheme: tag = AD-like source identifier.

| Direction | Action at each boundary router |
|---|---|
| OSPF → EIGRP | Deny routes tagged 90 (they came from EIGRP); set tag 110 on the rest |
| EIGRP → OSPF | Deny routes tagged 110 (they came from OSPF); set tag 90 on the rest |

Other tools: `distribute-list` with prefix lists, `distance` to raise the AD of
external routes from a specific source (`distance ospf external 171`), and
`match source-protocol` in route maps (IOS-XE).

### Beyond ENCOR (ENARSI preview)

- Redistribution into and out of BGP (`bgp redistribute-internal`, prefix filtering).
- Redistributing connected routes vs `network` statements and the `match interface` trick.
- Route-map continue clauses and complex policy.
- Troubleshooting with `show ip route <prefix>` "Redistributing via" and debug filters.

## Configuration Reference

Mutual redistribution with tags (classic EIGRP, IOS 15.x):

```text
route-map EIGRP-TO-OSPF deny 10
 match tag 110
route-map EIGRP-TO-OSPF permit 20
 set tag 90
!
route-map OSPF-TO-EIGRP deny 10
 match tag 90
route-map OSPF-TO-EIGRP permit 20
 set tag 110
!
router ospf 1
 redistribute eigrp 100 subnets route-map EIGRP-TO-OSPF
!
router eigrp 100
 redistribute ospf 1 metric 1000000 10 255 1 1500 route-map OSPF-TO-EIGRP
```

Named-mode EIGRP equivalent:

```text
router eigrp ENTERPRISE
 address-family ipv4 unicast autonomous-system 100
  topology base
   redistribute ospf 1 metric 1000000 10 255 1 1500 route-map OSPF-TO-EIGRP
```

Redistributing static and connected routes selectively:

```text
route-map CONNECTED-INTO-OSPF permit 10
 match interface Loopback10
router ospf 1
 redistribute connected subnets route-map CONNECTED-INTO-OSPF
```

## Verification Commands

| Command | What to look for |
|---|---|
| `show ip route 10.4.1.0` | Source, "Redistributing via ospf 1", tag value, "Advertised by" |
| `show ip ospf database external` | External LSAs, `External Route Tag`, metric type, advertising router |
| `show ip eigrp topology 10.0.10.0/24` | "External data" block: originating router, external protocol, tag |
| `show ip route ospf \| include E2` | Which prefixes entered as OSPF externals |
| `show route-map` | Match counters for deny/permit sequences |
| `show ip protocols` | Redistribution configured per process |

## Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Nothing redistributed into EIGRP | No seed metric | Add `metric` or `default-metric` |
| Only classful networks appear in OSPF (IOS 15.x) | Missing `subnets` | `redistribute eigrp 100 subnets` |
| Route flaps between two sources | Feedback loop through second boundary | Tag-and-deny route maps; `show ip route` age resets |
| Traffic for EIGRP prefixes goes through OSPF domain | OSPF E2 (110) beat EIGRP external (170) | Tags, or `distance eigrp 90 105` / `distance ospf external 171` |
| Connected link of the boundary router missing | Interface not in the source protocol | `redistribute connected` or add the network to the source protocol |
| Route map denies everything | Missing final permit sequence | Add `route-map NAME permit 99` |

## Knowledge Check

**Q1.** What is the default seed metric when redistributing OSPF into EIGRP?

<details><summary>Answer</summary>

Infinity — the routes are not advertised until a metric is set with `metric` on the redistribute command or `default-metric`.

</details>

**Q2.** What metric type and value do routes redistributed into OSPF get by default?

<details><summary>Answer</summary>

External type 2 (E2) with metric 20 (1 for routes from BGP).

</details>

**Q3.** Why is mutual redistribution at two points more dangerous than at one point?

<details><summary>Answer</summary>

Routes can be redistributed out at one boundary and back in at the other (feedback), creating suboptimal routing or loops when AD makes the re-imported route preferable.

</details>

**Q4.** How do route tags prevent redistribution feedback?

<details><summary>Answer</summary>

Routes are tagged when they cross a boundary, and route maps at every boundary deny routes carrying the tag of the opposite direction, so they cannot re-enter their original domain.

</details>

**Q5.** Which routes does `redistribute ospf 1` take from the RIB?

<details><summary>Answer</summary>

Routes installed in the RIB by OSPF process 1, plus connected networks on interfaces where OSPF process 1 is enabled.

</details>

**Q6.** What AD do EIGRP external routes have, and why does it matter here?

<details><summary>Answer</summary>

170. It is higher than OSPF (110), so an EIGRP-external prefix re-learned as OSPF external is preferred over the native EIGRP-external path — a common source of suboptimal routing.

</details>

**Q7.** What does the `subnets` keyword do on classic IOS?

<details><summary>Answer</summary>

It allows non-classful subnets to be redistributed into OSPF; without it only classful networks are redistributed.

</details>

**Q8.** Which exam covers route redistribution in depth?

<details><summary>Answer</summary>

ENARSI 300-410. It is not an objective on ENCOR 350-401 v1.2.

</details>

## Labs

| Lab | Level | Scope | Topics |
|---|---|---|---|
| [encor-lab-06-02-single-point-redistribution-seed-metrics](labs/encor-lab-06-02-single-point-redistribution-seed-metrics/README.md) | 1 Fundamentals | Supplementary | One ASBR: connected/static/OSPF/EIGRP redistribution, seed metrics, `subnets`, E1 vs E2, external summary (ENARSI 1.2, 1.4, 1.5) |
| [encor-lab-06-03-bgp-ospf-edge-redistribution](labs/encor-lab-06-03-bgp-ospf-edge-redistribution/README.md) | 2 Intermediate | Supplementary + ENCOR 3.2.c | Internet edge: eBGP neighbor, OSPF → BGP (match external, MED, origin), outbound prefix list, aggregate, BGP → OSPF, default-information originate (ENARSI 1.2, 1.4, 1.5, 1.11.e) |
| [encor-lab-06-01-ospf-eigrp-mutual-redistribution](labs/encor-lab-06-01-ospf-eigrp-mutual-redistribution/README.md) | 3 Advanced | Supplementary | OSPF ↔ EIGRP mutual redistribution at two boundary routers, tags, AD-induced hairpin, multi-fault troubleshooting (ENARSI 1.1–1.4) |

Continue with [ENARSI 05 — Route Redistribution](../../enarsi/05-route-redistribution/README.md)
and [ENARSI 04 — Route Maps and Prefix Lists](../../enarsi/04-route-maps-and-prefix-lists/README.md).

## References

- Cisco, *Redistributing Routing Protocols* — <https://www.cisco.com/c/en/us/support/docs/ip/enhanced-interior-gateway-routing-protocol-eigrp/8606-redist.html>
- Cisco, *IP Routing: Protocol-Independent Configuration Guide* — <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/iproute_pi/configuration/xe-16/iri-xe-16-book.html>
- RFC 2328 §A.4.5, *AS-external-LSAs (external route tag)* — <https://www.rfc-editor.org/rfc/rfc2328>

## ملخص بالعربية

إعادة التوزيع (redistribution) تنقل المسارات الموجودة في جدول التوجيه من مصدر (بروتوكول
أو static أو connected) إلى بروتوكول توجيه آخر. هذا الموضوع جزء من امتحان ENARSI وليس من
امتحان ENCOR v1.2، لذلك يُعد هذا الموديول مادة إضافية تمهيدية.

لكل بروتوكول قيمة metric ابتدائية (seed metric): في OSPF القيمة 20 من النوع E2، وفي
EIGRP القيمة لانهائية فلا تُنشر المسارات إلا بعد تحديد metric صريح. في IOS 15 يجب
استخدام `subnets` عند التوزيع إلى OSPF.

عند وجود نقطتي توزيع متبادل (mutual redistribution) قد يخرج المسار من مجاله عبر راوتر
ويعود عبر الآخر، مما يسبب توجيهاً غير مثالي أو حلقات بسبب اختلاف الـ AD (مثلاً EIGRP
external بقيمة 170 مقابل OSPF بقيمة 110). الحل المعتمد هو وسم المسارات (route tags) عند
عبور الحدود ورفض المسارات الموسومة عند محاولة عودتها باستخدام route-map.
