# Lab 02-08 — Three-Tier Campus with Routed Access: Failure Domains, Summarization, ECMP and Fast Convergence

**Scope:** Exam — ENCOR 350-401 v1.2 (1.1.a High-level enterprise network design; 3.2.b OSPFv2 multi-area with summarization)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-02-08-three-tier-routed-access-design` |
| Track / Module | CCNP ENCOR — [02 Advanced Layer 3 Routing](../../README.md) (design theory: *Enterprise design: tiered, fabric and cloud*) |
| Level | 2 Intermediate (lab.yaml `level`) |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | CML, EVE-NG, GNS3 (IOSv + IOSvL2) |
| Requirements | IOSv 15.9 and IOSvL2 15.2 (CML reference platforms or your own licensed images) — 5 nodes, fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 1.1.a, 3.2.b |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Build one building block of a three-tier campus: core, distribution and **routed access**.
- Place each tier's job correctly: the core only switches packets; the distribution layer
  summarizes and bounds the failure domain; the access layer is the users' gateway.
- Use OSPF areas as failure domains: area 0 for core/distribution, a totally stubby area 1 for the block.
- Verify ECMP in both directions and measure convergence with BFD and fast hellos.
- Compare routed access with the Layer 2 access of [Lab 02-07](../encor-lab-02-07-collapsed-core-two-tier-redundancy/README.md),
  and relate the design to the routed underlay of a fabric.

## 2. Scenario

After the expansion predicted in Lab 02-07, the company now has four buildings and a data centre.
The architect chooses a three-tier design with routed access, because the security team wants small
broadcast domains and operations wants sub-second convergence without STP. You build and prove one
building block; the others are identical copies.

## 3. Required Devices

| Device | Tier / role | Image | Free option | Qty |
|---|---|---|---|---|
| CORE1, CORE2 | Core | IOSv 15.9 | CML-Free reference platform | 2 |
| DSW1, DSW2 | Distribution (ABRs) | IOSv 15.9 (stands in for L3 switches) | CML-Free reference platform | 2 |
| ASW1 | Routed access | IOSvL2 15.2 | CML-Free (IOL-L2) | 1 |

## 4. Topology

```mermaid
flowchart TB
    C1["CORE1<br/>Lo200 10.0.200.1/24 (DC)"] -- "Gi0/0 .1 — 10.255.0.0/30 — .2 Gi0/0" --- C2["CORE2<br/>Lo201 10.0.201.1/24"]
    C1 -- "Gi0/1 .5 — .6 Gi0/0" --- D1["DSW1 (ABR)"]
    C1 -- "Gi0/2 .9 — .10 Gi0/0" --- D2["DSW2 (ABR)"]
    C2 -- "Gi0/1 .13 — .14 Gi0/1" --- D1
    C2 -- "Gi0/2 .17 — .18 Gi0/1" --- D2
    D1 -- "Gi0/2 .21 — 10.255.0.20/30 — .22 Gi0/2" --- D2
    D1 -- "Gi0/3 10.255.1.1 — .2 Gi0/0<br/>area 1" --- A1["ASW1 routed access<br/>Lo10 10.0.10.1/24, Lo20 10.0.20.1/24"]
    D2 -- "Gi0/3 10.255.1.5 — .6 Gi0/1<br/>area 1" --- A1
