# Lab 22-02 — Multi-Area IS-IS: Level-1/Level-2, Attached Bit, Route Leaking and IPv6 Multi-Topology

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-22-02-multi-area-isis-ipv6` |
| Track / Module | CCNA — [22 IS-IS](../../README.md) (supplementary) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML (Packet Tracer does not support IS-IS) |
| Requirements | Cisco IOSv 15.9 (CML reference image; CML-Free uses IOL-XE). 5 nodes — fits CML-Free exactly |
| Exam mapping | Supplementary — beyond the CCNA 200-301 v1.1 blueprint; context for ENCOR 350-401 v1.2 1.3 (SD-Access underlay) |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

**Scope:** Supplementary — beyond the current exam blueprint

## 1. Objective

- Design a two-area IS-IS domain with Level-1 routers, Level-1-2 border routers and a contiguous Level-2 backbone.
- Control which levels run on each link with `is-type` and `isis circuit-type`.
- Move the whole domain to wide metrics and use them to describe a low-capacity backup link.
- Explain and verify the default route that Level-1 routers derive from the attached (ATT) bit, including its suboptimal-routing side effect.
- Fix that side effect for one critical prefix with Level-2 → Level-1 route leaking and a route-map.
- Run IPv6 in a separate IS-IS topology (multi-topology, MT ID 2) with its own metrics and verify it independently of IPv4.

## 2. Scenario

A retail company has two regions. Area **49.0001** is the branch region: branch router
R1 is dual-homed to two regional routers, R2 (on a 1 Gb/s circuit to the data center)
and R3 (on a slow backup circuit). Area **49.0002** is the data-center region: R4 is the
data-center border router and R5 serves the server LAN 10.0.50.0/24 /
2001:db8:0:50::/64.

The network team wants the branch region to stay small and stable (no data-center
prefixes in it), but the point-of-sale application in 10.0.50.0/24 must always use the
fast circuit. IPv6 is being introduced at the same time and must not depend on the IPv4
topology.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Qty |
|---|---|---|---|
| R1 | Branch, Level-1 only, area 49.0001 | Cisco IOSv 15.9 | 1 |
| R2 | Regional border, L1/L2, area 49.0001, fast uplink | Cisco IOSv 15.9 | 1 |
| R3 | Regional border, L1/L2, area 49.0001, slow backup uplink | Cisco IOSv 15.9 | 1 |
| R4 | Data-center border, L1/L2, area 49.0002 | Cisco IOSv 15.9 | 1 |
| R5 | Server LAN router, Level-1 only, area 49.0002 | Cisco IOSv 15.9 | 1 |

Licensing and images: IOSv is a CML reference-platform image; GNS3 and EVE-NG need a
legally obtained image. CML-Free allows exactly five nodes, so this lab fits with IOL-XE
(`python3 tools/cml_lab.py ... --profile free`). Loopback1 on R1 and R5 replaces end
hosts to stay within that limit. Packet Tracer has no IS-IS support.

## 4. Topology

```mermaid
flowchart LR
    subgraph A1["Area 49.0001 (branch region)"]
        R1["R1 — L1<br/>Lo0 10.0.0.1<br/>Lo1 10.0.10.1/24"]
        R2["R2 — L1/L2<br/>Lo0 10.0.0.2"]
        R3["R3 — L1/L2<br/>Lo0 10.0.0.3"]
    end
    subgraph A2["Area 49.0002 (data center)"]
        R4["R4 — L1/L2<br/>Lo0 10.0.0.4"]
        R5["R5 — L1<br/>Lo0 10.0.0.5<br/>Lo1 10.0.50.1/24"]
    end
    R1 -- "Gi0/0 .1 — 10.255.12.0/30 — Gi0/0 .2<br/>L1, metric 10" --- R2
    R1 -- "Gi0/1 .1 — 10.255.13.0/30 — Gi0/0 .2<br/>L1, metric 10" --- R3
    R2 == "Gi0/1 .1 — 10.255.24.0/30 — Gi0/0 .2<br/>L2, metric 10" === R4
    R3 == "Gi0/1 .1 — 10.255.34.0/30 — Gi0/1 .2<br/>L2, metric 100" === R4
    R4 -- "Gi0/2 .1 — 10.255.45.0/30 — Gi0/0 .2<br/>L1, metric 10" --- R5
