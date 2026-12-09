# Lab 10-03 — OSPFv2 Area 0 Troubleshooting: Neighbours, DR/BDR, Cost and Default Route

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-10-03-ospf-troubleshooting` |
| Track / Module | CCNA — [10 OSPF](../../README.md) |
| Level | 3 Advanced — multi-fault troubleshooting |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 and IOSvL2 15.2 (CML reference images; CML-Free uses IOL/IOL-L2), VPCS (free); or Packet Tracer 8.x (free). 8 nodes — exceeds CML-Free |
| Exam mapping | CCNA 200-301 v1.1 — 3.1, 3.2, 3.4, 3.4.a–c |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Troubleshoot a multi-router OSPFv2 area 0 from a written design specification, using only `show` and `debug` output.
- Work through the adjacency checklist (area, subnet, hello/dead timers, network type, passive state) and explain why some mismatches stop adjacency while others give a FULL neighbour with missing routes.
- Restore the intended DR/BDR roles, knowing that the election is not preemptive.
- Find why equal-cost paths disappeared (inconsistent reference bandwidth) and why no default route reaches the area.
- Verify the result against expected routing tables, metrics and ECMP.

## 2. Scenario

A regional office runs OSPF area 0 on four routers. R1, R2 and R3 share a
switched core segment; R4 serves a remote floor and is dual-homed to R2 and R3
over point-to-point links. R1 is the Internet edge. After a night of "standards
alignment" by an outsourced team, monitoring shows:

| Alert | Detail |
|---|---|
| A1 | PC4 and PC2 cannot reach the Internet (198.51.100.1). Internal pings work. |
| A2 | R3 shows no OSPF neighbours on the core segment. |
| A3 | Traffic from R4 to the core always uses R2; the R3 uplink carries nothing. |
| A4 | The core segment has no BDR, and R1 — the most powerful router — is not the DR. |

The design specification (the "source of truth") is:

| Item | Intended |
|---|---|
| Area | Everything in area 0, router IDs = Lo0 |
| Core segment 10.0.123.0/24 | Broadcast; R1 DR (priority 255), R2 BDR (priority 100), R3 never DR (priority 0) |
| R2–R4, R3–R4 | Network type point-to-point on both ends |
| Hello/Dead | Defaults (10 s / 40 s) everywhere |
| Cost | `auto-cost reference-bandwidth 10000` on every router (GigabitEthernet = 10) |
| R4 → core | ECMP over R2 and R3 |
| Default route | R1 static default to the ISP, originated into OSPF (`O*E2` elsewhere) |

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | Edge router, ASBR, DR | Cisco IOSv 15.9 | ISR 4331 | 1 |
| R2, R3 | Core routers | Cisco IOSv 15.9 | ISR 4331 | 2 |
| R4 | Dual-homed floor router | Cisco IOSv 15.9 | ISR 4331 | 1 |
| ISP | Simulated provider (no OSPF) | Cisco IOSv 15.9 | ISR 4331 | 1 |
| SW1 | Core segment switch | Cisco IOSvL2 15.2 | Catalyst 2960 | 1 |
| PC2, PC4 | Hosts | VPCS / Alpine (CML) | PC-PT | 2 |

Licensing and images: IOSv and IOSvL2 are CML reference-platform images; GNS3/EVE-NG
need legally obtained images. CML-Free (IOL-XE / IOL-L2 via `--profile free`) allows
only 5 nodes and this lab has **8**: use CML Personal/Enterprise, GNS3 or EVE-NG, or
drop ISP, PC2 and PC4 and test with router loopbacks (then Fault 4 cannot be shown).
VPCS is free; Packet Tracer 8.x is free with a Networking Academy account.

> **Packet Tracer mapping:** ISR 4331 `Gi0/0/0`–`Gi0/0/2` map to `Gi0/0`–`Gi0/2`. On
> the 2960 use `Fa0/1`–`Fa0/3` for the router ports. Packet Tracer supports all OSPF
> commands used here.

## 4. Topology

```mermaid
flowchart TB
    ISP["ISP<br/>Lo0 198.51.100.1"] -- "Gi0/0 .1 — Gi0/1 .2<br/>203.0.113.0/30" --- R1
    R1["R1 RID 10.0.0.1<br/>prio 255 (DR)"] -- "Gi0/0 .1" --- SW1["SW1 VLAN 123<br/>10.0.123.0/24<br/>broadcast"]
    SW1 -- "Gi0/0 .2" --- R2["R2 RID 10.0.0.2<br/>prio 100 (BDR)"]
    SW1 -- "Gi0/0 .3" --- R3["R3 RID 10.0.0.3<br/>prio 0 (DROTHER)"]
    R2 -- "Gi0/1 .1 — Gi0/0 .2<br/>10.255.24.0/30 P2P" --- R4["R4 RID 10.0.0.4"]
    R3 -- "Gi0/1 .1 — Gi0/1 .2<br/>10.255.34.0/30 P2P" --- R4
    R2 -- "Gi0/2 10.0.20.1/24 (passive)" --- PC2["PC2 10.0.20.10"]
    R4 -- "Gi0/2 10.0.40.1/24 (passive)" --- PC4["PC4 10.0.40.10"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | OSPF | Description |
|---|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | area 0 | Router ID |
| R1 | Gi0/0 | 10.0.123.1/24 | broadcast, priority 255 | Core segment (SW1 Gi0/0) |
| R1 | Gi0/1 | 203.0.113.2/30 | not in OSPF | Uplink to ISP |
| R2 | Lo0 | 10.0.0.2/32 | area 0 | Router ID |
| R2 | Gi0/0 | 10.0.123.2/24 | broadcast, priority 100 | Core segment (SW1 Gi0/1) |
| R2 | Gi0/1 | 10.255.24.1/30 | point-to-point | To R4 |
| R2 | Gi0/2 | 10.0.20.1/24 | passive | LAN PC2 |
| R3 | Lo0 | 10.0.0.3/32 | area 0 | Router ID |
| R3 | Gi0/0 | 10.0.123.3/24 | broadcast, priority 0 | Core segment (SW1 Gi0/2) |
| R3 | Gi0/1 | 10.255.34.1/30 | point-to-point | To R4 |
| R4 | Lo0 | 10.0.0.4/32 | area 0 | Router ID |
| R4 | Gi0/0 | 10.255.24.2/30 | point-to-point | To R2 |
| R4 | Gi0/1 | 10.255.34.2/30 | point-to-point | To R3 |
| R4 | Gi0/2 | 10.0.40.1/24 | passive | LAN PC4 |
| ISP | Gi0/0 / Lo0 | 203.0.113.1/30 / 198.51.100.1/32 | — | Static route 10.0.0.0/8 → R1 |
| PC2 / PC4 | eth0 | 10.0.20.10/24 gw .1 / 10.0.40.10/24 gw .1 | — | Hosts |

## 6. VLAN Table

| VLAN | Name | Device | Ports | Purpose |
|---|---|---|---|---|
| 123 | OSPF-SEGMENT | SW1 | Gi0/0–Gi0/2 | Shared broadcast segment for R1, R2, R3 |
| 666 | BLACKHOLE | SW1 | unused (shut) | Unused ports |

The routers themselves use routed interfaces only.

## 7. Configuration Files

| Device | Initial (faulty) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/initial/R3.cfg](configs/initial/R3.cfg) | [configs/final/R3.cfg](configs/final/R3.cfg) |
| R4 | [configs/initial/R4.cfg](configs/initial/R4.cfg) | [configs/final/R4.cfg](configs/final/R4.cfg) |
| ISP | [configs/initial/ISP.cfg](configs/initial/ISP.cfg) | [configs/final/ISP.cfg](configs/final/ISP.cfg) |
| SW1 | [configs/initial/SW1.cfg](configs/initial/SW1.cfg) | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

