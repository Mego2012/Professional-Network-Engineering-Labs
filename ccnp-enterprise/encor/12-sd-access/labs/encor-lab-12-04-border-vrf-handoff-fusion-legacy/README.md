# Lab 12-04 — Fabric Border Hand-off to a Traditional Campus: VRF-lite per VN, eBGP, Fusion Leaking and OSPF

**Scope:** Exam — ENCOR 350-401 v1.2 (1.3.b Traditional campus interoperating with SD-Access; 2.2.a VRF)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-12-04-border-vrf-handoff-fusion-legacy` |
| Track / Module | CCNP ENCOR — [12 SD-Access](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level`) |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | CML, EVE-NG, GNS3 (Cat8000v + IOSv + Alpine) |
| Requirements | Catalyst 8000V 17.9+ and IOSv 15.9 (CML reference platforms or your own licensed images), Alpine Linux (free) — 4 nodes, fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 1.3.b, 2.2.a |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

> **Honest scope statement.** A real border node learns VN prefixes from the LISP control plane
> and is provisioned by Catalyst Center ("IP transit" hand-off). Here, loopbacks inside each VRF
> stand in for the fabric pools so that the part that *is* identical in every SD-Access
> deployment — the per-VN VRF-lite + eBGP hand-off, the fusion router and the connection to the
> traditional campus — can be built and tested with free images.

## 1. Objective

- Configure the border side of an SD-Access IP hand-off: one VRF per VN, one 802.1Q sub-interface and one eBGP session per VRF.
- Configure a fusion router that terminates the hand-off and leaks shared services into each VN with route targets, without leaking VNs into each other.
- Connect VN CORP to a traditional OSPF campus that has no VRFs, so fabric and legacy users reach each other during migration.
- Verify reachability and *non*-reachability per VN, and explain the routing path in each direction.

## 2. Scenario

The annex fabric from Lab 12-03 is live with two VNs: **CORP** (users) and **IOT** (cameras). The
main building is still a traditional campus with no VRFs. Shared services (DHCP, DNS, the camera
NVR) sit in a data-centre segment. Requirements: fabric users and legacy users talk freely; cameras
reach only shared services; nothing from IOT reaches CORP or the legacy campus.

## 3. Required Devices

| Device | Role | Image | Free option | Qty |
|---|---|---|---|---|
| BORDER | Fabric border node (hand-off side) | Cat8000v 17.9+ | CML-Free reference platform | 1 |
| FUSION | Fusion router | Cat8000v 17.9+ | CML-Free reference platform | 1 |
| DSW-LEGACY | Traditional campus core | IOSv 15.9 | CML-Free reference platform | 1 |
| SRV1 | Shared services host | Alpine Linux | Free | 1 |

## 4. Topology

```mermaid
flowchart LR
    subgraph FAB["SD-Access fabric (stand-in)"]
      B["BORDER AS 65002<br/>Lo10 vrf CORP 10.2.10.1/24<br/>Lo110 vrf IOT 10.2.110.1/24"]
    end
    B -- "Gi1.3001 10.255.30.1/30 — Gi1.3001 .2 (CORP)<br/>Gi1.3002 10.255.30.5/30 — Gi1.3002 .6 (IOT)" --- F["FUSION AS 65001<br/>VRFs CORP, IOT, SHARED"]
    F -- "Gi2 10.255.40.2/30 (vrf CORP) — Gi0/0 .1<br/>OSPF area 0" --- L["DSW-LEGACY<br/>Lo10 10.0.10.1/24<br/>Lo40 10.0.40.1/24"]
    F -- "Gi3 10.0.100.1/24 (vrf SHARED) — eth0" --- S["SRV1 10.0.100.10"]
```

## 5. IP Addressing Table

| Device | Interface | VRF | IPv4 | Description |
|---|---|---|---|---|
| BORDER | Loopback0 | global | 10.2.0.1/32 | RLOC / router ID |
| BORDER | Loopback10 | CORP | 10.2.10.1/24 | Fabric pool CORP-USERS stand-in |
| BORDER | Loopback110 | IOT | 10.2.110.1/24 | Fabric pool IOT-CAMERAS stand-in |
| BORDER | Gi1.3001 / Gi1.3002 | CORP / IOT | 10.255.30.1/30, 10.255.30.5/30 | Hand-off |
| FUSION | Loopback0 | global | 10.0.0.250/32 | Router ID |
| FUSION | Gi1.3001 / Gi1.3002 | CORP / IOT | 10.255.30.2/30, 10.255.30.6/30 | Hand-off |
| FUSION | Gi2 | CORP | 10.255.40.2/30 | To legacy campus |
| FUSION | Gi3 | SHARED | 10.0.100.1/24 | Shared services gateway |
| DSW-LEGACY | Loopback0 / Lo10 / Lo40 | global | 10.0.0.1/32, 10.0.10.1/24, 10.0.40.1/24 | Legacy core and SVI stand-ins |
| DSW-LEGACY | Gi0/0 | global | 10.255.40.1/30 | To FUSION |
| SRV1 | eth0 | — | 10.0.100.10/24 gw 10.0.100.1 | DHCP/DNS/NVR stand-in |