```

Every link is an `isis network point-to-point` circuit and also carries IPv6
(`2001:db8:ffff:<xy>::/64`, link-local `fe80::<router>`). The thick links form the
Level-2 backbone; the area boundary is on those links.

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 global | Link-local | IS-IS |
|---|---|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | 2001:db8::1/128 | — | NET `49.0001.0100.0000.0001.00`, `level-1` |
| R1 | Lo1 | 10.0.10.1/24 | 2001:db8:0:10::1/64 | — | Branch LAN |
| R1 | Gi0/0 | 10.255.12.1/30 | 2001:db8:ffff:12::1/64 | fe80::1 | L1 to R2 |
| R1 | Gi0/1 | 10.255.13.1/30 | 2001:db8:ffff:13::1/64 | fe80::1 | L1 to R3 |
| R2 | Lo0 | 10.0.0.2/32 | 2001:db8::2/128 | — | NET `49.0001.0100.0000.0002.00`, `level-1-2` |
| R2 | Gi0/0 | 10.255.12.2/30 | 2001:db8:ffff:12::2/64 | fe80::2 | circuit L1 |
| R2 | Gi0/1 | 10.255.24.1/30 | 2001:db8:ffff:24::1/64 | fe80::2 | circuit L2, metric 10 |
| R3 | Lo0 | 10.0.0.3/32 | 2001:db8::3/128 | — | NET `49.0001.0100.0000.0003.00`, `level-1-2` |
| R3 | Gi0/0 | 10.255.13.2/30 | 2001:db8:ffff:13::2/64 | fe80::3 | circuit L1 |
| R3 | Gi0/1 | 10.255.34.1/30 | 2001:db8:ffff:34::1/64 | fe80::3 | circuit L2, metric 100 (IPv4 and IPv6) |
| R4 | Lo0 | 10.0.0.4/32 | 2001:db8::4/128 | — | NET `49.0002.0100.0000.0004.00`, `level-1-2` |
| R4 | Gi0/0 | 10.255.24.2/30 | 2001:db8:ffff:24::2/64 | fe80::4 | circuit L2, metric 10 |
| R4 | Gi0/1 | 10.255.34.2/30 | 2001:db8:ffff:34::2/64 | fe80::4 | circuit L2, metric 100 (IPv4 and IPv6) |
| R4 | Gi0/2 | 10.255.45.1/30 | 2001:db8:ffff:45::1/64 | fe80::4 | circuit L1 |
| R5 | Lo0 | 10.0.0.5/32 | 2001:db8::5/128 | — | NET `49.0002.0100.0000.0005.00`, `level-1` |
| R5 | Lo1 | 10.0.50.1/24 | 2001:db8:0:50::1/64 | — | Server LAN |
| R5 | Gi0/0 | 10.255.45.2/30 | 2001:db8:ffff:45::2/64 | fe80::5 | L1 to R4 |

## 6. VLAN Table

Not applicable — all links are routed point-to-point interfaces; there are no switches or VLANs.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/final/R3.cfg](configs/final/R3.cfg) |
| R4 | [configs/final/R4.cfg](configs/final/R4.cfg) |
| R5 | [configs/final/R5.cfg](configs/final/R5.cfg) |

Start from blank routers and build up to the final configs in the order of section 8.
Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Addressing.** Configure all IPv4, IPv6 global and static link-local addresses
from section 5 and `ipv6 unicast-routing` on every router.

**Task 2 — IS-IS processes with the right router level.**

```text
! R1 and R5 (area routers)
router isis CORE
 net 49.0001.0100.0000.0001.00          ! R5: 49.0002.0100.0000.0005.00
 is-type level-1
 metric-style wide
 log-adjacency-changes
!
! R2, R3 and R4 (border routers)
router isis CORE
 net 49.0001.0100.0000.0002.00          ! R3: ...0003.00, R4: 49.0002.0100.0000.0004.00
 is-type level-1-2
 metric-style wide
 log-adjacency-changes
```

Configure `metric-style wide` **before** you enable interfaces so the domain never runs
mixed metric styles.

**Task 3 — Enable IPv4 on the circuits and restrict the levels.**

```text
interface GigabitEthernet0/0            ! on R2, towards R1
 ip router isis CORE
 isis network point-to-point
 isis circuit-type level-1
