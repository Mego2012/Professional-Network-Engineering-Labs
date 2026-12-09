# Lab 10-01 — Single-area OSPFv2: DR/BDR Election, Cost Tuning and Default Route

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-10-01-single-area-ospfv2` |
| Track / Module | CCNA — [10 OSPF](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 90 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 and IOSvL2 15.2 (CML reference images; CML-Free uses IOL/IOL-L2), VPCS (free); or Packet Tracer 8.x (free). 7 nodes — drop the PCs to fit CML-Free |
| Exam mapping | CCNA 200-301 v1.1 — 3.1, 3.2, 3.4.a–d |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Configure single-area OSPFv2 (area 0) on three routers with explicit router IDs.
- Control the DR/BDR election on a broadcast segment with `ip ospf priority`.
- Use `passive-interface default` so Hellos are only sent on transit links.
- Raise the reference bandwidth so GigabitEthernet links get a meaningful cost.
- Observe equal-cost multipath (ECMP), then tune `ip ospf cost` to make a link a backup.
- Inject a default route from the edge router with `default-information originate`.
- Read the OSPF neighbor table, interface table, LSDB and routing table.

## 2. Scenario

A company has three routers in its head office. R1 connects to the Internet
service provider; R2 and R3 each serve a user LAN. The three routers share a
switched core segment (VLAN 123 on SW1). R2 and R3 also have a direct
GigabitEthernet cable that the network team wants to use **only as a backup**.

Requirements from the network architect:

1. R1 must always be the DR, R2 the BDR, and R3 must never take either role
   (R3 is an older router with limited CPU).
2. User LANs must be advertised, but no OSPF Hellos may be sent toward users.
3. All routers must learn a default route toward the ISP dynamically.
4. Router IDs must be predictable (Loopback0 = RID = `10.0.0.<n>`).

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1, R2, R3 | OSPF routers | Cisco IOSv 15.9 | ISR4331 (use Gi0/0/0–0/0/2) or 2911 | 3 |
| ISP | Simulated provider | Cisco IOSv 15.9 | 2911 | 1 |
| SW1 | Shared segment | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 1 |
| PC2, PC3 | End hosts | VPCS or Linux container | PC-PT | 2 |

> **Packet Tracer mapping:** ISR4331 interfaces are `GigabitEthernet0/0/0`–`0/0/2`.
> Replace `Gi0/0` → `Gi0/0/0`, `Gi0/1` → `Gi0/0/1`, `Gi0/2` → `Gi0/0/2`. A 2911 uses
> `Gi0/0`–`Gi0/2` exactly like IOSv. Packet Tracer accepts `auto-cost reference-bandwidth`
> and `ip ospf priority`, but its `show` output is abbreviated compared with IOSv.

## 4. Topology

```mermaid
flowchart TB
    ISP["ISP<br/>Lo0 198.51.100.1"] -- "Gi0/0 203.0.113.1 — 203.0.113.0/30 — Gi0/1 .2" --- R1
    R1["R1 — RID 10.0.0.1<br/>priority 255 (DR)"] -- "Gi0/0 .1" --- SW1
    SW1["SW1<br/>VLAN 123<br/>10.0.123.0/24"] -- "Gi0/1 — Gi0/0 .2" --- R2
    SW1 -- "Gi0/2 — Gi0/0 .3" --- R3
    R2["R2 — RID 10.0.0.2<br/>priority 100 (BDR)"] -- "Gi0/2 .1 — 10.255.23.0/30 P2P cost 100 — Gi0/2 .2" --- R3["R3 — RID 10.0.0.3<br/>priority 0 (DROTHER)"]
    R2 -- "Gi0/1 10.0.20.1/24 (passive)" --- PC2["PC2<br/>10.0.20.10"]
    R3 -- "Gi0/1 10.0.30.1/24 (passive)" --- PC3["PC3<br/>10.0.30.10"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 address | Description |
|---|---|---|---|
| R1 | Loopback0 | 10.0.0.1/32 | Router ID |
| R1 | Gi0/0 | 10.0.123.1/24 | Shared segment (SW1 Gi0/0) |
| R1 | Gi0/1 | 203.0.113.2/30 | Uplink to ISP |
| R2 | Loopback0 | 10.0.0.2/32 | Router ID |
| R2 | Gi0/0 | 10.0.123.2/24 | Shared segment (SW1 Gi0/1) |
| R2 | Gi0/1 | 10.0.20.1/24 | LAN PC2 (passive) |
| R2 | Gi0/2 | 10.255.23.1/30 | P2P backup to R3 |
| R3 | Loopback0 | 10.0.0.3/32 | Router ID |
| R3 | Gi0/0 | 10.0.123.3/24 | Shared segment (SW1 Gi0/2) |
| R3 | Gi0/1 | 10.0.30.1/24 | LAN PC3 (passive) |
| R3 | Gi0/2 | 10.255.23.2/30 | P2P backup to R2 |
| ISP | Gi0/0 | 203.0.113.1/30 | Customer link |
| ISP | Loopback0 | 198.51.100.1/32 | Simulated Internet host |
| PC2 | eth0 | 10.0.20.10/24, GW 10.0.20.1 | User host |
| PC3 | eth0 | 10.0.30.10/24, GW 10.0.30.1 | User host |

## 6. VLAN Table

| VLAN | Name | Subnet | Ports (SW1) | Notes |
|---|---|---|---|---|
| 123 | OSPF-SEGMENT | 10.0.123.0/24 | Gi0/0–Gi0/2 | Router-facing access ports |
| 666 | BLACKHOLE | — | Gi0/3, Gi1/0–Gi1/3 | Unused, shutdown |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/final/R3.cfg](configs/final/R3.cfg) |
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| ISP | [configs/final/ISP.cfg](configs/final/ISP.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml). Start every device from a
blank configuration with only the hostname set.