ISP and SW1 have no faults. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Build and collect evidence.** Load the initial configs and wait two
minutes for OSPF to settle. On every router save the output of:

```text
show ip ospf neighbor
show ip ospf interface brief
show ip route ospf
show ip protocols
```

**Task 2 — Compare with the specification, interface by interface.** For each
OSPF interface fill a table: area, network type, cost, priority, hello/dead,
state (DR/BDR/DROTHER/P2P), neighbour count. `show ip ospf interface Gi0/0` gives
all of these on one screen.

```text
R3# show ip ospf interface GigabitEthernet0/0 | include Network Type|Cost|Timer|Priority|State
```

**Task 3 — Adjacency problems first.** A router without neighbours cannot learn
anything, so fix missing adjacencies before costs or the default route. If the
cause is not obvious, use a focused debug and stop it immediately afterwards:

```text
R3# debug ip ospf hello
R3# undebug all
```

**Task 4 — "FULL but no routes".** If `show ip ospf neighbor` shows FULL on a link
but `show ip route ospf` has no paths through it, compare the network type on both
ends and look at the router LSAs: `show ip ospf database router 10.0.0.4`.

**Task 5 — Restore the DR/BDR roles.** After correcting priorities, remember that
the election is not preemptive. Reset the process on the current DR **in a
maintenance window** (it drops all its adjacencies briefly):

