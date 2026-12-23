# Lab 05-03 — Two-Point Mutual Redistribution Fault Hunt: Administrative Distance, Tags and Feedback Prevention

**Scope:** Exam — ENARSI 300-410 v1.1 (1.1 administrative distance, 1.2 route maps, 1.3 loop prevention, 1.4 redistribution).

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-05-03-two-point-redistribution-ad-tag-fault-hunt` |
| Track / Module | CCNP ENARSI — [05 Route Redistribution](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Expert |
| Estimated time | 150 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Catalyst 8000V IOS XE 17.9+ (CML reference image, ~4 GB RAM each; CML-Free uses IOL-XE). 4 nodes — fits CML-Free |
| Exam mapping | ENARSI 300-410 v1.1 — 1.1, 1.2, 1.3, 1.4 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

Prerequisites: [05-01](../enarsi-lab-05-01-mutual-redistribution/README.md) and [05-02](../enarsi-lab-05-02-dual-stack-redistribution-fault-hunt/README.md).

## 1. Objective

- Predict, for every prefix, which protocol and next hop each boundary router should use, from AD and metric rules.
- Troubleshoot suboptimal routing caused by administrative distance at two-point mutual redistribution.
- Troubleshoot route feedback with tags set at redistribution and tag filters inbound and at redistribution.
- Troubleshoot redistribution of static sources and seed metrics.

## 2. Scenario

The OSPF HQ network (R1) and the EIGRP plant network (R4) are joined at two boundary routers for redundancy. The design:

| # | Mechanism | Where |
|---|---|---|
| D1 | EIGRP → OSPF sets tag 90; OSPF → EIGRP sets tag 110 and the seed metric | R2, R3: `EIGRP-TO-OSPF`, `OSPF-TO-EIGRP` |
| D2 | Never redistribute a route back into the domain it came from (deny tag 110 into OSPF, deny tag 90 into EIGRP) | Same route maps, sequence 10 |
| D3 | Never install an EIGRP copy of an OSPF-origin route (deny tag 110 inbound in EIGRP) | R2, R3: `distribute-list route-map BLOCK-OSPF-ORIGIN in` |
| D4 | EIGRP externals (AD 170) must beat OSPF copies of themselves (AD 110 by default) | R2, R3: `distance ospf external 175` |
| D5 | Each domain redistributes one static: 172.16.11.0/24 (R1 into OSPF), 172.16.44.0/24 (R4 into EIGRP) | Prefix lists + route maps |

Symptoms: 172.16.44.0/24 is unknown everywhere, the plant reaches HQ only through R2, `traceroute` from R3 to 172.16.11.1 goes through the plant, and once the plant
static appears, R2 reaches it through HQ and R3.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | OSPF HQ | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |
| R2, R3 | Boundary routers | Catalyst 8000V 17.9+ (or IOL-XE) | 2 |
| R4 | EIGRP plant | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |

## 4. Topology

```mermaid
flowchart TB
    R1["R1 HQ (OSPF area 0)<br/>Lo1 10.10.1.0/24<br/>static 172.16.11.0/24 → OSPF E2"]
    R2["R2 boundary A<br/>OSPF ⇄ EIGRP"]
    R3["R3 boundary B<br/>OSPF ⇄ EIGRP"]
    R4["R4 plant (EIGRP AS 100)<br/>10.40.1.0/24, 10.40.2.0/24<br/>static 172.16.44.0/24 → EIGRP external"]
    R1 -- "Gi1 — Gi1<br/>10.255.12.0/30" --- R2
    R1 -- "Gi2 — Gi1<br/>10.255.13.0/30" --- R3
    R2 -- "Gi2 — Gi1<br/>10.255.24.0/30" --- R4
    R3 -- "Gi2 — Gi2<br/>10.255.34.0/30" --- R4
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Domain |
|---|---|---|---|
| R1 | Lo0 / Lo1 / Gi1 / Gi2 | 10.0.0.1/32, 10.10.1.1/24, 10.255.12.1/30, 10.255.13.1/30 | OSPF |
| R2 | Lo0 / Gi1 / Gi2 | 10.0.0.2/32 (OSPF), 10.255.12.2/30 (OSPF), 10.255.24.1/30 (EIGRP) | both |
| R3 | Lo0 / Gi1 / Gi2 | 10.0.0.3/32 (OSPF), 10.255.13.2/30 (OSPF), 10.255.34.1/30 (EIGRP) | both |
| R4 | Lo0 / Lo1 / Lo2 / Gi1 / Gi2 | 10.0.0.4/32, 10.40.1.1/24, 10.40.2.1/24, 10.255.24.2/30, 10.255.34.2/30 | EIGRP |

