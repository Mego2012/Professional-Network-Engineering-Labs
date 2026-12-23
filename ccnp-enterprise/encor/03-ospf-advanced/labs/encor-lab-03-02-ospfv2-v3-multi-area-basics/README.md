# Lab 03-02 — Dual-Stack Multi-Area OSPFv2 and OSPFv3 Basics

**Scope:** Exam — ENCOR 350-401 v1.2 (3.2.b simple OSPFv2/v3 environments with multiple normal areas; link-state concepts for 3.2.a).

| Item | Value |
|---|---|
| Lab ID | `encor-lab-03-02-ospfv2-v3-multi-area-basics` |
| Track / Module | CCNP ENCOR — [03 OSPF Advanced](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 75 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9 (CML reference image; CML-Free uses IOL-XE). 4 nodes — fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 3.2.b, 3.2.a; CCNA 200-301 v1.1 — 3.4.a–d; ENARSI 300-410 v1.1 — 1.10.a |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Enable OSPFv2 and OSPFv3 per interface in three normal areas (0, 1, 2) with explicit router IDs.
- Explain why OSPFv3 needs an IPv4-format router ID and uses link-local next hops.
- Observe the DR/BDR election on a broadcast segment and compare it with point-to-point links.
- Use passive interfaces for LAN segments and verify that no neighbor forms on them.
- Read the LSDB by LSA type (router, network, summary/inter-area-prefix) and relate it to `O`, `O IA`, `OI` routes.

## 2. Scenario

A company is opening two branch areas off a backbone formed by two ABRs. The design standard is: every router dual-stack, OSPF enabled
on interfaces (no `network` statements), router ID = Loopback0, point-to-point network type on every routed link that has only two
routers, the backbone segment left as broadcast because more routers will join it later, and reference bandwidth 10 Gb/s.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Area 1 internal | IOSv 15.9(3)M | 1 |
| R2 | ABR 0/1, DR (priority 100) | IOSv 15.9(3)M | 1 |
| R3 | ABR 0/2, BDR (priority 50) | IOSv 15.9(3)M | 1 |
| R4 | Area 2 internal | IOSv 15.9(3)M | 1 |

## 4. Topology

```mermaid
flowchart LR
    R1["R1<br/>Lo0 10.0.0.1<br/>Lo1 10.1.10.1/24"] -- "Gi0/0 — Gi0/0<br/>10.255.12.0/30<br/>2001:db8:ffff:12::/64<br/>area 1 p2p" --- R2["R2 (ABR)<br/>Lo0 10.0.0.2"]
    R2 -- "Gi0/1 — Gi0/1<br/>10.255.0.0/24<br/>2001:db8:ffff::/64<br/>area 0 broadcast" --- R3["R3 (ABR)<br/>Lo0 10.0.0.3"]
    R3 -- "Gi0/0 — Gi0/0<br/>10.255.34.0/30<br/>2001:db8:ffff:34::/64<br/>area 2 p2p" --- R4["R4<br/>Lo0 10.0.0.4<br/>Lo1 10.2.10.1/24"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | Area |
|---|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | 2001:db8::1/128 | 1 |
| R1 | Lo1 (passive) | 10.1.10.1/24 | 2001:db8:1:10::1/64 | 1 |
| R1 | Gi0/0 | 10.255.12.1/30 | 2001:db8:ffff:12::1/64 | 1 |
| R2 | Lo0 | 10.0.0.2/32 | 2001:db8::2/128 | 0 |
| R2 | Gi0/0 | 10.255.12.2/30 | 2001:db8:ffff:12::2/64 | 1 |
| R2 | Gi0/1 | 10.255.0.2/24 | 2001:db8:ffff::2/64 | 0 |
| R3 | Lo0 | 10.0.0.3/32 | 2001:db8::3/128 | 0 |
| R3 | Gi0/1 | 10.255.0.3/24 | 2001:db8:ffff::3/64 | 0 |
| R3 | Gi0/0 | 10.255.34.1/30 | 2001:db8:ffff:34::1/64 | 2 |
| R4 | Lo0 | 10.0.0.4/32 | 2001:db8::4/128 | 2 |
| R4 | Lo1 (passive) | 10.2.10.1/24 | 2001:db8:2:10::1/64 | 2 |
| R4 | Gi0/0 | 10.255.34.2/30 | 2001:db8:ffff:34::2/64 | 2 |

## 6. VLAN Table

Not applicable — routed links only; the branch LANs are simulated with Loopback1.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/final/R3.cfg](configs/final/R3.cfg) |
| R4 | [configs/final/R4.cfg](configs/final/R4.cfg) |

## 8. Implementation Steps

**Task 1 — Addressing and IPv6 routing**

Configure the addressing table and `ipv6 unicast-routing` on all routers. Verify with `show ip interface brief` and `show ipv6 interface brief`.

**Task 2 — OSPF processes and router IDs (all routers)**

```text
router ospf 1
 router-id 10.0.0.1
 auto-cost reference-bandwidth 10000
ipv6 router ospf 1
 router-id 10.0.0.1
 auto-cost reference-bandwidth 10000
```

Use each router's Loopback0 address. Without IPv4 addresses on the box, OSPFv3 would refuse to start until you set `router-id` — it is always a 32-bit value.

**Task 3 — Enable OSPF per interface**

```text
interface GigabitEthernet0/0
 ip ospf 1 area 1
 ipv6 ospf 1 area 1
```

Repeat for every interface with the area from the addressing table. An ABR is simply a router with interfaces in area 0 and another area.

**Task 4 — Network types**

On the R1–R2 and R3–R4 links and on Loopback1: `ip ospf network point-to-point` and `ipv6 ospf network point-to-point`.
Leave R2–R3 Gi0/1 as broadcast and set `ip ospf priority 100` / `ipv6 ospf priority 100` on R2, 50 on R3.
After the change, `clear ip ospf process` and `clear ipv6 ospf process` on R2 and R3 (answer `yes`) — the DR election is not pre-emptive.

**Task 5 — Passive LAN interfaces (R1, R4)**

```text
router ospf 1
 passive-interface Loopback1
ipv6 router ospf 1
 passive-interface Loopback1
```

**Task 6 — Read adjacencies and the LSDB**

1. `show ip ospf neighbor` and `show ipv6 ospf neighbor` on R2: R1 in state `FULL/  -` (point-to-point, no DR) and R3 in `FULL/BDR`.
2. `show ip ospf interface brief` on R2: Gi0/1 state `DR`, Gi0/0 state `P2P`, costs 10.
3. On R1 `show ip ospf database`: area 1 holds router LSAs (type 1) for R1 and R2 and summary LSAs (type 3) generated by R2 for every prefix of areas 0 and 2. There is no type 2 in area 1 — no DR on point-to-point links.
4. On R2 `show ip ospf database network` shows the single type 2 LSA for 10.255.0.0/24 originated by the DR.
5. On R1 `show ipv6 ospf database`: note the separate **Link (type 8)** and **Intra Area Prefix (type 9)** LSAs — in OSPFv3 prefixes moved out of router/network LSAs.

**Task 7 — Routing tables and path cost**

On R1: `show ip route ospf` and `show ipv6 route ospf`. Predict and confirm the cost to 10.2.10.0/24: 10 (R1–R2) + 10 (R2–R3) + 10 (R3–R4) + 1 (Lo1) = 31.
Then ping R4's Lo1 from R1's Lo1 for both families: `ping 10.2.10.1 source Loopback1`, `ping 2001:db8:2:10::1 source Loopback1`.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip ospf neighbor` / `show ipv6 ospf neighbor` | R2 | R1 `FULL/ -`, R3 `FULL/BDR` |
| `show ip ospf interface brief` | R2 | Area per interface; Gi0/1 DR, Gi0/0 P2P; cost 10 |
| `show ip ospf` | R2 | `It is an area border router`, number of areas 2 |
| `show ip ospf database` | R1 | Types 1 and 3 only in area 1 |
| `show ip route ospf` | R1 | `O IA 10.2.10.0/24 [110/31]`, `O IA 10.0.0.4/32 [110/31]` |
| `show ipv6 route ospf` | R1 | `OI 2001:DB8:2:10::/64 [110/31]` via a `FE80::` next hop |
| `show ip protocols` | R4 | Router ID 10.0.0.4, passive interface Loopback1 |

## 10. Expected Output

Representative output:

```text
R2# show ip ospf neighbor
Neighbor ID     Pri   State           Dead Time   Address         Interface
10.0.0.1          0   FULL/  -        00:00:35    10.255.12.1     GigabitEthernet0/0
10.0.0.3         50   FULL/BDR        00:00:31    10.255.0.3      GigabitEthernet0/1
```

```text
R1# show ip route ospf
      10.0.0.0/8 is variably subnetted, 9 subnets, 3 masks
O IA     10.0.0.2/32 [110/11] via 10.255.12.2, 00:06:12, GigabitEthernet0/0
O IA     10.0.0.3/32 [110/21] via 10.255.12.2, 00:06:12, GigabitEthernet0/0
O IA     10.0.0.4/32 [110/31] via 10.255.12.2, 00:05:40, GigabitEthernet0/0
O IA     10.2.10.0/24 [110/31] via 10.255.12.2, 00:05:40, GigabitEthernet0/0
O IA     10.255.0.0/24 [110/20] via 10.255.12.2, 00:06:12, GigabitEthernet0/0
O IA     10.255.34.0/30 [110/30] via 10.255.12.2, 00:05:40, GigabitEthernet0/0
```

```text
R1# show ipv6 route ospf
OI  2001:DB8:2:10::/64 [110/31]
     via FE80::5054:FF:FE02:0, GigabitEthernet0/0
OI  2001:DB8:FFFF::/64 [110/20]
     via FE80::5054:FF:FE02:0, GigabitEthernet0/0
```

```text
R1# show ip ospf database
            OSPF Router with ID (10.0.0.1) (Process ID 1)
                Router Link States (Area 1)
Link ID         ADV Router      Age         Seq#       Checksum Link count
10.0.0.1        10.0.0.1        412         0x80000004 0x00A1B2 4
10.0.0.2        10.0.0.2        409         0x80000003 0x00C3D4 2
                Summary Net Link States (Area 1)
Link ID         ADV Router      Age         Seq#       Checksum
10.0.0.2        10.0.0.2        409         0x80000001 0x0012AB
10.0.0.3        10.0.0.2        399         0x80000001 0x0034CD
10.2.10.0       10.0.0.2        360         0x80000001 0x0056EF
```

## 11. Troubleshooting Scenarios

**Fault A — Area mismatch**

- *Break it:* on R4 Gi0/0 `ip ospf 1 area 0`.
- *Symptoms:* no IPv4 neighbor R3–R4 (IPv6 still forms); R3 logs `%OSPF-4-ERRRCV: Received invalid packet: mismatched area ID`.
- *Diagnose:* `show ip ospf interface Gi0/0` on both routers; compare the `Area` field.
- *Fix:* `ip ospf 1 area 2` on R4 Gi0/0.

**Fault B — Network type mismatch**

- *Break it:* on R1 Gi0/0 `no ip ospf network point-to-point` (back to broadcast) while R2 stays point-to-point.
- *Symptoms:* the adjacency may reach FULL but R1 has no routes beyond R2, or routes flap; `show ip ospf database router 10.0.0.1` shows a transit link while R2 describes a point-to-point link.
- *Diagnose:* `show ip ospf interface Gi0/0` — `Network Type BROADCAST` vs `POINT_TO_POINT`; hello timers match (10/40), so the adjacency is not refused, but the LSAs do not describe a consistent graph.
- *Fix:* the same network type on both ends.

**Fault C — Passive on the wrong interface**

- *Break it:* on R3 `router ospf 1` → `passive-interface GigabitEthernet0/0`.
- *Symptoms:* R4 loses IPv4 routes to everything outside area 2; IPv6 unaffected.
- *Diagnose:* `show ip protocols` lists Gi0/0 as passive; `show ip ospf interface Gi0/0` → `No Hellos (Passive interface)`.
- *Fix:* `no passive-interface GigabitEthernet0/0`.

**Fault D — Duplicate router ID**

- *Break it:* on R4 `router ospf 1` → `router-id 10.0.0.1`, then `clear ip ospf process`.
- *Symptoms:* R1 or R4 logs `%OSPF-4-DUP_RTRID_AREA` / `DUP_RTRID_NBR`; routes to the R1 or R4 loopbacks flap.
- *Fix:* restore the unique router ID and clear the process.

## 12. Final Solution

Three normal areas joined by two ABRs; OSPFv2 and OSPFv3 enabled per interface with Loopback0 router IDs, point-to-point links at the edges,
a broadcast backbone with R2 as DR and R3 as BDR, passive branch LANs and a 10 Gb/s reference bandwidth.
Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) · [R4](configs/final/R4.cfg).