```text
R2# clear ip ospf process
Reset ALL OSPF processes? [no]: yes
```

**Task 6 — Costs and ECMP.** On R4, `show ip route 10.0.0.1` must list two equal
paths. Check `show ip ospf interface brief` costs on R2 vs R3 and
`show ip protocols` / `show running-config | section router ospf` for the
reference bandwidth.

**Task 7 — Default route.** `show ip ospf database external` on any router must
list `0.0.0.0` advertised by 10.0.0.1. If not, check R1's own routing table first:
`default-information originate` (without `always`) only advertises a default that
R1 itself has.

**Task 8 — Acceptance.** PC4 and PC2 ping 198.51.100.1; R4 shows ECMP to the core
and to the default route; R1 is DR, R2 BDR, R3 DROTHER.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip ospf neighbor` | R1 | R2 `FULL/BDR`, R3 `FULL/DROTHER` |
| `show ip ospf neighbor` | R4 | R2 and R3 `FULL/  -` (point-to-point, no DR) |
| `show ip ospf interface brief` | all | Costs of 10 on GigabitEthernet, 1 on Lo0; states DR/BDR/DROTHER/P2P as designed |
| `show ip ospf interface Gi0/1` | R3, R4 | `Network Type POINT_TO_POINT` on both ends; `Hello 10, Dead 40` |
| `show ip route 10.0.0.1` | R4 | Two paths, metric 21, via 10.255.24.1 and 10.255.34.1 |
| `show ip route ospf \| include 0.0.0.0` | R2, R3, R4 | `O*E2 0.0.0.0/0 [110/1]` |
| `show ip ospf database external` | any | Type-5 LSA for 0.0.0.0 from ADV router 10.0.0.1 |
| `show ip route static` | R1 | `S* 0.0.0.0/0 [1/0] via 203.0.113.1` installed |
| `traceroute 198.51.100.1` | PC4 | R4 → R2 or R3 → R1 → ISP |

## 10. Expected Output

Representative output after all fixes:

```text
R1# show ip ospf neighbor

Neighbor ID     Pri   State           Dead Time   Address         Interface
10.0.0.2        100   FULL/BDR        00:00:36    10.0.123.2      GigabitEthernet0/0
10.0.0.3          0   FULL/DROTHER    00:00:33    10.0.123.3      GigabitEthernet0/0
```

```text
R4# show ip route ospf | begin Gateway
Gateway of last resort is 10.255.34.1 to network 0.0.0.0

O*E2  0.0.0.0/0 [110/1] via 10.255.34.1, 00:04:10, GigabitEthernet0/1
                [110/1] via 10.255.24.1, 00:04:10, GigabitEthernet0/0
      10.0.0.0/8 is variably subnetted, 12 subnets, 3 masks
O        10.0.0.1/32 [110/21] via 10.255.34.1, 00:04:10, GigabitEthernet0/1
                     [110/21] via 10.255.24.1, 00:04:10, GigabitEthernet0/0
