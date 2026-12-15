# Lab 22-01 — Single-Area Level-2 IS-IS for IPv4

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-22-01-single-area-isis` |
| Track / Module | CCNA — [22 IS-IS](../../README.md) (supplementary) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 75 minutes |
| Platforms | GNS3, EVE-NG, CML (Packet Tracer does not support IS-IS) |
| Requirements | Cisco IOSv 15.9 (CML reference image; CML-Free uses IOL-XE). 4 nodes — fits CML-Free |
| Exam mapping | Supplementary — beyond the CCNA 200-301 v1.1 blueprint; context for ENCOR 350-401 v1.2 1.3 (SD-Access underlay) |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

**Scope:** Supplementary — beyond the current exam blueprint

## 1. Objective

- Build a NET for each router from its Loopback0 address and explain every field.
- Enable IS-IS with `router isis`, `net`, `is-type level-2-only` and per-interface `ip router isis`.
- Advertise loopbacks with `passive-interface` and keep router-to-router links free of unnecessary DIS elections with `isis network point-to-point`.
- Observe a DIS election and a pseudonode LSP on the one link left as a broadcast circuit.
- Read `show isis neighbors`, `show clns interface`, `show isis database`, `show isis topology` and `show ip route isis`, and relate each to the link-state theory.

## 2. Scenario

A regional service provider is building a small aggregation core and has standardised on
IS-IS, the same protocol it already runs in the national backbone. The design team wants
a single flat Level-2 domain now so that new areas can be added later without
reconfiguring the core. Four routers are racked: R2 is the hub, R3 and R4 form a ring
with it, and R1 is connected to R2 through a shared Ethernet segment that will later
receive more routers, so it stays a broadcast circuit. Loopback1 on R1, R3 and R4
stands in for customer LANs.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Qty |
|---|---|---|---|
| R1 | Edge router on a broadcast circuit, simulated LAN 10.0.10.0/24 | Cisco IOSv 15.9 | 1 |
| R2 | Hub router, DIS on the R1 segment | Cisco IOSv 15.9 | 1 |
| R3, R4 | Ring routers, simulated LANs 10.0.30.0/24 and 10.0.40.0/24 | Cisco IOSv 15.9 | 2 |

Licensing and images: IOSv is a CML reference-platform image; GNS3 and EVE-NG need a
legally obtained image. CML-Free can run this lab (4 nodes) with IOL-XE through
`python3 tools/cml_lab.py ... --profile free`; IOL interfaces are named `Ethernet0/0`
and so on, and the tool renames them. Packet Tracer has no IS-IS support.

## 4. Topology

```mermaid
flowchart LR
    R1["R1<br/>Lo0 10.0.0.1<br/>Lo1 10.0.10.1/24"] -- "Gi0/0 .1 — 10.255.12.0/30 — Gi0/0 .2<br/>broadcast circuit (DIS = R2)" --- R2["R2<br/>Lo0 10.0.0.2"]
    R2 -- "Gi0/1 .1 — 10.255.23.0/30 — Gi0/0 .2<br/>point-to-point" --- R3["R3<br/>Lo0 10.0.0.3<br/>Lo1 10.0.30.1/24"]
    R2 -- "Gi0/2 .1 — 10.255.24.0/30 — Gi0/0 .2<br/>point-to-point" --- R4["R4<br/>Lo0 10.0.0.4<br/>Lo1 10.0.40.1/24"]
    R3 -- "Gi0/1 .1 — 10.255.34.0/30 — Gi0/1 .2<br/>point-to-point" --- R4
