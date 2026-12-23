# Lab 09-02 — Multicast on the Receiver LAN: IGMPv2/v3, Querier vs PIM DR, IGMP Snooping and the RPF Check

**Scope:** Exam — ENCOR 350-401 v1.2 (3.3.d describe multicast protocols: RPF check, PIM SM, IGMP v2/v3). The exam asks you to *describe*; this lab makes each concept visible.

| Item | Value |
|---|---|
| Lab ID | `encor-lab-09-02-igmp-snooping-querier-rpf-basics` |
| Track / Module | CCNP ENCOR — [09 Multicast](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 90 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9 and IOSvL2 15.2 (CML reference images; CML-Free uses IOL-XE/IOL-L2). 5 nodes — fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 3.3.d |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Enable multicast routing and PIM sparse mode with a static RP, and explain the role of each router.
- Identify the IGMP querier (lowest IP in IGMPv2/v3) and the PIM designated router (highest IP) on a shared LAN, and explain why they can be different routers.
- Follow an IGMPv2 membership report, leave and group-specific query; compare them with IGMPv3 reports sent to 224.0.0.22.
- Show how IGMP snooping on the switch limits multicast to the ports that asked for it.
- Explain the RPF check, cause an RPF failure with a static route, see the effect and fix it.

## 2. Scenario

A training company streams lectures with multicast. The receivers sit on VLAN 10, which two routers serve for redundancy. Users complain that some
classrooms see the stream and others do not, and the network team wants to understand the receiver side before they open a ticket with the
video vendor. The source is simulated on R1's Loopback100 (10.0.100.1), and R1 is also the RP.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | RP (Lo0 10.0.0.1), first-hop router for source 10.0.100.1 | IOSv 15.9(3)M | 1 |
| R2 | Receiver LAN router 10.0.10.2 | IOSv 15.9(3)M | 1 |
| R3 | Receiver LAN router 10.0.10.3 | IOSv 15.9(3)M | 1 |
| SW1 | Access switch, IGMP snooping | IOSvL2 15.2 | 1 |
| RCV1 | Receiver host (IOSv with `no ip routing`) | IOSv 15.9(3)M | 1 |

## 4. Topology

```mermaid
flowchart TB
    R1["R1 RP 10.0.0.1<br/>Lo100 source 10.0.100.1"]
    R1 -- "Gi0/1 — Gi0/1<br/>10.255.12.0/30" --- R2["R2 .2<br/>(querier)"]
    R1 -- "Gi0/2 — Gi0/1<br/>10.255.13.0/30" --- R3["R3 .3<br/>(PIM DR)"]
    R2 -- "Gi0/0 — Gi0/0" --- SW1["SW1 VLAN 10<br/>IGMP snooping"]
    R3 -- "Gi0/0 — Gi0/1" --- SW1
    SW1 -- "Gi0/2 — Gi0/0" --- RCV1["RCV1 10.0.10.10<br/>joins 239.1.1.10"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Lo0 / Lo100 | 10.0.0.1/32, 10.0.100.1/24 | RP / simulated source LAN (PIM enabled) |
| R1 | Gi0/1 / Gi0/2 | 10.255.12.1/30, 10.255.13.1/30 | To R2 / R3 |
| R2 | Gi0/0 / Gi0/1 / Lo0 | 10.0.10.2/24, 10.255.12.2/30, 10.0.0.2/32 | |
| R3 | Gi0/0 / Gi0/1 / Lo0 | 10.0.10.3/24, 10.255.13.2/30, 10.0.0.3/32 | |
| SW1 | Vlan10 | 10.0.10.250/24 | Management only |
| RCV1 | Gi0/0 | 10.0.10.10/24, gateway 10.0.10.3 | Receiver |

## 6. VLAN Table

| VLAN | Name | Ports | Notes |
|---|---|---|---|
| 10 | RECEIVERS | Gi0/0 (R2), Gi0/1 (R3), Gi0/2 (RCV1), Gi0/3 (spare, shut) | IGMP snooping enabled (global default) |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/final/R3.cfg](configs/final/R3.cfg) |
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| RCV1 | [configs/final/RCV1.cfg](configs/final/RCV1.cfg) |

## 8. Implementation Steps

**Task 1 — Unicast first**

Configure addressing, SW1 and OSPF as in the final configs (receiver-LAN interfaces passive). Verify `show ip route 10.0.100.0` on R2 and R3 points to R1.
Multicast forwarding depends on the unicast table (RPF), so this must work first.

**Task 2 — Multicast routing and PIM-SM (R1, R2, R3)**

```text
ip multicast-routing
ip pim rp-address 10.0.0.1
interface range GigabitEthernet0/0 - 2   ! only the interfaces that exist on that router
 ip pim sparse-mode
```

On R1 also `ip pim sparse-mode` on Loopback0 and Loopback100. Check `show ip pim neighbor` (R1 sees R2 and R3; R2 and R3 see each other on VLAN 10) and `show ip pim rp mapping`.

**Task 3 — Who is querier, who is DR?**

1. Set `ip igmp version 2` on R2 and R3 Gi0/0. Run `show ip igmp interface GigabitEthernet0/0` on both: the IGMP querier is **10.0.10.2** (lowest IP wins in IGMPv2 and v3).
2. Run `show ip pim interface GigabitEthernet0/0` on both: the PIM DR is **10.0.10.3** (highest priority, then highest IP).
3. Write down which router sends queries and which router will send PIM joins towards the RP for receivers on this LAN. Both roles are needed; they do not have to be on the same router.

**Task 4 — Follow an IGMPv2 join and leave**

1. On R3 `debug ip igmp`. On RCV1 `interface Gi0/0` → `ip igmp version 2` → `ip igmp join-group 239.1.1.10`.
2. R3 logs a v2 report for 239.1.1.10 from 10.0.10.10. `show ip igmp groups` on R2 and R3 lists the group (both routers listen to reports).
3. `show ip mroute 239.1.1.10` on R3 (DR): `(*, 239.1.1.10)` with RP 10.0.0.1, incoming interface Gi0/1, outgoing interface list Gi0/0 — R3 joined the shared tree. On R2 the entry
   exists but its outgoing list is `Null`: the non-DR does not forward.
4. On R1 `ping 239.1.1.10 source Loopback100 repeat 5`: RCV1 replies (`Reply to request 0 from 10.0.10.10`).
5. On RCV1 `no ip igmp join-group 239.1.1.10`. The debug shows a **leave** (sent to 224.0.0.2), followed by a **group-specific query** from the querier R2; with no reply,
   the group times out after the last-member query interval. Re-join the group.

**Task 5 — IGMPv3 comparison**

Change R2 and R3 Gi0/0 and RCV1 Gi0/0 to `ip igmp version 3`, re-join, and capture on the R3–SW1 link (Wireshark in GNS3/CML, filter `igmp`). Compare:

| | IGMPv2 | IGMPv3 |
|---|---|---|
| Report destination | the group address (239.1.1.10) | 224.0.0.22 |
| Leave | explicit leave to 224.0.0.2 | report with mode change (TO_IN with empty source list) |
| Source filtering | no | INCLUDE/EXCLUDE source lists (needed for SSM) |

Return all three interfaces to `ip igmp version 2` (final configs).

**Task 6 — IGMP snooping (SW1)**

1. `show ip igmp snooping groups` → 239.1.1.10 on Gi0/2 only. `show ip igmp snooping mrouter` → Gi0/0 and Gi0/1 (learned from PIM hellos and queries).
2. Bring up Gi0/3 (a spare port, no host connected) and run `show interfaces Gi0/3 counters` while R1 pings the group: multicast output stays flat.
3. `no ip igmp snooping vlan 10`, repeat: the switch now floods the group to every port in VLAN 10 (counters on Gi0/3 increase). Re-enable snooping and shut Gi0/3.

**Task 7 — The RPF check**

1. On R3 `show ip rpf 10.0.100.1`: RPF interface Gi0/1, RPF neighbor 10.255.13.1 (from OSPF).
2. Break it: on R3 `ip route 10.0.100.0 255.255.255.0 10.0.10.2` (towards R2 over the LAN). `show ip rpf 10.0.100.1` now shows RPF interface Gi0/0 — the same interface as the receivers.
3. Ping the group from R1 again: RCV1 stops replying once traffic moves to the source tree. `show ip mroute 239.1.1.10` on R3 shows the (S,G) incoming interface Gi0/0 and `show ip mroute count`
   shows the `RPF failed` counter increasing for packets arriving on Gi0/1.
4. Fix: remove the static route (or, if the unicast path must stay, add `ip mroute 10.0.100.0 255.255.255.0 10.255.13.1` to give multicast its own RPF path). Verify the pings again.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip pim neighbor` | R1, R2, R3 | PIM adjacencies on all links |
| `show ip pim rp mapping` | R2, R3 | Static RP 10.0.0.1 for 224.0.0.0/4 |
| `show ip igmp interface Gi0/0` | R2, R3 | IGMP version, querier 10.0.10.2 |
| `show ip pim interface Gi0/0` | R2, R3 | DR 10.0.10.3 |
| `show ip igmp groups` | R3 | 239.1.1.10 reported by 10.0.10.10 |
| `show ip mroute 239.1.1.10` | R3, R2, R1 | (*,G) and (S,G); OIL on the DR only |
| `show ip igmp snooping groups` / `mrouter` | SW1 | Group port list and router ports |
| `show ip rpf 10.0.100.1` | R3 | RPF interface and neighbour |
| `ping 239.1.1.10 source Loopback100 repeat 5` | R1 | End-to-end delivery (replies from 10.0.10.10) |

## 10. Expected Output

Representative output:

```text
R2# show ip igmp interface GigabitEthernet0/0
GigabitEthernet0/0 is up, line protocol is up
  Internet address is 10.0.10.2/24
  IGMP is enabled on interface
  Current IGMP host version is 2
  Current IGMP router version is 2
  IGMP query interval is 60 seconds
  IGMP querier timeout is 120 seconds
  IGMP max query response time is 10 seconds
  Last member query count is 2
  Last member query response interval is 1000 ms
  Multicast routing is enabled on interface
  Multicast designated router (DR) is 10.0.10.3
  IGMP querying router is 10.0.10.2 (this system)
```

```text
R3# show ip mroute 239.1.1.10
(*, 239.1.1.10), 00:04:12/00:02:51, RP 10.0.0.1, flags: SJC
  Incoming interface: GigabitEthernet0/1, RPF nbr 10.255.13.1
  Outgoing interface list:
    GigabitEthernet0/0, Forward/Sparse, 00:04:12/00:02:51

(10.0.100.1, 239.1.1.10), 00:00:21/00:02:38, flags: JT
  Incoming interface: GigabitEthernet0/1, RPF nbr 10.255.13.1
  Outgoing interface list:
    GigabitEthernet0/0, Forward/Sparse, 00:00:21/00:02:51
```

```text
R1# ping 239.1.1.10 source Loopback100 repeat 2
Type escape sequence to abort.
Sending 2, 100-byte ICMP Echos to 239.1.1.10, timeout is 2 seconds:
Packet sent with a source address of 10.0.100.1

Reply to request 0 from 10.0.10.10, 9 ms
Reply to request 1 from 10.0.10.10, 4 ms
```

```text
SW1# show ip igmp snooping groups
Vlan      Group                    Type        Version     Port List
-----------------------------------------------------------------------
10        239.1.1.10               igmp        v2          Gi0/2
```

## 11. Troubleshooting Scenarios

**Fault A — PIM missing on the receiver LAN of the DR**

- *Break it:* on R3 `interface Gi0/0` → `no ip pim sparse-mode`.
- *Symptoms:* on IOS, IGMP is enabled together with PIM, so R3 stops processing IGMP as well; R2 becomes the only PIM router on the LAN, so it is DR and querier and the traffic now arrives via R2. Users notice nothing — a good reason to check DR and querier explicitly after every change.
- *Fix:* re-enable PIM; check `show ip pim interface`.

**Fault B — Static RP missing on one router**

- *Break it:* on R3 `no ip pim rp-address 10.0.0.1`.
- *Symptoms:* `show ip mroute 239.1.1.10` on R3 shows no RP; `(*,G)` has `Null` incoming interface and no join is sent; RCV1 stops receiving.
- *Fix:* the same RP mapping on every router (static, Auto-RP or BSR).

**Fault C — RPF failure (Task 7)**

- *Symptoms:* (S,G) incoming interface is not where traffic arrives; `RPF failed` counter in `show ip mroute count`.
- *Fix:* correct the unicast route or add a static `ip mroute`.

## 12. Final Solution

PIM-SM with static RP 10.0.0.1 on R1–R3; IGMPv2 on the receiver LAN with R2 as querier and R3 as PIM DR; IGMP snooping on SW1 limits the group to RCV1's port;
the RPF path for 10.0.100.0/24 on R3 is Gi0/1 via OSPF.
Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) · [SW1](configs/final/SW1.cfg) · [RCV1](configs/final/RCV1.cfg).

