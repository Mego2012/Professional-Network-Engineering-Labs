# Lab 03-01 — Multi-Area OSPF with Totally Stubby and NSSA Areas

**Scope:** Exam — ENCOR 350-401 v1.2 (Infrastructure: Layer 3 — OSPF multiple areas, area types, summarization, filtering, network types)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-03-01-multi-area-ospf-stub-nssa` |
| Track / Module | CCNP ENCOR — [03 OSPF Advanced](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9 (CML reference image; CML-Free uses IOL-XE). 5 nodes — fits CML-Free |
| Image | Cisco IOSv 15.9(3)M (all routers) |
| Exam mapping | ENCOR 350-401 v1.2 — Infrastructure / Layer 3: OSPF area types, multi-area, summarization, filtering, network types |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Build a three-area OSPFv2 domain with two ABRs and two ASBRs.
- Convert area 10 to stub and then to totally stubby; convert area 20 to NSSA with a default route.
- Summarize area 10 on its ABR and the external routes on the backbone ASBR.
- Filter a transit prefix from entering area 20 with `area filter-list`.
- Identify every LSA type in each area's LSDB and explain why it is (or is not) there.
- Compare point-to-point and broadcast network types on Ethernet.

## 2. Scenario

A regional enterprise has a backbone (area 0) with an Internet-edge router R1
that injects external partner routes (172.31.0.0/16). The branch-office area 10
has small routers that must keep a minimal routing table. Area 20 is a
manufacturing site that has its own external connection (172.20.1.0/24 behind
R5) which must be visible to the rest of the company, while the manufacturing
site must not learn about the head-office infrastructure link to area 10.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Backbone router, ASBR (Type 5) | IOSv 15.9 | 1 |
| R2 | ABR area 0 / area 10 (totally stubby) | IOSv 15.9 | 1 |
| R3 | Internal router area 10 | IOSv 15.9 | 1 |
| R4 | ABR area 0 / area 20 (NSSA), Type 7→5 translator | IOSv 15.9 | 1 |
| R5 | Internal router area 20, ASBR (Type 7) | IOSv 15.9 | 1 |

## 4. Topology

```mermaid
flowchart LR
    subgraph AREA10["Area 10 — totally stubby"]
        R3["R3<br/>Lo0 10.0.0.3<br/>LANs 10.10.1.0/24, 10.10.2.0/24"]
    end
    subgraph AREA0["Area 0"]
        R2["R2 ABR<br/>Lo0 10.0.0.2"]
        R1["R1 ASBR<br/>Lo0 10.0.0.1<br/>LAN 10.0.10.0/24<br/>ext 172.31.1.0/24, 172.31.2.0/24"]
        R4["R4 ABR<br/>Lo0 10.0.0.4"]
    end
    subgraph AREA20["Area 20 — NSSA"]
        R5["R5 ASBR<br/>Lo0 10.0.0.5<br/>LAN 10.20.1.0/24<br/>ext 172.20.1.0/24"]
    end
    R3 -- "Gi0/1 — Gi0/2<br/>10.255.10.0/30 (broadcast)" --- R2
    R2 -- "Gi0/1 — Gi0/1<br/>10.255.1.0/30 (point-to-point)" --- R1
    R1 -- "Gi0/2 — Gi0/1<br/>10.255.2.0/30 (broadcast, DR)" --- R4
    R4 -- "Gi0/2 — Gi0/1<br/>10.255.20.0/30 (broadcast)" --- R5
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | OSPF area | Network type |
|---|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | 0 | loopback |
| R1 | Gi0/0 | 10.0.10.1/24 | 0 (passive) | broadcast |
| R1 | Gi0/1 | 10.255.1.1/30 | 0 | point-to-point |
| R1 | Gi0/2 | 10.255.2.1/30 | 0 | broadcast |
| R2 | Lo0 | 10.0.0.2/32 | 0 | loopback |
| R2 | Gi0/1 | 10.255.1.2/30 | 0 | point-to-point |
| R2 | Gi0/2 | 10.255.10.1/30 | 10 | broadcast |
| R3 | Lo0 | 10.0.0.3/32 | 10 | loopback |
| R3 | Gi0/0 | 10.10.1.1/24 | 10 (passive) | broadcast |
| R3 | Lo1 | 10.10.2.1/24 | 10 | point-to-point (advertised as /24) |
| R3 | Gi0/1 | 10.255.10.2/30 | 10 | broadcast |
| R4 | Lo0 | 10.0.0.4/32 | 0 | loopback |
| R4 | Gi0/1 | 10.255.2.2/30 | 0 | broadcast |
| R4 | Gi0/2 | 10.255.20.1/30 | 20 | broadcast |
| R5 | Lo0 | 10.0.0.5/32 | 20 | loopback |
| R5 | Gi0/0 | 10.20.1.1/24 | 20 (passive) | broadcast |
| R5 | Gi0/1 | 10.255.20.2/30 | 20 | broadcast |

