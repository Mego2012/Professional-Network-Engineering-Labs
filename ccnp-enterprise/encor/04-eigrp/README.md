# Module 04 — EIGRP

**Scope:** Exam — ENCOR 350-401 v1.2 (Infrastructure: Layer 3 — compare EIGRP and OSPF: advanced distance vector vs link state, load balancing, path selection, path operations, metrics). EIGRP *configuration* depth (named mode, stub, variance tuning) is supplementary here and examined in ENARSI.

ENCOR asks you to *compare* EIGRP with OSPF rather than to configure every
feature. To compare them meaningfully you need to understand DUAL, the
composite metric and feasibility, so this module covers those in exam depth and
then adds named-mode configuration as **Beyond the exam** material that leads
into [ENARSI 02 — Advanced EIGRP](../../enarsi/02-advanced-eigrp/README.md).

## Learning Objectives

- Explain EIGRP as an advanced distance-vector protocol and contrast it with OSPF link-state operation.
- Describe the EIGRP packet types, neighbour requirements and the topology table.
- Calculate the classic composite metric and describe wide metrics.
- Apply the feasibility condition to identify successors and feasible successors.
- Explain equal-cost and unequal-cost (`variance`) load balancing.
- Explain how stub routing and summarization limit the query scope.
- Configure EIGRP in named mode with stub, summarization and variance (supplementary).

## Exam Mapping

| ENCOR v1.2 topic (Infrastructure → Layer 3) | Depth | Covered in |
|---|---|---|
| Compare EIGRP and OSPF: advanced distance vector vs link state | Exam | Key Concepts → EIGRP vs OSPF |
| Load balancing, path selection, path operations, metrics | Exam | Key Concepts → Metric, DUAL, load balancing |
| Named-mode configuration, stub, summarization, variance tuning | Supplementary (ENARSI) | Configuration Reference; Lab 04-01 |

> Objective wording follows the published ENCOR blueprint; v1.2 (live since
> 2026-03-19) removed wireless items, so numbering may differ — confirm on the
> official Cisco exam page.

## Key Concepts

### EIGRP vs OSPF

| Aspect | EIGRP | OSPF |
|---|---|---|
| Algorithm | Advanced distance vector, DUAL | Link state, Dijkstra SPF |
| What neighbours exchange | Routes with their metric (distance vectors) | LSAs describing topology |
| Topology knowledge | Only neighbours' advertised distances | Full map of the area |
| Hierarchy | Flat; boundaries via summarization and stub | Areas, ABRs, LSA types |
| Metric | Composite: bandwidth + delay (default K1=K3=1) | Cost = reference BW / interface BW |
| Unequal-cost load balancing | Yes (`variance`) | No |
| Backup path | Pre-computed feasible successor, instant failover | Recomputed by SPF (fast with LFA/iSPF) |
| Transport / addressing | IP protocol 88, multicast 224.0.0.10 | IP protocol 89, 224.0.0.5/6 |
| AD | 90 internal, 170 external, 5 summary | 110 |
| Standard | Cisco, published as informational RFC 7868 | IETF standard |

### Neighbours and packets

EIGRP sends **Hello** (5 s on LAN, hold time 15 s), **Update**, **Query**,
**Reply** and **Ack** packets. Updates, queries and replies are sent reliably by
RTP (sequence numbers, acknowledgements). Neighbours must share the AS number
(or named-mode autonomous system), subnet, K values and authentication; hold
timers need *not* match. Three tables are kept: neighbour, topology and routing.

### Metric

Classic composite metric with default K values (K1 = K3 = 1, others 0):

```text
metric = 256 × ( 10^7 / min_bandwidth_kbps  +  sum_of_delays_in_tens_of_µs )
```

GigabitEthernet: bandwidth 1,000,000 kbps, delay 10 µs. The classic formula
cannot distinguish links faster than 1 Gbps (10^7 / BW truncates), so named mode
uses **wide metrics** (64-bit, delay in picoseconds, scaled by 65,536) and then
divides by `metric rib-scale` (default 128) to fit the 32-bit RIB.

Only bandwidth (minimum along the path) and delay (cumulative) matter by
default; change **delay**, not bandwidth, to influence path selection, because
bandwidth also drives QoS and EIGRP pacing.

### DUAL terminology

| Term | Meaning |
|---|---|
| Reported (advertised) distance, RD | The neighbour's own metric to the destination |
| Feasible distance, FD | Lowest total metric this router has to the destination |
| Successor | Neighbour providing the FD — installed in the RIB |
| Feasibility condition | A neighbour's RD < current FD |
| Feasible successor | Neighbour that meets the feasibility condition — loop-free backup |

```mermaid
flowchart LR
    R1["R1"] -- "FD via R2 = 2,621,440" --> R2["R2<br/>RD 1,966,080"]
    R1 -- "metric via R3 = 3,932,160" --> R3["R3<br/>RD 1,966,080"]
    R2 --> R4["R4 LAN"]
    R3 --> R4
    NOTE["RD via R3 (1,966,080) &lt; FD (2,621,440)<br/>→ R3 is a feasible successor"] -.-> R3
```

