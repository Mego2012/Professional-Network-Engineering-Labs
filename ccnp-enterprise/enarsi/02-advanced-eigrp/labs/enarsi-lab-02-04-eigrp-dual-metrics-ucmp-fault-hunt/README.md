# Lab 02-04 — EIGRP Dual-Stack Fault Hunt: K-Values, Wide Metrics, Feasible Successors, UCMP, Summaries, Stubs and Query Scope

**Scope:** Exam — ENARSI 300-410 v1.1 (1.9.a–f EIGRP, 1.5 summarization).

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-02-04-eigrp-dual-metrics-ucmp-fault-hunt` |
| Track / Module | CCNP ENARSI — [02 Advanced EIGRP](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Expert |
| Estimated time | 150 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Catalyst 8000V IOS XE 17.9+ (CML reference image; CML-Free uses IOL-XE). 4 nodes — fits CML-Free |
| Exam mapping | ENARSI 300-410 v1.1 — 1.9.a, 1.9.b, 1.9.c, 1.9.d, 1.9.e, 1.9.f, 1.5 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

Prerequisites: [02-02](../enarsi-lab-02-02-eigrp-classic-named-dual-stack-metrics/README.md) (metric arithmetic, DUAL) and
[02-03](../enarsi-lab-02-03-eigrp-vrf-lite-dual-stack-fault-hunt/README.md).

## 1. Objective

- Troubleshoot a dual-stack EIGRP domain whose faults show up as **wrong paths** rather than missing routes.
- Diagnose K-value mismatches, bandwidth-versus-delay metric mistakes and per-AF load-balancing settings.
- Prove with numbers (FD, RD, variance × FD) why a path is or is not a feasible successor and whether it is installed.
- Find a summary missing on one uplink and explain the longest-match and cross-link effects it causes.
- Find a stub misconfiguration in one AF, measure query scope with and without stubs, and explain stuck-in-active protection.

## 2. Scenario

A campus HQ (R1) reaches branch R4 through two distribution routers. The design:

| # | Requirement |
|---|---|
| D1 | Named-mode EIGRP AS 100 (instance CAMPUS), IPv4 and IPv6 AFs, MD5 key chain, default K-values |
| D2 | Paths are steered with **delay** only: R1–R3 carries `delay 200` (2 ms) on both ends |
| D3 | R1 load-shares unequally to the branch in both AFs: `variance 2`, `maximum-paths 4` |
| D4 | R4 is a stub (`connected summary`) in both AFs and sends one summary per AF — 10.40.0.0/16 and 2001:db8:40::/48 — on **both** uplinks |
| D5 | A branch-LAN failure must never cause queries beyond the distribution layer |

After a "metric clean-up" change, traffic to the branch uses only one path, IPv6 to the branch LANs is broken, and R3 has lost its IPv4 neighbors.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | HQ | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |
| R2 | Distribution A | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |
| R3 | Distribution B | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |
| R4 | Stub branch | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |

## 4. Topology

```mermaid
flowchart TB
    R1["R1 HQ<br/>Lo0 10.0.0.1 · Lo1 10.1.0.0/24<br/>variance 2, maximum-paths 4"]
    R1 -- "Gi1 — Gi1<br/>10.255.12.0/30 · 2001:db8:ffff:12::/64" --- R2["R2 distribution A<br/>Lo0 10.0.0.2"]
    R1 -- "Gi2 — Gi1 (delay 200)<br/>10.255.13.0/30 · 2001:db8:ffff:13::/64" --- R3["R3 distribution B<br/>Lo0 10.0.0.3"]
    R2 -- "Gi3 — Gi3 cross-link<br/>10.255.23.0/30 · 2001:db8:ffff:23::/64" --- R3
    R2 -- "Gi2 — Gi1<br/>10.255.24.0/30 · 2001:db8:ffff:24::/64" --- R4["R4 stub branch<br/>Lo1–Lo3 10.40.1–3.0/24<br/>2001:db8:40:1–3::/64<br/>summaries 10.40.0.0/16, 2001:db8:40::/48"]
    R3 -- "Gi2 — Gi2<br/>10.255.34.0/30 · 2001:db8:ffff:34::/64" --- R4
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 / link-local |
|---|---|---|---|
| R1 | Lo0 / Lo1 | 10.0.0.1/32, 10.1.0.1/24 | 2001:db8::1/128, 2001:db8:1::1/64 |
| R1 | Gi1 / Gi2 | 10.255.12.1/30, 10.255.13.1/30 | 2001:db8:ffff:12::1/64, 2001:db8:ffff:13::1/64, FE80::1 |
| R2 | Lo0 | 10.0.0.2/32 | 2001:db8::2/128 |
| R2 | Gi1 / Gi2 / Gi3 | 10.255.12.2/30, 10.255.24.1/30, 10.255.23.1/30 | matching 2001:db8:ffff:xx::/64 (.1/.2 pattern), FE80::2 |
| R3 | Lo0 | 10.0.0.3/32 | 2001:db8::3/128 |
| R3 | Gi1 / Gi2 / Gi3 | 10.255.13.2/30, 10.255.34.1/30, 10.255.23.2/30 | matching 2001:db8:ffff:xx::/64, FE80::3 |
| R4 | Lo0 | 10.0.0.4/32 | 2001:db8::4/128 |
| R4 | Lo1 / Lo2 / Lo3 | 10.40.1.1/24, 10.40.2.1/24, 10.40.3.1/24 | 2001:db8:40:1::1/64, 2001:db8:40:2::1/64, 2001:db8:40:3::1/64 |
| R4 | Gi1 / Gi2 | 10.255.24.2/30, 10.255.34.2/30 | 2001:db8:ffff:24::2/64, 2001:db8:ffff:34::2/64, FE80::4 |

