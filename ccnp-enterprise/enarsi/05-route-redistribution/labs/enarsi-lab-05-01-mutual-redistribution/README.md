# Lab 05-01 — Mutual Redistribution OSPF / EIGRP / BGP with Tags and AD Tuning

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-05-01-mutual-redistribution` |
| Track / Module | CCNP ENARSI — [05 Route Redistribution](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Expert |
| Estimated time | 150 minutes |
| Platforms | GNS3, EVE-NG, CML (IOSv 15.9(3)M) |
| Requirements | IOSv 15.9(3)M (CML reference image; CML-Free uses IOL-XE). 5 nodes — fits CML-Free |
| Exam mapping | ENARSI 300-410 v1.1 — 1.1, 1.2, 1.3, 1.4 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

**Scope:** Exam — ENARSI 300-410 v1.1 (1.4 redistribution)

## 1. Objective

- Configure two-way OSPF ⇄ EIGRP redistribution at two boundary routers with correct seed metrics.
- Observe the suboptimal path and feedback loop that appear with naive redistribution.
- Remove them with route tags, tag-based inbound filters and `distance ospf external`.
- Redistribute a filtered eBGP prefix into OSPF as E1 with a tag and carry it into EIGRP.
- Explain every route on R2 by source, AD, metric and tag.

## 2. Scenario

After acquiring a company that runs EIGRP, the enterprise (OSPF) connected the two
networks through two routers for redundancy. Within a day the help desk reported
intermittent reachability to the acquired company's legacy block 10.44.0.0/16 and
slow access because traffic was crossing the OSPF core unnecessarily. In addition,
the partner network 198.51.100.0/24 (AS 65100), learned by R1 via eBGP, must be
reachable from both domains. Design rules:

- Every prefix must be reachable from every router through its *native* domain.
- No routing loops or route flapping after link failures.
- Only the partner prefix may enter from BGP; only 10.0.0.0/8 may be sent to the partner.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | OSPF core, eBGP edge | IOSv 15.9(3)M | 1 |
| R2, R3 | Boundary routers OSPF ⇄ EIGRP | IOSv 15.9(3)M | 2 |
| R4 | EIGRP router (acquired company) | IOSv 15.9(3)M | 1 |
| R5 | Partner, AS 65100 | IOSv 15.9(3)M | 1 |

## 4. Topology

```mermaid
flowchart LR
    R5["R5 AS 65100<br/>198.51.100.0/24"] -- "Gi0/0 203.0.113.0/30 Gi0/2<br/>eBGP" --- R1["R1 OSPF + BGP 65001<br/>Lo1 10.1.1.0/24"]
    R1 -- "Gi0/0 10.255.12.0/30 Gi0/0<br/>OSPF" --- R2["R2 boundary"]
    R1 -- "Gi0/1 10.255.13.0/30 Gi0/0<br/>OSPF" --- R3["R3 boundary"]
    R2 -- "Gi0/1 10.255.24.0/30 Gi0/0<br/>EIGRP 100" --- R4["R4 EIGRP<br/>10.4.1.0/24, 10.4.2.0/24<br/>D EX 10.44.0.0/16"]
    R3 -- "Gi0/1 10.255.34.0/30 Gi0/1<br/>EIGRP 100" --- R4
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Domain |
|---|---|---|---|
| R1 | Lo0 / Lo1 | 10.0.0.1/32, 10.1.1.1/24 | OSPF area 0 |
| R1 | Gi0/0 | 10.255.12.1/30 | OSPF |
| R1 | Gi0/1 | 10.255.13.1/30 | OSPF |
| R1 | Gi0/2 | 203.0.113.1/30 | eBGP |
| R2 | Lo0 | 10.0.0.2/32 | OSPF |
| R2 | Gi0/0 | 10.255.12.2/30 | OSPF |
| R2 | Gi0/1 | 10.255.24.1/30 | EIGRP |
| R3 | Lo0 | 10.0.0.3/32 | OSPF |
| R3 | Gi0/0 | 10.255.13.2/30 | OSPF |
| R3 | Gi0/1 | 10.255.34.1/30 | EIGRP |
| R4 | Lo0 / Lo1 / Lo2 | 10.0.0.4/32, 10.4.1.1/24, 10.4.2.1/24 | EIGRP internal |
| R4 | Lo44 | 10.44.0.1/16 | Redistributed connected → EIGRP external |
| R4 | Gi0/0 / Gi0/1 | 10.255.24.2/30, 10.255.34.2/30 | EIGRP |
| R5 | Lo1 | 198.51.100.1/24 | BGP AS 65100 |
| R5 | Gi0/0 | 203.0.113.2/30 | eBGP |