O        10.0.0.2/32 [110/11] via 10.255.24.1, 00:04:10, GigabitEthernet0/0
O        10.0.0.3/32 [110/11] via 10.255.34.1, 00:04:10, GigabitEthernet0/1
O        10.0.20.0/24 [110/20] via 10.255.24.1, 00:04:10, GigabitEthernet0/0
O        10.0.123.0/24 [110/20] via 10.255.34.1, 00:04:10, GigabitEthernet0/1
                       [110/20] via 10.255.24.1, 00:04:10, GigabitEthernet0/0
```

```text
R3# show ip ospf interface brief
Interface    PID   Area            IP Address/Mask    Cost  State Nbrs F/C
Lo0          1     0               10.0.0.3/32        1     LOOP  0/0
Gi0/1        1     0               10.255.34.1/30     10    P2P   1/1
Gi0/0        1     0               10.0.123.3/24      10    DROTH 2/2
```

## 11. Troubleshooting Scenarios

The five faults below are all present in `configs/initial/`. A useful order is
adjacency → network type → DR roles → cost → default route.

**Fault 1 — Hello/Dead timer mismatch on the core segment (A2)**

- *Symptoms:* R3 lists only R4 as a neighbour; R1 and R2 do not see R3 on Gi0/0. R3 can still reach the core through R4, so pings "mostly work".
- *Diagnose:* `show ip ospf interface Gi0/0` on R3 → `Timer intervals configured, Hello 5, Dead 20`; on R1 → `Hello 10, Dead 40`. `debug ip ospf hello` on R3 reports mismatched hello parameters from 10.0.123.1/.2.
- *Root cause:* `ip ospf hello-interval 5` on R3 Gi0/0 (which also changes the dead interval to 20). Hello and dead intervals must match for neighbours to form.
- *Fix:* R3 `interface Gi0/0` → `no ip ospf hello-interval`.

**Fault 2 — Network-type mismatch on the R3–R4 link (A3, part 1)**

- *Symptoms:* R3 and R4 are `FULL` with each other, yet R4 has no OSPF routes via 10.255.34.1 and R3 has none via R4. R4 shows R3 as `FULL/DR` or `FULL/BDR`; R3 shows R4 as `FULL/  -`.
- *Diagnose:* `show ip ospf interface Gi0/1` → R4 `Network Type BROADCAST`, R3 `Network Type POINT_TO_POINT`. `show ip ospf database router 10.0.0.4` describes the link as a transit network, while R3 describes it as point-to-point, so SPF cannot confirm the link in both directions and does not use it.
- *Root cause:* `ip ospf network point-to-point` missing on R4 Gi0/1. The hello parameters still match, so the adjacency forms — this is the classic "FULL but no routes" case.
- *Fix:* R4 `interface Gi0/1` → `ip ospf network point-to-point`.

**Fault 3 — Inconsistent reference bandwidth (A3, part 2)**

- *Symptoms:* after Fault 2 is fixed, R4 still sends everything for the core via R2. `show ip route 10.0.0.1` on R4 shows one path with metric 11 instead of two with metric 21.
- *Diagnose:* R2 `show ip ospf interface brief` → cost 1 on every GigabitEthernet interface; R3 → cost 10. `show running-config | section router ospf` on R2 lacks `auto-cost reference-bandwidth 10000` (IOS also logs a reminder to keep the reference bandwidth consistent when it is changed).
- *Root cause:* R2 uses the default reference of 100 Mb/s, so its 1 Gb/s links cost 1 and attract all traffic.
- *Fix:* R2 `router ospf 1` → `auto-cost reference-bandwidth 10000`.

**Fault 4 — Default route not originated (A1)**

- *Symptoms:* no `O*E2` route anywhere; PCs cannot reach 198.51.100.1. R1's configuration does contain `default-information originate`.
- *Diagnose:* R1 `show ip route 0.0.0.0` → `% Network not in table`; `show running-config | include ip route` → next hop `203.0.113.5`, which is outside the connected 203.0.113.0/30 (.1–.2 usable), so the static route is never installed. `show ip ospf database external` is empty.
- *Root cause:* without the `always` keyword, `default-information originate` only advertises a default route that is present in R1's own routing table.
- *Fix:* `no ip route 0.0.0.0 0.0.0.0 203.0.113.5`, `ip route 0.0.0.0 0.0.0.0 203.0.113.1 name ISP-DEFAULT`. (Do not "fix" it with `always`: the area would then follow a default even when the ISP link is down.)

**Fault 5 — Wrong DR priority and a non-preemptive election (A4)**

- *Symptoms:* R2 is DR, there is no BDR (`show ip ospf interface Gi0/0` on R2 shows `Backup Designated router` missing), R1 is `DROTHER`.
- *Diagnose:* R1 `show ip ospf interface Gi0/0 | include Priority` → `Priority 0`. With R1 and R3 both at priority 0, R2 is the only eligible router.
- *Root cause:* `ip ospf priority 0` on R1 Gi0/0 instead of 255.
- *Fix:* R1 `interface Gi0/0` → `ip ospf priority 255`. R1 now becomes BDR only; to make it DR, reset OSPF on R2 (`clear ip ospf process`) in a maintenance window — R1 (BDR) is promoted to DR and R2 becomes BDR.

## 12. Final Solution

All routers run OSPF process 1 in area 0 with router IDs from Lo0, a reference
bandwidth of 10 000 Mb/s, passive interfaces by default and default timers. The
core segment elects R1 (255) as DR and R2 (100) as BDR; R3 (0) is DROTHER. Both
R4 links are point-to-point at both ends, giving R4 equal-cost paths. R1 holds a
static default to the ISP and originates it as `O*E2`. Configs:
[R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) ·
[R4](configs/final/R4.cfg) · [ISP](configs/final/ISP.cfg) · [SW1](configs/final/SW1.cfg).

| Fault | Device | Wrong | Right |
|---|---|---|---|
| 1 | R3 Gi0/0 | `ip ospf hello-interval 5` | default timers |
| 2 | R4 Gi0/1 | broadcast (default) | `ip ospf network point-to-point` |
| 3 | R2 | reference bandwidth 100 (default) | `auto-cost reference-bandwidth 10000` |
| 4 | R1 | default route via 203.0.113.5 (not installed) | via 203.0.113.1 |
| 5 | R1 Gi0/0 | `ip ospf priority 0` | `ip ospf priority 255` + `clear ip ospf process` on R2 |

## 13. Lessons Learned

- Separate "no neighbour" faults (area, subnet, timers, authentication, passive, ACLs) from "neighbour but no routes" faults (network-type mismatch, MTU stuck in EXSTART/EXCHANGE, missing `network` for a prefix).
- `show ip ospf interface` is the single most useful command: network type, cost, timers, priority and DR/BDR in one place.
- DR/BDR elections are not preemptive; plan priority changes together with a controlled process reset.
- The reference bandwidth must be identical on every router or costs — and therefore paths — become inconsistent.
- `default-information originate` advertises only what the ASBR really has; check the ASBR's own table first.
- Troubleshoot against a written specification; "it pings" is not the same as "it matches the design".

> **ملاحظة:** إذا كانت حالة الجار FULL لكن المسارات غير موجودة، قارن نوع الشبكة (Network type) على طرفي الوصلة؛ عدم التطابق بين Broadcast وPoint-to-point يسمح بالـ Adjacency لكنه يمنع حساب المسارات.

## 14. Cleanup and Reset

1. Stop any debug still running: `undebug all` on every router.
2. To repeat the lab, push the faulty state again:
   `python3 tools/gns3_lab.py build ccna/10-ospf/labs/ccna-lab-10-03-ospf-troubleshooting --replace --start --push-configs --configs initial`
   (GNS3), or re-import a CML export created with `--configs initial`.
3. To remove OSPF from a router you want to reuse: `no router ospf 1`, then remove interface-level OSPF commands (`no ip ospf priority`, `no ip ospf network`, `no ip ospf hello-interval`).
4. Full reset: `write erase` and `reload` without saving on all routers and SW1 (SW1 also `delete flash:vlan.dat`); `clear ip` on the PCs.
5. When finished, delete the GNS3 project or Stop → Wipe → Delete the CML lab.
