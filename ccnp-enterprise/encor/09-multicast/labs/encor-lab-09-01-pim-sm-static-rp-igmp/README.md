# Lab 09-01 — PIM Sparse Mode with a Static RP, IGMP, RPF and SSM

**Scope:** Exam — ENCOR 350-401 v1.2 (IP Services: describe multicast protocols — RPF check, PIM SM, IGMP v2/v3, SSM). The exam requires *describe*-level knowledge; this lab makes those concepts observable.

| Item | Value |
|---|---|
| Lab ID | `encor-lab-09-01-pim-sm-static-rp-igmp` |
| Track / Module | CCNP ENCOR — [09 IP Multicast](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 90 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9 (CML reference image; CML-Free uses IOL-XE). 6 nodes — merge SRC into R1 (loopback source) to fit CML-Free |
| Image | Cisco IOSv 15.9(3)M (all nodes; SRC and RCV are IOSv routers acting as hosts) |
| Exam mapping | ENCOR 350-401 v1.2 — IP Services: RPF check, PIM SM, IGMP v2/v3, SSM |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Enable multicast routing and PIM sparse mode on a four-router square topology.
- Configure a static RP and verify consistent RP mapping.
- Join a group from a receiver with IGMP and trace the (*,G) and (S,G) state hop by hop.
- Observe the shared tree via the RP and the SPT switchover to a different path chosen by the RPF check.
- Use SSM (232.1.1.1) with IGMPv3 to join a source tree directly without the RP.

## 2. Scenario

A company streams internal training video from a server in the data centre
(10.0.100.10) to employees in a branch LAN (10.0.10.0/24). The network team wants
PIM-SM with a simple static RP on the core router R2 for general-purpose groups
(239.0.0.0/8), and SSM for the video service so receivers join the known source
directly. The network has two equal-cost paths between the source and receiver
sides, so the team must understand which path the multicast stream really uses.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | First-hop router (source DR) | IOSv 15.9 | 1 |
| R2 | Rendezvous point (Lo0 10.0.0.2) | IOSv 15.9 | 1 |
| R3 | Last-hop router (receiver DR, IGMPv3) | IOSv 15.9 | 1 |
| R4 | Alternate transit router | IOSv 15.9 | 1 |
| SRC | Multicast source (router as host) | IOSv 15.9 | 1 |
| RCV | Multicast receiver (router as host, `ip igmp join-group`) | IOSv 15.9 | 1 |

## 4. Topology

```mermaid
flowchart LR
    SRC["SRC<br/>10.0.100.10"] -- "Gi0/0 — Gi0/0<br/>10.0.100.0/24" --- R1["R1 FHR<br/>Lo0 10.0.0.1"]
    R1 -- "Gi0/1 — Gi0/1<br/>10.255.1.0/30" --- R2["R2 RP<br/>Lo0 10.0.0.2"]
    R2 -- "Gi0/2 — Gi0/1<br/>10.255.2.0/30" --- R3["R3 LHR<br/>Lo0 10.0.0.3"]
    R1 -- "Gi0/2 — Gi0/1<br/>10.255.3.0/30" --- R4["R4<br/>Lo0 10.0.0.4"]
    R4 -- "Gi0/2 — Gi0/2<br/>10.255.4.0/30" --- R3
    R3 -- "Gi0/0 — Gi0/0<br/>10.0.10.0/24" --- RCV["RCV<br/>10.0.10.10<br/>joins 239.1.1.1 and (10.0.100.10, 232.1.1.1)"]
```

All router-to-router links are OSPF area 0 with cost 1 and PIM sparse mode.

## 5. IP Addressing Table

| Device | Interface | IPv4 | Notes |
|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | Router ID |
| R1 | Gi0/0 | 10.0.100.1/24 | Source LAN, PIM DR |
| R1 | Gi0/1 | 10.255.1.1/30 | To R2 |
| R1 | Gi0/2 | 10.255.3.1/30 | To R4 |
| R2 | Lo0 | 10.0.0.2/32 | RP address, PIM enabled |
| R2 | Gi0/1 | 10.255.1.2/30 | To R1 |
| R2 | Gi0/2 | 10.255.2.1/30 | To R3 |
| R3 | Lo0 | 10.0.0.3/32 | Router ID |
| R3 | Gi0/0 | 10.0.10.1/24 | Receiver LAN, IGMPv3 querier |
| R3 | Gi0/1 | 10.255.2.2/30 | To R2 |
| R3 | Gi0/2 | 10.255.4.2/30 | To R4 |
| R4 | Lo0 | 10.0.0.4/32 | Router ID |
| R4 | Gi0/1 | 10.255.3.2/30 | To R1 |
| R4 | Gi0/2 | 10.255.4.1/30 | To R3 |
| SRC | Gi0/0 | 10.0.100.10/24, default via 10.0.100.1 | Source |
| RCV | Gi0/0 | 10.0.10.10/24, default via 10.0.10.1 | Receiver |

| Group | Model | RP |
|---|---|---|
| 239.1.1.1 | ASM (PIM-SM, shared tree then SPT) | 10.0.0.2 (static) |
| 232.1.1.1 | SSM, source 10.0.100.10 | none |

## 6. VLAN Table

Not applicable — routed interfaces only; IGMP snooping is discussed in the module but not used here.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/final/R3.cfg](configs/final/R3.cfg) |
| R4 | [configs/final/R4.cfg](configs/final/R4.cfg) |
| SRC | [configs/final/SRC.cfg](configs/final/SRC.cfg) |
| RCV | [configs/final/RCV.cfg](configs/final/RCV.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Unicast routing first (R1–R4)**

Multicast forwarding depends on the unicast RIB for RPF. Configure OSPF area 0
and confirm R3 has **two** equal-cost routes to 10.0.100.0/24 (via R2 and via R4,
cost 3) but a single best route to the RP 10.0.0.2 (via R2, cost 2).

**Task 2 — Multicast routing and PIM-SM (R1–R4)**

```text
ip multicast-routing
ip pim rp-address 10.0.0.2
ip pim ssm default
interface range GigabitEthernet0/0 - 2
 ip pim sparse-mode
interface Loopback0
 ip pim sparse-mode
```

(Configure only the interfaces each router actually uses; `ip pim ssm default`
reserves 232.0.0.0/8 for SSM on every router.)

**Task 3 — IGMPv3 on the receiver LAN (R3)**

```text
interface GigabitEthernet0/0
 ip pim sparse-mode
 ip igmp version 3
```

IGMP is enabled automatically on interfaces with PIM. IGMPv3 routers also
understand v2 reports.

**Task 4 — Receiver and source hosts**

```text
! RCV
interface GigabitEthernet0/0
 ip igmp version 3
 ip igmp join-group 239.1.1.1
 ip igmp join-group 232.1.1.1 source 10.0.100.10
! SRC (generate traffic from exec mode)
ping 239.1.1.1 repeat 1000
ping 232.1.1.1 repeat 1000
```

**Task 5 — Watch the trees form**

1. Before SRC sends: `show ip mroute 239.1.1.1` on R3 and R2 — only (*,G), incoming interface towards the RP.
2. Start the ping: R1 registers the source to R2; R2 joins (S,G) towards R1; data flows down the shared tree R1 → R2 → R3.
3. R3 receives the first packet and joins the SPT. Its RPF lookup for 10.0.100.10 has two equal-cost paths; IOS chooses the PIM neighbour with the **highest IP address**, 10.255.4.1 (R4). The (S,G) entry on R3 moves to Gi0/2 and R3 prunes the source off the shared tree.

**Task 6 — SSM**

`show ip mroute 232.1.1.1` on R3 shows only an (S,G) entry with flag `s` (SSM)
and no RP involvement; R2 has no state for 232.1.1.1 at all.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip pim neighbor` | R3 | Neighbours 10.255.2.1 (R2) and 10.255.4.1 (R4) |
| `show ip pim rp mapping` | all | Group 224.0.0.0/4, RP 10.0.0.2, static |
| `show ip igmp groups` | R3 | 239.1.1.1 and 232.1.1.1 on Gi0/0, last reporter 10.0.10.10 |
| `show ip igmp interface Gi0/0` | R3 | IGMP version 3, querier 10.0.10.1 |
| `show ip rpf 10.0.0.2` | R3 | RPF interface Gi0/1, neighbour 10.255.2.1 (shared tree) |
| `show ip rpf 10.0.100.10` | R3 | RPF interface Gi0/2, neighbour 10.255.4.1 (SPT, highest PIM neighbour among ECMP) |
| `show ip mroute 239.1.1.1` | R3 | (*,G) flags `SJC` via Gi0/1; (S,G) flags `JT` via Gi0/2 |
| `show ip mroute 239.1.1.1` | R2 | (S,G) entry with outgoing interface list empty/pruned after switchover |
| `show ip mroute count` | R4 | Packet counters increasing for (10.0.100.10, 239.1.1.1) |
| SRC `ping 239.1.1.1` | SRC | Replies from 10.0.10.10 |

## 10. Expected Output

Representative output:

```text
R3# show ip mroute 239.1.1.1
IP Multicast Routing Table
Flags: D - Dense, S - Sparse, B - Bidir Group, s - SSM Group, C - Connected,
       L - Local, P - Pruned, R - RP-bit set, F - Register flag,
       T - SPT-bit set, J - Join SPT
(*, 239.1.1.1), 00:06:40/stopped, RP 10.0.0.2, flags: SJC
  Incoming interface: GigabitEthernet0/1, RPF nbr 10.255.2.1
  Outgoing interface list:
    GigabitEthernet0/0, Forward/Sparse, 00:06:40/00:02:12

(10.0.100.10, 239.1.1.1), 00:00:52/00:02:07, flags: JT
  Incoming interface: GigabitEthernet0/2, RPF nbr 10.255.4.1
  Outgoing interface list:
    GigabitEthernet0/0, Forward/Sparse, 00:00:52/00:02:12
```

```text
R3# show ip rpf 10.0.100.10
RPF information for ? (10.0.100.10)
  RPF interface: GigabitEthernet0/2
  RPF neighbor: ? (10.255.4.1)
  RPF route/mask: 10.0.100.0/24
  RPF type: unicast (ospf 1)
  Doing distance-preferred lookups across tables
  RPF topology: ipv4 multicast base, originated from ipv4 unicast base
```

```text
R3# show ip mroute 232.1.1.1
(10.0.100.10, 232.1.1.1), 00:03:18/00:02:41, flags: sTI
  Incoming interface: GigabitEthernet0/2, RPF nbr 10.255.4.1
  Outgoing interface list:
    GigabitEthernet0/0, Forward/Sparse, 00:03:18/00:02:41
```

```text
SRC# ping 239.1.1.1 repeat 2
Type escape sequence to abort.
Sending 2, 100-byte ICMP Echos to 239.1.1.1, timeout is 2 seconds:

Reply to request 0 from 10.0.10.10, 6 ms
Reply to request 1 from 10.0.10.10, 4 ms
```

## 11. Troubleshooting Scenarios

**Fault A — Inconsistent RP address**

- *Break it:* on R3 `no ip pim rp-address 10.0.0.2` and `ip pim rp-address 10.0.0.4`.
- *Symptoms:* RCV stops receiving 239.1.1.1 when the SPT state times out (or immediately after `clear ip mroute *`); SSM 232.1.1.1 still works.
- *Diagnose:* `show ip pim rp mapping` differs between R3 and the other routers; on R3 the (*,G) points to R4 (towards 10.0.0.4), which is not acting as RP and receives no registers.
- *Root cause:* all routers must agree on the group-to-RP mapping.
- *Fix:* restore `ip pim rp-address 10.0.0.2` on R3.

**Fault B — Receiver uses IGMPv2 for an SSM group**

- *Break it:* on RCV `interface Gi0/0` → `ip igmp version 2` (the source-specific join is then rejected).
- *Symptoms:* 239.1.1.1 still works; 232.1.1.1 stops. R3 shows no entry for 232.1.1.1 in `show ip igmp groups` (or logs that the SSM report without source is ignored).
- *Diagnose:* `show ip igmp interface Gi0/0` on RCV; `show ip igmp groups 232.1.1.1 detail` on R3.
- *Root cause:* SSM requires IGMPv3 (source-specific) membership reports.
- *Fix:* `ip igmp version 3` on RCV and re-apply the source-specific join.

**Fault C — PIM missing on the receiver LAN**

- *Break it:* on R3 `interface Gi0/0` → `no ip pim sparse-mode`.
- *Symptoms:* no multicast reaches RCV; R3 has no (*,239.1.1.1) state and R2 has no outgoing interface for the group.
- *Diagnose:* `show ip igmp interface Gi0/0` on R3 reports that IGMP is disabled (or no querier); `show ip igmp groups` is empty.
- *Root cause:* on IOS, enabling PIM on an interface is what enables IGMP processing there.
- *Fix:* `ip pim sparse-mode` (and `ip igmp version 3`) on R3 Gi0/0.

**Fault D — Unicast change moves the multicast path**

- *Break it:* on R3 `interface Gi0/2` → `ip ospf cost 10`.
- *Symptoms:* not a failure: the (S,G) incoming interface on R3 moves from Gi0/2 to Gi0/1 and counters on R4 stop increasing. Learners often expect multicast to stay on the old path.
- *Diagnose:* `show ip rpf 10.0.100.10` now shows Gi0/1 / 10.255.2.1.
- *Fix / lesson:* remove the cost to restore the original design; RPF always follows the unicast RIB unless static mroutes are configured.

## 12. Final Solution

All four routers run OSPF and PIM sparse mode with static RP 10.0.0.2 (R2) and
the default SSM range. R3 runs IGMPv3 on the receiver LAN. The ASM stream for
239.1.1.1 starts on the shared tree via R2 and switches to the SPT via R4,
selected by the RPF rule for equal-cost paths; the SSM stream for 232.1.1.1
uses only the (S,G) tree. Configs: [R1](configs/final/R1.cfg) ·
[R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) · [R4](configs/final/R4.cfg) ·
[SRC](configs/final/SRC.cfg) · [RCV](configs/final/RCV.cfg).

## 13. Lessons Learned

- Get unicast right first: every multicast forwarding decision is checked against the unicast RIB (RPF).
- The shared tree and the source tree can use different paths; `show ip rpf` explains which.
- A static RP must be identical on every router; production designs use Anycast RP or BSR for redundancy.
- SSM removes the RP entirely and is the simplest model when sources are known, but needs IGMPv3 on receivers.
- Flags in `show ip mroute` (`S`, `C`, `J`, `T`, `F`, `P`, `s`) tell the story of how state was built.

> **ملاحظة:** فحص RPF يعتمد على جدول التوجيه العادي (unicast)؛ أي تغيير في الـ OSPF cost قد ينقل مسار الـ multicast.

## 14. Cleanup and Reset

1. Stop the test streams on SRC (`Ctrl+Shift+6` on the extended ping) and remove the joins on RCV: `no ip igmp join-group ...` under the receiver interface.
2. Remove multicast: `no ip pim sparse-mode` on every interface, `no ip pim rp-address ...`, `no ip pim ssm ...` and `no ip multicast-routing`.
3. Full reset: `write erase` and `reload` without saving on all six routers.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/09-multicast/labs/encor-lab-09-01-pim-sm-static-rp-igmp --replace`. CML: Stop → Wipe → Delete the lab.