| Tag | Meaning | Set by |
|---|---|---|
| 90 | Originated in EIGRP, now in OSPF | R2/R3 EIGRP → OSPF |
| 110 | Originated in OSPF (or BGP via OSPF), now in EIGRP | R2/R3 OSPF → EIGRP |
| 200 | Originated in BGP, now in OSPF | R1 BGP → OSPF |

## 6. VLAN Table

Not applicable — routed links only.

## 7. Configuration Files

| Device | Final |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/final/R3.cfg](configs/final/R3.cfg) |
| R4 | [configs/final/R4.cfg](configs/final/R4.cfg) |
| R5 | [configs/final/R5.cfg](configs/final/R5.cfg) |

Metadata: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Build each domain alone.** OSPF on R1/R2/R3 (area 0), EIGRP 100 on
R2/R3/R4, R4 redistributes only Lo44 (`route-map CONN-TO-EIGRP`). Verify R2 sees
`D EX 10.44.0.0/16 [170/...]`.

**Task 2 — Naive mutual redistribution (to observe the problem).** On R2 and R3:

```text
router ospf 1
 redistribute eigrp 100 subnets
router eigrp 100
 redistribute ospf 1 metric 1000000 10 255 1 1500
```

Now on R2: `show ip route 10.44.0.0`. Expect `O E2 [110/20] via 10.255.12.1` —
traffic to R4's block goes R2 → R1 → R3 → R4. Shut R3 Gi0/1 and watch R2/R3 point
at each other until the stale E2 ages out; `debug ip routing` shows add/delete churn.

**Task 3 — Tags on both redistributions.** Apply `EIGRP-TO-OSPF` (deny tag 110,
set tag 90) and `OSPF-TO-EIGRP` (deny tag 90, set tag 110) on R2 and R3. This stops
routes from returning to the domain they came from.

**Task 4 — Prefer native paths.**

```text
router ospf 1
 distance ospf external 175
router eigrp 100
 distribute-list route-map BLOCK-OSPF-ORIGIN in
```

AD 175 makes R2 prefer the EIGRP external 10.44.0.0/16 (170) over the OSPF E2
copy injected by R3. The inbound distribute-list stops R2 from installing an
OSPF-origin prefix (tag 110) learned via R4 from R3, so OSPF and BGP-origin routes
are always reached through OSPF.

**Task 5 — BGP into OSPF (R1).** eBGP to R5 with inbound prefix-list PARTNER and
outbound ENTERPRISE; `redistribute bgp 65001 subnets route-map BGP-TO-OSPF` sets
metric 20, type E1, tag 200. The route reaches EIGRP through R2/R3 with tag 110.

## 9. Verification