```

Area 0: everything above the access uplinks. Area 1 (totally stubby): the two access uplinks and the access switch.

## 5. IP Addressing Table

| Device | Interface | IPv4 | OSPF area |
|---|---|---|---|
| CORE1 | Lo0 / Lo200 | 10.255.255.1/32, 10.0.200.1/24 | 0 |
| CORE1 | Gi0/0 / Gi0/1 / Gi0/2 | 10.255.0.1/30, 10.255.0.5/30, 10.255.0.9/30 | 0 |
| CORE2 | Lo0 / Lo201 | 10.255.255.2/32, 10.0.201.1/24 | 0 |
| CORE2 | Gi0/0 / Gi0/1 / Gi0/2 | 10.255.0.2/30, 10.255.0.13/30, 10.255.0.17/30 | 0 |
| DSW1 | Lo0 / Gi0/0 / Gi0/1 / Gi0/2 | 10.255.255.11/32, 10.255.0.6/30, 10.255.0.14/30, 10.255.0.21/30 | 0 |
| DSW1 | Gi0/3 | 10.255.1.1/30 | 1 |
| DSW2 | Lo0 / Gi0/0 / Gi0/1 / Gi0/2 | 10.255.255.12/32, 10.255.0.10/30, 10.255.0.18/30, 10.255.0.22/30 | 0 |
| DSW2 | Gi0/3 | 10.255.1.5/30 | 1 |
| ASW1 | Lo0 / Gi0/0 / Gi0/1 | 10.255.255.21/32, 10.255.1.2/30, 10.255.1.6/30 | 1 |
| ASW1 | Lo10 / Lo20 | 10.0.10.1/24, 10.0.20.1/24 (stand-ins for VLAN 10/20 SVIs) | 1 |

Building summary advertised into area 0: **10.0.0.0/19**.

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Note |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 on ASW1 | Lo10 stands in for the SVI so it stays up without hosts |
| 20 | VOICE | 10.0.20.0/24 | 10.0.20.1 on ASW1 | Lo20 stands in for the SVI |

No VLAN crosses an uplink: every inter-switch link is a routed point-to-point interface.

## 7. Configuration Files

| Device | Final configuration |
|---|---|
| CORE1 | [configs/final/CORE1.cfg](configs/final/CORE1.cfg) |
| CORE2 | [configs/final/CORE2.cfg](configs/final/CORE2.cfg) |
| DSW1 | [configs/final/DSW1.cfg](configs/final/DSW1.cfg) |
| DSW2 | [configs/final/DSW2.cfg](configs/final/DSW2.cfg) |
| ASW1 | [configs/final/ASW1.cfg](configs/final/ASW1.cfg) |

## 8. Implementation Steps

**Task 1 — Core.** Address CORE1/CORE2, run OSPF area 0 on all links with
`ip ospf network point-to-point` (no DR election on links with two routers) and
`auto-cost reference-bandwidth 100000` on every router. Add BFD on core links
(`bfd interval 100 min_rx 100 multiplier 3`, `ip ospf bfd`). The core carries no ACLs and no policy.

**Task 2 — Distribution as the block boundary.** On DSW1/DSW2 put the core links and the
DSW interconnect in area 0, the access links in area 1, and configure:

```text
router ospf 1
 area 1 stub no-summary
 area 1 range 10.0.0.0 255.255.224.0
```

`stub no-summary` makes area 1 totally stubby: the access switch gets only a default route.
`area 1 range` advertises the whole building as one /19, so changes inside the block never reach the core.
The DSW interconnect in area 0 keeps the two ABRs connected in the backbone if one loses its core links.

**Task 3 — Routed access.** On ASW1 enable `ip routing`, make both uplinks `no switchport`
routed interfaces in area 1 (`area 1 stub`), use fast hellos
`ip ospf dead-interval minimal hello-multiplier 4` (≈ 1 s detection), and advertise the user
subnets (loopbacks standing in for SVIs). `maximum-paths 4` keeps both uplinks active.

**Task 4 — Verify routing design.** Use section 9: ASW1 holds only intra-area routes plus two
equal default routes; the cores hold one /19 for the building via both DSWs.

**Task 5 — Prove the failure domain.** On CORE1 note `show ip ospf | include SPF algorithm executed`.
On ASW1 `interface Loopback20` / `shutdown`, then `no shutdown`. Check CORE1's SPF counter and
`show ip route 10.0.0.0`: no change (the summary hides it). On DSW1 the counter does change.

**Task 6 — Measure convergence.** On ASW1:
`ping 10.0.200.1 source Loopback10 repeat 5000 timeout 1`. Shut DSW1 Gi0/3 (far end of ASW1's
uplink, so ASW1's own interface stays up and must *detect* the failure). Count lost replies. Repeat
by shutting DSW1 Gi0/0 and Gi0/1 (DSW1 loses the core; BFD and the DSW interconnect re-route).

**Task 7 — Design comparison.** Fill this table from your results and Lab 02-07:

| Criterion | Layer 2 access (02-07) | Routed access (this lab) |
|---|---|---|
| Where is the gateway? | | |
| STP between tiers? | | |
| Uplinks used at the same time per VLAN | | |
| Failover mechanism and measured time | | |
| Can a VLAN span two access switches? | | |
| Fit as a fabric underlay (SD-Access) | | |

## 9. Verification

| Command | Expected / proves |
|---|---|
| `show ip ospf neighbor` (DSW1) | FULL with CORE1, CORE2, DSW2, ASW1 (no DR/BDR — point-to-point) |
| `show bfd neighbors` (DSW1) | Up to CORE1, CORE2 and DSW2 |
| `show ip route ospf` (ASW1) | `O*IA 0.0.0.0/0` via 10.255.1.1 **and** 10.255.1.5; no other inter-area routes |
| `show ip route 10.0.0.0 255.255.224.0` (CORE1) | `O IA 10.0.0.0/19` via DSW1 and DSW2 (ECMP) |
| `show ip route 10.0.10.0` (CORE1) | Only the /19 summary matches — no /24 |
| `show ip ospf database summary 10.0.0.0` (CORE1) | Type-3 LSAs from both ABRs |
| `show ip ospf \| include SPF` (CORE1, Task 5) | Counter unchanged after the access flap |
| Task 6 ping | ≤ 1–2 lost replies per failure |

## 10. Expected Output

Representative output (values vary):

```text
ASW1# show ip route ospf
Gateway of last resort is 10.255.1.5 to network 0.0.0.0
O*IA  0.0.0.0/0 [110/101] via 10.255.1.5, 00:12:20, GigabitEthernet0/1
                [110/101] via 10.255.1.1, 00:12:20, GigabitEthernet0/0