```

All routers: area 49.0001, `is-type level-2-only`, process tag `CORE`, default (narrow) metrics of 10.

## 5. IP Addressing Table

| Device | Interface | IPv4 | NET / IS-IS | Description |
|---|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | NET `49.0001.0100.0000.0001.00`, passive | Router ID / system ID source |
| R1 | Lo1 | 10.0.10.1/24 | passive | Simulated LAN |
| R1 | Gi0/0 | 10.255.12.1/30 | broadcast, priority 64 | To R2 Gi0/0 |
| R2 | Lo0 | 10.0.0.2/32 | NET `49.0001.0100.0000.0002.00`, passive | Router ID |
| R2 | Gi0/0 | 10.255.12.2/30 | broadcast, L2 priority 100 (DIS) | To R1 Gi0/0 |
| R2 | Gi0/1 | 10.255.23.1/30 | point-to-point | To R3 Gi0/0 |
| R2 | Gi0/2 | 10.255.24.1/30 | point-to-point | To R4 Gi0/0 |
| R3 | Lo0 | 10.0.0.3/32 | NET `49.0001.0100.0000.0003.00`, passive | Router ID |
| R3 | Lo1 | 10.0.30.1/24 | passive | Simulated LAN |
| R3 | Gi0/0 | 10.255.23.2/30 | point-to-point | To R2 Gi0/1 |
| R3 | Gi0/1 | 10.255.34.1/30 | point-to-point | To R4 Gi0/1 |
| R4 | Lo0 | 10.0.0.4/32 | NET `49.0001.0100.0000.0004.00`, passive | Router ID |
| R4 | Lo1 | 10.0.40.1/24 | passive | Simulated LAN |
| R4 | Gi0/0 | 10.255.24.2/30 | point-to-point | To R2 Gi0/2 |
| R4 | Gi0/1 | 10.255.34.2/30 | point-to-point | To R3 Gi0/1 |

## 6. VLAN Table

Not applicable — all links are routed router-to-router interfaces; there are no switches or VLANs.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/final/R3.cfg](configs/final/R3.cfg) |
| R4 | [configs/final/R4.cfg](configs/final/R4.cfg) |

There are no initial configs: start from blank routers. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Plan the NETs.** Derive the system ID from Loopback0 by padding each octet to
three digits and regrouping in fours: 10.0.0.3 → `010 000 000 003` → `0100.0000.0003`.
Write the NET as AFI 49, area `0001`, system ID, NSEL `00`: `49.0001.0100.0000.0003.00`.

**Task 2 — Addressing.** Configure the hostnames, loopbacks and interface addresses from
section 5 and bring the interfaces up. Confirm with `show ip interface brief`.

**Task 3 — Start the IS-IS process (all routers).**

```text
router isis CORE
 net 49.0001.0100.0000.0001.00          ! unique per router
 is-type level-2-only                   ! one database instead of L1 + L2
 log-adjacency-changes
```

The tag `CORE` is local; neighbors do not need the same tag. Nothing is advertised yet:
the NET only identifies the router.

**Task 4 — Enable IS-IS on the transit interfaces.**

```text
interface GigabitEthernet0/1
 ip router isis CORE
 isis network point-to-point            ! R2-R3, R2-R4 and R3-R4, on both ends
```

Leave R1 Gi0/0 and R2 Gi0/0 as the default broadcast type and add `isis priority 100
level-2` on R2 Gi0/0 so R2 wins the DIS election deterministically.

**Task 5 — Advertise the loopbacks.**

```text
router isis CORE
 passive-interface Loopback0
 passive-interface Loopback1
```

`passive-interface` makes IS-IS advertise the prefix without sending hellos. Note that
unlike OSPF, the /24 on Loopback1 is advertised as a /24 — IS-IS does not turn loopbacks
into host routes.

**Task 6 — Verify adjacencies.** On R2 run `show isis neighbors`: three neighbors, type
`L2`, state `UP`. R1 appears with circuit ID `R2.01` (the pseudonode), R3 and R4 with
circuit ID `00` (point-to-point).

**Task 7 — Examine the circuit.** `show clns interface GigabitEthernet0/0` on R1 and R2:
CLNS MTU 1497, circuit type, Level-2 metric 10, priority 64 versus 100 and the DIS ID.

**Task 8 — Examine the database and SPF result.** `show isis database` on every router
must list the same five LSPs: four router LSPs (`Rn.00-00`) and one pseudonode LSP
(`R2.01-00`). Then `show isis database detail R4.00-00` and `show isis topology`.

**Task 9 — Verify routing.** `show ip route isis` on R1 and R4. All remote loopbacks,
LANs and transit links appear as `i L2` with AD 115. On R4, the R2–R3 link
10.255.23.0/30 has two equal-cost next hops. Finally ping between the simulated LANs:
`ping 10.0.40.1 source 10.0.10.1` on R1.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show isis neighbors` | R2 | R1, R3, R4 `L2 UP`; circuit ID `R2.01` on Gi0/0 |
| `show clns interface Gi0/0` | R1 | Broadcast circuit, MTU 1497, L2 priority 64, DIS `R2.01` |
| `show clns protocol` | any | Tag CORE, `IS-IS Router`, system ID, area 49.0001, `level-2` only, narrow metrics, passive interfaces |
| `show isis database` | all | Identical list: R1–R4 `.00-00` plus `R2.01-00`; holdtime below 1200 |
| `show isis database detail R2.01-00` | any | The pseudonode lists R1 and R2 with metric 0 |
| `show isis topology` | R1 | R2 at metric 10, R3 and R4 at 20 via R2 |
| `show ip route isis` | R1, R4 | `i L2` routes, `[115/20]` and `[115/30]`, ECMP on R4 to 10.255.23.0/30 |
| `ping 10.0.40.1 source 10.0.10.1` | R1 | End-to-end reachability between simulated LANs |

