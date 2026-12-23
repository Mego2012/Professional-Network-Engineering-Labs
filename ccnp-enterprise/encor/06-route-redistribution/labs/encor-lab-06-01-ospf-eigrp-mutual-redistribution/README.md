# Lab 06-01 — OSPF ↔ EIGRP Mutual Redistribution with Route Tags

**Scope:** Supplementary — beyond the current ENCOR 350-401 v1.2 blueprint; redistribution is examined in ENARSI 300-410 v1.1 ([ENARSI 05](../../../../enarsi/05-route-redistribution/README.md)).

| Item | Value |
|---|---|
| Lab ID | `encor-lab-06-01-ospf-eigrp-mutual-redistribution` |
| Track / Module | CCNP ENCOR — [06 Route Redistribution](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 90 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9(3)M on all routers (CML reference image; CML-Free uses IOL-XE). 4 nodes — fits CML-Free |
| Exam mapping | Supplementary — ENARSI 300-410 v1.1 route redistribution; reinforces ENCOR AD/metric concepts |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Join an OSPF domain and an EIGRP domain at two boundary routers with mutual redistribution.
- Set correct seed metrics and use the `subnets` keyword on IOS 15.x.
- Tag routes at each boundary and deny tagged routes from re-entering their original domain.
- Observe and fix suboptimal routing caused by OSPF external AD (110) beating EIGRP external AD (170).

## 2. Scenario

The company acquired a business that runs EIGRP AS 100 (R4 and its LANs). The
head office runs OSPF. During a migration period, two routers (R2 and R3) join
the domains for redundancy. The acquired network also has a partner route
(172.16.44.0/24) that is redistributed into EIGRP as an external route on R4.
Every prefix must be reachable from both sides, and failure of either boundary
router must not break connectivity — without loops or traffic hairpinning
through the wrong domain.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | OSPF internal router (HQ) | IOSv 15.9 | 1 |
| R2 | Boundary router OSPF/EIGRP | IOSv 15.9 | 1 |
| R3 | Boundary router OSPF/EIGRP | IOSv 15.9 | 1 |
| R4 | EIGRP internal router, redistributes a static | IOSv 15.9 | 1 |

## 4. Topology

```mermaid
flowchart LR
    subgraph OSPF["OSPF area 0"]
        R1["R1<br/>Lo0 10.0.0.1<br/>LAN 10.0.10.0/24"]
    end
    subgraph BOUNDARY["Redistribution points"]
        R2["R2<br/>Lo0 10.0.0.2 (OSPF)"]
        R3["R3<br/>Lo0 10.0.0.3 (OSPF)"]
    end
    subgraph EIGRP["EIGRP AS 100"]
        R4["R4<br/>Lo0 10.0.0.4<br/>LAN 10.4.1.0/24<br/>static 172.16.44.0/24 (D EX)"]
    end
    R1 -- "Gi0/1 — Gi0/1<br/>10.255.1.0/30 OSPF" --- R2
    R1 -- "Gi0/2 — Gi0/1<br/>10.255.2.0/30 OSPF" --- R3
    R2 -- "Gi0/2 — Gi0/1<br/>10.255.3.0/30 EIGRP" --- R4
    R3 -- "Gi0/2 — Gi0/2<br/>10.255.4.0/30 EIGRP" --- R4
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Protocol |
|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | OSPF |
| R1 | Gi0/0 | 10.0.10.1/24 | OSPF (passive) |
| R1 | Gi0/1 | 10.255.1.1/30 | OSPF |
| R1 | Gi0/2 | 10.255.2.1/30 | OSPF |
| R2 | Lo0 | 10.0.0.2/32 | OSPF |
| R2 | Gi0/1 | 10.255.1.2/30 | OSPF |
| R2 | Gi0/2 | 10.255.3.1/30 | EIGRP |
| R3 | Lo0 | 10.0.0.3/32 | OSPF |
| R3 | Gi0/1 | 10.255.2.2/30 | OSPF |
| R3 | Gi0/2 | 10.255.4.1/30 | EIGRP |
| R4 | Lo0 | 10.0.0.4/32 | EIGRP |
| R4 | Gi0/0 | 10.4.1.1/24 | EIGRP (passive) |
| R4 | Gi0/1 | 10.255.3.2/30 | EIGRP |
| R4 | Gi0/2 | 10.255.4.2/30 | EIGRP |
| R4 | static | 172.16.44.0/24 → Null0 | Redistributed into EIGRP (external) |

## 6. VLAN Table

Not applicable — routed interfaces only.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/final/R3.cfg](configs/final/R3.cfg) |
| R4 | [configs/final/R4.cfg](configs/final/R4.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Build both domains without redistribution**

R1, R2 and R3 run OSPF area 0 on their OSPF interfaces and loopbacks; R2, R3 and
R4 run classic EIGRP AS 100 on their EIGRP interfaces. On R4:

```text
ip route 172.16.44.0 255.255.255.0 Null0 name PARTNER
router eigrp 100
 redistribute static metric 1000000 10 255 1 1500
```

Confirm R1 knows nothing about 10.4.1.0/24 and R4 nothing about 10.0.10.0/24.

**Task 2 — Route maps with tags (R2 and R3, identical)**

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
```

**Task 3 — Mutual redistribution (R2 and R3)**

```text
router ospf 1
 redistribute eigrp 100 subnets route-map EIGRP-TO-OSPF
router eigrp 100
 redistribute ospf 1 metric 1000000 10 255 1 1500 route-map OSPF-TO-EIGRP
```

The EIGRP metric values are bandwidth 1,000,000 kbit/s, delay 10 (tens of µs),
reliability 255, load 1, MTU 1500 — equivalent to a GigabitEthernet hop.

**Task 4 — Observe the AD problem**

On R3 run `show ip route 172.16.44.0`. Without further tuning R3 prefers the
**OSPF E2** route (AD 110, learned from R2 via R1) over its directly attached
EIGRP neighbour's **EIGRP external** route (AD 170). Traffic from R3 to the
partner prefix hairpins R3 → R1 → R2 → R4. R2 has the mirror-image problem
via R3.

**Task 5 — Fix with AD for OSPF externals (R2 and R3)**

```text
router ospf 1
 distance ospf external 171
```

Now EIGRP externals (170) beat OSPF externals (171) on the boundary routers,
while OSPF intra-area routes (110) still beat EIGRP externals. R1 is unaffected
because it only has OSPF routes.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip route ospf` | R1 | `O E2 10.4.1.0/24`, `10.0.0.4/32`, `172.16.44.0/24`, `10.255.3.0/30`, `10.255.4.0/30` via both R2 and R3 (ECMP, metric 20) |
| `show ip ospf database external 10.4.1.0` | R1 | Two Type 5 LSAs (from 10.0.0.2 and 10.0.0.3) with External Route Tag 90 |
| `show ip route eigrp` | R4 | `D EX 10.0.10.0/24`, `10.0.0.1/32`, etc. via both R2 and R3 |
| `show ip eigrp topology 10.0.10.0/24` | R4 | External data: protocol OSPF, tag 110 |
| `show ip route 172.16.44.0` | R3 | `Known via "eigrp 100", distance 170` via 10.255.4.2 |
| `show ip route 10.0.10.0` | R2 | Known via OSPF (110), not EIGRP external |
| `show route-map EIGRP-TO-OSPF` | R2 | Deny sequence 10 counters (routes tagged 110 blocked) |

## 10. Expected Output

Representative output:

```text
R1# show ip route ospf
      10.0.0.0/8 is variably subnetted, 11 subnets, 3 masks
O        10.0.0.2/32 [110/2] via 10.255.1.2, 00:06:21, GigabitEthernet0/1
O        10.0.0.3/32 [110/2] via 10.255.2.2, 00:06:21, GigabitEthernet0/2
O E2     10.0.0.4/32 [110/20] via 10.255.2.2, 00:03:10, GigabitEthernet0/2
                     [110/20] via 10.255.1.2, 00:03:10, GigabitEthernet0/1
O E2     10.4.1.0/24 [110/20] via 10.255.2.2, 00:03:10, GigabitEthernet0/2
                     [110/20] via 10.255.1.2, 00:03:10, GigabitEthernet0/1
O E2     10.255.3.0/30 [110/20] via 10.255.2.2, 00:03:10, GigabitEthernet0/2
                       [110/20] via 10.255.1.2, 00:03:10, GigabitEthernet0/1
O E2     10.255.4.0/30 [110/20] via 10.255.2.2, 00:03:10, GigabitEthernet0/2
                       [110/20] via 10.255.1.2, 00:03:10, GigabitEthernet0/1
      172.16.0.0/24 is subnetted, 1 subnets
O E2     172.16.44.0 [110/20] via 10.255.2.2, 00:03:10, GigabitEthernet0/2
                     [110/20] via 10.255.1.2, 00:03:10, GigabitEthernet0/1
```

```text
R4# show ip eigrp topology 10.0.10.0/24
EIGRP-IPv4 Topology Entry for AS(100)/ID(10.0.0.4) for 10.0.10.0/24
  State is Passive, Query origin flag is 1, 2 Successor(s), FD is 5376
  Descriptor Blocks:
  10.255.3.1 (GigabitEthernet0/1), from 10.255.3.1, Send flag is 0x0
      Composite metric is (5376/5120), route is External
      External data:
        Originating router is 10.0.0.2
        AS number of route is 1
        External protocol is OSPF, external metric is 2
        Administrator tag is 110 (0x0000006E)
```

```text
R3# show ip route 172.16.44.0
Routing entry for 172.16.44.0/24
  Known via "eigrp 100", distance 170, metric 5376, type external
  Redistributing via ospf 1, eigrp 100
  Advertised by ospf 1 subnets route-map EIGRP-TO-OSPF
  Routing Descriptor Blocks:
  * 10.255.4.2, from 10.255.4.2, 00:01:12 ago, via GigabitEthernet0/2
      Route metric is 5376, traffic share count is 1
```

## 11. Troubleshooting Scenarios

**Fault A — No seed metric into EIGRP**

- *Break it:* on R2 and R3 `router eigrp 100` → `redistribute ospf 1 route-map OSPF-TO-EIGRP` (no metric).
- *Symptoms:* R4 has no `D EX` routes for 10.0.10.0/24 or 10.0.0.1/32; R1 still learns EIGRP routes.
- *Diagnose:* `show ip eigrp topology` on R2 — the OSPF routes are absent; `show ip protocols` shows redistribution without a default metric.
- *Root cause:* the default seed metric into EIGRP is infinity.
- *Fix:* add `metric 1000000 10 255 1 1500` (or `default-metric 1000000 10 255 1 1500`).

**Fault B — Missing `subnets`**

- *Break it:* on R2 and R3 `redistribute eigrp 100 route-map EIGRP-TO-OSPF` (without `subnets`).
- *Symptoms:* R1 loses every redistributed subnet; IOS 15.9 also prints a warning "Only classful networks will be redistributed".
- *Diagnose:* `show ip ospf database external` — no Type 5 LSAs for 10.4.1.0/24 or 172.16.44.0/24.
- *Fix:* re-add `subnets`.

**Fault C — AD-induced hairpin**

- *Break it:* on R3 `router ospf 1` → `no distance ospf external 171`.
- *Symptoms:* `traceroute 172.16.44.1` from R3 goes 10.255.2.1 (R1) → 10.255.1.2 (R2) → R4 instead of directly to R4. If R2 is also changed, both boundaries can point at each other through R1 for that prefix during convergence.
- *Diagnose:* `show ip route 172.16.44.0` on R3 — `Known via "ospf 1", distance 110 ... type extern 2`, tag 90.
- *Root cause:* OSPF externals (110) beat EIGRP externals (170).
- *Fix:* restore `distance ospf external 171`.

**Fault D — Tag check removed (feedback)**

- *Break it:* on R3 delete `route-map OSPF-TO-EIGRP deny 10`.
- *Symptoms:* R3 redistributes OSPF E2 routes that originally came from EIGRP (tag 90) back into EIGRP whenever they win in its RIB (for example while Fault C is also present); R4's topology table shows extra external paths with tag 110 for its own partner prefix.
- *Diagnose:* `show ip eigrp topology 172.16.44.0/24` on R4 — paths with external protocol OSPF; `show route-map OSPF-TO-EIGRP` counters.
- *Fix:* restore the deny sequence.

## 12. Final Solution

R2 and R3 redistribute mutually with seed metrics, tagging OSPF-originated
routes 110 and EIGRP-originated routes 90 and refusing to re-import routes
carrying the opposite tag. `distance ospf external 171` on both boundary routers
makes them prefer EIGRP externals over OSPF externals, eliminating the hairpin
for the partner route. Configs: [R1](configs/final/R1.cfg) ·
[R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) · [R4](configs/final/R4.cfg).

## 13. Lessons Learned

- Redistribution only moves what is in the RIB; seed metrics are mandatory into EIGRP.
- With more than one redistribution point, always tag and filter — AD alone is not a loop-prevention design.
- EIGRP external AD 170 vs OSPF 110 is the classic trap; adjust AD on the boundary routers only.
- Document the tag scheme centrally; it becomes part of the network's routing policy.
- The long-term goal of a migration is to remove redistribution, not to perfect it.

> **ملاحظة:** الوسوم (tags) تمنع عودة المسار إلى مجاله الأصلي، أما مشكلة الـ AD فتُحل بتعديل `distance` على راوترات الحدود فقط.

## 14. Cleanup and Reset

1. Undo the faults: restore the `metric` and `subnets` keywords, `distance ospf external 171` and `route-map OSPF-TO-EIGRP deny 10` on R2 and R3.
2. To remove redistribution only: on R2 and R3 `router ospf 1` → `no redistribute eigrp 100` and `no distance ospf external 171`; `router eigrp 100` → `no redistribute ospf 1`; `no route-map EIGRP-TO-OSPF` and `no route-map OSPF-TO-EIGRP`. On R4 `no ip route 172.16.44.0 255.255.255.0 Null0`.
3. Full reset: `write erase` and `reload` without saving on R1–R4.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/06-route-redistribution/labs/encor-lab-06-01-ospf-eigrp-mutual-redistribution --replace`. CML: Stop → Wipe → Delete the lab.