CORE1# show ip route 10.0.0.0 255.255.224.0
Routing entry for 10.0.0.0/19
  Known via "ospf 1", distance 110, metric 201, type inter area
  Routing Descriptor Blocks:
  * 10.255.0.10, from 10.255.255.12, 00:11:02 ago, via GigabitEthernet0/2
    10.255.0.6, from 10.255.255.11, 00:11:02 ago, via GigabitEthernet0/1

CORE1# show ip ospf | include SPF algorithm
    SPF algorithm executed 6 times
```

Task 6 on ASW1 (representative):

```text
!!!!!!!!!!!!!!!!!!!!!!!!!!!!.!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
```

Task 7 key: L2 access — gateway on distribution (FHRP), STP between tiers, one uplink per VLAN
forwarding, RSTP + FHRP hold time, VLANs can span closets, poor underlay. Routed access — gateway on
the access switch, no STP between tiers, both uplinks (ECMP), IGP fast hellos/BFD ≈ 1 s, VLANs
local to one switch, ideal underlay (SD-Access LAN Automation builds exactly this with IS-IS).

## 11. Troubleshooting Scenarios

**Scenario A — stub flag mismatch.** Remove `area 1 stub` on ASW1. Symptom: adjacencies to DSW1/DSW2
stay down (`show ip ospf neighbor` empty); `debug ip ospf adj` shows the stub/transit option
mismatch in hellos. Fix: every router in the area must agree on the stub flag.

**Scenario B — summary missing on one ABR.** Remove `area 1 range` from DSW2. Symptom: the cores
now hold the /19 via DSW1 **and** the /24s via DSW2; longest match sends all building traffic to
DSW2, ECMP is lost and every access flap reaches the core. Fix: identical summaries on both ABRs.

**Scenario C — timer mismatch.** Configure fast hellos only on DSW1 Gi0/3. Symptom: the adjacency
never forms (hello/dead intervals must match). Fix: same `dead-interval minimal` setting on both ends.

## 12. Final Solution

Core in area 0 with BFD; distribution routers as ABRs that summarize the block to 10.0.0.0/19 and
make area 1 totally stubby; routed access with two ECMP uplinks, fast hellos and local gateways.
Configs: [CORE1](configs/final/CORE1.cfg), [CORE2](configs/final/CORE2.cfg), [DSW1](configs/final/DSW1.cfg),
[DSW2](configs/final/DSW2.cfg), [ASW1](configs/final/ASW1.cfg).

## 13. Lessons Learned

- Three tiers = three jobs: access connects, distribution summarizes and bounds failures, core transports.
- Summarization at the distribution layer is what makes a block a failure domain.
- Routed access removes STP and FHRP from the design and uses both uplinks.
- The routed-access campus is the underlay that fabrics (SD-Access) are built on.

> **ملاحظة:** في تصميم الـ routed access تكون بوابة المستخدمين على محول الـ access نفسه، وتعمل الروابط الصاعدة كلها معاً (ECMP) دون STP؛ وهذا هو الـ underlay الذي يبنى عليه SD-Access.

## 14. Cleanup and Reset

1. `no shutdown` everything shut in Tasks 5–6 and revert Scenarios A–C, or reload `configs/final`.
2. To reuse the devices: `no router ospf 1` and remove BFD/OSPF interface settings.
3. Delete the CML/GNS3/EVE-NG project when finished.