| Command | Device | Expected |
|---|---|---|
| `show ip route 10.44.0.0` | R2 | `D EX [170/...] via 10.255.24.2`, not O E2 |
| `show ip route 10.4.1.0` | R1 | `O E2 [110/20]`, Tag 90, two equal paths via R2 and R3 |
| `show ip route 10.1.1.0` | R4 | `D EX [170/...]`, two paths, tag 110 visible in `show ip eigrp topology 10.1.1.0/24` |
| `show ip route 198.51.100.0` | R2 | `O E1 [175/...]` Tag 200 |
| `show ip eigrp topology 198.51.100.0/24` | R4 | External protocol OSPF, Administrator tag 110 |
| `show ip eigrp topology 10.1.1.0/24` | R2 | Not present (filtered inbound by tag) — R2 reaches it through OSPF |
| `show route-map EIGRP-TO-OSPF` | R2 | Matches in seq 20, none in seq 10 in steady state |
| `traceroute 10.44.0.1` | R1 | Two hops via R2 or R3 — no loop |
| `traceroute 198.51.100.1 source Lo1` | R4 | R4 → R2/R3 → R1 → R5 |

## 10. Expected Output

```text
R2# show ip route 10.44.0.0
Routing entry for 10.44.0.0/16
  Known via "eigrp 100", distance 170, metric 130816, type external
  Redistributing via ospf 1, eigrp 100
  Advertised by ospf 1 subnets route-map EIGRP-TO-OSPF
  Last update from 10.255.24.2 on GigabitEthernet0/1, 00:12:03 ago
  Routing Descriptor Blocks:
  * 10.255.24.2, from 10.255.24.2, 00:12:03 ago, via GigabitEthernet0/1
      Route metric is 130816, traffic share count is 1
```

```text
R1# show ip route 10.4.1.0
Routing entry for 10.4.1.0/24
  Known via "ospf 1", distance 110, metric 20
  Tag 90, type extern 2, forward metric 1
  Routing Descriptor Blocks:
  * 10.255.12.2, from 10.0.0.2, via GigabitEthernet0/0
      Route metric is 20, traffic share count is 1
    10.255.13.2, from 10.0.0.3, via GigabitEthernet0/1
      Route metric is 20, traffic share count is 1
```

```text
R4# show ip eigrp topology 198.51.100.0/24
EIGRP-IPv4 Topology Entry for AS(100)/ID(10.0.0.4) for 198.51.100.0/24
  State is Passive, Query origin flag is 1, 2 Successor(s), FD is 3072
  Descriptor Blocks:
  10.255.24.1 (GigabitEthernet0/0), from 10.255.24.1, Send flag is 0x0
      Composite metric is (3072/2816), route is External
      External data:
        Originating router is 10.0.0.2
        AS number of route is 1
        External protocol is OSPF, external metric is 22
        Administrator tag is 110 (0x0000006E)
```

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Command → evidence | Root cause | Fix |
|---|---|---|---|---|---|
| A | R2/R3: remove `distance ospf external 175` | R2 reaches 10.44.0.0/16 via R1 and R3 | R2 `show ip route 10.44.0.0` → `O E2 [110/20] via 10.255.12.1`; `traceroute` 4 hops | OSPF AD 110 beats EIGRP external 170 | Restore AD 175 (or match specific externals with a per-source distance) |
| B | R2: remove `route-map EIGRP-TO-OSPF` from redistribution and the inbound distribute-list | After R1 Lo1 shut/no shut, 10.1.1.0/24 flaps on R2/R3 | `debug ip routing` → repeated `RT: add 10.1.1.0/24 via 10.255.24.2, eigrp metric [170/...]` then delete; R1 LSDB shows a type-5 for its own connected prefix advertised by 10.0.0.2 | Feedback: OSPF→EIGRP at R3, EIGRP→OSPF at R2 | Restore tag deny (tag 110) and inbound filter |
| C | R2: `redistribute ospf 1 route-map OSPF-TO-EIGRP` (no metric) | R4 learns OSPF routes only via R3 | R4 `show ip eigrp topology` → only 10.255.34.1 as source | Seed metric infinite | Add `metric 1000000 10 255 1 1500` |
| D | R3: `redistribute eigrp 100 route-map EIGRP-TO-OSPF` (no `subnets`) | R1 receives no EIGRP prefixes from R3 (all of them are subnets of 10.0.0.0/8) | R1 `show ip ospf database external` → no LSAs from 10.0.0.3; IOS warns `Only classful networks will be redistributed` | `subnets` missing on IOS 15 | Add `subnets` |
| E | R1: `redistribute bgp 65001 subnets` without route-map | Works, but tag 0 and E2/metric 1 | R2 `show ip route 198.51.100.0` → `Tag 0, type extern 2` | No tag → R2/R3 cannot tell its origin | Reapply `BGP-TO-OSPF` |
| F | R1: remove `prefix-list PARTNER in` and have R5 originate 10.200.0.0/16 | Partner can inject routes into the enterprise | R4 `show ip route 10.200.0.0` present | No inbound filter on the eBGP edge | Restore prefix-list |
| G | R2: OSPF-TO-EIGRP seq 10 changed to `match tag 110` | EIGRP-origin prefixes leak back into EIGRP from R2 after a failure | `show route-map OSPF-TO-EIGRP` → seq 10 never matches; R4 `show ip eigrp topology 10.44.0.0/16 all-links` shows an extra path from 10.255.24.1 with tag 110 | Wrong tag denied — routes from EIGRP carry tag 90 in OSPF, not 110 | Deny tag 90 on OSPF→EIGRP and tag 110 on EIGRP→OSPF |