## 6. VLAN Table

Not applicable — routed links only.

## 7. Configuration Files

| Device | Start state (faulty) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) (no faults) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/initial/R3.cfg](configs/initial/R3.cfg) | [configs/final/R3.cfg](configs/final/R3.cfg) |
| R4 | [configs/initial/R4.cfg](configs/initial/R4.cfg) | [configs/final/R4.cfg](configs/final/R4.cfg) |

## 8. Implementation Steps

**Task 1 — Predict.** Before loading the configs, fill this table for the *final* design: for 10.10.1.0/24, 172.16.11.0/24, 10.40.1.0/24 and 172.16.44.0/24, which code (`O`, `O E2`, `D`, `D EX`), AD
and next hop should R2 and R3 install? Use D1–D4. (Answer in section 10.)

**Task 2 — Baseline.** Load the initial configs. On every router `show ip route | begin Gateway`, on R2/R3 `show ip protocols` (note the distances section) and `show route-map`.

**Task 3 — The plant static (D5).** 172.16.44.0/24 is in R4's RIB (`S … Null0`) but not in `show eigrp address-family ipv4 topology`. `show route-map STATIC-TO-EIGRP` matches prefix list PLANT-STATIC; `show ip prefix-list detail PLANT-STATIC`
→ `172.16.44.0/22` with 0 hits — the length must match exactly. Fix to /24 and verify `D EX 172.16.44.0/24` on R2 and R3.

**Task 4 — Administrative distance (D4).**

1. Now look at 172.16.44.0/24 on R2: `show ip route 172.16.44.0` → `O E2 … tag 90` via R1. R3 redistributed the EIGRP external into OSPF; R2 learns it back through OSPF with AD 110, lower than EIGRP external 170, and prefers the long path R2 → R1 → R3 → R4.
2. `show ip protocols | section ospf` on R2 shows no distance change; on R3 `Distance: (default is 110) … external 175`. Add `distance ospf external 175` under R2's OSPF process.
3. `clear ip route 172.16.44.0` on R2 and confirm `D EX 172.16.44.0/24 [170/…] via 10.255.24.2`. Why does R3 not show the problem? (Its distance was already raised.)
4. Explain why `distance ospf external 175` does not make R2 prefer an EIGRP copy of HQ's 172.16.11.0/24 (AD 170 < 175): D3 keeps routes tagged 110 out of the EIGRP RIB — next task shows what happens when the tag is missing.

**Task 5 — Route feedback via a missing tag (D1–D3).**

1. On R3 `show ip route 172.16.11.0` → `D EX … via 10.255.34.2` (through the plant), tag 0. `traceroute 172.16.11.1` from R3 goes R4 → R2 → R1.
2. `show eigrp address-family ipv4 topology 172.16.11.0/24` on R3: external data shows originating router 10.0.0.2 and **administrator tag 0**. R3's inbound filter denies only tag 110.
3. On R2 `show route-map OSPF-TO-EIGRP`: sequence 20 sets no tag. Add `set tag 110`.
4. Look for the feedback this caused: on R1 `show ip ospf database external 172.16.11.0` — while the fault was present R3 also originated a type-5 LSA for 172.16.11.0/24 (tag 90), re-injecting HQ's own route into HQ. It ages out (`MaxAge`) after the fix.
5. Verify R3: `O E2 172.16.11.0/24 [175/20] via 10.255.13.1`.

**Task 6 — Lost redundancy (D1).** On R4 `show eigrp address-family ipv4 topology 10.10.1.0/24` — one successor (via R2) and no feasible successor. On R3 `show route-map OSPF-TO-EIGRP` has no hits and the `redistribute ospf 1` line has no metric.
Add `metric 1000000 10 255 1 1500`. R4 now shows two equal-cost successors (`show ip route 10.10.1.0` lists both next hops).

