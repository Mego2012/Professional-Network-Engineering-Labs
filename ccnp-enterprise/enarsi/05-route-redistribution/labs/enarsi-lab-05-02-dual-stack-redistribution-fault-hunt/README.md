# Lab 05-02 — Dual-Stack Redistribution Fault Hunt: Seed Metrics, Route Types, include-connected and Summarisation

**Scope:** Exam — ENARSI 300-410 v1.1 (1.4 redistribution, 1.2 route maps).

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-05-02-dual-stack-redistribution-fault-hunt` |
| Track / Module | CCNP ENARSI — [05 Route Redistribution](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 90 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Catalyst 8000V IOS XE 17.9+ (CML reference image, ~4 GB RAM each; CML-Free uses IOL-XE). 3 nodes — fits CML-Free |
| Exam mapping | ENARSI 300-410 v1.1 — 1.4, 1.2 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

Prerequisite: [05-01](../enarsi-lab-05-01-mutual-redistribution/README.md). Next: [05-03](../enarsi-lab-05-03-two-point-redistribution-ad-tag-fault-hunt/README.md).

## 1. Objective

- Troubleshoot redistribution into named-mode EIGRP (seed metric, OSPF route-type matching) for IPv4 and IPv6.
- Explain and fix the IPv6 rule that redistribution does not include the source protocol's connected interfaces unless `include-connected` is configured.
- Troubleshoot summarisation at an ASBR (`summary-address` for OSPFv2, `summary-prefix` for OSPFv3).
- Verify tags and metric type set by a redistribution route map.

## 2. Scenario

A new site (R3, EIGRP) is connected to HQ (R1, OSPF) through ASBR R2. Requirements, both address families:

| # | Requirement |
|---|---|
| R1 | The site receives every HQ prefix **and** the default route originated by R1 (an OSPF external type 2 route) |
| R2 | HQ receives the site as one summary per AF (10.30.0.0/22, 2001:db8:30::/62) as E1 routes with tag 100, plus R3's loopback and the R2–R3 transit link |
| R3 | Seed metric into EIGRP: bandwidth 1 Gbps, delay 10 (tens of µs), reliability 255, load 1, MTU 1500 |

Symptoms: R3 has no IPv4 routes from HQ, IPv6 works except the default, HQ sees four site /24s, and R1 cannot ping R3's Gi1 IPv6 address.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | HQ (OSPFv2 + OSPFv3) | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |
| R2 | ASBR | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |
| R3 | Site (EIGRP named mode `LAB`, AS 100) | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |

## 4. Topology

```mermaid
flowchart LR
    R1["R1 HQ<br/>OSPF + OSPFv3 area 0<br/>Lo1 10.10.1.0/24 · 2001:db8:10:1::/64<br/>default-information originate always"] -- "Gi1 — Gi1<br/>10.255.12.0/30 · 2001:db8:ffff:12::/64" --- R2["R2 ASBR<br/>OSPF ⇄ EIGRP (IPv4 + IPv6)"]
    R2 -- "Gi2 — Gi1<br/>10.255.23.0/30 · 2001:db8:ffff:23::/64" --- R3["R3 site (EIGRP AS 100)<br/>10.30.0.0–10.30.3.0/24<br/>2001:db8:30:0–3::/64"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | Protocol |
|---|---|---|---|---|
| R1 | Lo0 / Lo1 | 10.0.0.1/32, 10.10.1.1/24 | 2001:db8::1/128, 2001:db8:10:1::1/64 | OSPF |
| R1 | Gi1 | 10.255.12.1/30 | 2001:db8:ffff:12::1/64, FE80::1 | OSPF |
| R2 | Lo0 / Gi1 | 10.0.0.2/32, 10.255.12.2/30 | 2001:db8::2/128, 2001:db8:ffff:12::2/64, FE80::2 | OSPF |
| R2 | Gi2 | 10.255.23.1/30 | 2001:db8:ffff:23::1/64, FE80::2 | EIGRP |
| R3 | Lo0 / Lo1–Lo4 | 10.0.0.3/32, 10.30.0.1/24 … 10.30.3.1/24 | 2001:db8::3/128, 2001:db8:30:0::1/64 … 2001:db8:30:3::1/64 | EIGRP |
| R3 | Gi1 | 10.255.23.2/30 | 2001:db8:ffff:23::2/64, FE80::3 | EIGRP |

## 6. VLAN Table

Not applicable — routed links only.

## 7. Configuration Files

| Device | Start state (faulty) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) (no faults) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/initial/R3.cfg](configs/initial/R3.cfg) (no faults) | [configs/final/R3.cfg](configs/final/R3.cfg) |