**Ticket B in detail.** Sequence without tags: R1's 10.1.1.0/24 is O at R2 and R3.
R3 redistributes it into EIGRP; R4 passes it to R2 as D EX (170) — R2 keeps O (110),
no harm yet. Now R1 Lo1 goes down: R2 loses the O route, the D EX copy from R3 is
still in its topology table and is installed, and R2 redistributes it back into
OSPF as E2. R3 also loses its O route and learns the E2 from R2 → it keeps
advertising into EIGRP. The prefix survives in a circle between R2 and R3 until
EIGRP and OSPF converge in the right order — a classic redistribution loop.

## 12. Final Solution

R2 and R3 run mutual redistribution with route maps that tag (90 / 110) and deny
returning tags, an EIGRP inbound tag filter, and `distance ospf external 175`. R1
redistributes only the partner prefix from eBGP into OSPF as E1 with tag 200 and
advertises only 10.0.0.0/8 to the partner. Configs: [R1](configs/final/R1.cfg) ·
[R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) · [R4](configs/final/R4.cfg) ·
[R5](configs/final/R5.cfg).

## 13. Lessons Learned

- Redistribution reads the RIB, so AD decides what can be redistributed.
- With two boundary routers, assume loops and suboptimal paths until tags and AD prove otherwise.
- Tag on the way in, deny the tag on the way back — and filter inbound if you also want native paths.
- EIGRP needs a seed metric; OSPF on IOS 15 needs `subnets`.
- Tag BGP-origin routes too; tags are how downstream routers understand a route's history.
- If business rules allow, one-way redistribution plus a default route is simpler than any of this.

> **ملاحظة:** إعادة التوزيع تأخذ المسارات من جدول التوجيه فقط؛ إذا فاز بروتوكول آخر بسبب المسافة الإدارية فلن يُعاد توزيع المسار.

## 14. Cleanup and Reset

1. Remove redistribution before the routing processes to avoid a burst of withdrawals: on R2 and R3 `router ospf 1` → `no redistribute eigrp 100` and `router eigrp 100` → `no redistribute ospf 1`; on R1 `no redistribute bgp 65001` and on R4 `no redistribute connected`.
2. Remove the tag route-maps and `distance ospf external` lines, then `no router ospf 1`, `no router eigrp 100`, `no router bgp <asn>`.
3. To repeat the lab: `write erase`, `reload` without saving and start again from section 8 Task 1.
4. GNS3: stop the nodes (R1–R5) and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/enarsi/05-route-redistribution/labs/enarsi-lab-05-01-mutual-redistribution --replace`. CML: Stop → Wipe → Delete the lab.
