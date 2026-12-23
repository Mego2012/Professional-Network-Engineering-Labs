# Lab 04-01 — EIGRP Named Mode: Feasible Successors, Variance, Stub and Summarization

**Scope:** Supplementary — beyond the ENCOR 350-401 v1.2 "compare EIGRP and OSPF" objective; configuration depth aligns with ENARSI 300-410 v1.1. The DUAL/feasibility analysis directly supports the ENCOR objective.

| Item | Value |
|---|---|
| Lab ID | `encor-lab-04-01-eigrp-named-mode-variance-stub` |
| Track / Module | CCNP ENCOR — [04 EIGRP](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 75 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9 (CML reference image; CML-Free uses IOL-XE). 4 nodes — fits CML-Free |
| Image | Cisco IOSv 15.9(3)M (all routers) |
| Exam mapping | ENCOR 350-401 v1.2 — Infrastructure / Layer 3: compare EIGRP and OSPF (load balancing, path selection, metrics) |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Configure EIGRP named mode (`ENTERPRISE`, AS 100) with passive interfaces by default.
- Manipulate interface delay to create a primary and a secondary path and calculate wide metrics by hand.
- Identify successor and feasible successor and prove instant failover.
- Enable unequal-cost load balancing with `variance 2`.
- Make branch router R4 a stub that advertises only connected and summary routes, summarized as 10.4.0.0/16.

## 2. Scenario

HQ router R1 reaches branch R4 over two WAN providers: a low-latency service
through R2 and a higher-latency service through R3. The business wants both
links used (more traffic on the faster one), sub-second failover without route
recomputation, and the branch must never become a transit path between the two
providers. HQ routers should see a single summary for all branch subnets.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | HQ router, variance | IOSv 15.9 | 1 |
| R2 | Provider A transit (low delay) | IOSv 15.9 | 1 |
| R3 | Provider B transit (high delay) | IOSv 15.9 | 1 |
| R4 | Branch router, EIGRP stub | IOSv 15.9 | 1 |

IOSv GigabitEthernet defaults: bandwidth 1,000,000 kbit/s, delay 10 µs.

## 4. Topology

```mermaid
flowchart LR
    LAN0["HQ LAN<br/>10.0.10.0/24"] --- R1
    R1["R1<br/>Lo0 10.0.0.1"] -- "Gi0/1 — Gi0/1<br/>10.255.1.0/30<br/>delay 10 µs" --- R2["R2<br/>Lo0 10.0.0.2"]
    R1 -- "Gi0/2 — Gi0/1<br/>10.255.2.0/30<br/>delay 30 µs both ends" --- R3["R3<br/>Lo0 10.0.0.3"]
    R2 -- "Gi0/2 — Gi0/1<br/>10.255.3.0/30" --- R4["R4 stub<br/>Lo0 10.0.0.4"]
    R3 -- "Gi0/2 — Gi0/2<br/>10.255.4.0/30" --- R4
    R4 --- LAN4["Branch LANs<br/>10.4.1.0/24 (Gi0/0)<br/>10.4.2.0/24 (Lo1)<br/>summary 10.4.0.0/16"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Notes |
|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | Router ID |
| R1 | Gi0/0 | 10.0.10.1/24 | HQ LAN, passive |
| R1 | Gi0/1 | 10.255.1.1/30 | To R2 |
| R1 | Gi0/2 | 10.255.2.1/30 | To R3, `delay 3` |
| R2 | Lo0 | 10.0.0.2/32 | Router ID |
| R2 | Gi0/1 | 10.255.1.2/30 | To R1 |
| R2 | Gi0/2 | 10.255.3.1/30 | To R4 |
| R3 | Lo0 | 10.0.0.3/32 | Router ID |
| R3 | Gi0/1 | 10.255.2.2/30 | To R1, `delay 3` |
| R3 | Gi0/2 | 10.255.4.1/30 | To R4 |
| R4 | Lo0 | 10.0.0.4/32 | Router ID |
| R4 | Gi0/0 | 10.4.1.1/24 | Branch LAN, passive |
| R4 | Lo1 | 10.4.2.1/24 | Simulated second branch LAN |
| R4 | Gi0/1 | 10.255.3.2/30 | To R2, summary 10.4.0.0/16 |
| R4 | Gi0/2 | 10.255.4.2/30 | To R3, summary 10.4.0.0/16 |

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

**Task 1 — Named-mode EIGRP on all routers**

```text
router eigrp ENTERPRISE
 address-family ipv4 unicast autonomous-system 100
  af-interface default
   passive-interface
  exit-af-interface
  af-interface GigabitEthernet0/1
   no passive-interface
  exit-af-interface
  af-interface GigabitEthernet0/2
   no passive-interface
  exit-af-interface
  network 10.0.0.0 0.255.255.255
  eigrp router-id 10.0.0.1
 exit-address-family
```

At this stage both paths from R1 to the branch are equal (ECMP).

**Task 2 — Make the R3 path slower (R1 Gi0/2 and R3 Gi0/1)**

```text
interface GigabitEthernet0/2       ! on R3: GigabitEthernet0/1
 delay 3
```

Setting delay on both ends keeps the path symmetric for return traffic.

**Task 3 — Calculate the metrics (wide metric, K1 = K3 = 1)**

For a 1 Gbps path: throughput term = 10^7 × 65,536 / 1,000,000 = 655,360;
latency term = delay_ps × 65,536 / 10^6, i.e. 655,360 per 10 µs.

| Path from R1 to 10.4.0.0/16 | Sum of delays | Composite (wide) | RIB metric (÷128) |
|---|---|---|---|
| R4 itself (best component, Gi0/0) | 10 µs | 1,310,720 | 10,240 |
| R2's RD (R2 Gi0/2 + R4) | 20 µs | 1,966,080 | 15,360 |
| R3's RD (R3 Gi0/2 + R4) | 20 µs | 1,966,080 | 15,360 |
| R1 via R2 (FD) | 30 µs | 2,621,440 | 20,480 |
| R1 via R3 | 50 µs | 3,932,160 | 30,720 |

R3's RD (1,966,080) < FD (2,621,440) → **R3 is a feasible successor**. Via-R3 metric
/ FD = 1.5, so `variance 2` will install it.

**Task 4 — Unequal-cost load balancing (R1)**

```text
router eigrp ENTERPRISE
 address-family ipv4 unicast autonomous-system 100
  topology base
   variance 2
  exit-af-topology
```

**Task 5 — Stub and summary on R4**

```text
router eigrp ENTERPRISE
 address-family ipv4 unicast autonomous-system 100
  af-interface GigabitEthernet0/1
   summary-address 10.4.0.0 255.255.0.0
  exit-af-interface
  af-interface GigabitEthernet0/2
   summary-address 10.4.0.0 255.255.0.0
  exit-af-interface
  eigrp stub connected summary
```

R4 now advertises the summary (and connected routes outside it, such as Lo0 and
its WAN links) but never re-advertises routes learned from R2 to R3 or vice versa.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show eigrp protocols` | R1 | Named mode, K values 1 0 1 0 0 0, rib-scale 128, variance 2 |
| `show ip eigrp neighbors` | R1 | R2 and R3 up, Q count 0 |
| `show ip eigrp neighbors detail` | R2 | "Stub Peer Advertising (CONNECTED SUMMARY) Routes" for R4 |
| `show ip eigrp topology 10.4.0.0/16` | R1 | Two entries; via R3 marked as feasible successor |
| `show ip route 10.4.0.0` | R1 | Two next hops with different traffic share counts |
| `show ip route eigrp` | R2 | Only 10.4.0.0/16 (summary), not the /24 components |
| `show ip route 10.255.4.0` | R2 | Learned via R1 only — R4 does not provide transit |
| `show ip route eigrp \| include Null0` | R4 | `D 10.4.0.0/16 is a summary, Null0` |
| Shut R1 Gi0/1, `show ip eigrp topology 10.4.0.0/16` | R1 | Route stays passive; no queries sent (feasible successor promoted) |

## 10. Expected Output

Representative output:

```text
R1# show ip eigrp topology 10.4.0.0/16
EIGRP-IPv4 VR(ENTERPRISE) Topology Entry for AS(100)/ID(10.0.0.1) for 10.4.0.0/16
  State is Passive, Query origin flag is 1, 2 Successor(s), FD is 2621440, RIB is 20480
  Descriptor Blocks:
  10.255.1.2 (GigabitEthernet0/1), from 10.255.1.2, Send flag is 0x0
      Composite metric is (2621440/1966080), route is Internal
      Vector metric:
        Minimum bandwidth is 1000000 Kbit
        Total delay is 30000000 picoseconds
        Reliability is 255/255
        Load is 1/255
        Minimum MTU is 1500
        Hop count is 2
        Originating router is 10.0.0.4
  10.255.2.2 (GigabitEthernet0/2), from 10.255.2.2, Send flag is 0x0
      Composite metric is (3932160/1966080), route is Internal
      Vector metric:
        Minimum bandwidth is 1000000 Kbit
        Total delay is 50000000 picoseconds
        Hop count is 2
        Originating router is 10.0.0.4
```

```text
R1# show ip route 10.4.0.0
Routing entry for 10.4.0.0/16
  Known via "eigrp 100", distance 90, metric 20480, type internal
  Routing Descriptor Blocks:
  * 10.255.1.2, from 10.255.1.2, 00:01:05 ago, via GigabitEthernet0/1
      Route metric is 20480, traffic share count is 3
    10.255.2.2, from 10.255.2.2, 00:01:05 ago, via GigabitEthernet0/2
      Route metric is 30720, traffic share count is 2
```

```text
R2# show ip eigrp neighbors detail
EIGRP-IPv4 VR(ENTERPRISE) Address-Family Neighbors for AS(100)
H   Address        Interface   Hold Uptime   SRTT   RTO  Q  Seq
                               (sec)         (ms)       Cnt Num
1   10.255.3.2     Gi0/2         13 00:06:12    4   100  0  11
   Version 23.0/2.0, Retrans: 0, Retries: 0, Prefixes: 4
   Topology-ids from peer - 0
   Stub Peer Advertising (CONNECTED SUMMARY ) Routes
   Suppressing queries
```

## 11. Troubleshooting Scenarios

**Fault A — Alternate path not a feasible successor**

- *Break it:* on R3 `interface Gi0/2` → `delay 5` (50 µs).
- *Symptoms:* R1 uses only R2 despite `variance 2`.
- *Diagnose:* `show ip eigrp topology all-links` on R1 — R3's RD is now 60 µs → 4,587,520, which is **greater** than the FD 2,621,440, so it fails the feasibility condition and does not appear in `show ip eigrp topology 10.4.0.0/16`.
- *Root cause:* variance only considers feasible successors.
- *Fix:* `no delay` on R3 Gi0/2.

**Fault B — Stub configured as receive-only**

- *Break it:* on R4 `eigrp stub receive-only`.
- *Symptoms:* R1, R2 and R3 lose 10.4.0.0/16; branch users cannot reach HQ although R4 still has HQ routes.
- *Diagnose:* `show ip eigrp neighbors detail` on R2 shows "Stub Peer Advertising ( ) Routes"; `show ip route 10.4.0.0` on R1 — not found.
- *Fix:* `eigrp stub connected summary`.

**Fault C — Authentication or AS mismatch**

- *Break it:* on R3 rebuild EIGRP with `autonomous-system 200`.
- *Symptoms:* no neighbour R1–R3 or R3–R4; no error message by default because packets from a different AS are simply ignored.
- *Diagnose:* `show ip protocols` / `show eigrp protocols` on both; `debug eigrp packets hello`.
- *Fix:* use AS 100 on R3.

**Fault D — Stub removed: R4 becomes transit**

- *Break it:* on R4 `no eigrp stub`.
- *Symptoms:* R2 now has a second path to 10.255.2.0/30 and other R3-side prefixes via R4; when R1–R2 fails, R1 queries are propagated to R4 as well (bigger query domain).
- *Diagnose:* `show ip route 10.255.2.0` on R2, `show ip eigrp neighbors detail` — the stub line has gone.
- *Fix:* restore `eigrp stub connected summary`.

## 12. Final Solution

All routers run EIGRP named mode ENTERPRISE / AS 100 with passive interfaces by
default. Delay 30 µs on the R1–R3 link makes R2 the successor (FD 2,621,440) and
R3 a feasible successor (RD 1,966,080). `variance 2` on R1 load-shares 3:2. R4
is a `connected summary` stub advertising 10.4.0.0/16 on both uplinks.
Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) ·
[R3](configs/final/R3.cfg) · [R4](configs/final/R4.cfg).

## 13. Lessons Learned

- Always check the feasibility condition before relying on variance; `show ip eigrp topology all-links` shows the paths that failed it.
- Change delay to steer EIGRP; leave bandwidth reflecting the real circuit.
- Stub routers and summaries are the main tools for keeping EIGRP query domains small and avoiding SIA.
- Named mode is the modern syntax; `show eigrp protocols` tells you which mode a router runs.
- Compared with OSPF, EIGRP's feasible successor gives instant failover without SPF, but the protocol has no built-in hierarchy — you create it with summarization.

> **ملاحظة:** الأمر `variance` لا يستخدم إلا المسارات التي تحقق شرط الـ feasibility، حتى لو كان الـ metric ضمن المضاعف المحدد.

## 14. Cleanup and Reset

1. Reverse the troubleshooting breaks (K-values, AS number, stub, variance) so the configs match `configs/final`.
2. Remove EIGRP: `no router eigrp ENTERPRISE` (named mode removes every address family and topology with it).
3. Full reset: `write erase` and `reload` without saving on R1–R4.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/04-eigrp/labs/encor-lab-04-01-eigrp-named-mode-variance-stub --replace`. CML: Stop → Wipe → Delete the lab.