All four faults are on R2. Work from symptoms, not by diffing the files.

## 8. Implementation Steps

**Task 1 — Baseline.** On R1: `show ip route ospf`, `show ipv6 route ospf`. On R3: `show ip route eigrp`, `show ipv6 route eigrp`. On R2: `show ip protocols`, `show ipv6 protocols`,
`show running-config | section router`. Write down every expected prefix that is missing.

**Task 2 — IPv4 OSPF → EIGRP.**

1. R3 has no `D EX` routes. On R2 `show eigrp address-family ipv4 topology` — no external entries either, so the problem is at redistribution, not propagation.
2. Read the `redistribute ospf 1` line in the IPv4 AF: there is no `metric`. EIGRP has no default seed metric for routes from another routing protocol (only connected and static sources get one from the interface), so nothing is redistributed.
3. Add `metric 1000000 10 255 1 1500` (or `default-metric` under `topology base`). Verify `D EX 10.10.1.0/24` and `D*EX 0.0.0.0/0` on R3.

**Task 3 — IPv6 default missing.** R3 has `D EX 2001:db8:10:1::/64` but no `::/0`. On R2 `show ipv6 route ospf` lists `OE2 ::/0`. The IPv6 `redistribute ospf 1` matches only `internal`.
Re-enter the line with `match internal external 1 external 2` and verify `D*EX ::/0` on R3. (For IPv4 this keyword set is already correct — the default would have been the next thing missing.)

**Task 4 — IPv6 transit link missing on R1.**

1. `show ipv6 route 2001:db8:ffff:23::/64` on R1: not found; the IPv4 equivalent 10.255.23.0/30 is present.
2. On R2 the prefix is **connected** (not EIGRP-learned). IPv4 redistribution of a routing protocol also takes the connected networks that the protocol runs on; IPv6 redistribution does not.
3. Add `include-connected` to `redistribute eigrp 100` under OSPFv3 `address-family ipv6 unicast` (the same final config also uses it in the EIGRP IPv6 AF so that R3 learns 2001:db8:ffff:12::/64). Verify `OE1 2001:DB8:FFFF:23::/64 … tag 100` on R1.

**Task 5 — Summarisation.** R1 shows `O E1 10.30.0.0/24`, `10.30.1.0/24`, `10.30.2.0/24`, `10.30.3.0/24`. On R2 `show ip ospf summary-address`: the configured summary is 10.30.0.0/24 — it covers only one route.
Fix it to `summary-address 10.30.0.0 255.255.252.0`. Check `show ip route 10.30.0.0 255.255.252.0` on R2 (`O 10.30.0.0/22 is a summary, … Null0` — the discard route) and the single `O E1 10.30.0.0/22` on R1.
Compare IPv6: `show ospfv3 ipv6 summary-prefix` on R2 already shows 2001:db8:30::/62.

