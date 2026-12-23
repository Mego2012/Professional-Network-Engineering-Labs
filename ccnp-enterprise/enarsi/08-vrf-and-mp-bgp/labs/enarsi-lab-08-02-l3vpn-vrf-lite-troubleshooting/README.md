# Lab 08-02 — MPLS L3VPN and Multi-VRF CE Troubleshooting

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-08-02-l3vpn-vrf-lite-troubleshooting` |
| Track / Module | CCNP ENARSI — [08 VRF and MP-BGP](../../README.md) |
| Level | Intermediate (lab.yaml `level`) |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | CML, GNS3, EVE-NG (IOSv 15.9(3)M) |
| Requirements | 5 × IOSv (free option: CML-Free with IOL — exactly the 5-node limit) |
| Exam mapping | ENARSI 300-410 v1.1 — 2.2, 1.7; ENCOR 350-401 v1.2 — 2.2.a |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

**Scope:** Exam — ENARSI 300-410 v1.1 (2.2 Describe MPLS Layer 3 VPN; 1.7 VRF-Lite). Describing L3VPN well means
being able to follow one prefix through every table it crosses; this lab makes you do exactly that.

## 1. Objective

- Follow a customer prefix through the five tables of an L3VPN: CE RIB → PE VRF RIB → VPNv4 BGP (RD + RT + VPN
  label) → remote PE VRF RIB → remote CE RIB, and say at which table it disappears.
- Explain the roles of RD (makes overlapping prefixes unique) and RT (controls import/export) from live output.
- Troubleshoot PE-CE routing with EIGRP named mode, OSPF and static routes in VRFs, including redistribution.
- Troubleshoot VRF-Lite on multi-VRF CEs: interface VRF membership and OSPF `capability vrf-lite`.

## 2. Scenario

A managed-service provider runs MPLS L3VPN for two tenants with identical addressing: **RED** (an engineering firm)
and **BLUE** (its spin-off). Both tenants share one CE router per site, which separates them with VRF-Lite. Site 1
uses EIGRP for RED (legacy) and static routing for BLUE; Site 2 uses OSPF for RED and static routing for BLUE.
After a maintenance window, the monitoring system reports:

| Ticket | Text |
|---|---|
| 1 | RED Site 2 cannot reach RED Site 1 (10.10.1.0/24). Site 1 claims it sees Site 2's route. |
| 2 | RED Site 1 has no route to RED Site 2, although PE1 has it in its VRF table. |
| 3 | BLUE Site 2 cannot reach BLUE Site 1. |
| 4 | After ticket 3 is fixed, BLUE pings to 10.10.1.1 from Site 2 time out with a TTL exceeded message. |
| 5 | RED Site 2 CE does not install any route learned from PE2, although the OSPF neighbor is FULL. |

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| CE1, CE2 | Multi-VRF CE routers (VRF-Lite) | IOSv 15.9(3)M (CML-Free: IOL) | 2 |
| PE1, PE2 | Provider edge routers, VPNv4 | IOSv 15.9(3)M | 2 |
| P | Core LSR | IOSv 15.9(3)M | 1 |

## 4. Topology

```mermaid
flowchart LR
    CE1["CE1<br/>RED Lo10 10.10.1.1/24<br/>BLUE Lo20 10.10.1.1/24"]
    PE1["PE1<br/>Lo0 10.0.0.1"]
    P["P<br/>Lo0 10.0.0.2"]
    PE2["PE2<br/>Lo0 10.0.0.3"]
    CE2["CE2<br/>RED Lo10 10.10.2.1/24<br/>BLUE Lo20 10.10.2.1/24"]
    CE1 -- "Gi0/0 dot1q 10 RED 10.255.101.0/30 (EIGRP AS 10)<br/>dot1q 20 BLUE 10.255.101.4/30 (static)" --- PE1
    PE1 -- "Gi0/1 10.255.12.0/30 Gi0/0<br/>OSPF + LDP" --- P
    P -- "Gi0/1 10.255.23.0/30 Gi0/1<br/>OSPF + LDP" --- PE2
    PE2 -- "Gi0/0 dot1q 10 RED 10.255.202.0/30 (OSPF 10)<br/>dot1q 20 BLUE 10.255.202.4/30 (static)" --- CE2
    PE1 <-. "MP-iBGP VPNv4 AS 65000" .-> PE2
