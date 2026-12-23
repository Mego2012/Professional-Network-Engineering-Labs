# Lab 01-01 — Multi-Area OSPF Troubleshooting

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-01-01-ospf-troubleshooting` |
| Track / Module | CCNP ENARSI — [01 Advanced OSPF](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML (IOSv 15.9(3)M) |
| Requirements | IOSv 15.9(3)M (CML reference image; CML-Free uses IOL-XE). 5 nodes — fits CML-Free |
| Exam mapping | ENARSI 300-410 v1.1 — 1.10.b, 1.10.c, 1.3, 1.5 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

**Scope:** Exam — ENARSI 300-410 v1.1 (1.10 OSPF)

## 1. Objective

- Load deliberately broken configurations and restore a working multi-area OSPF design.
- Diagnose adjacency failures caused by authentication, MTU, area ID, hello timers and network type.
- Repair a virtual link that attaches area 2 to the backbone through transit area 1.
- Correct an ABR summary (`area range`) and a type-3 LSA filter (`area filter-list`).
- Practise a disciplined, evidence-based workflow: symptom → command → output → root cause → fix.

## 2. Scenario

A regional company merged two OSPF networks. Area 2 (a newly acquired site behind
R4) has no physical link to the backbone, so the design uses a virtual link
between R2 and R3 across area 1. The change window ended with half the network
unreachable and a ticket queue full of complaints. You inherit the configurations
in `configs/initial/`. The design intent is:

- Area 0 (R1, R2, R5 and the virtual link) is authenticated with MD5.
- Area 2 advertises **one** summary, 10.2.0.0/22, to the rest of the domain.
- The lab test network 10.2.99.0/24 must never leave area 2.
- Every router reaches every loopback and LAN.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Backbone router, DR for 10.255.15.0/29 | IOSv 15.9(3)M | 1 |
| R2 | ABR area 0/1, virtual-link end | IOSv 15.9(3)M | 1 |
| R3 | ABR area 1/2 (backbone via virtual link) | IOSv 15.9(3)M | 1 |
| R4 | Internal router area 2 | IOSv 15.9(3)M | 1 |
| R5 | Backbone router | IOSv 15.9(3)M | 1 |

All interface names follow IOSv (`GigabitEthernet0/0`–`0/3`). On CSR1000v rename to `GigabitEthernet1`–`4`.

## 4. Topology

```mermaid
flowchart LR
    R1["R1<br/>Lo0 10.0.0.1<br/>LAN 10.0.10.0/24"] -- "Gi0/0 10.255.12.0/30 Gi0/0<br/>area 0 P2P MD5" --- R2["R2 ABR<br/>Lo0 10.0.0.2<br/>LAN 10.1.1.0/24 (area 1)"]
    R1 -- "Gi0/1 10.255.15.0/29 Gi0/0<br/>area 0 broadcast MD5" --- R5["R5<br/>Lo0 10.0.0.5<br/>LAN 10.0.50.0/24"]
    R2 -- "Gi0/3 10.255.25.0/30 Gi0/1<br/>area 0 P2P MD5" --- R5
    R2 -- "Gi0/1 10.255.23.0/30 Gi0/0<br/>area 1 (transit)" --- R3["R3 ABR<br/>Lo0 10.0.0.3"]
    R3 -- "Gi0/1 10.255.34.0/30 Gi0/0<br/>area 2" --- R4["R4<br/>Lo0 10.0.0.4<br/>10.2.0-3.0/24, 10.2.99.0/24"]
    R2 -. "virtual link (area 0) via area 1" .- R3
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | OSPF area / type | Description |
|---|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | 0 | Router ID |
| R1 | Gi0/0 | 10.255.12.1/30 | 0, point-to-point | To R2 |
| R1 | Gi0/1 | 10.255.15.1/29 | 0, broadcast (priority 100) | To R5 |
| R1 | Gi0/2 | 10.0.10.1/24 | 0, passive | HQ LAN |
| R2 | Lo0 | 10.0.0.2/32 | 0 | Router ID |
| R2 | Gi0/0 | 10.255.12.2/30 | 0, point-to-point | To R1 |
| R2 | Gi0/1 | 10.255.23.1/30 | 1, point-to-point | To R3 (transit) |
| R2 | Gi0/2 | 10.1.1.1/24 | 1, passive | Area 1 LAN |
| R2 | Gi0/3 | 10.255.25.1/30 | 0, point-to-point | To R5 |
| R3 | Lo0 | 10.0.0.3/32 | 1 | Router ID |
| R3 | Gi0/0 | 10.255.23.2/30 | 1, point-to-point | To R2 |
| R3 | Gi0/1 | 10.255.34.1/30 | 2, point-to-point | To R4 |
| R4 | Lo0 | 10.0.0.4/32 | 2 | Router ID |
| R4 | Lo10–Lo13 | 10.2.0.1/24 – 10.2.3.1/24 | 2, point-to-point | Summarized as 10.2.0.0/22 |
| R4 | Lo99 | 10.2.99.1/24 | 2 | Lab network, filtered at R3 |
| R4 | Gi0/0 | 10.255.34.2/30 | 2, point-to-point | To R3 |
| R5 | Lo0 | 10.0.0.5/32 | 0 | Router ID |
| R5 | Gi0/0 | 10.255.15.5/29 | 0, broadcast | To R1 |
| R5 | Gi0/1 | 10.255.25.2/30 | 0, point-to-point | To R2 |
| R5 | Gi0/2 | 10.0.50.1/24 | 0, passive | Branch LAN |