When the successor fails and a feasible successor exists, the route stays
**passive** and switches instantly. Without one, the route goes **active** and the
router sends queries to all neighbours; queries propagate until they hit a
router that has no information (or a stub or summary boundary). A query that is
not answered within the active timer (3 min) causes **stuck-in-active (SIA)** and
resets the neighbour that did not reply; SIA-Query/SIA-Reply messages make this
rare in modern IOS.

### Load balancing

- **Equal cost:** up to 4 paths by default (`maximum-paths`, up to 32 on modern IOS).
- **Unequal cost:** `variance N` installs any **feasible successor** whose metric is
  less than N × FD. Traffic share is inversely proportional to metric
  (`traffic-share balanced`, default). Paths that are not feasible successors are
  never used, even if within variance — that would risk loops.

### Limiting the query domain

- **Stub routers** (`eigrp stub`) tell neighbours they are not transit paths;
  neighbours never send them queries. Options: `connected`, `summary` (default
  pair), `static`, `redistributed`, `receive-only`, `leak-map`.
- **Summarization** on an interface (`summary-address` in named-mode
  `af-interface`) stops queries for component routes at the summarizing router
  and installs a Null0 discard route with AD 5.

### Beyond the exam

- **Named mode** groups everything under `router eigrp NAME` → `address-family`
  → `af-interface` / `topology base`; required for wide metrics, SHA-256 HMAC
  authentication and newer features. Classic `router eigrp 100` commands map
  directly (`show eigrp protocols` reveals the mode).
- **Add-paths, OTP (Over the Top) and EIGRP over DMVPN** — see ENARSI.
- **Leak maps** allow a stub to advertise selected learned routes.
- **Authentication:** `authentication mode hmac-sha-256 <password>` in named mode.

## Configuration Reference

Named mode (IOS 15.x / IOS-XE):

```text
router eigrp ENTERPRISE
 address-family ipv4 unicast autonomous-system 100
  af-interface default
   passive-interface                       ! passive everywhere ...
  exit-af-interface
  af-interface GigabitEthernet0/1
   no passive-interface                    ! ... except uplinks
  exit-af-interface
  topology base
   variance 2
   maximum-paths 4
  exit-af-topology
  network 10.0.0.0 0.255.255.255
  eigrp router-id 10.0.0.1
 exit-address-family
```

Stub branch with a summary towards the hub:

```text
router eigrp ENTERPRISE
 address-family ipv4 unicast autonomous-system 100
  af-interface GigabitEthernet0/1
   summary-address 10.4.0.0 255.255.0.0
  exit-af-interface
  eigrp stub connected summary
 exit-address-family
```

Influence path choice with delay (tens of microseconds):

```text
interface GigabitEthernet0/2
 delay 3          ! 30 µs instead of the default 10 µs
```

Classic-mode equivalent for comparison:

```text
router eigrp 100
 network 10.0.0.0
 variance 2
 eigrp stub connected summary
interface GigabitEthernet0/1
 ip summary-address eigrp 100 10.4.0.0 255.255.0.0
```

## Verification Commands

| Command | What to look for |
|---|---|
| `show ip eigrp neighbors` | Neighbours, hold time, uptime, SRTT/RTO, Q count (should be 0) |
| `show ip eigrp neighbors detail` | "Stub Peer Advertising (CONNECTED SUMMARY) Routes" |
| `show ip eigrp topology` | Successors and FD/RD pairs `(FD/RD)`; `P` passive vs `A` active |
| `show ip eigrp topology 10.4.1.0/24` | All paths, feasible successors, composite metric components |
| `show ip eigrp topology all-links` | Also paths that fail the feasibility condition |
| `show ip route eigrp` | `D` internal, `D EX` external, traffic share counts with variance |
| `show eigrp protocols` | Named vs classic, K values, metric rib-scale, variance |
| `show ip protocols` | Networks, passive interfaces, stub, distance |

## Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| No neighbour | AS mismatch, K-value mismatch, passive interface, subnet mismatch, authentication | `%DUAL-5-NBRCHANGE` messages; `show ip protocols`; `debug eigrp packets hello` |
| `K-value mismatch` in log | `metric weights` differ | Restore defaults on both sides |
| Neighbour flaps every 3 minutes | Stuck-in-active, often a query to a distant/unresponsive router | `show ip eigrp topology active`; add stub/summaries |
| Variance has no effect | Alternate path is not a feasible successor | `show ip eigrp topology all-links`; compare RD with FD |
| Hub sees no routes from branch | Branch `eigrp stub receive-only`, or stub without `connected` | `show ip eigrp neighbors detail` |
| Transit traffic black-holed through a stub | Expected — stubs do not re-advertise learned routes | Use a leak map or redesign |
| Summary hides a more specific route needed elsewhere | Summarization too broad | Use `leak-map` or a narrower summary |

## Knowledge Check

**Q1.** What is the feasibility condition?

<details><summary>Answer</summary>

A neighbour's reported distance must be strictly less than the router's current feasible distance. A neighbour meeting it cannot be routing through this router, so it is a loop-free backup (feasible successor).