## 6. VLAN Table

Not applicable — routed point-to-point links only.

## 7. Configuration Files

| Device | Start state (faulty) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) (no faults) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/initial/R3.cfg](configs/initial/R3.cfg) | [configs/final/R3.cfg](configs/final/R3.cfg) |
| R4 | [configs/initial/R4.cfg](configs/initial/R4.cfg) | [configs/final/R4.cfg](configs/final/R4.cfg) |

## 8. Implementation Steps

**Task 1 — Predict before you look.** Using the design (D2) compute what R1 *should* see for the branch summary 10.40.0.0/16 (wide metric, GigE throughput term 655 360, 65 536 per µs of delay, loopback delay 5000 µs):

| Path from R1 | Delay (µs) | Composite | RIB (÷128) | RD (neighbor's own metric) |
|---|---|---|---|---|
| via R2 | 10 + 10 + 5000 = 5020 | 329 646 080 | 2 575 360 | 328 990 720 |
| via R3 | 2000 + 10 + 5000 = 7010 | 460 062 720 | 3 594 240 | 328 990 720 |

Feasibility: RD 328 990 720 < FD 329 646 080 → R3 is a feasible successor. Variance: 2 × 329 646 080 = 659 292 160 > 460 062 720 → both paths should be installed.

**Task 2 — Baseline.** Load the initial configs and record on every router:

```text
show eigrp address-family ipv4 neighbors
show eigrp address-family ipv6 neighbors
show eigrp protocols
show ip route eigrp
show ipv6 route eigrp
```

From R1: `traceroute 10.40.1.1 source Loopback1`, `ping 2001:db8:40:1::1 source Loopback1`.

**Task 3 — Neighbors and K-values (R3).** R3 has no IPv4 neighbors, IPv6 is fine. `show eigrp protocols` on R3 versus R2: compare the `Metric weight` lines of the IPv4 AF.
`debug eigrp packets hello` on R2 shows R3's hellos rejected for a K-value mismatch (`%DUAL-5-NBRCHANGE … K-value mismatch` in the log). Restore the defaults (`no metric weights`).

**Task 4 — Metrics (R1).** Now compare R1's topology table with your Task 1 prediction:

1. `show eigrp address-family ipv4 topology 10.40.0.0/16` — which path is the successor? Read the vector metric: the minimum bandwidth on the R2 path is not 1 000 000 kbit.
2. `show interfaces GigabitEthernet1 | include BW|DLY` on R1. A `bandwidth` statement changes the throughput term for every route that leaves through the interface (and for both AFs). Remove it; the design steers with delay.
3. Recompute: is the R2 path within variance of the R3 path with the wrong bandwidth (1000 kbit → throughput term 655 360 000)? Explain why the start state used one path only.

**Task 5 — Load balancing in each AF (R1).**

1. `show ip route 10.40.0.0` still lists one next hop. `show eigrp protocols` (IPv4 AF): `Maximum path` value. Correct it under `topology base`.
2. `show ipv6 route 2001:db8:40::/48` — one next hop. Compare `show running-config | section topology base` for both AFs: variance and maximum-paths are **per AF**.
3. Verify the traffic share counts and `show ip cef 10.40.1.1 detail` for the load-share buckets.

**Task 6 — Summaries and the cross-link (R4).**

1. `show ip route eigrp | include 10.40` on R1. If you see /24 routes next to (or instead of) the /16, find who originates them: `show eigrp address-family ipv4 topology 10.40.1.0/24` on R2 shows them coming from R3 over the cross-link.
2. `show running-config | section af-interface` on R4: the summary is configured on Gi1 only, so R4 sends its /24s to R3, R3 re-advertises them to R2 and R1, and longest match makes R1 follow a path through the cross-link. Add the summary to `af-interface GigabitEthernet2`.
3. `traceroute 10.40.1.1 source Loopback1` from R1: the second hop must be R4 (no R2 → R3 hairpin).

**Task 7 — Stubs and IPv6 (R4).**

1. IPv6 branch LANs are missing everywhere. `show eigrp protocols` on R4 and `show eigrp address-family ipv6 neighbors detail` on R2 (look at the `Stub Peer Advertising` line). A receive-only stub advertises nothing. Make the IPv6 AF `eigrp stub connected summary`.
2. Verify on R1: `show ipv6 route 2001:db8:40::/48` has two next hops with unequal share.

**Task 8 — Query scope and stuck-in-active analysis.**

1. On all routers `clear eigrp address-family ipv4 100 traffic`. On R1 `shutdown` Loopback1, wait 10 s, `no shutdown`.
2. `show eigrp address-family ipv4 traffic` everywhere: R1 queries R2 and R3, they query each other, but R4 (stub) receives **no** query. Record the counters.
3. Temporarily remove the stub on R4 (IPv4 AF `no eigrp stub`), clear the counters and repeat: R4 is now queried by R2 and R3 and must reply before they can finish. Restore the stub.
4. While R1 Lo1 is down, run `show eigrp address-family ipv4 topology active` on R2 quickly: the route is `A` (active) with replies outstanding. Explain the protection: a router waits `timers active-time` (default 3 min); at half that time it sends an **SIA-Query**, and only a neighbor that also fails to answer the SIA-Query is reset with `%DUAL-3-SIA … stuck-in-active`. Stubs and summaries are the design fix — they keep queries short.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show eigrp protocols` | R3 | Default K-values (K1 = K3 = 1, others 0) in both AFs |
| `show eigrp address-family ipv4 neighbors` | R2 | Three neighbors (R1, R3, R4) |
| `show interfaces GigabitEthernet1 \| include BW` | R1 | `BW 1000000 Kbit/sec` — no bandwidth override |
| `show eigrp address-family ipv4 topology 10.40.0.0/16` | R1 | FD 329 646 080 via R2, FS via R3 (RD 328 990 720) |
| `show ip route 10.40.0.0` | R1 | Two next hops, unequal traffic share, no /24s |
| `show ipv6 route 2001:db8:40::/48` | R1 | Two next hops in the IPv6 AF |
| `show eigrp address-family ipv6 neighbors detail` | R2 | R4: `Stub Peer Advertising (CONNECTED SUMMARY) Routes` |
| `show eigrp address-family ipv4 traffic` | R4 | Queries received 0 after the Lo1 flap on R1 |
| `traceroute 10.40.1.1 source Loopback1` | R1 | Two hops, no hairpin over the cross-link |

## 10. Expected Output

Representative output after all fixes:

```text
R1# show ip route 10.40.0.0
Routing entry for 10.40.0.0/16
  Known via "eigrp 100", distance 90, metric 2575360, type internal
  Routing Descriptor Blocks:
  * 10.255.12.2, from 10.255.12.2, via GigabitEthernet1
      Route metric is 2575360, traffic share count is 120
      Total delay is 5020 microseconds, minimum bandwidth is 1000000 Kbit
    10.255.13.2, from 10.255.13.2, via GigabitEthernet2
      Route metric is 3594240, traffic share count is 86
      Total delay is 7010 microseconds, minimum bandwidth is 1000000 Kbit
```

```text
R1# show eigrp address-family ipv4 topology 10.40.0.0/16
EIGRP-IPv4 VR(CAMPUS) Topology Entry for AS(100)/ID(10.0.0.1) for 10.40.0.0/16
  State is Passive, Query origin flag is 1, 1 Successor(s), FD is 329646080, RIB is 2575360
  Descriptor Blocks:
  10.255.12.2 (GigabitEthernet1), from 10.255.12.2, Send flag is 0x0
      Composite metric is (329646080/328990720), route is Internal
  10.255.13.2 (GigabitEthernet2), from 10.255.13.2, Send flag is 0x0
      Composite metric is (460062720/328990720), route is Internal
```

```text
R4# show eigrp address-family ipv4 traffic      (Task 8 step 2, stub in place)
EIGRP-IPv4 VR(CAMPUS) Address-Family Traffic Statistics for AS(100)
  Hellos sent/received: 388/771
  Updates sent/received: 9/14
  Queries sent/received: 0/0
  Replies sent/received: 0/0
```

## 11. Troubleshooting Scenarios

Answer key for the start state (six faults):

| # | Device | Symptom | Evidence | Root cause | Fix |
|---|---|---|---|---|---|
| 1 | R3 | No IPv4 neighbors on R3; IPv6 normal | `show eigrp protocols`: K2 = 1 in R3's IPv4 AF; K-value mismatch in the log | `metric weights 0 1 1 1 0 0 0` | `no metric weights` |
| 2 | R1 | Branch traffic prefers R3 although R3 has the higher delay | Vector metric via R2: minimum bandwidth 1000 Kbit; `show interfaces Gi1` BW 1000 | `bandwidth 1000` on R1 Gi1 inflates the throughput term (both AFs) | `no bandwidth` on Gi1 |
| 3 | R1 | IPv4 uses one path although R3 is a feasible successor within variance | `show eigrp protocols`: maximum path 1 | `maximum-paths 1` in the IPv4 AF | `maximum-paths 4` |
| 4 | R1 | IPv6 uses one path | IPv6 AF `topology base` has no variance | Variance configured in the IPv4 AF only | `variance 2` in the IPv6 AF |
| 5 | R4 | /24 branch routes leak via R3; R1's traffic hairpins R2 → R3 | Summary only on `af-interface Gi1`; R2 learns the /24s from R3 | Summary missing on the R3 uplink | `summary-address 10.40.0.0 255.255.0.0` under `af-interface GigabitEthernet2` |
| 6 | R4 | No IPv6 branch LANs anywhere | Stub peer advertising "RECEIVE-ONLY" in the IPv6 AF | `eigrp stub receive-only` in the IPv6 AF | `eigrp stub connected summary` |

**Order matters.** Fault 1 hides faults 2–4 (R1 has only one IPv4 neighbor), and fault 2 hides fault 3 (with the wrong bandwidth the second path is outside
variance anyway). Work bottom-up: neighbors → metrics → installation (maximum-paths, variance) → advertisement (summaries, stub).

**Extra scenario — variance cannot rescue a non-feasible path.**
*Break:* `delay 600` on R3 Gi2 (towards R4). R3's RD becomes larger than R1's FD via R2, so R3 is no longer a feasible successor; even `variance 10` adds nothing.
*Lesson:* the feasibility condition is checked first; variance only selects among feasible successors.

## 12. Final Solution

Default K-values everywhere; delay-only path steering (`delay 200` on R1–R3); `variance 2` and `maximum-paths 4` in both AFs on R1; R4 a `connected summary`
stub in both AFs with the summary on both uplinks. Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) · [R4](configs/final/R4.cfg).

## 13. Lessons Learned

- K-values must match per AF; a mismatch kills the adjacency and is logged.
- `bandwidth` changes the throughput term for every route out of the interface — steer EIGRP with `delay`.
- UCMP needs three things per AF: a feasible successor, `variance` large enough and `maximum-paths` large enough.
- A summary must be configured on every interface it should be sent out of; a single leaking uplink turns longest match against you.
- Stubs and summaries bound the query domain; SIA-Query keeps a slow neighbor from being reset as long as it still answers.

> **ملاحظة:** الأمر `variance` لا يضيف مساراً إلا إذا كان Feasible Successor، ويجب ضبطه مع `maximum-paths` في كل عائلة عناوين على حدة (IPv4 وIPv6).

## 14. Cleanup and Reset

1. `no shutdown` R1 Loopback1 if it is still down; restore the stub on R4; remove any extra delay from section 11; `undebug all`.
2. Remove EIGRP: `no router eigrp CAMPUS` and `no key chain EIGRP-KEYS` on all routers; `no delay` on R1 Gi2 and R3 Gi1.
3. To repeat the hunt: `write erase`, `reload` without saving and paste the `configs/initial` files.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/enarsi/02-advanced-eigrp/labs/enarsi-lab-02-04-eigrp-dual-metrics-ucmp-fault-hunt --replace`. CML: Stop → Wipe → Delete the lab.