## 6. VLAN Table

Not applicable — the lab is purely routed; every link is a routed IOSv interface with no 802.1Q segmentation.

## 7. Configuration Files

| Device | Initial (broken) | Final (solution) |
|---|---|---|
| R1 | [initial/R1.cfg](configs/initial/R1.cfg) | [final/R1.cfg](configs/final/R1.cfg) |
| R2 | [initial/R2.cfg](configs/initial/R2.cfg) | [final/R2.cfg](configs/final/R2.cfg) |
| R3 | [initial/R3.cfg](configs/initial/R3.cfg) | [final/R3.cfg](configs/final/R3.cfg) |
| R4 | [initial/R4.cfg](configs/initial/R4.cfg) | [final/R4.cfg](configs/final/R4.cfg) |
| R5 | [initial/R5.cfg](configs/initial/R5.cfg) | [final/R5.cfg](configs/final/R5.cfg) |

Topology metadata: [lab.yaml](lab.yaml). Do **not** diff initial and final before you have worked each ticket — the point of the lab is the diagnostic process.

## 8. Implementation Steps

**Task 1 — Build and baseline.** Cable the five routers as in the topology, paste
the `configs/initial/` files and wait two minutes. Record a baseline:

```text
show ip ospf neighbor
show ip ospf interface brief
show ip route ospf | include /
show ip ospf virtual-links
```

**Task 2 — Enable focused debugging (lab only).** On R1, R2 and R3 run
`debug ip ospf adj` and `debug ip ospf hello`. On production routers restrict
debugs with `debug condition interface GigabitEthernet0/0` first.

**Task 3 — Work the tickets in section 11 in order.** Each ticket is a single root
cause. Fix it, verify it, then move to the next — never change two variables at once.

**Task 4 — Confirm the design intent.** When all adjacencies are FULL, check:

- Area 0 interfaces show "Message digest authentication enabled".
- R1 and R5 see exactly one `O IA 10.2.0.0/22` and **no** 10.2.99.0/24.
- R3 has a `10.2.0.0/22 is a summary ... Null0` discard route.
- `show ip ospf` on R3 states "It is an area border router" and lists area BACKBONE(0) with one virtual link.

**Task 5 — Save.** `copy running-config startup-config` on all routers, then
`undebug all`.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip ospf neighbor` | all | Every expected neighbor is FULL (R1: 2, R2: 3 + VL, R3: 2 + VL, R4: 1, R5: 2) |
| `show ip ospf interface Gi0/1` | R1 | Broadcast type, R1 is DR, MD5 enabled |
| `show ip ospf virtual-links` | R2, R3 | VL up, adjacency FULL, MD5 in use |
| `show ip ospf database summary 10.2.0.0` | R1 | Single type-3 LSA advertised by 10.0.0.3 (and re-originated by R2) |
| `show ip ospf database summary 10.2.99.0` | R1 | No LSA — filtered at R3 |
| `show ip route 10.2.0.0 255.255.252.0` | R3 | Null0 discard route for the summary |
| `ping 10.2.3.1 source Loopback0` | R1 | End-to-end reachability into area 2 via the virtual link |
| `traceroute 10.0.50.1` | R4 | Return path R4 → R3 → R2 → R5 |

## 10. Expected Output

Representative output after all fixes (timers and counters will differ):

```text
R2# show ip ospf neighbor

Neighbor ID     Pri   State           Dead Time   Address         Interface
10.0.0.3          0   FULL/  -           -        10.255.23.2     OSPF_VL0
10.0.0.5          0   FULL/  -        00:00:35    10.255.25.2     GigabitEthernet0/3
10.0.0.3          0   FULL/  -        00:00:31    10.255.23.2     GigabitEthernet0/1
10.0.0.1          0   FULL/  -        00:00:38    10.255.12.1     GigabitEthernet0/0
```

```text
R3# show ip ospf virtual-links
Virtual Link OSPF_VL0 to router 10.0.0.2 is up
  Run as demand circuit
  DoNotAge LSA allowed.
  Transit area 1, via interface GigabitEthernet0/0
  Topology-MTID    Cost    Disabled     Shutdown      Topology Name
        0           100       no          no            Base
  Transmit Delay is 1 sec, State POINT_TO_POINT,
  Timer intervals configured, Hello 10, Dead 40, Wait 40, Retransmit 5
    Adjacency State FULL (Hello suppressed)
    Index 1/2/3, retransmission queue length 0, number of retransmission 0
  Message digest authentication enabled
    Youngest key id is 1