</details>

**Q2.** Which two metric components are used by default?

<details><summary>Answer</summary>

Minimum bandwidth along the path and cumulative delay (K1 = K3 = 1).

</details>

**Q3.** `variance 2` is configured. A path has metric 1.6 × FD but fails the feasibility condition. Is it installed?

<details><summary>Answer</summary>

No. Variance only applies to feasible successors.

</details>

**Q4.** Why should delay rather than bandwidth be changed to influence EIGRP paths?

<details><summary>Answer</summary>

Delay is cumulative and only affects routing, while bandwidth is the minimum along the path and also influences QoS calculations and EIGRP's own bandwidth pacing (50 % default).

</details>

**Q5.** What does a stub router change in the query process?

<details><summary>Answer</summary>

Neighbours do not send queries to stub routers, which bounds the query domain and reduces the risk of stuck-in-active.

</details>

**Q6.** Give two fundamental differences between EIGRP and OSPF operation.

<details><summary>Answer</summary>

EIGRP exchanges distance vectors and only knows neighbours' distances, using DUAL with pre-computed feasible successors; OSPF floods LSAs so each router holds the full area topology and runs SPF. EIGRP supports unequal-cost load balancing; OSPF does not. EIGRP has no areas; OSPF is hierarchical.

</details>

**Q7.** Why does named mode use wide metrics?

<details><summary>Answer</summary>

The classic 32-bit metric cannot distinguish interfaces faster than 1 Gbps; wide metrics use 64-bit values with picosecond delay and are scaled down by `metric rib-scale` for the RIB.

</details>

**Q8.** What AD does an EIGRP summary route to Null0 have, and why does it exist?

<details><summary>Answer</summary>

AD 5. The discard route prevents loops for traffic destined to non-existent components of the summary.

</details>

**Q9.** Do EIGRP hello and hold timers have to match between neighbours?

<details><summary>Answer</summary>

No. Each router uses the hold time advertised by its neighbour. AS number, K values, subnet and authentication must match.

</details>

## Labs

| Lab | Level | Scope | Topics |
|---|---|---|---|
| [encor-lab-04-02-eigrp-vs-ospf-side-by-side](labs/encor-lab-04-02-eigrp-vs-ospf-side-by-side/README.md) | Fundamentals | Exam | EIGRP and OSPF on one topology: AD, topology table vs LSDB, metric vs cost, unequal vs equal-cost load balancing, failover timing |
| [encor-lab-04-01-eigrp-named-mode-variance-stub](labs/encor-lab-04-01-eigrp-named-mode-variance-stub/README.md) | Intermediate | Supplementary | Named mode, wide metrics, feasible successors, variance, stub, summarization |
| [encor-lab-04-03-eigrp-stub-summary-auth-fault-hunt](labs/encor-lab-04-03-eigrp-stub-summary-auth-fault-hunt/README.md) | Advanced | Exam | Four-fault hunt (AS, HMAC-SHA-256 authentication, summary interface, receive-only stub), query-scope measurement vs OSPF areas, stub leak-map |

## References

- RFC 7868, *Cisco's Enhanced Interior Gateway Routing Protocol (EIGRP)* — <https://www.rfc-editor.org/rfc/rfc7868>
- Cisco, *IP Routing: EIGRP Configuration Guide* — <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/iproute_eigrp/configuration/xe-16/ire-xe-16-book.html>
- Cisco, *EIGRP Wide Metrics* — <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/iproute_eigrp/configuration/xe-16/ire-xe-16-book/ire-wid-met.html>

## ملخص بالعربية

بروتوكول EIGRP هو بروتوكول distance vector متقدم يستخدم خوارزمية DUAL، بينما OSPF
بروتوكول link state يبني خريطة كاملة للمنطقة. يتبادل جيران EIGRP المسارات مع الـ metric
فقط، ويحتفظ كل راوتر بثلاثة جداول: الجيران والطوبولوجيا والتوجيه.

الـ metric الافتراضي يعتمد على أقل bandwidth في المسار ومجموع الـ delay. الأفضل تعديل
الـ delay وليس الـ bandwidth للتأثير على اختيار المسار. في الـ named mode تُستخدم
wide metrics لتمييز الروابط الأسرع من 1 Gbps.

مصطلحات DUAL: الـ FD هو أفضل metric لدى الراوتر، والـ RD هو metric الجار نفسه. الجار
الذي يعطي أفضل مسار هو الـ successor، وأي جار يكون الـ RD لديه أقل من الـ FD هو feasible
successor أي مسار احتياطي خالٍ من الحلقات يُستخدم فوراً عند الفشل. إذا لم يوجد feasible
successor يصبح المسار active ويرسل الراوتر queries.

الأمر `variance` يسمح بموازنة الحمل على مسارات غير متساوية بشرط أن تكون feasible
successors. الراوتر stub والتلخيص يحدّان من انتشار الـ queries ويقللان خطر
stuck-in-active. التكوين التفصيلي (named mode و stub و variance) يُعد مادة إضافية هنا
ويُدرس بعمق في امتحان ENARSI.
