# Lab 02-07 — Two-Tier Collapsed-Core Campus: Build, Align Redundancy, Fail It, Decide When to Add a Core

**Scope:** Exam — ENCOR 350-401 v1.2 (1.1.a High-level enterprise network design; 1.1.b High-availability techniques)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-02-07-collapsed-core-two-tier-redundancy` |
| Track / Module | CCNP ENCOR — [02 Advanced Layer 3 Routing](../../README.md) (design theory: *Enterprise design: tiered, fabric and cloud*) |
| Level | 1 Fundamentals (lab.yaml `level`) |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | CML, EVE-NG, GNS3 (IOSvL2 + VPCS) |
| Requirements | IOSvL2 15.2 (CML reference platform or your own licensed image; IOL-L2 on CML-Free), VPCS (free) — 5 nodes, fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 1.1.a, 1.1.b |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Build a two-tier (collapsed core) campus: a core/distribution pair and dual-homed access switches.
- Apply the basic HA techniques of a tiered design: redundant uplinks (triangles), an EtherChannel
  interconnect, Rapid PVST+, and HSRPv2 with the active gateway aligned to the STP root per VLAN.
- Measure the outage for an access-uplink failure and for the loss of a whole core/distribution switch.
- Calculate link counts for two-tier and three-tier designs and decide when a dedicated core is justified.

## 2. Scenario

A company occupies two floors (building 1 and building 2 wings) served from one equipment room.
The consultant proposes a collapsed core: two Layer 3 switches act as both core and distribution.
Management asks two questions: "what happens when a switch dies?" and "when we lease the buildings
next door, do we need to redesign?" You build the design, measure failures and answer with numbers.

## 3. Required Devices

| Device | Role | Image | Free option | Qty |
|---|---|---|---|---|
| DSW1, DSW2 | Collapsed core/distribution (L3 gateways) | IOSvL2 15.2 | CML-Free (IOL-L2) | 2 |
| ASW1, ASW2 | Access switches | IOSvL2 15.2 | CML-Free (IOL-L2) | 2 |
| PC1 | Test host | VPCS | Free | 1 |

## 4. Topology

```mermaid
flowchart TB
    DSW1["DSW1<br/>root VLAN 10/99, HSRP active 10/99<br/>SVIs .2"] == "Po1 (Gi0/0-1) LACP trunk" === DSW2["DSW2<br/>root VLAN 20, HSRP active 20<br/>SVIs .3"]
    DSW1 -- "Gi0/2 — Gi0/0" --- ASW1["ASW1 (building 1)<br/>Vlan99 10.0.99.11"]
    DSW2 -- "Gi0/2 — Gi0/1" --- ASW1
    DSW1 -- "Gi0/3 — Gi0/0" --- ASW2["ASW2 (building 2)<br/>Vlan99 10.0.99.12"]
    DSW2 -- "Gi0/3 — Gi0/1" --- ASW2
    ASW1 -- "Gi0/2 VLAN 10" --- PC1["PC1 10.0.10.11"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| DSW1 | Vlan10 / Vlan20 / Vlan99 | 10.0.10.2, 10.0.20.2, 10.0.99.2 /24 | Real SVI addresses |
| DSW2 | Vlan10 / Vlan20 / Vlan99 | 10.0.10.3, 10.0.20.3, 10.0.99.3 /24 | Real SVI addresses |
| HSRP VIP | VLAN 10 / 20 / 99 | 10.0.10.1, 10.0.20.1, 10.0.99.1 | Default gateways |
| ASW1 | Vlan99 | 10.0.99.11/24 | Management |
| ASW2 | Vlan99 | 10.0.99.12/24 | Management |
| PC1 | eth0 | 10.0.10.11/24, gw 10.0.10.1 | Test host |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway (VIP) | STP root / HSRP active | Ports |
|---|---|---|---|---|---|
| 10 | USERS-B1 | 10.0.10.0/24 | 10.0.10.1 | DSW1 | ASW1 Gi0/2 |
| 20 | USERS-B2 | 10.0.20.0/24 | 10.0.20.1 | DSW2 | ASW2 Gi0/2 |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 | DSW1 | SVIs |
| 999 | NATIVE-UNUSED | — | — | — | Native on all trunks |

## 7. Configuration Files

| Device | Final configuration |
|---|---|
| DSW1 | [configs/final/DSW1.cfg](configs/final/DSW1.cfg) |
| DSW2 | [configs/final/DSW2.cfg](configs/final/DSW2.cfg) |
| ASW1 | [configs/final/ASW1.cfg](configs/final/ASW1.cfg) |
| ASW2 | [configs/final/ASW2.cfg](configs/final/ASW2.cfg) |

PC1 (VPCS): `ip 10.0.10.11/24 10.0.10.1`.

## 8. Implementation Steps

**Task 1 — Draw the tiers.** Before configuring, label each device with its tier (access,
distribution, core) and mark the Layer 2/Layer 3 boundary on your diagram. In a collapsed core,
DSW1/DSW2 hold *two* tiers; the L2/L3 boundary is at their SVIs.

**Task 2 — VLANs and Rapid PVST+.** Create VLANs 10, 20, 99, 999 on all four switches and enable
`spanning-tree mode rapid-pvst`. Make DSW1 root for VLANs 10/99 (priority 4096) and secondary for 20
(8192); mirror it on DSW2. Distributing roots lets both uplinks of each access switch carry traffic.

**Task 3 — Interconnect and uplinks.** Bundle DSW1–DSW2 Gi0/0–1 into LACP Po1 (`channel-group 1
mode active`). Configure every inter-switch link as an 802.1Q trunk with an allowed list and native
VLAN 999, `switchport nonegotiate`.

**Task 4 — Gateways with HSRPv2.** On each SVI configure `standby version 2`, the VIP `.1`,
priority 110 where the switch is STP root for that VLAN (90 elsewhere) and
`preempt delay minimum 30`. This aligns the gateway with the root, so traffic from an access switch
goes straight up one uplink to the active gateway.

**Task 5 — Access switches.** Configure both uplinks as trunks, PC1's port as access VLAN 10 with
PortFast and BPDU Guard, and Vlan99 management with `ip default-gateway 10.0.99.1`.

**Task 6 — Verify the design** with the commands in section 9.

**Task 7 — Failure test 1: access uplink.** On PC1 run `ping 10.0.99.12 -t`. Shut DSW1 Gi0/2
(ASW1's uplink to the active gateway). Count lost replies. Explain which port on ASW1 moved to
forwarding and why RSTP converged quickly. `no shutdown` and wait 60 s.

**Task 8 — Failure test 2: core/distribution switch.** Keep the ping running and shut **all**
interfaces on DSW1 (`interface range Gi0/0 - 3` / `shutdown`). Count lost replies. Explain the two
mechanisms involved (STP root change for VLAN 10 and HSRP failover to DSW2 after the hold time).
Restore DSW1 and observe preemption only after the 30-second delay.

**Task 9 — Two-tier versus three-tier calculation.** For *n* buildings, each with its own pair of
distribution switches, and two links between every pair of connected switches:

- without a core, every distribution pair must connect to every other pair: links = *n(n−1)/2 × 4*
  (each pair-to-pair connection is a 2 × 2 square of links);
- with a two-switch core, each distribution switch has one link to each core switch: links = *4n*, plus the core interconnect.

Fill the table for n = 2, 4, 8 and write a two-sentence recommendation for each case.

## 9. Verification

| Command | Expected / proves |
|---|---|
| `show etherchannel summary` (DSW1) | Po1 `(SU)` with Gi0/0 and Gi0/1 `(P)` |
| `show spanning-tree root` (DSW1) | DSW1 is root for VLAN 10 and 99; root port for VLAN 20 is Po1 |
| `show spanning-tree vlan 10` (ASW1) | Gi0/0 (to DSW1) root port, Gi0/1 alternate (blocking) |
| `show spanning-tree vlan 20` (ASW1) | Gi0/1 (to DSW2) root port — load shared per VLAN |
| `show standby brief` (DSW1/DSW2) | DSW1 active for 10/99, DSW2 active for 20, `P` flag set |
| `ping 10.0.99.12` (PC1) | Inter-VLAN routing via the VIP works |
| Task 7 / Task 8 ping counts | Uplink loss ≈ 0–2 lost; switch loss ≈ HSRP hold time (≈ 10 s with default timers) |
| Task 9 table | Values match section 10 |

## 10. Expected Output

Representative output (values vary):

```text
DSW1# show standby brief
                     P indicates configured to preempt.
                     |
Interface   Grp  Pri P State   Active          Standby         Virtual IP
Vl10        10   110 P Active  local           10.0.10.3       10.0.10.1
Vl20        20   90  P Standby 10.0.20.3       local           10.0.20.1
Vl99        99   110 P Active  local           10.0.99.3       10.0.99.1

ASW1# show spanning-tree vlan 10 | begin Interface
Interface           Role Sts Cost      Prio.Nbr Type
------------------- ---- --- --------- -------- --------------------------------
Gi0/0               Root FWD 4         128.1    P2p
Gi0/1               Altn BLK 4         128.2    P2p
Gi0/2               Desg FWD 4         128.3    P2p Edge
```

Task 8 on PC1 (representative):

```text
84 bytes from 10.0.99.12 icmp_seq=21 ttl=254 time=3.1 ms
10.0.99.12 icmp_seq=22 timeout
...
10.0.99.12 icmp_seq=30 timeout
84 bytes from 10.0.99.12 icmp_seq=31 ttl=254 time=4.0 ms
```

Task 9 key:

| Buildings (n) | Two-tier full mesh links: 4 × n(n−1)/2 | Three-tier links: 4n (+ core interconnect) | Recommendation |
|---|---|---|---|
| 2 | 4 | 8 + 2 | Two-tier: one pair of collapsed-core switches is simpler (the lab) |
| 4 | 24 | 16 + 2 | Three-tier becomes cheaper in links and isolates each building's failure domain |
| 8 | 112 | 32 + 2 | Three-tier is mandatory; a full mesh is unmanageable |

## 11. Troubleshooting Scenarios

**Scenario A — gateway not aligned with the root.** On DSW1 set `standby 10 priority 90` and on
DSW2 `standby 10 priority 110`. Symptom: everything works, but `show interfaces Port-channel1`
counters rise with VLAN 10 traffic: frames go up to DSW1 (root), across Po1 to the active gateway
on DSW2. Fix: restore alignment — the HSRP active must be the STP root for the same VLAN.

**Scenario B — no preemption.** Remove `standby 10 preempt` on DSW1 and repeat Task 8. Symptom:
after DSW1 recovers it stays standby; VLAN 10 remains misaligned (as in A). Fix: re-add preempt with a delay.

**Scenario C — single-homed access.** Shut DSW2 Gi0/2 permanently and repeat Task 7. Symptom:
building 1 loses all connectivity — redundancy needs *two* uplinks to *two* upper-tier devices.

## 12. Final Solution

DSW1 and DSW2 form the collapsed core with an LACP interconnect, distributed STP roots and HSRPv2
active gateways matching those roots; ASW1/ASW2 are dual-homed. Configs:
[DSW1](configs/final/DSW1.cfg), [DSW2](configs/final/DSW2.cfg), [ASW1](configs/final/ASW1.cfg),
[ASW2](configs/final/ASW2.cfg). The design is correct for two buildings; Task 9 shows why it should
become three-tier from about four buildings.

## 13. Lessons Learned

- A collapsed core merges core and distribution; its L2/L3 boundary is at the core/distribution SVIs.
- Redundancy = triangles (every access dual-homed) + a bundled interconnect + aligned STP root/FHRP.
- An uplink failure is handled by RSTP in about a second; a switch failure also waits for FHRP hold time.
- Full-mesh distribution grows with n²; a dedicated core grows linearly — that is the reason for three tiers.

> **ملاحظة:** في تصميم الطبقتين (collapsed core) يجمع زوج المحولات بين طبقتي الـ core والـ distribution؛ ومع زيادة المباني يصبح إضافة core مستقل أرخص وأبسط لأن عدد الروابط ينمو خطياً بدلاً من تربيعياً.

## 14. Cleanup and Reset

1. `no shutdown` every interface you shut in Tasks 7–8 and Scenario C; restore HSRP priorities/preempt from Scenarios A–B.
2. Reload `configs/final` to repeat the lab, or `write erase` plus `delete flash:vlan.dat` and reload all four switches.
3. Delete the CML/GNS3/EVE-NG project when finished.