External (static to Null0, redistributed): R1 172.31.1.0/24 and 172.31.2.0/24 (summarized as 172.31.0.0/16, Type 5); R5 172.20.1.0/24 (Type 7, translated by R4).

## 6. VLAN Table

Not applicable — routed point-to-point and LAN interfaces only, no 802.1Q.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/final/R3.cfg](configs/final/R3.cfg) |
| R4 | [configs/final/R4.cfg](configs/final/R4.cfg) |
| R5 | [configs/final/R5.cfg](configs/final/R5.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Normal multi-area OSPF (all routers)**

Configure interfaces, then OSPF with a consistent reference bandwidth and passive
interfaces by default. Example for R2:

```text
router ospf 1
 router-id 10.0.0.2
 auto-cost reference-bandwidth 100000
 passive-interface default
 no passive-interface GigabitEthernet0/1
 no passive-interface GigabitEthernet0/2
 network 10.0.0.2 0.0.0.0 area 0
 network 10.255.1.0 0.0.0.3 area 0
 network 10.255.10.0 0.0.0.3 area 10
```

Set `ip ospf network point-to-point` on R1 Gi0/1 and R2 Gi0/1, and on R3 Lo1 so
it is advertised as a /24 rather than a /32.

**Task 2 — External routes on R1 with summarization**

```text
ip route 172.31.1.0 255.255.255.0 Null0
ip route 172.31.2.0 255.255.255.0 Null0
router ospf 1
 redistribute static subnets
 summary-address 172.31.0.0 255.255.0.0
```

Record `show ip ospf database` on R3 now: it contains Type 3, 4 and 5 LSAs.

**Task 3 — Area 10 stub, then totally stubby**

On R2 and R3: `area 10 stub`. The adjacency resets (the stub flag changes in
Hellos). R3 loses the Type 5 and Type 4 LSAs and gains `O*IA 0.0.0.0/0`. Then on
R2 only: `area 10 stub no-summary`. R3's table now contains only area-10
routes plus the default.

**Task 4 — Inter-area summary of area 10 (R2)**

```text
router ospf 1
 area 10 range 10.10.0.0 255.255.0.0
```

R1 and R4 see a single `O IA 10.10.0.0/16`; R2 installs `10.10.0.0/16 is a summary, Null0`.

**Task 5 — Area 20 NSSA with default route and external on R5**

```text
! R4 and R5
router ospf 1
 area 20 nssa
! R4 additionally
router ospf 1
 area 20 nssa default-information-originate
! R5
ip route 172.20.1.0 255.255.255.0 Null0
router ospf 1
 redistribute static subnets
```

**Task 6 — Filter the area 10 transit link from area 20 (R4)**

```text
ip prefix-list FILTER-TO-AREA20 seq 5 deny 10.255.10.0/30
ip prefix-list FILTER-TO-AREA20 seq 10 permit 0.0.0.0/0 le 32
router ospf 1
 area 20 filter-list prefix FILTER-TO-AREA20 in
```

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip ospf neighbor` | all | All adjacencies FULL; R1–R2 shows state `FULL/  -` (no DR) |
| `show ip ospf interface brief` | R1 | Gi0/1 `P2P`, Gi0/2 `DR` or `BDR` |
| `show ip ospf` | R2, R4 | "area border router", area 10 "stub area, no summary LSA", area 20 "NSSA" |
| `show ip route ospf` | R3 | Only `O` routes in area 10 plus `O*IA 0.0.0.0/0` |
| `show ip route ospf` | R1 | `O IA 10.10.0.0/16`, `O E2 172.20.1.0/24` (translated) |
| `show ip route ospf` | R5 | `O IA` routes, `O*N2 0.0.0.0/0`, **no** 10.255.10.0/30 |
| `show ip ospf database nssa-external` | R4 | Type 7 for 172.20.1.0 from 10.0.0.5 and the default it originated |
| `show ip ospf database external` | R1 | Type 5 172.31.0.0/16 and translated 172.20.1.0 advertised by 10.0.0.4 |
| `show ip ospf database` | R3 | Only Router, Network and one Summary Net (0.0.0.0) LSA |

## 10. Expected Output

Representative output:

```text
R3# show ip route ospf
Gateway of last resort is 10.255.10.1 to network 0.0.0.0

O*IA  0.0.0.0/0 [110/101] via 10.255.10.1, 00:02:11, GigabitEthernet0/1
```

```text
R3# show ip ospf database

            OSPF Router with ID (10.0.0.3) (Process ID 1)

                Router Link States (Area 10)

Link ID         ADV Router      Age         Seq#       Checksum Link count
10.0.0.2        10.0.0.2        131         0x80000004 0x00A1B2 1
10.0.0.3        10.0.0.3        129         0x80000005 0x00C3D4 4

                Net Link States (Area 10)

Link ID         ADV Router      Age         Seq#       Checksum
10.255.10.2     10.0.0.3        129         0x80000001 0x004E5F

                Summary Net Link States (Area 10)

Link ID         ADV Router      Age         Seq#       Checksum
0.0.0.0         10.0.0.2        140         0x80000001 0x0091A2
```

```text
R1# show ip route ospf
      10.0.0.0/8 is variably subnetted, 12 subnets, 4 masks
O        10.0.0.2/32 [110/101] via 10.255.1.2, 00:05:40, GigabitEthernet0/1
O IA     10.0.0.3/32 [110/201] via 10.255.1.2, 00:03:15, GigabitEthernet0/1
O        10.0.0.4/32 [110/101] via 10.255.2.2, 00:05:40, GigabitEthernet0/2
O IA     10.0.0.5/32 [110/201] via 10.255.2.2, 00:04:02, GigabitEthernet0/2
O IA     10.10.0.0/16 [110/201] via 10.255.1.2, 00:03:15, GigabitEthernet0/1
O IA     10.20.1.0/24 [110/201] via 10.255.2.2, 00:04:02, GigabitEthernet0/2
O IA     10.255.10.0/30 [110/200] via 10.255.1.2, 00:05:40, GigabitEthernet0/1
O IA     10.255.20.0/30 [110/200] via 10.255.2.2, 00:05:40, GigabitEthernet0/2
      172.20.0.0/24 is subnetted, 1 subnets
O E2     172.20.1.0 [110/20] via 10.255.2.2, 00:03:50, GigabitEthernet0/2
```

R3's loopback 10.0.0.3/32 lies outside the 10.10.0.0/16 range, so it is still
advertised as its own `O IA` route; only 10.10.1.0/24 and 10.10.2.0/24 are
summarized. The 172.31.0.0/16 summary is R1's own and does not appear in its
OSPF table (R1 installs `172.31.0.0/16 is a summary, Null0` instead).

```text
R5# show ip route ospf | include N2|0.0.0.0
O*N2  0.0.0.0/0 [110/1] via 10.255.20.1, 00:02:44, GigabitEthernet0/1
```

## 11. Troubleshooting Scenarios

**Fault A — Stub flag mismatch**

- *Break it:* on R3 `router ospf 1` → `no area 10 stub`.
- *Symptoms:* R2–R3 adjacency drops and does not return. `debug ip ospf hello` on R2 shows
  `Hello from 10.0.0.3 with mismatched Stub/Transit area option bit`.
- *Diagnose:* `show ip ospf` on both routers — area 10 type differs.
- *Root cause:* the E-bit in Hellos must match for all routers in the area.
- *Fix:* `area 10 stub` on R3.

**Fault B — NSSA without default route**

- *Break it:* on R4 `router ospf 1` → `no area 20 nssa default-information-originate` then `area 20 nssa`.
- *Symptoms:* R5 cannot ping 172.31.1.1-range destinations (R1's externals); `show ip route 172.31.0.0` on R5 returns nothing, while inter-area routes still work.
- *Diagnose:* `show ip ospf database` on R5 — no Type 5, no Type 7 default.
- *Root cause:* NSSAs block Type 5 LSAs and do not receive an automatic default.
- *Fix:* restore `area 20 nssa default-information-originate` (or use `no-summary` for totally NSSA).

**Fault C — Summary configured on the wrong router**

- *Break it:* remove `area 10 range` from R2 and configure it on R1.
- *Symptoms:* R1 still shows two separate `O IA` /24 routes for 10.10.1.0 and 10.10.2.0; R4 likewise.
- *Diagnose:* `show ip ospf` on R1 — it is not an ABR for area 10, so the command has no effect.
- *Fix:* configure `area 10 range 10.10.0.0 255.255.0.0` on R2, the ABR for area 10.

**Fault D — MTU mismatch**

- *Break it:* on R5 `interface Gi0/1` → `ip mtu 1400`.
- *Symptoms:* R4–R5 neighbour stuck in `EXSTART/EXCHANGE`; `%OSPF-5-ADJCHG ... from EXCHANGE to DOWN, Neighbor Down: Too many retransmissions`.
- *Diagnose:* `show ip ospf neighbor`, `show ip interface Gi0/1 | include MTU` on both sides.
- *Fix:* `no ip mtu` on R5 (matching MTUs is preferred over `ip ospf mtu-ignore`).

## 12. Final Solution

Area 0 contains R1, R2 and R4; area 10 is totally stubby (R3 sees only a
default plus intra-area routes) and is summarized as 10.10.0.0/16 by R2; area 20
is an NSSA with a Type 7 default from R4, and R5's external 172.20.1.0/24 is
translated by R4 into a Type 5 LSA. R1 summarizes its externals as
172.31.0.0/16. R4 filters 10.255.10.0/30 from area 20.
Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) ·
[R3](configs/final/R3.cfg) · [R4](configs/final/R4.cfg) · [R5](configs/final/R5.cfg).

## 13. Lessons Learned

- Area type must be configured on **every** router in the area; `no-summary` only matters on the ABR.
- NSSAs need an explicit default route; totally stubby areas get one automatically.
- Summaries can only be configured where LSAs are generated: `area range` on ABRs, `summary-address` on ASBRs/translators.
- Use the same `auto-cost reference-bandwidth` everywhere or costs become inconsistent.
- Reading the LSDB by type is the fastest way to prove what an area design actually does.

> **ملاحظة:** منطقة NSSA لا تحصل على مسار افتراضي تلقائياً، بخلاف المنطقة stub؛ يجب إضافة `default-information-originate` على الـ ABR.

## 14. Cleanup and Reset

1. Reverse the troubleshooting breaks first (area type mismatches, filter-list, summary ranges) so the final configs match `configs/final`.
2. To remove OSPF from a router: `no router ospf 1`, then check `show running-config | include ospf` for interface-level leftovers.
3. Full reset: `write erase` and `reload` without saving on all five routers.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/03-ospf-advanced/labs/encor-lab-03-01-multi-area-ospf-stub-nssa --replace`. CML: Stop → Wipe → Delete the lab.