## 10. Expected Output

Representative output (holdtimes, sequence numbers and checksums will differ):

```text
R2# show isis neighbors

Tag CORE:
System Id       Type Interface     IP Address      State Holdtime Circuit Id
R1              L2   Gi0/0         10.255.12.1     UP    27       R2.01
R3              L2   Gi0/1         10.255.23.2     UP    26       00
R4              L2   Gi0/2         10.255.24.2     UP    28       00
```

```text
R1# show clns interface GigabitEthernet0/0
GigabitEthernet0/0 is up, line protocol is up
  Checksums enabled, MTU 1497, Encapsulation SAP
  ...
  Routing Protocol: IS-IS (CORE)
    Circuit Type: level-1-2
    Interface number 0x0, local circuit ID 0x1
    Level-2 Metric: 10, Priority: 64, Circuit ID: R2.01
    DR ID: R2.01
    Number of active level-2 adjacencies: 1
    Next IS-IS LAN Level-2 Hello in 5 seconds
```

The circuit type still reads `level-1-2` (the interface default); the router-wide
`is-type level-2-only` is what limits the router to Level 2.

```text
R1# show isis database

Tag CORE:
IS-IS Level-2 Link State Database:
LSPID                 LSP Seq Num  LSP Checksum  LSP Holdtime/Rcvd ATT/P/OL
R1.00-00            * 0x00000004   0x5D1E                1101/*         0/0/0
R2.00-00              0x00000005   0x8C42                1087/1199      0/0/0
R2.01-00              0x00000002   0x2B7F                1087/1199      0/0/0
R3.00-00              0x00000004   0xA813                1093/1199      0/0/0
R4.00-00              0x00000004   0x41C9                1096/1199      0/0/0
```

The asterisk marks the router's own LSP. `R2.01-00` is the pseudonode for the R1–R2 segment.

```text
R1# show isis topology

Tag CORE:
IS-IS TID 0 paths to level-2 routers
System Id            Metric     Next-Hop             Interface   SNPA
R1                   --
R2                   10         R2                   Gi0/0       5254.0012.0002
R3                   20         R2                   Gi0/0       5254.0012.0002
R4                   20         R2                   Gi0/0       5254.0012.0002
```

```text
R4# show ip route isis | begin Gateway
Gateway of last resort is not set

      10.0.0.0/8 is variably subnetted, 14 subnets, 3 masks
i L2     10.0.0.1/32 [115/30] via 10.255.24.1, 00:06:12, GigabitEthernet0/0
i L2     10.0.0.2/32 [115/20] via 10.255.24.1, 00:06:12, GigabitEthernet0/0
i L2     10.0.0.3/32 [115/20] via 10.255.34.1, 00:06:12, GigabitEthernet0/1
i L2     10.0.10.0/24 [115/30] via 10.255.24.1, 00:06:12, GigabitEthernet0/0
i L2     10.0.30.0/24 [115/20] via 10.255.34.1, 00:06:12, GigabitEthernet0/1
i L2     10.255.12.0/30 [115/20] via 10.255.24.1, 00:06:12, GigabitEthernet0/0
i L2     10.255.23.0/30 [115/20] via 10.255.34.1, 00:06:12, GigabitEthernet0/1
                        [115/20] via 10.255.24.1, 00:06:12, GigabitEthernet0/0
```

Every hop costs 10, and the passive loopbacks are advertised with their interface metric
of 10, so R4 reaches R2's loopback at 10 + 10 = 20.

## 11. Troubleshooting Scenarios