```

```text
R1# show ip route ospf | begin Gateway
      10.0.0.0/8 is variably subnetted, 14 subnets, 4 masks
O        10.0.0.2/32 [110/112] via 10.255.12.2, 00:04:10, GigabitEthernet0/0
O IA     10.0.0.3/32 [110/212] via 10.255.12.2, 00:04:10, GigabitEthernet0/0
O IA     10.0.0.4/32 [110/312] via 10.255.12.2, 00:02:01, GigabitEthernet0/0
O        10.0.0.5/32 [110/112] via 10.255.15.5, 00:04:10, GigabitEthernet0/1
O        10.0.50.0/24 [110/200] via 10.255.15.5, 00:04:10, GigabitEthernet0/1
O IA     10.1.1.0/24 [110/200] via 10.255.12.2, 00:04:10, GigabitEthernet0/0
O IA     10.2.0.0/22 [110/312] via 10.255.12.2, 00:02:01, GigabitEthernet0/0
O IA     10.255.23.0/30 [110/200] via 10.255.12.2, 00:04:10, GigabitEthernet0/0
O IA     10.255.34.0/30 [110/300] via 10.255.12.2, 00:02:01, GigabitEthernet0/0
```

With `auto-cost reference-bandwidth 100000` each GigabitEthernet hop costs 100 and each loopback 12. 10.2.99.0/24 is absent, as required.

## 11. Troubleshooting Scenarios

The initial configuration contains **eight** faults. Each ticket lists the user
symptom, the commands that isolate it, representative evidence, the root cause
and the fix.

| # | Ticket symptom | Isolating command | Key evidence | Root cause | Fix |
|---|---|---|---|---|---|
| 1 | R1 has no neighbor on Gi0/0 | `debug ip ospf adj` (R1) | `Mismatched Authentication type. Input packet specified type 0, we use type 2` | R2 Gi0/0 has `ip ospf authentication null`, overriding `area 0 authentication message-digest` | R2: `interface Gi0/0`, `no ip ospf authentication null`, `ip ospf message-digest-key 1 md5 CHANGE_ME_LAB_ONLY` |
| 2 | R2–R3 stuck EXSTART/EXCHANGE | `show ip ospf neighbor` (R2), `debug ip ospf adj` | `Nbr 10.0.0.3 has smaller interface MTU` / state `EXSTART` | R3 Gi0/0 has `ip mtu 1400`; R2 sends 1500-byte DBDs | R3: `interface Gi0/0`, `no ip mtu` |
| 3 | R4 isolated | `show log` (R3) | `%OSPF-4-ERRRCV: Received invalid packet: mismatched area ID from backbone area` (or `... from area 3`) | R4 Gi0/0 is in area 3 | R4: `interface Gi0/0`, `ip ospf 1 area 2` |
| 4 | R1–R5 FULL, but R5 LAN reached only via R2, R1 LSDB inconsistent | `show ip ospf interface Gi0/1` (R1) vs `Gi0/0` (R5) | R1: `Network Type BROADCAST`; R5: `Network Type POINT_TO_POINT` | Network type mismatch on 10.255.15.0/29 | R5: `interface Gi0/0`, `no ip ospf network point-to-point` |
| 5 | R2–R5 no neighbor | `debug ip ospf hello` (R2) | `Mismatched hello parameters from 10.255.25.2 ... Dead R 20 C 40, Hello R 5 C 10` | R5 Gi0/1 `ip ospf hello-interval 5` (dead auto-set to 20) | R5: `interface Gi0/1`, `no ip ospf hello-interval` |
| 6 | Area 2 unreachable from area 0 although R3–R4 is FULL | `show ip ospf virtual-links` (R2) | `Virtual Link OSPF_VL0 to router 10.0.0.3 is down` | Virtual link configured only on R2 | R3: `router ospf 1`, `area 1 virtual-link 10.0.0.2 message-digest-key 1 md5 CHANGE_ME_LAB_ONLY` |
| 7 | R1 sees 10.2.0.0/23, 10.2.2.0/24 and 10.2.3.0/24 instead of one /22 | `show ip ospf database summary` (R1), `show run \| i range` (R3) | Three type-3 LSAs from 10.0.0.3 | `area 2 range 10.2.0.0 255.255.254.0` covers only half the block | R3: `no area 2 range 10.2.0.0 255.255.254.0`, `area 2 range 10.2.0.0 255.255.252.0` |
| 8 | 10.2.99.0/24 visible on R1 and R5 | `show ip ospf database summary 10.2.99.0` (R1) | LSA advertised by 10.0.0.3 | `area 2 filter-list prefix NO-LABNET in` filters LSAs *entering* area 2, not leaving it | R3: `no area 2 filter-list prefix NO-LABNET in`, `area 2 filter-list prefix NO-LABNET out` |

### Detailed walk-through of selected tickets

**Ticket 1 — Authentication type mismatch.** The area command sets the default for
all area 0 interfaces, but interface-level `ip ospf authentication` always wins.
On R2 `show ip ospf interface Gi0/0` lacks the line "Message digest authentication
enabled". R1's debug message names the types numerically (0 = null, 1 = simple, 2 = MD5),
which tells you immediately which side is wrong. A *key* mismatch, by contrast, logs
`Mismatched Authentication Key - Message Digest Key 1`.

**Ticket 2 — MTU.** Hellos do not carry MTU, so the neighbor appears and the DR/P2P
negotiation completes. The Database Description packet carries the interface MTU;
the receiver drops a DBD whose MTU exceeds its own, so the master keeps
retransmitting and the state oscillates between EXSTART and EXCHANGE.
`ip ospf mtu-ignore` hides the symptom but risks LSU fragmentation problems; fix the MTU.

**Ticket 4 — Network type mismatch.** This is the hardest ticket because nothing
logs an error. Compare the router LSA of R5 with the network LSA of R1:

```text
R1# show ip ospf database router 10.0.0.5 | include Link connected|Link ID
    Link connected to: another Router (point-to-point)
     (Link ID) Neighboring Router ID: 10.0.0.1