```

## 5. IP Addressing Table

| Device | Interface | VRF | IPv4 | Notes |
|---|---|---|---|---|
| CE1 | Lo10 / Lo20 | RED / BLUE | 10.10.1.1/24 (both) | Overlapping tenant LANs |
| CE1 | Gi0/0.10 / Gi0/0.20 | RED / BLUE | 10.255.101.2/30 / 10.255.101.6/30 | EIGRP AS 10 / static default |
| PE1 | Gi0/0.10 / Gi0/0.20 | RED / BLUE | 10.255.101.1/30 / 10.255.101.5/30 | |
| PE1 | Lo0 / Gi0/1 | global | 10.0.0.1/32 / 10.255.12.1/30 | VPNv4 source / core |
| P | Lo0 / Gi0/0 / Gi0/1 | global | 10.0.0.2/32 / 10.255.12.2/30 / 10.255.23.1/30 | |
| PE2 | Lo0 / Gi0/1 | global | 10.0.0.3/32 / 10.255.23.2/30 | |
| PE2 | Gi0/0.10 / Gi0/0.20 | RED / BLUE | 10.255.202.1/30 / 10.255.202.5/30 | OSPF 10 / static |
| CE2 | Gi0/0.10 / Gi0/0.20 | RED / BLUE | 10.255.202.2/30 / 10.255.202.6/30 | |
| CE2 | Lo10 / Lo20 | RED / BLUE | 10.10.2.1/24 (both) | |

| VRF | RD | RT export / import |
|---|---|---|
| RED | 65000:10 | 65000:10 / 65000:10 |
| BLUE | 65000:20 | 65000:20 / 65000:20 |

## 6. VLAN Table

| VLAN (802.1Q tag) | Name | Subnet (site 1 / site 2) | Gateway | Ports |
|---|---|---|---|---|
| 10 | RED PE-CE | 10.255.101.0/30 / 10.255.202.0/30 | PE subinterface .1 | CE Gi0/0.10 ↔ PE Gi0/0.10 |
| 20 | BLUE PE-CE | 10.255.101.4/30 / 10.255.202.4/30 | PE subinterface .5 | CE Gi0/0.20 ↔ PE Gi0/0.20 |

## 7. Configuration Files

| Device | Initial (faulty) | Final |
|---|---|---|
| CE1 | [configs/initial/CE1.cfg](configs/initial/CE1.cfg) | [configs/final/CE1.cfg](configs/final/CE1.cfg) |
| PE1 | [configs/initial/PE1.cfg](configs/initial/PE1.cfg) | [configs/final/PE1.cfg](configs/final/PE1.cfg) |
| P | [configs/initial/P.cfg](configs/initial/P.cfg) | [configs/final/P.cfg](configs/final/P.cfg) |
| PE2 | [configs/initial/PE2.cfg](configs/initial/PE2.cfg) | [configs/final/PE2.cfg](configs/final/PE2.cfg) |
| CE2 | [configs/initial/CE2.cfg](configs/initial/CE2.cfg) | [configs/final/CE2.cfg](configs/final/CE2.cfg) |

Metadata: [lab.yaml](lab.yaml). Section 11 is the answer key.

## 8. Implementation Steps

**Task 1 — Prove the provider core first.** Paste `configs/initial/`. On PE1 and PE2:

```text
show mpls ldp neighbor
show bgp vpnv4 unicast all summary
ping 10.0.0.3 source Loopback0            ! PE1
```

LDP and the VPNv4 session must be up; if they are, every ticket is in a VRF, an RT or a PE-CE protocol.

**Task 2 — Build a prefix-tracking sheet.** For each of the four tenant LANs (RED/BLUE × site 1/2) fill in a row
with: CE RIB → local PE VRF RIB → local PE VPNv4 (RD, RT, label) → remote PE VRF RIB → remote CE RIB. Commands:

```text
CE#  show ip route vrf RED
PE#  show ip route vrf RED
PE#  show bgp vpnv4 unicast vrf RED
PE#  show bgp vpnv4 unicast vrf RED 10.10.1.0/24
PE#  show bgp vpnv4 unicast all
PE#  show vrf detail RED
```

Repeat for BLUE. The column where a prefix stops is the place of the fault.

**Task 3 — Ticket 1 (route-target import).** 10.10.1.0/24 RED leaves PE1 with `RT:65000:10`, but PE2's VRF RED
table does not contain it. Compare `show vrf detail RED` on both PEs: the import list must contain an RT that the
remote PE exports. Correct PE2 and run `clear bgp vpnv4 unicast * soft in`. Note that IOS discards VPNv4 routes for
which no local VRF imports the RT, so they are not even visible in `show bgp vpnv4 unicast all` on PE2.

**Task 4 — Ticket 2 (BGP → EIGRP).** PE1 has 10.10.2.0/24 in VRF RED as a BGP route, CE1 does not have it:

```text
PE1# show eigrp address-family ipv4 vrf RED topology
PE1# show running-config | section router eigrp
CE1# show ip route vrf RED eigrp
```

The route is absent from the EIGRP topology table because BGP routes need a seed metric when they are redistributed
into EIGRP (only routes that carry EIGRP cost-community attributes from another EIGRP PE keep their metric). Add the
metric to the redistribution under `topology base`.

**Task 5 — Ticket 3 (static PE-CE).** BLUE 10.10.1.0/24 is in PE1's VRF BLUE as a static route but not in VPNv4.
Check `show bgp vpnv4 unicast vrf BLUE` on PE1: only routes that are redistributed (or `network` statements) under
`address-family ipv4 vrf BLUE` become VPNv4 routes. Add `redistribute static`.

**Task 6 — Ticket 4 (VRF-Lite membership on CE1).**

```text
CE2# ping vrf BLUE 10.10.1.1 source Loopback20
CE2# traceroute vrf BLUE 10.10.1.1 source Loopback20
CE1# show ip vrf interfaces
CE1# show ip route vrf BLUE
```

The traceroute alternates between 10.255.101.5 and 10.255.101.6 until the TTL expires: PE1 sends the packet to CE1,
CE1 receives it in VRF BLUE, has no connected 10.10.1.0/24 in BLUE and follows its BLUE default route back to PE1.
`show ip vrf interfaces` shows Loopback20 is not in any VRF. Re-apply `vrf forwarding BLUE` and the IP address
(changing VRF membership removes the address).

**Task 7 — Ticket 5 (OSPF on a multi-VRF CE).**

```text
CE2# show ip ospf 10 neighbor
CE2# show ip ospf 10 database summary
CE2# show ip ospf 10 database external
CE2# show ip route vrf RED ospf
```

The LSAs from PE2 are in the database with the **Downward** bit set (PE2 marks routes it redistributes from
MP-BGP so that another PE will not re-inject them). An OSPF process inside a VRF behaves like a PE and ignores
those LSAs. On a CE that only uses VRF-Lite, configure `capability vrf-lite` under `router ospf 10 vrf RED`.

**Task 8 — Final isolation test.** RED and BLUE must work and stay separate:

```text
CE1# ping vrf RED 10.10.2.1 source Loopback10
CE1# ping vrf BLUE 10.10.2.1 source Loopback20
PE1# show ip route vrf RED 10.10.2.0
PE1# show ip route vrf BLUE 10.10.2.0
```

Both pings succeed although the destination address is the same: the VRF of the ingress interface chooses the
table, and the RD keeps the two 10.10.2.0/24 routes distinct in VPNv4 (`65000:10:10.10.2.0/24` and
`65000:20:10.10.2.0/24`).

## 9. Verification

| Command | Device | Expected result / what it proves |
|---|---|---|
| `show bgp vpnv4 unicast all` | PE1 | Four tenant LANs: two with RD 65000:10, two with RD 65000:20 |
| `show vrf detail RED` | PE2 | Export and import RT 65000:10 |
| `show ip route vrf RED` | CE1 | `D EX 10.10.2.0/24 via 10.255.101.1` |
| `show eigrp address-family ipv4 vrf RED neighbors` | PE1 | CE1 10.255.101.2 on Gi0/0.10 |
| `show ip route vrf RED ospf` | CE2 | `O E2 10.10.1.0/24` (or `O IA`) via 10.255.202.1 |
| `show running-config \| section router ospf 10` | CE2 | `capability vrf-lite` present |
| `show ip vrf interfaces` | CE1 | Lo10 + Gi0/0.10 in RED; Lo20 + Gi0/0.20 in BLUE |
| `ping vrf BLUE 10.10.1.1 source Loopback20` | CE2 | Succeeds |
| `ping vrf RED 10.10.1.1 source Loopback10` | CE2 | Succeeds |
| `show bgp vpnv4 unicast vrf RED 10.10.2.0/24` | PE1 | `Extended Community: RT:65000:10 ...`, `mpls labels in/out nolabel/<VPN label>` |

## 10. Expected Output

Representative output after the fixes.

```text
PE1# show bgp vpnv4 unicast all
     Network          Next Hop            Metric LocPrf Weight Path
