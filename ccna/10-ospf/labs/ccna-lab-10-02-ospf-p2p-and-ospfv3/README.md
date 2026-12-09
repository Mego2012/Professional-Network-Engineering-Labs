# Lab 10-02 — OSPF Point-to-Point Network Type with OSPFv2 and OSPFv3

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-10-02-ospf-p2p-and-ospfv3` |
| Track / Module | CCNA — [10 OSPF](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 75 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 (CML reference image; CML-Free uses IOL-XE), VPCS (free); or Packet Tracer 8.x (free). 6 nodes — drop one PC to fit CML-Free |
| Exam mapping | CCNA 200-301 v1.1 — 3.4.a, 3.4.b, 3.4.d; OSPFv3 is supplementary |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Enable OSPFv2 per interface with `ip ospf 1 area 0` instead of `network` statements.
- Compare the default **broadcast** network type on Ethernet with **point-to-point**.
- Observe the effect of network type on neighbor state, LSA count and convergence time.
- Run OSPFv3 for IPv6 in parallel, using link-local next hops and a manual router ID.
- Diagnose a network-type mismatch and a passive-interface mistake.

## 2. Scenario

A regional office connects three routers in a triangle with direct GigabitEthernet
cables. Every link has exactly two routers on it, so a DR/BDR election only adds
delay (the 40-second wait timer) and an extra Type 2 LSA per link. The team also
wants to roll out IPv6 with the same design. Your job: build dual-stack OSPF with
point-to-point links and prove that both address families converge on the same paths.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1, R2, R3 | Dual-stack OSPF routers | Cisco IOSv 15.9 | ISR4331 or 2911 | 3 |
| PC1, PC2, PC3 | Dual-stack hosts | VPCS (IPv4 + `ip auto` for SLAAC) or Linux | PC-PT | 3 |

> **Packet Tracer note:** recent Packet Tracer releases support `ipv6 ospf 1 area 0`
> and `ip ospf network point-to-point`. If your version rejects interface-level
> OSPFv2 (`ip ospf 1 area 0`), use `network <ip> 0.0.0.0 area 0` statements instead —
> the result is identical.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>10.0.10.10"] -- "Gi0/2 10.0.10.1/24<br/>2001:db8:0:10::1/64" --- R1
    R1["R1<br/>RID 10.0.0.1"] -- "Gi0/0 .1 — 10.255.12.0/30<br/>2001:db8:ffff:12::/64 — Gi0/0 .2" --- R2["R2<br/>RID 10.0.0.2"]
    R1 -- "Gi0/1 .1 — 10.255.13.0/30<br/>2001:db8:ffff:13::/64 — Gi0/0 .2" --- R3["R3<br/>RID 10.0.0.3"]
    R2 -- "Gi0/1 .1 — 10.255.23.0/30<br/>2001:db8:ffff:23::/64 — Gi0/1 .2" --- R3
    R2 -- "Gi0/2 10.0.20.1/24<br/>2001:db8:0:20::1/64" --- PC2["PC2<br/>10.0.20.10"]
    R3 -- "Gi0/2 10.0.30.1/24<br/>2001:db8:0:30::1/64" --- PC3["PC3<br/>10.0.30.10"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 global | IPv6 link-local |
|---|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | 2001:db8::1/128 | — |
| R1 | Gi0/0 | 10.255.12.1/30 | 2001:db8:ffff:12::1/64 | fe80::1 |
| R1 | Gi0/1 | 10.255.13.1/30 | 2001:db8:ffff:13::1/64 | fe80::1 |
| R1 | Gi0/2 | 10.0.10.1/24 | 2001:db8:0:10::1/64 | fe80::1 |
| R2 | Lo0 | 10.0.0.2/32 | 2001:db8::2/128 | — |
| R2 | Gi0/0 | 10.255.12.2/30 | 2001:db8:ffff:12::2/64 | fe80::2 |
| R2 | Gi0/1 | 10.255.23.1/30 | 2001:db8:ffff:23::1/64 | fe80::2 |
| R2 | Gi0/2 | 10.0.20.1/24 | 2001:db8:0:20::1/64 | fe80::2 |
| R3 | Lo0 | 10.0.0.3/32 | 2001:db8::3/128 | — |
| R3 | Gi0/0 | 10.255.13.2/30 | 2001:db8:ffff:13::2/64 | fe80::3 |
| R3 | Gi0/1 | 10.255.23.2/30 | 2001:db8:ffff:23::2/64 | fe80::3 |
| R3 | Gi0/2 | 10.0.30.1/24 | 2001:db8:0:30::1/64 | fe80::3 |
| PC1/PC2/PC3 | eth0 | 10.0.x.10/24, GW 10.0.x.1 | SLAAC from 2001:db8:0:x::/64 | auto |

Static link-local addresses (`fe80::<router number>`) make OSPFv3 neighbor tables
and IPv6 next hops easy to read.

## 6. VLAN Table

Not applicable — every link is a routed point-to-point or LAN interface with no switches or VLANs.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/final/R3.cfg](configs/final/R3.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Addressing.** Configure IPv4, IPv6 global and static link-local addresses
from section 5. Enable `ipv6 unicast-routing` (without it the router neither routes
IPv6 nor sends Router Advertisements, so SLAAC hosts get no prefix).

**Task 2 — OSPFv2 with default network type first.**

```text
router ospf 1
 router-id 10.0.0.1
 auto-cost reference-bandwidth 10000
 passive-interface GigabitEthernet0/2