## 8. Implementation Steps

**Task 1 — Addressing and the switch.** Configure SW1 from its final config, then
apply the interface addresses from section 5 on every router and the ISP.
Verify with `show ip interface brief` and ping each neighbor on the shared segment.

**Task 2 — ISP and static default.**

```text
ISP(config)# ip route 10.0.0.0 255.0.0.0 203.0.113.2
R1(config)#  ip route 0.0.0.0 0.0.0.0 203.0.113.1
```

The ISP does not speak OSPF; a static summary route back to the customer is typical.

**Task 3 — Priorities before OSPF starts.** Set priorities first so the very first
election already produces the desired result (the election is non-preemptive):

```text
R1(config)# interface GigabitEthernet0/0
R1(config-if)#  ip ospf priority 255
R2(config)# interface GigabitEthernet0/0
R2(config-if)#  ip ospf priority 100
R3(config)# interface GigabitEthernet0/0
R3(config-if)#  ip ospf priority 0
```

**Task 4 — Enable OSPF (R2 shown; adapt RIDs and networks).**

```text
router ospf 1
 router-id 10.0.0.2
 auto-cost reference-bandwidth 10000
 passive-interface default
 no passive-interface GigabitEthernet0/0
 no passive-interface GigabitEthernet0/2
 network 10.0.0.2 0.0.0.0 area 0
 network 10.0.20.0 0.0.0.255 area 0
 network 10.0.123.0 0.0.0.255 area 0
 network 10.255.23.0 0.0.0.3 area 0
```

IOS prints `% OSPF: Reference bandwidth is changed. Please ensure reference bandwidth
is consistent across all routers.` — a reminder to configure it everywhere.

**Task 5 — Point-to-point link without cost tuning.** On R2 and R3 Gi0/2 configure
only `ip ospf network point-to-point`. Check `show ip route 10.0.30.0` on R2: you
should see **two** equal-cost paths ([110/20]) — via 10.0.123.3 and via 10.255.23.2.

**Task 6 — Make the direct link a backup.**

```text
interface GigabitEthernet0/2
 ip ospf cost 100
```

Configure it on **both** ends; OSPF cost is applied outbound, so each router uses its
own interface cost. R2 now reaches 10.0.30.0/24 only via the shared segment (cost 20);
the direct path (cost 110) is used only if the segment fails.

**Task 7 — Default route.** On R1 under `router ospf 1` add
`default-information originate`. R1 becomes an ASBR and floods a Type 5 LSA.

