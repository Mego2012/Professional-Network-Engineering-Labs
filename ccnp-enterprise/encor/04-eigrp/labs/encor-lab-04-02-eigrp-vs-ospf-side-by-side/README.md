# Lab 04-02 — EIGRP and OSPF Side by Side: Distance Vector vs Link State on One Topology

**Scope:** Exam — ENCOR 350-401 v1.2 (3.2.a compare routing concepts of EIGRP and OSPF).

| Item | Value |
|---|---|
| Lab ID | `encor-lab-04-02-eigrp-vs-ospf-side-by-side` |
| Track / Module | CCNP ENCOR — [04 EIGRP](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 90 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9 (CML reference image; CML-Free uses IOL-XE). 4 nodes — fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 3.2.a; ENARSI 300-410 v1.1 — 1.1, 1.9.c, 1.9.e, 1.9.f |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Run EIGRP (classic mode) and OSPF on identical links and explain why only one of them fills the routing table (administrative distance).
- Compare what each protocol knows: EIGRP topology table (neighbours' reported distances) versus OSPF LSDB (the whole area graph).
- Calculate an EIGRP classic composite metric and an OSPF cost for the same path and explain why they pick different "best" paths.
- Identify successor, feasible distance, reported distance and feasible successor, and compare unequal-cost (`variance`) with OSPF equal-cost load balancing.
- Measure and explain failover: EIGRP feasible successor (no queries) versus OSPF SPF recalculation.

## 2. Scenario

The network team must choose one IGP for a merger. One camp says "EIGRP converges faster", the other "OSPF scales and is a standard".
You are asked to settle the argument with evidence from a pilot: four routers, both protocols running at once, a primary path via R2 and
a secondary via R3 whose links have higher latency (delay), and a written comparison that the architects can use.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | HQ, measurement point | IOSv 15.9(3)M | 1 |
| R2 | Primary transit | IOSv 15.9(3)M | 1 |
| R3 | Secondary transit (delay 20 = 200 µs on the R1–R3 link) | IOSv 15.9(3)M | 1 |
| R4 | Branch | IOSv 15.9(3)M | 1 |

## 4. Topology

```mermaid
flowchart LR
    R1["R1<br/>Lo1 10.1.10.0/24"] -- "Gi0/1 — Gi0/1<br/>10.255.12.0/30" --- R2["R2"]
    R1 -- "Gi0/2 — Gi0/1<br/>10.255.13.0/30<br/>delay 20 (200 µs)" --- R3["R3"]
    R2 -- "Gi0/2 — Gi0/1<br/>10.255.24.0/30" --- R4["R4<br/>Lo1 10.4.10.0/24"]
    R3 -- "Gi0/2 — Gi0/2<br/>10.255.34.0/30" --- R4
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Lo0 / Lo1 | 10.0.0.1/32, 10.1.10.1/24 | Router ID / HQ users |
| R1 | Gi0/1 / Gi0/2 | 10.255.12.1/30, 10.255.13.1/30 | To R2 / to R3 (delay 20) |
| R2 | Lo0 / Gi0/1 / Gi0/2 | 10.0.0.2/32, 10.255.12.2/30, 10.255.24.1/30 | |
| R3 | Lo0 / Gi0/1 / Gi0/2 | 10.0.0.3/32, 10.255.13.2/30 (delay 20), 10.255.34.1/30 | |
| R4 | Lo0 / Lo1 | 10.0.0.4/32, 10.4.10.1/24 | Router ID / branch users |
| R4 | Gi0/1 / Gi0/2 | 10.255.24.2/30, 10.255.34.2/30 | |

## 6. VLAN Table

Not applicable — routed links only; user LANs are simulated with Loopback1.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/final/R3.cfg](configs/final/R3.cfg) |
| R4 | [configs/final/R4.cfg](configs/final/R4.cfg) |

## 8. Implementation Steps

**Task 1 — Addressing, delay and timestamps**

Configure the addressing table, `service timestamps debug datetime msec` on all routers, and `delay 20` on R1 Gi0/2 and R3 Gi0/1
(`delay` is in tens of microseconds; it changes only the EIGRP metric, not the real latency).

**Task 2 — Run both protocols (all routers)**

```text
router eigrp 100
 eigrp router-id 10.0.0.1
 network 10.0.0.1 0.0.0.0
 network 10.1.10.0 0.0.0.255
 network 10.255.12.0 0.0.0.3
 network 10.255.13.0 0.0.0.3
 no auto-summary
router ospf 1
 router-id 10.0.0.1
 auto-cost reference-bandwidth 10000
 network 10.0.0.1 0.0.0.0 area 0
 network 10.1.10.0 0.0.0.255 area 0
 network 10.255.12.0 0.0.0.3 area 0
 network 10.255.13.0 0.0.0.3 area 0
```

Adapt the network statements on R2–R4. Set `ip ospf network point-to-point` on all links and loopbacks.

**Task 3 — Who wins the RIB?**

On R1 `show ip route 10.4.10.0`. Only EIGRP (`D`, AD 90) is installed; OSPF (AD 110) has a valid path but loses on administrative distance.
Prove OSPF's route exists: `show ip ospf database router 10.0.0.4` and `show ip route ospf` (empty). Then temporarily on R1:

```text
router eigrp 100
 distance eigrp 120 170
```

Now `show ip route 10.4.10.0` shows `O … [110/21]` with **two** next hops. Remove the `distance` command afterwards.

**Task 4 — What each protocol knows**

| Question | EIGRP evidence | OSPF evidence |
|---|---|---|
| Does R1 know the link R2–R4 exists as a link? | `show ip eigrp topology 10.255.24.0/30` — only a prefix with a distance reported by R2 | `show ip ospf database router 10.0.0.2` — a link object from R2 to R4 |
| What does R1 know about R3's view? | Reported distance from R3 in `show ip eigrp topology 10.4.10.0/24` | Full router LSA of R3 |
| What triggers an update? | Changes only, sent to neighbours (partial, bounded) | LSA flooded to every router in the area, then SPF |

Write one sentence per row: "EIGRP knows distances from neighbours; OSPF knows the map".

**Task 5 — Calculate the metrics for 10.4.10.0/24**

EIGRP classic (K1 = K3 = 1): `metric = 256 × (10^7 / min_bandwidth_kbps + sum_delay_tens_of_µs)`. All links are 1 Gb/s → bandwidth term 10. Loopback delay is 500 (5000 µs).

| Path | Sum of delay (tens of µs) | EIGRP metric | OSPF cost (ref 10 Gb/s) |
|---|---|---|---|
| R2's reported distance (R2 Gi0/2 + R4 Lo1) | 1 + 500 = 501 | 256 × 511 = 130,816 | 10 + 1 = 11 |
| R3's reported distance (R3 Gi0/2 + R4 Lo1) | 1 + 500 = 501 | 130,816 | 11 |
| R1 via R2 (feasible distance) | 1 + 1 + 500 = 502 | 256 × 512 = 131,072 | 21 |
| R1 via R3 | 20 + 1 + 500 = 521 | 256 × 531 = 135,936 | 21 |

Conclusions to verify: EIGRP prefers R2 (delay counts), OSPF sees two equal paths (cost depends on bandwidth only). R3's reported distance (130,816) is lower than the
feasible distance (131,072), so R3 is a **feasible successor**.

**Task 6 — Load balancing**

On R1 EIGRP has `variance 2` (in the final config). 135,936 < 2 × 131,072, and R3 is a feasible successor, so both paths are installed with **unequal**
traffic share counts. Compare with Task 3: OSPF only installs equal-cost paths (up to `maximum-paths`). Check `show ip route 10.4.10.0` for the traffic share counts.

**Task 7 — Measure failover**

1. Remove `variance 2` (so R3 is a backup only). On R1: `debug eigrp fsm`, then `interface Gi0/1` → `shutdown`. Note the timestamps: the route switches to the
   feasible successor locally, with no query (`DUAL: Find FS … FS is …`). `no shutdown`, `undebug all`.
2. Repeat with OSPF in the RIB (`distance eigrp 120 170`): `debug ip ospf spf statistic`, shut Gi0/1, and read the SPF run times and the time between the
   interface event and the new route. Remove the distance change.
3. Remove the feasible successor (on R1 `interface Gi0/2` → `delay 2000`), clear the EIGRP neighbours and repeat step 1: now R1 must send **queries**
   (`debug eigrp packets query reply`) and goes Active before it finds a path. Restore `delay 20`.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip route 10.4.10.0` | R1 | `D [90/131072]` via R2, plus via R3 with variance; traffic share counts |
| `show ip eigrp topology 10.4.10.0/24` | R1 | FD 131072, successor R2 (RD 130816), FS R3 (RD 130816) |
| `show ip eigrp topology all-links` | R1 | Paths that are not feasible successors also appear here |
| `show ip ospf database` | R1 | One router LSA per router — the whole area map |
| `show ip route ospf` (with `distance eigrp 120 170`) | R1 | `O 10.4.10.0/24 [110/21]` with two equal next hops |
| `show ip protocols` | R1 | Both protocols, EIGRP K-values and variance, OSPF reference bandwidth, administrative distances |
| `debug eigrp fsm` / `debug ip ospf spf statistic` | R1 | Failover mechanics and timing |

## 10. Expected Output

Representative output:

```text
R1# show ip eigrp topology 10.4.10.0/24
EIGRP-IPv4 Topology Entry for AS(100)/ID(10.0.0.1) for 10.4.10.0/24
  State is Passive, Query origin flag is 1, 2 Successor(s), FD is 131072
  Descriptor Blocks:
  10.255.12.2 (GigabitEthernet0/1), from 10.255.12.2, Send flag is 0x0
      Composite metric is (131072/130816), route is Internal
      Vector metric:
        Minimum bandwidth is 1000000 Kbit
        Total delay is 5020 microseconds
  10.255.13.2 (GigabitEthernet0/2), from 10.255.13.2, Send flag is 0x0
      Composite metric is (135936/130816), route is Internal
      Vector metric:
        Minimum bandwidth is 1000000 Kbit
        Total delay is 5210 microseconds
```

```text
R1# show ip route 10.4.10.0
Routing entry for 10.4.10.0/24
  Known via "eigrp 100", distance 90, metric 131072, type internal
  Routing Descriptor Blocks:
  * 10.255.12.2, from 10.255.12.2, 00:02:11 ago, via GigabitEthernet0/1
      Route metric is 131072, traffic share count is 240
    10.255.13.2, from 10.255.13.2, 00:02:11 ago, via GigabitEthernet0/2
      Route metric is 135936, traffic share count is 231
```

```text
R1# debug eigrp fsm          <- Task 7 step 1, Gi0/1 shut
*Dec 23 09:14:02.117: DUAL: Find FS for dest 10.4.10.0/24. FD is 131072, RD is 131072
*Dec 23 09:14:02.117: DUAL:    10.255.13.2 metric 135936/130816 found Dmin is 135936
*Dec 23 09:14:02.118: DUAL: RT installed 10.4.10.0/24 via 10.255.13.2
```

## 11. Troubleshooting Scenarios

**Fault A — "OSPF does not work"**

- *Break it:* nothing — ask a colleague to check why `show ip route ospf` is empty.
- *Diagnose:* `show ip ospf neighbor` is FULL and the LSDB is complete; `show ip route 10.4.10.0` shows EIGRP with AD 90. Not a fault: AD decides between protocols.
- *Lesson:* use `show ip ospf rib` (where supported) or change AD temporarily to inspect a losing protocol.

**Fault B — Variance has no effect**

- *Break it:* on R1 set `delay 2000` on Gi0/2.
- *Symptoms:* even with `variance 2`, only R2's path is installed.
- *Diagnose:* `show ip eigrp topology 10.4.10.0/24` — R3's metric exceeds 2 × FD; and if R3's RD were ≥ FD it would not be a feasible successor at all (`show ip eigrp topology all-links`).
- *Fix:* restore `delay 20`. Variance only installs feasible successors within the multiplier.

**Fault C — K-value mismatch**

- *Break it:* on R2 `router eigrp 100` → `metric weights 0 1 0 1 1 0`.
- *Symptoms:* R1–R2 and R2–R4 EIGRP neighbours drop; logs `%DUAL-5-NBRCHANGE … K-value mismatch`. OSPF keeps working.
- *Fix:* `no metric weights` (default 0 1 0 1 0 0).

## 12. Final Solution

Both protocols run on all four routers; EIGRP (AD 90) populates the RIB, prefers R2 because of the delay difference and load-shares unequally with
`variance 2` over the feasible successor R3; OSPF sees two equal-cost paths. See the comparison table you built in Tasks 4–7.
Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) · [R4](configs/final/R4.cfg).

## 13. Lessons Learned

| Topic | EIGRP | OSPF |
|---|---|---|
| Algorithm | Advanced distance vector, DUAL | Link state, Dijkstra SPF per area |
| What a router knows | Neighbours' reported distances | Full map of its area(s) |
| Metric | Bandwidth + delay (K-values), 32-bit classic / 64-bit wide | Cost = reference bandwidth / interface bandwidth |
| Load balancing | Equal and unequal cost (`variance`) | Equal cost only |
| Failover | Instant with a feasible successor; queries otherwise | SPF run after LSA flooding |
| Hierarchy | None built in; summarization and stubs limit queries | Areas and area types limit flooding |
| AD | 90 internal, 170 external | 110 |

> **ملاحظة:** وجود بروتوكولين على نفس الروابط لا يعني أن كليهما يضع مساراته في جدول التوجيه؛ المسافة الإدارية AD هي التي تحسم، والبروتوكول الخاسر يبقى يحسب مساراته في قاعدة بياناته فقط.

## 14. Cleanup and Reset

1. Remove temporary changes: `no distance eigrp 120 170`, restore `delay 20` on R1 Gi0/2, `no metric weights` on R2, `no shutdown` on any interface shut in Task 7, `undebug all`.
2. To remove the protocols: `no router eigrp 100` and `no router ospf 1` on all routers.
3. Full reset: `write erase` and `reload` without saving on R1–R4.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/04-eigrp/labs/encor-lab-04-02-eigrp-vs-ospf-side-by-side --replace`. CML: Stop → Wipe → Delete the lab.