**Fault A — Interface not enabled for IS-IS**

- *Break it:* on R3 Gi0/1, `no ip router isis CORE`.
- *Symptoms:* the R3–R4 adjacency disappears (`%CLNS-5-ADJCHANGE ... Down`). R4 still
  reaches 10.0.30.0/24, now at metric 30 via R2; 10.255.34.0/30 vanishes from every
  routing table except R3's and R4's connected entries.
- *Diagnose:* `show clns interface Gi0/1` on R3 no longer lists "Routing Protocol:
  IS-IS"; `show isis neighbors` on R4 lacks R3 on Gi0/1.
- *Root cause:* the NET identifies the router, but each interface has to be enabled with
  `ip router isis` (or `passive-interface` for stub networks).
- *Fix:* `ip router isis CORE` on R3 Gi0/1 (the `isis network point-to-point` line is
  kept or must be re-added depending on IOS release; check the running config).

**Fault B — LAN prefix not advertised**

- *Break it:* on R4, `router isis CORE` → `no passive-interface Loopback1`.
- *Symptoms:* R1 cannot ping 10.0.40.1 from 10.0.10.1; `show ip route 10.0.40.0` on R1
  returns `% Subnet not in table`. All adjacencies remain Up.
- *Diagnose:* `show isis database detail R4.00-00` lists 10.0.0.4/32 and the transit
  links, but not 10.0.40.0/24.
- *Root cause:* Loopback1 is not part of IS-IS at all, so R4 does not put its prefix in its LSP.
- *Fix:* `passive-interface Loopback1` under `router isis CORE`.

**Fault C — DIS preemption (observation exercise)**

- *Break it:* on R1 Gi0/0, `isis priority 127 level-2`.
- *Symptoms:* within one hello interval R1 becomes DIS: `show isis neighbors` on R2 shows
  circuit ID `R1.01`, and `show isis database` shows `R1.01-00` while `R2.01-00` is purged
  (it briefly appears with holdtime 0).
- *Explanation:* unlike OSPF, the IS-IS DIS election is preemptive. On a busy LAN an
  unstable high-priority router causes repeated pseudonode changes and SPF runs.
- *Fix / restore:* `no isis priority 127 level-2` on R1 Gi0/0 (R2 takes over again).

## 12. Final Solution

All four routers run IS-IS process `CORE` as Level-2-only routers in area 49.0001 with
NETs derived from Loopback0 and the default narrow metric of 10. Router-to-router links
in the ring are point-to-point circuits; the R1–R2 segment is a broadcast circuit on
which R2 (L2 priority 100) is the DIS and originates pseudonode `R2.01`. Loopbacks are
advertised through `passive-interface`. Configs:
[R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) · [R4](configs/final/R4.cfg).

## 13. Lessons Learned

- The NET only identifies the router and its area; IS-IS runs on an interface only after `ip router isis` or `passive-interface`.
- `is-type level-2-only` gives a single database in a flat design and makes later growth into areas straightforward.
- On two-router Ethernet links, `isis network point-to-point` removes the DIS, the pseudonode and periodic CSNPs.
- The DIS election is preemptive and there is no backup DIS; set priorities deliberately.
- Default metrics are 10 everywhere, regardless of bandwidth; the IS-IS AD on IOS is 115.
- Loopbacks are advertised with their real mask, not as /32 host routes.

> **ملاحظة:** الـ NET وحده لا يشغّل IS-IS على أي واجهة؛ يجب إضافة `ip router isis` على الواجهة أو `passive-interface` للشبكات الطرفية.

## 14. Cleanup and Reset

1. Undo any change from section 11 (`ip router isis CORE` on R3 Gi0/1, `passive-interface Loopback1` on R4, `no isis priority 127 level-2` on R1 Gi0/0), or reload the final configs.
2. To remove IS-IS from a router you want to reuse: `no router isis CORE`, then remove leftover interface lines (`no isis network point-to-point`, `no isis priority 100 level-2`); check with `show running-config | include isis`.
3. Full reset: `write erase` and `reload` without saving on R1–R4.
4. GNS3: stop the nodes and delete the project, or rebuild it clean with `python3 tools/gns3_lab.py build ccna/22-is-is/labs/ccna-lab-22-01-single-area-isis --replace`. CML: Stop → Wipe → Delete the lab.