## 13. Lessons Learned

- IGMP is the host-to-router protocol; PIM is router-to-router. The querier (lowest IP) and the DR (highest IP) can be different routers on the same LAN.
- IGMPv2 uses explicit leaves and group-specific queries; IGMPv3 adds source lists, which SSM requires.
- IGMP snooping turns multicast from "flood to the VLAN" into "send to ports that joined plus router ports".
- The RPF check accepts a multicast packet only on the interface the router would use to reach the source; unicast routing changes can silently break multicast.

> **ملاحظة:** في الشبكة المشتركة قد يكون الـ IGMP querier (أقل عنوان IP) راوتراً مختلفاً عن الـ PIM DR (أعلى عنوان IP)، والـ DR هو الذي يرسل رسائل الـ Join نحو الـ RP.

## 14. Cleanup and Reset

1. Remove the RPF test route on R3 and any temporary `ip mroute`; re-enable `ip igmp snooping vlan 10` on SW1 and shut Gi0/3; `undebug all`.
2. Remove multicast: `no ip multicast-routing`, `no ip pim rp-address 10.0.0.1` and `no ip pim sparse-mode` on the interfaces; on RCV1 `no ip igmp join-group 239.1.1.10`.
3. Full reset: `write erase` and `reload` without saving on all nodes.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/09-multicast/labs/encor-lab-09-02-igmp-snooping-querier-rpf-basics --replace`. CML: Stop → Wipe → Delete the lab.