**Task 7 — Failure test.** Shut R2 Gi2. Everything must still be reachable through R3 within seconds; `no shutdown` and confirm the original paths return. Repeat with R3 Gi2.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip route 172.16.44.0` | R2, R3 | `D EX` via R4, AD 170 |
| `show ip route 172.16.11.0` | R2, R3 | `O E2` via R1, AD 175 |
| `show ip protocols \| include Distance\|external` | R2, R3 | OSPF external distance 175 |
| `show route-map OSPF-TO-EIGRP` / `EIGRP-TO-OSPF` | R2, R3 | Deny sequences with hits, tags set in the permit sequences |
| `show eigrp address-family ipv4 topology 172.16.11.0/24` | R4 | Two successors, administrator tag 110 |
| `show ip ospf database external` | R1 | Type-5 LSAs for the plant tagged 90 from both 10.0.0.2 and 10.0.0.3; none for 172.16.11.0/24 except R1's own |
| `traceroute 172.16.44.1` | R1 | Two hops (R2 or R3, then R4) |

## 10. Expected Output

Answer to Task 1 (final state, R2; R3 is symmetrical):

| Prefix | R2 installs | Why |
|---|---|---|
| 10.10.1.0/24 | `O [110/2]` via R1 | OSPF internal 110 beats nothing else — the EIGRP copy (tag 110) is filtered inbound |
| 172.16.11.0/24 | `O E2 [175/20]` via R1 | EIGRP copy filtered (tag 110); OSPF external distance raised |
| 10.40.1.0/24 | `D [90/…]` via R4 | EIGRP internal 90 beats the OSPF E2 copy from R3 (175) |
| 172.16.44.0/24 | `D EX [170/…]` via R4 | 170 < 175 |

```text
R2# show ip route 172.16.44.0
Routing entry for 172.16.44.0/24
  Known via "eigrp 100", distance 170, metric 15360, type external
  Redistributing via ospf 1, eigrp 100
  Advertised by ospf 1 subnets route-map EIGRP-TO-OSPF
  Last update from 10.255.24.2 on GigabitEthernet2, 00:04:20 ago
```

```text
R2# show route-map EIGRP-TO-OSPF
route-map EIGRP-TO-OSPF, deny, sequence 10
  Match clauses:
    tag 110
  Set clauses:
  Policy routing matches: 0 packets, 0 bytes
route-map EIGRP-TO-OSPF, permit, sequence 20
  Match clauses:
  Set clauses:
    tag 90
  Policy routing matches: 0 packets, 0 bytes
```

## 11. Troubleshooting Scenarios

Answer key:

| # | Device | Symptom | Root cause | Fix |
|---|---|---|---|---|
| 1 | R4 | 172.16.44.0/24 nowhere | `PLANT-STATIC` permits 172.16.44.0/22 (exact length) | `ip prefix-list PLANT-STATIC seq 5 permit 172.16.44.0/24` |
| 2 | R2 | R2 reaches 172.16.44.0/24 through HQ and R3 | OSPF external AD 110 < EIGRP external 170 | `distance ospf external 175` |
| 3 | R2 | R3 routes HQ's static through the plant; feedback LSA from R3 | `OSPF-TO-EIGRP` permit sequence sets no tag, so R3's tag-110 filters do not recognise the route | `set tag 110` in sequence 20 |
| 4 | R3 | Plant reaches HQ only via R2 | `redistribute ospf 1` without seed metric | Add `metric 1000000 10 255 1 1500` |

Fault 2 is visible only after fault 1 is fixed — a realistic reminder that fixing one fault often reveals the next.

**Extra scenario — distance by source.** Replace `distance ospf external 175` on R2 with `distance 175 10.0.0.3 0.0.0.0 PLANT-EXT` (a standard ACL named PLANT-EXT permitting 172.16.44.0). Discuss why per-source distance is more precise but harder to maintain than a protocol-wide external distance.

## 12. Final Solution

Tag 90/110 set at every redistribution point, denied at the opposite redistribution and filtered inbound in EIGRP; OSPF external distance 175 at both boundaries; seed metric at both; exact-length prefix lists for statics.
Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) · [R4](configs/final/R4.cfg).

## 13. Lessons Learned

- At two-point mutual redistribution, every redistributed route is learned back by the other boundary router; AD decides whether the router keeps the short or the long path.
- Tags only help if every redistribution point sets them; one missing `set tag` defeats every filter downstream.
- Raising one protocol's external distance can create the opposite problem; combine it with tag filters.
- Prefix lists match exact lengths unless `ge`/`le` is given; static sources need a route map or metric like any other source.
- Always test failure of each boundary link: redundancy that has never been tested is not redundancy.

> **ملاحظة:** عند إعادة التوزيع المتبادلة في نقطتين يجب استخدام الـ Tags في كل نقطة مع فلترة عكسية، وضبط المسافة الإدارية حتى لا يفضّل الراوتر المسار الطويل.

## 14. Cleanup and Reset

1. `no shutdown` any interface shut in Task 7.
2. On R2 and R3 remove redistribution first (`no redistribute …` in both protocols), then the distribute list, `distance ospf external`, and the route maps.
3. Remove the routing processes, statics, prefix lists and route maps on all routers.
4. To repeat the hunt: `write erase`, `reload` without saving and paste the `configs/initial` files. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/enarsi/05-route-redistribution/labs/enarsi-lab-05-03-two-point-redistribution-ad-tag-fault-hunt --replace`. CML: Stop → Wipe → Delete the lab.