**Task 8 — Hosts.** VPCS: `ip 10.0.20.10/24 10.0.20.1` and `ip 10.0.30.10/24 10.0.30.1`.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip ospf neighbor` | all | R1 sees R2 `FULL/BDR` and R3 `FULL/DROTHER`; R2 sees R3 twice (segment `FULL/DROTHER`, P2P `FULL/ -`) |
| `show ip ospf interface brief` | all | Gi0/0 state DR / BDR / DROTH; Gi0/2 state P2P; Gi0/1 and Lo0 listed with 0 neighbors; cost 10 on Gi, 100 on Gi0/2 |
| `show ip ospf interface Gi0/1` | R2 | "No Hellos (Passive interface)" |
| `show ip protocols` | R1 | RID 10.0.0.1, "It is an autonomous system boundary router", reference bandwidth 10000 |
| `show ip route ospf` | R2 | `O*E2 0.0.0.0/0 [110/1] via 10.0.123.1`, `O 10.0.30.0/24 [110/20] via 10.0.123.3` |
| `show ip ospf database` | any | 3 Router LSAs, 1 Net LSA (advertised by 10.0.0.1, the DR), 1 Type-5 for 0.0.0.0 |
| PC2 `ping 10.0.30.10`, `ping 198.51.100.1` | PC2 | End-to-end inside and toward the "Internet" |
| `traceroute 10.0.30.10` | R2 | Single hop via 10.0.123.3 (backup link unused) |

## 10. Expected Output

Representative output (timers and addresses of dead-time counters will differ):

```text
R1# show ip ospf neighbor

Neighbor ID     Pri   State           Dead Time   Address         Interface
10.0.0.2        100   FULL/BDR        00:00:36    10.0.123.2      GigabitEthernet0/0
10.0.0.3          0   FULL/DROTHER    00:00:33    10.0.123.3      GigabitEthernet0/0
```

```text
R2# show ip ospf neighbor

Neighbor ID     Pri   State           Dead Time   Address         Interface
10.0.0.1        255   FULL/DR         00:00:38    10.0.123.1      GigabitEthernet0/0
10.0.0.3          0   FULL/DROTHER    00:00:31    10.0.123.3      GigabitEthernet0/0
10.0.0.3          0   FULL/  -        00:00:35    10.255.23.2     GigabitEthernet0/2
```

```text
R2# show ip ospf interface brief
Interface    PID   Area            IP Address/Mask    Cost  State Nbrs F/C
Lo0          1     0               10.0.0.2/32        1     LOOP  0/0
Gi0/2        1     0               10.255.23.1/30     100   P2P   1/1
Gi0/1        1     0               10.0.20.1/24       10    BDR   0/0
Gi0/0        1     0               10.0.123.2/24      10    BDR   2/2
```

(A passive LAN interface still runs an election with itself; with no neighbors the
state shown can be DR or BDR depending on timing — it carries no adjacencies.)

```text
R2# show ip route ospf
Gateway of last resort is 10.0.123.1 to network 0.0.0.0

O*E2  0.0.0.0/0 [110/1] via 10.0.123.1, 00:04:10, GigabitEthernet0/0
      10.0.0.0/8 is variably subnetted, 9 subnets, 4 masks
O        10.0.0.1/32 [110/11] via 10.0.123.1, 00:04:10, GigabitEthernet0/0
O        10.0.0.3/32 [110/11] via 10.0.123.3, 00:04:10, GigabitEthernet0/0
O        10.0.30.0/24 [110/20] via 10.0.123.3, 00:04:10, GigabitEthernet0/0
```

Before Task 6 (ECMP):

```text
O        10.0.30.0/24 [110/20] via 10.255.23.2, 00:00:12, GigabitEthernet0/2
                      [110/20] via 10.0.123.3, 00:00:12, GigabitEthernet0/0