| VRF (FUSION) | RD | Export RT | Import RTs |
|---|---|---|---|
| CORP | 65001:10 | 65001:10 | 65001:10, 65001:100 |
| IOT | 65001:20 | 65001:20 | 65001:20, 65001:100 |
| SHARED | 65001:100 | 65001:100 | 65001:100, 65001:10, 65001:20 |

## 6. VLAN Table

| VLAN | Where | VRF | Purpose |
|---|---|---|---|
| 3001 | BORDER Gi1 ↔ FUSION Gi1 (802.1Q sub-interfaces) | CORP | Hand-off for VN CORP |
| 3002 | BORDER Gi1 ↔ FUSION Gi1 (802.1Q sub-interfaces) | IOT | Hand-off for VN IOT |

## 7. Configuration Files

| Device | Final configuration |
|---|---|
| BORDER | [configs/final/BORDER.cfg](configs/final/BORDER.cfg) |
| FUSION | [configs/final/FUSION.cfg](configs/final/FUSION.cfg) |
| DSW-LEGACY | [configs/final/DSW-LEGACY.cfg](configs/final/DSW-LEGACY.cfg) |

SRV1: `ip addr add 10.0.100.10/24 dev eth0 && ip route add default via 10.0.100.1`.

## 8. Implementation Steps

**Task 1 — VRFs on the border.** Create `vrf definition CORP` (rd 65002:4099) and `IOT`
(rd 65002:4100) with `address-family ipv4`, then the two loopback "pools". The RD number mirrors the
L3 VNI that Catalyst Center would assign — a convention that keeps troubleshooting readable.

**Task 2 — Per-VN hand-off sub-interfaces.** On BORDER and FUSION create Gi1.3001 (CORP) and
Gi1.3002 (IOT) with `encapsulation dot1Q`, `vrf forwarding` **before** `ip address` (adding
`vrf forwarding` later removes the address). Verify: `ping vrf CORP 10.255.30.2` and
`ping vrf IOT 10.255.30.6` from BORDER.

**Task 3 — eBGP per VRF.** On BORDER, under `router bgp 65002`, configure
`address-family ipv4 vrf CORP` and `vrf IOT`, each with its neighbour and a `network` statement for
its pool. On FUSION configure the matching address families (AS 65001). Verify `show bgp vpnv4
unicast all summary` (two sessions Established).

**Task 4 — Shared services and leaking on the fusion.** Create VRF SHARED on Gi3, add the route
targets from the table in section 5, and `redistribute connected` in `address-family ipv4 vrf SHARED`.
Local leaking between VRFs on one router needs no MPLS: BGP copies paths between VRF tables
whose export and import RTs match.

**Task 5 — Connect the traditional campus.** Configure DSW-LEGACY with OSPF area 0. On FUSION run
`router ospf 10 vrf CORP` on Gi2 with `default-information originate always` (the legacy core
needs only a default route towards everything new) and `redistribute ospf 10` in BGP
`address-family ipv4 vrf CORP` so the border learns the legacy subnets.

**Task 6 — Prove the policy.** Run every test in section 9 and fill a matrix of source × destination
with "reachable / not reachable" and the routing-table line that explains each result.

**Task 7 — Trace the path.** From DSW-LEGACY: `traceroute 10.2.10.1 source Loopback10`. Explain
each hop and the VRF the packet is in at FUSION.

## 9. Verification

| Test | Expected | Proves |
|---|---|---|
| `show bgp vpnv4 unicast all summary` (BORDER/FUSION) | Two eBGP sessions Established | One session per VN |
| `show ip route vrf CORP` (BORDER) | 10.0.10.0/24, 10.0.40.0/24, 10.0.100.0/24 via 10.255.30.2 | Legacy + shared routes reach VN CORP |
| `show ip route vrf IOT` (BORDER) | Only 10.0.100.0/24 via 10.255.30.6 | IOT sees shared services only |
| `show ip route vrf SHARED` (FUSION) | 10.2.10.0/24, 10.2.110.0/24, 10.0.10.0/24, 10.0.40.0/24 | Shared services can answer every VN |
| `show ip route ospf` (DSW-LEGACY) | `O*E2 0.0.0.0/0` via 10.255.40.2 | Legacy core uses the fusion for new destinations |
| `ping vrf CORP 10.0.10.1 source Loopback10` (BORDER) | Success | Fabric CORP ↔ legacy campus |
| `ping vrf CORP 10.0.100.10 source Loopback10` (BORDER) | Success | CORP → shared services |
| `ping vrf IOT 10.0.100.10 source Loopback110` (BORDER) | Success | Cameras → NVR |
| `ping vrf IOT 10.0.10.1 source Loopback110` (BORDER) | Fails — no route | IOT isolated from legacy |
| `ping vrf IOT 10.2.10.1 source Loopback110` (BORDER) | Fails — no route | VNs isolated from each other |
| `ping 10.2.110.1 source Loopback10` (DSW-LEGACY) | Fails (fusion VRF CORP has no IOT route) | Legacy cannot reach IOT |