R1# show ip ospf database network 10.255.15.1 | include Attached
    Attached Router: 10.0.0.1
```

R1, as DR, describes a transit network with only itself attached; R5 claims a
point-to-point link. SPF cannot validate a two-way link, so it routes to 10.0.50.0/24
over R2 instead. Matching the network type restores the direct path.

**Ticket 6 — Virtual link.** R3 must also know that it is an ABR attached to area 0;
until the virtual link is up, `show ip ospf` on R3 shows only areas 1 and 2, and an
ABR not attached to the backbone does not inject area 2 routes into area 1 as type-3.
After adding the command, note that R3 also needs `area 0 authentication
message-digest` (already present) — remove it temporarily and the log shows the VL
failing authentication, which proves the inheritance rule.

**Ticket 8 — filter-list direction.** Read the direction from the area's point of
view: `out` = summaries generated from area 2's routes towards other areas. Also
note that a `distribute-list in` on R1 would have hidden the route from R1's RIB
only — R5 would still show it.

## 12. Final Solution

After all eight fixes the network matches the design: three area 0 routers plus the
R2–R3 virtual link with MD5, transit area 1, area 2 summarized to 10.2.0.0/22 at R3
with 10.2.99.0/24 filtered by a type-3 filter-list, consistent network types and
timers, and a uniform reference bandwidth of 100 Gbps. Solution configs:
[R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) ·
[R4](configs/final/R4.cfg) · [R5](configs/final/R5.cfg).

## 13. Lessons Learned

- Always ask *which state* the neighbor is stuck in — it narrows the cause to a handful of parameters.
- Interface-level authentication overrides area-level; the virtual link inherits area 0 authentication.
- MTU is not in the Hello; it is checked in DBD packets, so MTU problems appear as EXSTART/EXCHANGE.
- A network-type mismatch can give FULL adjacencies and wrong routing — compare type-1 and type-2 LSAs.
- `area range` must cover all components with one mask; verify with the Null0 discard route on the ABR.
- `area filter-list ... out` stops LSAs leaving an area; `distribute-list in` only affects the local RIB.
- Pin `router-id` everywhere: virtual links are defined by RID and break if it changes.

> **ملاحظة:** اختلاف نوع الشبكة لا يمنع وصول الجوار إلى حالة FULL، لكنه يجعل SPF يتجاهل الرابط؛ قارن دائماً `show ip ospf interface` على الطرفين.

## 14. Cleanup and Reset

1. `undebug all` on R1, R2 and R3 (Task 2 debugs).
2. Remove OSPF from every router: `no router ospf 1`; on R1–R5 also remove the interface-level OSPF commands (`no ip ospf message-digest-key 1`, `no ip ospf network point-to-point`) or simply reload.
3. To repeat the ticket hunt: `write erase`, `reload` (answer **no** to save), then paste the `configs/initial` files again.
4. GNS3: stop the nodes (R1–R5) and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/enarsi/01-advanced-ospf/labs/enarsi-lab-01-01-ospf-troubleshooting --replace`. CML: Stop → Wipe → Delete the lab.