interface range GigabitEthernet0/0 - 2, Loopback0
 ip ospf 1 area 0
```

Run `show ip ospf neighbor` and note states `FULL/DR` or `FULL/BDR` on each link,
and `show ip ospf database` — three **Net Link States** (Type 2) appear, one per link.

**Task 3 — Switch the transit links to point-to-point** (both ends, all three links):

```text
interface range GigabitEthernet0/0 - 1
 ip ospf network point-to-point
```

Neighbors reset and come back as `FULL/ -`. The Type 2 LSAs age out; the LSDB now
contains only three Router LSAs. Adjacencies form immediately after the link comes up
because there is no wait timer for an election.

**Task 4 — OSPFv3.**

```text
ipv6 router ospf 1
 router-id 10.0.0.1                 ! required if the router had no IPv4 address
 auto-cost reference-bandwidth 10000
 passive-interface GigabitEthernet0/2
interface range GigabitEthernet0/0 - 1
 ipv6 ospf network point-to-point
 ipv6 ospf 1 area 0
interface range GigabitEthernet0/2, Loopback0
 ipv6 ospf 1 area 0
```

**Task 5 — Hosts.** VPCS: `ip 10.0.10.10/24 10.0.10.1` and `ip auto` (SLAAC).

## 9. Verification

| Command | What it proves |
|---|---|
| `show ip ospf neighbor` | Two neighbors per router, state `FULL/  -` (no DR/BDR) |
| `show ip ospf interface brief` | Transit links state `P2P`, LAN `DR` with 0 neighbors, cost 10 |
| `show ip ospf interface Gi0/0` | "Network Type POINT_TO_POINT", timers 10/40 |
| `show ip ospf database` | Only Router Link States (Type 1) — no Net Link States |
| `show ip route ospf` | Remote LANs `[110/20]`, loopbacks `[110/11]` |
| `show ipv6 ospf neighbor` | Neighbor ID = IPv4-style RID, Interface ID, `FULL/  -` |
| `show ipv6 route ospf` | `O 2001:db8:0:30::/64 [110/20] via FE80::3, GigabitEthernet0/1` |
| PC1 `ping 10.0.30.10` and `ping 2001:db8:0:30::<host>` | Dual-stack reachability |

## 10. Expected Output

Representative output:

```text
R1# show ip ospf neighbor

Neighbor ID     Pri   State           Dead Time   Address         Interface
10.0.0.3          0   FULL/  -        00:00:34    10.255.13.2     GigabitEthernet0/1
10.0.0.2          0   FULL/  -        00:00:37    10.255.12.2     GigabitEthernet0/0
```

```text
R1# show ipv6 ospf neighbor

            OSPFv3 Router with ID (10.0.0.1) (Process ID 1)

Neighbor ID     Pri   State           Dead Time   Interface ID    Interface
10.0.0.3          0   FULL/  -        00:00:31    3               GigabitEthernet0/1
10.0.0.2          0   FULL/  -        00:00:36    3               GigabitEthernet0/0
```

```text
R1# show ipv6 route ospf
O   2001:DB8::2/128 [110/10]
     via FE80::2, GigabitEthernet0/0
O   2001:DB8::3/128 [110/10]
     via FE80::3, GigabitEthernet0/1