!
interface GigabitEthernet0/1            ! on R2, towards R4
 ip router isis CORE
 isis network point-to-point
 isis circuit-type level-2-only
```

Apply the same pattern on R3 and R4 (L1 towards R1/R5, L2 between areas) and enable
`ip router isis CORE` on all loopbacks. On R3 Gi0/1 and R4 Gi0/1 add
`isis metric 100 level-2` so the backup link is clearly worse.

Check `show isis neighbors` on R2: R1 as `L1`, R4 as `L2`. Then on R1: R2 and R3 as `L1`
— R1 has no Level-2 neighbors and never will.

**Task 4 — Observe the attached bit and the default route.** On R1:

```text
show isis database
show ip route isis
traceroute 10.0.50.1 source 10.0.10.1 numeric
```

The Level-1 database shows `ATT/P/OL` = `1/0/0` for `R2.00-00` and `R3.00-00`. R1 has no
route for any area-49.0002 prefix; it installs `i*L1 0.0.0.0/0` with **two equal-cost
next hops** because R2 and R3 are both 10 away. Check which exit a given flow uses with
`show ip cef exact-route 10.0.10.1 10.0.50.1` and try other source/destination pairs
(for example from 10.0.0.1): some flows leave through R3 and cross the metric-100 backup
link, because the ATT default only knows the distance to the nearest exit.

**Task 5 — Leak the server prefix from Level 2 into Level 1 (R2 and R3).**

```text
ip prefix-list LEAK-SERVERS seq 5 permit 10.0.50.0/24
!
route-map L2-INTO-L1 permit 10
 match ip address prefix-list LEAK-SERVERS
!
router isis CORE
 redistribute isis ip level-2 into level-1 route-map L2-INTO-L1
```

R2 advertises 10.0.50.0/24 into area 49.0001 with its own Level-2 cost (30); R3
advertises it with 120. R1 now has `i ia 10.0.50.0/24 [115/40]` via R2 only and keeps
the ATT default for everything else. The leaked prefix has the up/down bit set, so
neither R2 nor R3 will ever push it back into Level 2.

**Task 6 — IPv6 multi-topology.** On every router:

```text
router isis CORE
 address-family ipv6
  multi-topology
 exit-address-family
!
interface range GigabitEthernet0/0 - 1      ! every IS-IS interface and the loopbacks
 ipv6 router isis CORE
```

On R3 Gi0/1 and R4 Gi0/1 also configure `isis ipv6 metric 100 level-2` — in
multi-topology the IPv6 metric is independent of `isis metric`. Adjacencies stay Up while
you add IPv6 router by router, which would not be guaranteed in single-topology mode.

**Task 7 — Verify IPv6.** `show isis neighbors detail` lists the IPv6 link-local
address and `Topology: IPv4, IPv6`; `show ipv6 route isis` on R1 shows `I1 ::/0` (the ATT
default for the IPv6 topology) and `I1` routes to R2/R3 loopbacks. On R4, the branch LAN
2001:db8:0:10::/64 is `I2` via fe80::2. Ping 2001:db8:0:50::1 from R1 sourced from
2001:db8:0:10::1.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show isis neighbors` | R2, R3, R4 | L1 neighbors inside the area, L2 neighbors across areas, no `L1L2` adjacencies |
| `show clns protocol` | R2 | `IS-IS Router` level-1-2, area 49.0001, wide metrics, "Redistribute: isis CORE level-2 into level-1 route-map L2-INTO-L1" |
| `show isis database level-1` | R1 | ATT=1 on R2.00-00 and R3.00-00; no ATT on R1 |
| `show isis database detail R2.00-00 level-1` | R1 | Leaked `IP-Interarea 10.0.50.0/24` with metric 30 |
| `show ip route isis` | R1 | `i*L1 0.0.0.0/0` via R2 and R3 (ECMP), `i ia 10.0.50.0/24 [115/40]` via R2 only |
| `show ip route isis` | R4 | Branch prefixes as `i L2`, via R2 (metric 30), not via R3 |
| `show ip route isis` | R5 | Only Level-1 routes and `i*L1 0.0.0.0/0` via R4 |
| `show isis topology` / `show isis ipv6 topology` | R4 | Separate IPv4 and IPv6 SPF trees, both preferring R2 |
| `show ipv6 route isis` | R1, R4 | `I1 ::/0`, `I1`, `I2` routes with link-local next hops |
| `ping 10.0.50.1 source 10.0.10.1` and `ping 2001:db8:0:50::1 source 2001:db8:0:10::1` | R1 | Dual-stack reachability across areas |