```

## 11. Troubleshooting Scenarios

**Fault A — R3 becomes DR after a reboot order change**

- *Break it:* on R3 set `ip ospf priority 1`; on R1 and R2 `shutdown` Gi0/0, wait for the
  dead timer, then `no shutdown` R1 and R2 again.
- *Symptoms:* `show ip ospf neighbor` on R1 shows R3 as `FULL/DR` although R1 has priority 255.
- *Diagnose:* `show ip ospf interface Gi0/0` on each router — "Designated Router (ID) 10.0.0.3".
- *Root cause:* the election is non-preemptive; R3 was alone on the segment and won.
  Its priority of 1 allowed it to stand for election at all.
- *Fix:* restore `ip ospf priority 0` on R3 (this alone makes it resign), then
  `clear ip ospf process` on R1 if R2 instead of R1 took over.

**Fault B — Missing user LAN after "hardening"**

- *Break it:* on R2 under `router ospf 1` enter `passive-interface GigabitEthernet0/0`.
- *Symptoms:* R2 loses its neighbors on the segment (`%OSPF-5-ADJCHG ... FULL to DOWN`);
  R2 keeps only its P2P adjacency with R3, so all of R2's traffic (to PC3, R1 and the
  default route) now crosses the backup link with costs of 100+ instead of 10–20.
- *Diagnose:* `show ip protocols` lists Gi0/0 under "Passive Interface(s)";
  `show ip ospf interface Gi0/0` shows "No Hellos (Passive interface)".
- *Root cause:* a transit interface was made passive.
- *Fix:* `no passive-interface GigabitEthernet0/0`.

**Fault C — Hello timer mismatch**

- *Break it:* on R3 Gi0/2 `ip ospf hello-interval 5`.
- *Symptoms:* after up to 40 s the R2–R3 P2P adjacency goes down; the segment adjacency stays up.
- *Diagnose:* `show ip ospf interface Gi0/2` on both routers — "Timer intervals configured,
  Hello 5, Dead 20" vs "Hello 10, Dead 40"; `debug ip ospf hello` shows "Mismatched hello parameters".
- *Fix:* `no ip ospf hello-interval` on R3 Gi0/2.

**Fault D — Reference bandwidth not consistent**

- *Break it:* on R3 `no auto-cost reference-bandwidth 10000` under `router ospf 1`.
- *Symptoms:* adjacencies stay up, but R3's Gi interfaces now cost 1 while the P2P link
  cost stays 100; R3's path selection to R2's LAN differs from R2's path back (asymmetric).
- *Diagnose:* `show ip ospf interface brief` (costs), `show ip protocols` (reference bandwidth).
- *Fix:* configure the same reference bandwidth on every router.

## 12. Final Solution

R1 is DR (priority 255) and ASBR, R2 is BDR (priority 100), R3 is a DROTHER
(priority 0). All routers use `router-id` = Loopback0, a 10 Gbps reference
bandwidth (Gi cost 10), passive-by-default interfaces and the R2–R3 link as a
point-to-point, cost-100 backup. R1 advertises its static default as `O*E2`.
Complete configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) ·
[R3](configs/final/R3.cfg) · [SW1](configs/final/SW1.cfg) · [ISP](configs/final/ISP.cfg).

## 13. Lessons Learned

- Set priorities **before** enabling OSPF or plan a controlled `clear ip ospf process`;
  the DR election never preempts.
- Priority 0 is the only reliable way to keep a router out of the DR/BDR roles.
- `passive-interface default` is safer than listing LAN interfaces one by one —
  new interfaces are passive automatically.
- Change the reference bandwidth on all routers, otherwise costs become inconsistent and paths asymmetric.
- OSPF cost is outbound: tune it on both ends of a link for symmetric routing.
- A default route originated without `always` disappears automatically when the
  static default is withdrawn — this is usually what you want.

> **ملاحظة:** انتخاب الـ DR لا يتم بشكل استباقي؛ الراوتر ذو الأولوية الأعلى لا يأخذ الدور إلا إذا سقط الـ DR الحالي أو أُعيد تشغيل عملية OSPF.

## 14. Cleanup and Reset

1. Undo any fault you introduced (priorities, costs, passive interfaces) or simply reload the final configs.
2. To reuse the routers without OSPF: `no router ospf 1` and remove interface-level commands (`no ip ospf priority`, `no ip ospf cost`, `no ip ospf network`); on R1 also `no ip route 0.0.0.0 0.0.0.0 203.0.113.1`.
3. Full reset: `write erase` and `reload` without saving on R1, R2, R3, ISP and SW1 (SW1 also `delete flash:vlan.dat`); `clear ip` on the PCs.
4. GNS3: stop the nodes and delete the project, or rebuild it clean with `python3 tools/gns3_lab.py build ccna/10-ospf/labs/ccna-lab-10-01-single-area-ospfv2 --replace`. CML: Stop → Wipe → Delete the lab.