## 13. Lessons Learned

- OSPFv2 and OSPFv3 are separate processes with separate LSDBs; the same design rules (areas, router IDs, network types) apply to both.
- An ABR originates type 3 (v2) / inter-area-prefix (v3) LSAs; internal routers in other areas never see your router LSAs — that is how areas limit SPF scope.
- A DR exists only on broadcast/NBMA segments; use point-to-point on two-router links to skip the election and the type 2 LSA.
- OSPF uses link-state flooding plus SPF per area; compare this with EIGRP, which only exchanges distance-vector updates with neighbours (Module 04, Lab 04-02).

> **ملاحظة:** في OSPFv3 تبقى قيمة router-id بصيغة IPv4 (32 بت) حتى لو كان الراوتر يعمل بـ IPv6 فقط، ولذلك يجب ضبطها يدوياً عند غياب عناوين IPv4.

## 14. Cleanup and Reset

1. Reverse any troubleshooting break (area, network type, passive interface, router ID) and run `clear ip ospf process` / `clear ipv6 ospf process`.
2. Remove OSPF: `no router ospf 1` and `no ipv6 router ospf 1`, then check `show running-config | include ospf` for interface lines.
3. Full reset: `write erase` and `reload` without saving on R1–R4.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/03-ospf-advanced/labs/encor-lab-03-02-ospfv2-v3-multi-area-basics --replace`. CML: Stop → Wipe → Delete the lab.