## 10. Expected Output

Representative output (timers, sequence numbers and checksums will differ):

```text
R1# show isis neighbors

Tag CORE:
System Id       Type Interface     IP Address      State Holdtime Circuit Id
R2              L1   Gi0/0         10.255.12.2     UP    26       00
R3              L1   Gi0/1         10.255.13.2     UP    23       00
```

```text
R1# show isis database

Tag CORE:
IS-IS Level-1 Link State Database:
LSPID                 LSP Seq Num  LSP Checksum  LSP Holdtime/Rcvd ATT/P/OL
R1.00-00            * 0x00000006   0x3F0A                1123/*         0/0/0
R2.00-00              0x00000009   0x9B21                1068/1199      1/0/0
R3.00-00              0x00000008   0x07D4                1071/1199      1/0/0
```

Before leaking (end of Task 4):

```text
R1# show ip route isis | begin Gateway
Gateway of last resort is 10.255.13.2 to network 0.0.0.0

i*L1  0.0.0.0/0 [115/10] via 10.255.13.2, 00:02:41, GigabitEthernet0/1
                [115/10] via 10.255.12.2, 00:02:41, GigabitEthernet0/0
      ... (connected routes trimmed)
i L1     10.0.0.2/32 [115/20] via 10.255.12.2, 00:02:41, GigabitEthernet0/0
i L1     10.0.0.3/32 [115/20] via 10.255.13.2, 00:02:41, GigabitEthernet0/1
```

After leaking (end of Task 5), the server prefix appears with the real end-to-end cost
(R1→R2 10 + R2→R4 10 + R4→R5 10 + R5 Lo1 10 = 40):

```text
R1# show ip route isis | include ia
i ia     10.0.50.0/24 [115/40] via 10.255.12.2, 00:00:37, GigabitEthernet0/0
```

```text
R1# show isis database detail R2.00-00 level-1
...
  Metric: 10         IP 10.0.0.2/32
  Metric: 10         IP 10.255.12.0/30
  Metric: 30         IP-Interarea 10.0.50.0/24
```

```text
R4# show ip route isis | include 10.0.10.0
i L2     10.0.10.0/24 [115/30] via 10.255.24.1, 00:05:02, GigabitEthernet0/0
```

```text
R1# show ipv6 route isis
I1  ::/0 [115/10]
     via FE80::2, GigabitEthernet0/0
     via FE80::3, GigabitEthernet0/1
I1  2001:DB8::2/128 [115/20]
     via FE80::2, GigabitEthernet0/0
I1  2001:DB8::3/128 [115/20]
     via FE80::3, GigabitEthernet0/1
```

```text
R4# show ipv6 route isis | include 2001:DB8:0:10
I2  2001:DB8:0:10::/64 [115/30]
```

Depending on the IOS release, the prefixes of the border routers' Level-2-only links
(10.255.24.0/30, 10.255.34.0/30) may or may not appear in their Level-1 LSPs; the
filtered outputs above avoid relying on either behaviour.

## 11. Troubleshooting Scenarios

**Fault A — Leaking configured on only one border router**

- *Break it:* on R2, `router isis CORE` → `no redistribute isis ip level-2 into level-1 route-map L2-INTO-L1`.
- *Symptoms:* R1 now learns 10.0.50.0/24 only from R3, as `i ia [115/130]`. A more
  specific route beats the default, so **all** server traffic now uses the slow link —
  worse than having no leaking at all.
- *Diagnose:* `show ip route 10.0.50.0` on R1 (next hop 10.255.13.2, metric 130);
  `show isis database detail R2.00-00 level-1 | include Interarea` returns nothing.
- *Root cause:* leaked routes are more specific than the ATT default; when you leak,
  leak from every exit point consistently.
- *Fix:* restore the `redistribute isis ip level-2 into level-1` line on R2.

**Fault B — Single topology with IPv6 on only part of the network**