Route Distinguisher: 65000:10 (default for vrf RED)
 *>  10.10.1.0/24     10.255.101.2        130816         32768 ?
 *>i 10.10.2.0/24     10.0.0.3                 2    100      0 ?
Route Distinguisher: 65000:20 (default for vrf BLUE)
 *>  10.10.1.0/24     10.255.101.6             0         32768 ?
 *>i 10.10.2.0/24     10.0.0.3                 0    100      0 ?
```

```text
PE1# show bgp vpnv4 unicast vrf RED 10.10.2.0/24
BGP routing table entry for 65000:10:10.10.2.0/24, version 14
Paths: (1 available, best #1, table RED)
  Local
    10.0.0.3 (metric 3) (via default) from 10.0.0.3 (10.0.0.3)
      Origin incomplete, metric 2, localpref 100, valid, internal, best
      Extended Community: RT:65000:10 OSPF DOMAIN ID:0x0005:0x0000000A0200
        OSPF RT:0.0.0.0:2:0 OSPF ROUTER ID:10.255.202.1:0
      mpls labels in/out nolabel/26
```

Ticket 5 evidence before the fix (CE2):

```text
CE2# show ip ospf 10 database external

            OSPF Router with ID (10.255.202.2) (Process ID 10)
                Type-5 AS External Link States
  LS age: 210
  Options: (No TOS-capability, DC, Downward)
  LS Type: AS External Link
  Link State ID: 10.10.1.0 (External Network Number )
  Advertising Router: 10.255.202.1
```

Ticket 4 evidence before the fix (CE2):

```text
CE2# traceroute vrf BLUE 10.10.1.1 source Loopback20
  1 10.255.202.5 1 msec 1 msec 1 msec
  2 10.255.101.5 [MPLS: Label 18 Exp 0] 3 msec 3 msec 3 msec
  3 10.255.101.6 3 msec 3 msec 3 msec
  4 10.255.101.5 3 msec 3 msec 3 msec
  5 10.255.101.6 4 msec ...
```

## 11. Troubleshooting Scenarios

Answer key for `configs/initial`.

| # | Device | Fault | Where the prefix stops | Root cause | Fix |
|---|---|---|---|---|---|
| 1 | PE2 | VRF RED `route-target import 65000:11` | Between PE1 VPNv4 and PE2 VRF RIB | Import RT does not match PE1's export RT; PE2 discards the route | `route-target import 65000:10` |
| 2 | PE1 | `redistribute bgp 65000` without metric under EIGRP VRF RED | Between PE1 VRF RIB and CE1 | No seed metric for BGP routes without EIGRP cost community | `redistribute bgp 65000 metric 1000000 10 255 1 1500` |
| 3 | PE1 | No `redistribute static` in `address-family ipv4 vrf BLUE` | Between PE1 VRF RIB and VPNv4 | Static PE-CE routes never become VPNv4 routes | Add `redistribute static` |
| 4 | CE1 | Loopback20 without `vrf forwarding BLUE` | Inside CE1 (VRF-Lite) | The LAN is in the global table; BLUE traffic loops between CE1's BLUE default route and PE1 | `vrf forwarding BLUE` + re-add the IP address |
| 5 | CE2 | `capability vrf-lite` missing | Inside CE2 (OSPF in a VRF) | Down-bit LSAs from the PE are ignored by an OSPF VRF process that assumes it is a PE | `capability vrf-lite` |

**Extra drills.**

1. Set PE2's RED RD to 65000:99 (it must be removed and re-added: `no rd` is not allowed while in use — remove the
   VRF address-family or recreate the VRF). Does RED still work? Why does the RD not need to match between PEs?
2. Remove `send-community extended` from PE1's VPNv4 neighbor. Which column of your tracking sheet breaks, and what
   does PE2 log?

## 12. Final Solution

Both PEs use RD 65000:10 / RT 65000:10 for RED and RD 65000:20 / RT 65000:20 for BLUE. PE1 redistributes EIGRP AS 10
(VRF RED) into MP-BGP and MP-BGP into EIGRP with a seed metric, and redistributes the BLUE static route; PE2 does the
same with OSPF 10 (VRF RED) and its BLUE static route. CE1 and CE2 keep each tenant LAN in its VRF, and CE2's OSPF
VRF process runs with `capability vrf-lite`. Final configs: [CE1](configs/final/CE1.cfg) · [PE1](configs/final/PE1.cfg) ·
[P](configs/final/P.cfg) · [PE2](configs/final/PE2.cfg) · [CE2](configs/final/CE2.cfg).

## 13. Lessons Learned

- Troubleshoot L3VPN with a table-by-table tracking sheet; the gap tells you which mechanism failed.
- The RD only makes prefixes unique; the RT decides where they are imported. Mismatched RDs are harmless, RTs are not.
- Every PE-CE protocol needs two redistributions on the PE, each with the right metric/options.
- Moving an interface into a VRF deletes its IP address; always re-check with `show ip vrf interfaces`.
- Multi-VRF CEs running OSPF need `capability vrf-lite` to accept down-bit LSAs from a PE.
- Ping and traceroute from inside the VRF (`ping vrf ... source ...`); a global ping tests a different table.

> **ملاحظة:** الـ RD يجعل البادئات المتداخلة فريدة فقط، أما الـ Route Target فهو الذي يحدد أي VRF يستورد المسار.

## 14. Cleanup and Reset

To repeat the tickets, `write erase` + `reload` the five routers and paste `configs/initial/`. To return to a working
network paste `configs/final/` and clear the protocols (`clear bgp vpnv4 unicast *`, `clear ip ospf process`,
`clear eigrp address-family ipv4 vrf RED 10 neighbors`). Stop, wipe and delete the CML lab (or delete the GNS3/EVE-NG
project) when you are finished.