## 10. Expected Output

Representative output (values vary):

```text
BORDER# show bgp vpnv4 unicast all summary
BGP router identifier 10.2.0.1, local AS number 65002
Neighbor        V    AS MsgRcvd MsgSent   TblVer  InQ OutQ Up/Down  State/PfxRcd
10.255.30.2     4 65001      15      14       11    0    0 00:09:12        3
10.255.30.6     4 65001      12      13       11    0    0 00:09:10        1

BORDER# show ip route vrf IOT bgp
B        10.0.100.0/24 [20/0] via 10.255.30.6, 00:08:55

FUSION# show ip route vrf SHARED
B        10.0.10.0/24 [20/2] via 10.255.40.1 (CORP), 00:07:40, GigabitEthernet2
B        10.0.40.0/24 [20/2] via 10.255.40.1 (CORP), 00:07:40, GigabitEthernet2
C        10.0.100.0/24 is directly connected, GigabitEthernet3
B        10.2.10.0/24 [20/0] via 10.255.30.1 (CORP), 00:08:58, GigabitEthernet1.3001
B        10.2.110.0/24 [20/0] via 10.255.30.5 (IOT), 00:08:57, GigabitEthernet1.3002

DSW-LEGACY# traceroute 10.2.10.1 source Loopback10
  1 10.255.40.2 2 msec 1 msec 1 msec
  2 10.255.30.1 2 msec 2 msec 2 msec
```

## 11. Troubleshooting Scenarios

**Scenario A — VN leak.** On FUSION add `route-target import 65001:20` to VRF CORP. Symptom:
`show ip route vrf CORP` on FUSION lists 10.2.110.0/24, and the legacy campus can ping cameras —
a security failure, not a connectivity one. Diagnose with `show vrf detail CORP` (import list).
Fix: remove the import; inter-VN traffic, if ever needed, must pass a firewall.

**Scenario B — sub-interface in the wrong VRF.** On BORDER swap `vrf forwarding` on Gi1.3001 and
Gi1.3002 (re-add the addresses). Symptom: BGP sessions stay Idle/Active — each VRF's neighbour is
unreachable in that VRF. Diagnose: `ping vrf CORP 10.255.30.2` fails, `show ip vrf interfaces`.
Fix: one VLAN ↔ one VRF consistently on both ends.

**Scenario C — legacy campus cannot reach the fabric.** Remove
`default-information originate always` from FUSION. Symptom: DSW-LEGACY has no route to 10.2.10.0/24;
fabric → legacy pings time out because replies have no path. Fix: re-add the default or redistribute
BGP into OSPF in VRF CORP.

## 12. Final Solution

BORDER hands off VN CORP and VN IOT on VLANs 3001/3002 with one eBGP session each. FUSION leaks
SHARED into both VNs (and both VNs into SHARED) via route targets, keeps CORP and IOT apart, and
joins CORP to the traditional OSPF campus with a default route outwards and OSPF→BGP redistribution
inwards. Configs: [BORDER](configs/final/BORDER.cfg), [FUSION](configs/final/FUSION.cfg),
[DSW-LEGACY](configs/final/DSW-LEGACY.cfg).

## 13. Lessons Learned

- The border–fusion hand-off is plain VRF-lite: one VLAN, one subnet and one routing session per VN.
- The fusion router is where VNs meet shared services and the traditional network; route targets make the leaking explicit and auditable.
- A traditional campus without VRFs joins exactly one VN; anything else must cross the fusion or a firewall.
- Test isolation (what must fail) as carefully as connectivity.

> **ملاحظة:** الـ border يسلّم كل VN في VRF مستقل إلى الـ fusion router، وهناك فقط يتم تسريب مسارات الخدمات المشتركة؛ أما الحرم التقليدي فيدخل إلى VN واحدة فقط.

## 14. Cleanup and Reset

1. Revert any Scenario A–C change or reload `configs/final`.
2. To reuse the routers: `no router bgp 65002` (BORDER), `no router bgp 65001` and `no router ospf 10 vrf CORP` (FUSION), remove the sub-interfaces and then the VRF definitions.
3. On SRV1 `ip addr flush dev eth0`, or delete the CML/GNS3 project.