**Task 6 — Route-map attributes.** On R1 `show ip route 10.30.0.0 255.255.252.0` and `show ipv6 route 2001:db8:30::/62`: `Tag 100, type extern 1`. Then `show route-map EIGRP-TO-OSPF` on R2 and explain why one route map serves both OSPFv2 and OSPFv3 (it only sets attributes; it matches nothing address-family specific).

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip route eigrp` / `show ipv6 route eigrp` | R3 | `D EX` HQ prefixes and `D*EX` defaults in both AFs |
| `show eigrp address-family ipv4 topology 10.10.1.0/24` | R3 | External data: originating router 10.0.0.2, protocol OSPF, seed metric |
| `show ip route ospf` | R1 | One `O E1 10.30.0.0/22` with tag 100, `O E1 10.255.23.0/30`, `O E1 10.0.0.3/32` |
| `show ipv6 route ospf` | R1 | `OE1 2001:DB8:30::/62`, `OE1 2001:DB8:FFFF:23::/64`, `OE1 2001:DB8::3/128` |
| `show ip ospf summary-address` | R2 | 10.30.0.0/255.255.252.0 |
| `ping 2001:db8:ffff:23::2 source Loopback1` | R1 | IPv6 reachability to the site transit address |

## 10. Expected Output

Representative output after all fixes:

```text
R1# show ip route ospf | include E1
O E1     10.0.0.3/32 [110/21] via 10.255.12.2, 00:03:10, GigabitEthernet1
O E1     10.30.0.0/22 [110/21] via 10.255.12.2, 00:01:02, GigabitEthernet1
O E1     10.255.23.0/30 [110/21] via 10.255.12.2, 00:03:10, GigabitEthernet1
```

```text
R3# show ipv6 route eigrp
EX  ::/0 [170/15360]
     via FE80::2, GigabitEthernet1
EX  2001:DB8:10:1::/64 [170/15360]
     via FE80::2, GigabitEthernet1
EX  2001:DB8:FFFF:12::/64 [170/15360]
     via FE80::2, GigabitEthernet1
```

## 11. Troubleshooting Scenarios

Answer key:

| # | Device | Symptom | Root cause | Fix |
|---|---|---|---|---|
| 1 | R2 | No IPv4 HQ routes on R3 | `redistribute ospf 1` in the IPv4 AF has no metric and there is no `default-metric` | Add `metric 1000000 10 255 1 1500` |
| 2 | R2 | No IPv6 default on R3 | IPv6 redistribution matches only `internal`; the default is OSPF E2 | `match internal external 1 external 2` |
| 3 | R2 | R1 lacks 2001:db8:ffff:23::/64 | OSPFv3 `redistribute eigrp 100` without `include-connected` | Add `include-connected` |
| 4 | R2 | Four /24s instead of one /22 at HQ | `summary-address 10.30.0.0 255.255.255.0` | `no summary-address 10.30.0.0 255.255.255.0`, `summary-address 10.30.0.0 255.255.252.0` |

**Extra scenario — metric type.** Remove `set metric-type type-1` from the route map and compare R1's metric for 10.30.0.0/22 before and after (`[110/21]` versus `[110/20]`). Explain when E1 matters (several ASBRs advertising the same prefix).

## 12. Final Solution

Seed metric and full route-type match for OSPF → EIGRP in both AFs; `include-connected` for IPv6 redistribution in both directions; ASBR summaries 10.30.0.0/22 and 2001:db8:30::/62;
one route map setting E1 and tag 100. Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg).

## 13. Lessons Learned

- Redistribution into EIGRP needs a seed metric; without one, routes from other routing protocols are silently not redistributed.
- `redistribute ospf` into EIGRP or BGP takes the route types you match; check that externals (including an E2 default) are included when you need them.
- IPv6 redistribution excludes the source protocol's connected interfaces unless `include-connected` is configured.
- Summarise at the ASBR with `summary-address` (OSPFv2) or `summary-prefix` (OSPFv3); `area range` works only for intra-area routes on an ABR.

> **ملاحظة:** في IPv6 لا تشمل إعادة التوزيع الشبكات المتصلة مباشرة بالبروتوكول المصدر إلا مع الخيار `include-connected`، بخلاف IPv4.

## 14. Cleanup and Reset

1. On R2 remove redistribution first (`no redistribute …` in OSPF, OSPFv3 and both EIGRP AFs), then the summaries and the route map.
2. Remove the routing processes on all routers (`no router eigrp LAB`, `no router ospfv3 1`, `no router ospf 1`).
3. To repeat the hunt: `write erase`, `reload` without saving and paste the `configs/initial` files.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/enarsi/05-route-redistribution/labs/enarsi-lab-05-02-dual-stack-redistribution-fault-hunt --replace`. CML: Stop → Wipe → Delete the lab.