O   2001:DB8:0:20::/64 [110/20]
     via FE80::2, GigabitEthernet0/0
O   2001:DB8:0:30::/64 [110/20]
     via FE80::3, GigabitEthernet0/1
O   2001:DB8:FFFF:23::/64 [110/20]
     via FE80::2, GigabitEthernet0/0
     via FE80::3, GigabitEthernet0/1
```

The R2–R3 transit prefix is reached by two equal-cost paths. OSPFv3 next hops are
always link-local addresses.

## 11. Troubleshooting Scenarios

**Fault A — Network type mismatch**

- *Break it:* on R3 Gi0/1 `no ip ospf network point-to-point` (R2 still point-to-point).
- *Symptoms:* the adjacency may reach FULL, but `show ip route` on R2 lacks some routes via
  R3 (or routes flap); R3 shows `FULL/DR` or waits ~40 s in the election while R2 shows `FULL/  -`.
- *Diagnose:* `show ip ospf interface Gi0/1` on both — "Network Type BROADCAST" vs
  "POINT_TO_POINT"; `show ip ospf database router 10.0.0.3` shows a transit link to a DR that no
  Type 2 LSA describes, so SPF cannot use the link.
- *Root cause:* broadcast and point-to-point are not compatible network types (the Hello
  timers match, so the neighbor forms, but the LSAs describe the link differently).
- *Fix:* configure the same network type on both ends.

**Fault B — Transit link made passive in one address family**

- *Break it:* on R2 `ipv6 router ospf 1` → `passive-interface GigabitEthernet0/0`.
- *Symptoms:* IPv4 is fine; `show ipv6 ospf neighbor` on R1 no longer lists 10.0.0.2 on Gi0/0.
  IPv6 traffic R1 ↔ R2 now detours via R3.
- *Diagnose:* `show ipv6 protocols` and `show ipv6 ospf interface Gi0/0` ("No Hellos (Passive interface)").
- *Root cause:* OSPFv2 and OSPFv3 are separate processes with separate passive lists.
- *Fix:* `no passive-interface GigabitEthernet0/0` under `ipv6 router ospf 1`.

**Fault C — OSPFv3 does not start**

- *Break it:* remove `router-id` from `ipv6 router ospf 1` on a router whose IPv4 addresses
  have been removed (simulate an IPv6-only router).
- *Symptoms:* `%OSPFv3-4-NORTRID: Process OSPFv3-1-IPv6 could not pick a router-id, please configure manually`.
- *Fix:* configure `router-id 10.0.0.x` under the OSPFv3 process.

## 12. Final Solution

All three routers run OSPFv2 and OSPFv3 enabled per interface in area 0. Transit links
use network type point-to-point in both address families, LANs are passive, router IDs
are set manually and the reference bandwidth is 10 Gbps. Complete configs:
[R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg).

## 13. Lessons Learned

- Interface-level `ip ospf <pid> area <id>` is explicit and avoids wildcard mistakes; it
  takes precedence over `network` statements.
- On two-router Ethernet links, point-to-point removes the DR/BDR election, the wait timer and Type 2 LSAs.
- Network type must match on both ends — a mismatch can produce a FULL neighbor that still breaks routing.
- OSPFv3 uses link-local next hops and needs a 32-bit router ID; configure it explicitly.
- OSPFv2 and OSPFv3 are independent: passive interfaces, costs and timers must be configured in each.

> **ملاحظة:** في الوصلات التي تربط راوترين فقط، استخدام `ip ospf network point-to-point` يلغي انتخاب DR/BDR ويسرّع تكوين العلاقة.

## 14. Cleanup and Reset

1. Restore any timer or network-type change made for the troubleshooting scenarios (`no ip ospf hello-interval`, `no ip ospf dead-interval`, `ip ospf network point-to-point`).
2. To remove the routing configuration: `no router ospf 1` and `no ipv6 router ospf 1`, then remove any interface-level `ip ospf 1 area 0` / `ipv6 ospf 1 area 0` lines that remain (check with `show running-config | include ospf`).
3. Full reset: `write erase` and `reload` without saving on R1–R3; `clear ip` / `clear ipv6` on the PCs.
4. GNS3: stop the nodes and delete the project, or rebuild it clean with `python3 tools/gns3_lab.py build ccna/10-ospf/labs/ccna-lab-10-02-ospf-p2p-and-ospfv3 --replace`. CML: Stop → Wipe → Delete the lab.