- *Break it:* on R4, remove `multi-topology` from `address-family ipv6` and on R4 Gi0/2
  remove `ipv6 router isis CORE`.
- *Symptoms:* IPv6 adjacencies across R4 reset; neighbors may log a topology or protocol
  mismatch, and IPv6 reachability to R5 is lost while IPv4 still works.
- *Diagnose:* `show clns protocol` on R4 no longer shows the IPv6 multi-topology;
  `show isis neighbors detail` lists different topologies on each side; `show ipv6 route
  isis` on R1 lacks 2001:db8:0:50::/64 although `show ip route` still has 10.0.50.0/24.
- *Root cause:* with multi-topology on some routers and single topology on others, the
  IPv6 topologies do not match, and in single-topology mode every IS-IS interface must
  also run IPv6.
- *Fix:* re-enable `multi-topology` under `address-family ipv6` and `ipv6 router isis
  CORE` on R4 Gi0/2.

**Fault C — L1 router without a default route**

- *Break it:* on R4, `interface GigabitEthernet0/0` and `interface GigabitEthernet0/1` →
  `shutdown` (R4 loses all Level-2 adjacencies).
- *Symptoms:* R5's `i*L1 0.0.0.0/0` disappears; R5 can still reach R4's loopback but
  nothing in area 49.0001.
- *Diagnose:* `show isis database level-1` on R5: `R4.00-00` now has ATT = 0.
- *Root cause:* a border router only sets ATT while it has Level-2 connectivity to
  another area. This is the protection that keeps L1 routers from black-holing traffic
  towards a disconnected border router.
- *Fix:* `no shutdown` on R4 Gi0/0 and Gi0/1.

## 12. Final Solution

Area 49.0001 contains R1 (L1) and two L1/L2 border routers R2 and R3; area 49.0002
contains R4 (L1/L2) and R5 (L1). Circuit types restrict each link to the level it needs,
every router uses wide metrics, and the R3–R4 backup link costs 100 for IPv4 and IPv6.
Level-1 routers reach other areas through the ATT default route; R2 and R3 leak only
10.0.50.0/24 into Level 1 so that the branch reaches the servers via R2. IPv6 runs in
multi-topology mode with link-local next hops. Configs:
[R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) ·
[R4](configs/final/R4.cfg) · [R5](configs/final/R5.cfg).

## 13. Lessons Learned

- IS-IS areas end on links: the L1/L2 router belongs entirely to one area, and Level-2 adjacencies ignore the area ID.
- `isis circuit-type` keeps unnecessary hellos and adjacencies off a link even when the router is L1/L2.
- The attached-bit default route makes L1 areas totally stubby by default, at the price of "nearest exit" routing.
- Leak selectively and from every exit; a leaked prefix is more specific than the default and pulls all its traffic.
- Wide metrics are required for multi-topology and should be the first line of every new IS-IS config.
- Multi-topology decouples IPv6 from IPv4 and lets you migrate router by router; it needs its own `isis ipv6 metric`.

> **ملاحظة:** راوتر Level-1 لا يرى مسارات المناطق الأخرى، بل يستخدم مساراً افتراضياً نحو أقرب راوتر L1/L2 يضبط الـ Attached bit؛ ولتوجيه بادئة مهمة عبر أفضل مخرج نستخدم Route leaking على كل راوترات الحدود.

## 14. Cleanup and Reset

1. Undo the section 11 faults (restore leaking on R2, multi-topology and `ipv6 router isis CORE` on R4, `no shutdown` on R4 Gi0/0–1), or reload the final configs.
2. To remove IS-IS from a router you want to reuse: `no router isis CORE`, `no route-map L2-INTO-L1`, `no ip prefix-list LEAK-SERVERS`, then remove leftover interface lines (`no isis circuit-type`, `no isis metric 100 level-2`, `no isis ipv6 metric 100 level-2`, `no isis network point-to-point`); check with `show running-config | include isis`.
3. Full reset: `write erase` and `reload` without saving on R1–R5.
4. GNS3: stop the nodes and delete the project, or rebuild it clean with `python3 tools/gns3_lab.py build ccna/22-is-is/labs/ccna-lab-22-02-multi-area-isis-ipv6 --replace`. CML: Stop → Wipe → Delete the lab.
