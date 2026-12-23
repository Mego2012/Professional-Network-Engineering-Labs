# Lab 08-01 — VRF-Lite and (Supplementary) MPLS L3VPN with MP-BGP

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-08-01-vrf-lite-and-l3vpn` |
| Track / Module | CCNP ENARSI — [08 VRF and MP-BGP](../../README.md) |
| Level | Fundamentals (lab.yaml `level`) |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3, EVE-NG, CML (IOSv 15.9(3)M) |
| Requirements | 5 × IOSv (free option: CML-Free with IOL) |
| Exam mapping | ENARSI 300-410 v1.1 — 1.7, 2.2 (Part B configuration is supplementary) |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

**Scope:** Part A — Exam (ENARSI 300-410 v1.1, 1.7 VRF-Lite). Part B — Supplementary — beyond the current exam blueprint (ENARSI only asks you to *describe* L3VPN, objective 2.2).

## 1. Objective

- Part A: create VRFs RED and BLUE, assign 802.1Q subinterfaces and loopbacks, run one OSPF process per VRF and prove isolation with deliberately overlapping addresses.
- Part A: use only VRF-aware show, ping and traceroute commands.
- Part B: carry both VRFs between two sites across an MPLS core with MP-BGP VPNv4, RDs and RTs.
- Part B: use OSPF (site 1) and eBGP (site 2) as PE-CE protocols and redistribute on the PEs.
- Read the two-label stack and identify the transport and VPN labels.

## 2. Scenario

An engineering firm shares its sites with contractors. Engineering (RED) and
contractors (BLUE) must never exchange traffic, and both teams reused the same
private addressing (10.1.1.0/24 at site 1, 10.2.2.0/24 at site 2). Site 1's router
CE1 is a multi-VRF CE connected to the provider edge PE1 with one subinterface per
VRF (Part A). The provider then extends the two VRFs to site 2 over its MPLS
backbone (Part B).

## 3. Required Devices

| Device | Role | Image | Part |
|---|---|---|---|
| CE1 | Multi-VRF CE, site 1, OSPF per VRF | IOSv 15.9(3)M | A, B |
| PE1 | PE (VRF-Lite peer in Part A) | IOSv 15.9(3)M | A, B |
| P | Core LSR | IOSv 15.9(3)M | B |
| PE2 | PE, eBGP to CE2 | IOSv 15.9(3)M | B |
| CE2 | Multi-VRF CE, site 2, eBGP AS 65002 per VRF | IOSv 15.9(3)M | B |

## 4. Topology

```mermaid
flowchart LR
    CE1["CE1<br/>RED Lo10 10.1.1.1/24<br/>BLUE Lo20 10.1.1.254/24"] -- "Gi0/0.10 RED / .20 BLUE<br/>10.255.101.0/30 Gi0/0" --- PE1["PE1<br/>Lo0 10.0.0.1"]
    PE1 -- "Gi0/1 10.255.12.0/30 Gi0/0<br/>OSPF 1 + LDP" --- P["P<br/>Lo0 10.0.0.2"]
    P -- "Gi0/1 10.255.23.0/30 Gi0/1<br/>OSPF 1 + LDP" --- PE2["PE2<br/>Lo0 10.0.0.3"]
    PE2 -- "Gi0/0.10 RED / .20 BLUE<br/>10.255.202.0/30 Gi0/0" --- CE2["CE2 AS 65002<br/>RED Lo10 10.2.2.1/24<br/>BLUE Lo20 10.2.2.254/24"]
    PE1 -. "MP-BGP VPNv4 AS 65000" .- PE2
```

## 5. IP Addressing Table

| Device | Interface | VRF | IPv4 | Notes |
|---|---|---|---|---|
| CE1 | Gi0/0.10 | RED | 10.255.101.2/30 | VLAN 10 |
| CE1 | Gi0/0.20 | BLUE | 10.255.101.1/30 | VLAN 20 — same subnet as RED, roles swapped |
| CE1 | Lo10 | RED | 10.1.1.1/24 | RED LAN |
| CE1 | Lo20 | BLUE | 10.1.1.254/24 | BLUE LAN (overlapping prefix) |
| PE1 | Gi0/0.10 | RED | 10.255.101.1/30 | |
| PE1 | Gi0/0.20 | BLUE | 10.255.101.2/30 | |
| PE1 | Lo0 / Gi0/1 | global | 10.0.0.1/32, 10.255.12.1/30 | Core |
| P | Lo0 / Gi0/0 / Gi0/1 | global | 10.0.0.2/32, 10.255.12.2/30, 10.255.23.1/30 | Core |
| PE2 | Lo0 / Gi0/1 | global | 10.0.0.3/32, 10.255.23.2/30 | Core |
| PE2 | Gi0/0.10 | RED | 10.255.202.1/30 | eBGP to CE2 |
| PE2 | Gi0/0.20 | BLUE | 10.255.202.2/30 | eBGP to CE2 |
| CE2 | Gi0/0.10 / Gi0/0.20 | RED / BLUE | 10.255.202.2/30, 10.255.202.1/30 | |
| CE2 | Lo10 / Lo20 | RED / BLUE | 10.2.2.1/24, 10.2.2.254/24 | |

| VRF | RD (PEs) | RT import/export | PE-CE site 1 | PE-CE site 2 |
|---|---|---|---|---|
| RED | 65000:10 | 65000:10 | OSPF process 10 | eBGP 65000 ↔ 65002 |
| BLUE | 65000:20 | 65000:20 | OSPF process 20 | eBGP 65000 ↔ 65002 |

## 6. VLAN Table

| VLAN | Name / VRF | Subnet (site 1) | Subnet (site 2) | Interfaces |
|---|---|---|---|---|
| 10 | RED | 10.255.101.0/30 | 10.255.202.0/30 | CE1/PE1 Gi0/0.10, PE2/CE2 Gi0/0.10 |
| 20 | BLUE | 10.255.101.0/30 | 10.255.202.0/30 | CE1/PE1 Gi0/0.20, PE2/CE2 Gi0/0.20 |

The VLAN tag is the only thing that keeps RED and BLUE apart on the wire between CE and PE.

## 7. Configuration Files

| Device | Final |
|---|---|
| CE1 | [configs/final/CE1.cfg](configs/final/CE1.cfg) |
| PE1 | [configs/final/PE1.cfg](configs/final/PE1.cfg) |
| P | [configs/final/P.cfg](configs/final/P.cfg) |
| PE2 | [configs/final/PE2.cfg](configs/final/PE2.cfg) |
| CE2 | [configs/final/CE2.cfg](configs/final/CE2.cfg) |

Metadata: [lab.yaml](lab.yaml). For Part A alone, load CE1 and PE1 and ignore PE1's BGP/MPLS sections.

## 8. Implementation Steps

### Part A — VRF-Lite (exam)

**Task A1 — VRFs.** On CE1 and PE1: `vrf definition RED` / `BLUE` with
`address-family ipv4`. (PE1 already gets RDs/RTs for Part B; they are harmless here.)

**Task A2 — Subinterfaces.** Create Gi0/0.10 and Gi0/0.20 with `encapsulation dot1Q`,
then `vrf forwarding`, **then** `ip address` (assigning the VRF deletes the address).

**Task A3 — Overlapping LANs.** CE1 Lo10 (RED) 10.1.1.1/24 and Lo20 (BLUE) 10.1.1.254/24.

**Task A4 — OSPF per VRF.** `router ospf 10 vrf RED` and `router ospf 20 vrf BLUE`
on both routers. CE1 adds `capability vrf-lite` (needed once PE1 becomes an MPLS PE).

**Task A5 — Prove isolation.** On PE1: `show ip route vrf RED` and `show ip route vrf BLUE`
both contain 10.1.1.0/24 with different next hops; `ping vrf RED 10.1.1.254` fails
because 10.1.1.254 exists only in BLUE (it is routed to CE1's RED table, where no such host exists).

### Part B — MPLS L3VPN (supplementary)

**Task B1 — Core.** OSPF 1 and LDP on PE1, P, PE2 (global table).

**Task B2 — VRFs with RD/RT on PE2.** Same RTs as PE1.

**Task B3 — MP-BGP.** iBGP PE1 ↔ PE2 between loopbacks, `no bgp default ipv4-unicast`,
activate under `address-family vpnv4` with `send-community extended`.

**Task B4 — PE-CE.** PE1: `redistribute ospf 10` under `address-family ipv4 vrf RED`
and `redistribute bgp 65000 subnets` under `router ospf 10 vrf RED` (same for BLUE / 20).
PE2 and CE2: eBGP per VRF; CE2 VRFs need a local RD before BGP accepts the VRF address family.

**Task B5 — End-to-end test.** `ping vrf RED 10.2.2.1 source Loopback10` from CE1 succeeds;
`ping vrf BLUE 10.2.2.1 source Loopback20` fails (10.2.2.1 is RED-only), proving separation.

## 9. Verification

| Command | Device | Proves |
|---|---|---|
| `show vrf` | CE1, PE1 | Two VRFs, correct interfaces |
| `show ip vrf interfaces` | CE1 | Subinterfaces and loopbacks in the right VRFs |
| `show ip ospf 10 neighbor` / `show ip ospf 20 neighbor` | PE1 | One FULL neighbor per VRF |
| `show ip route vrf RED 10.1.1.0` vs `vrf BLUE` | PE1 | Same prefix, two independent entries |
| `show bgp vpnv4 unicast all summary` | PE1 | Session to 10.0.0.3 Established, prefixes received |
| `show bgp vpnv4 unicast vrf RED 10.2.2.0/24` | PE1 | RD 65000:10, `Extended Community: RT:65000:10`, next hop 10.0.0.3, labels |
| `show ip cef vrf RED 10.2.2.0/24 detail` | PE1 | Label stack `{transport VPN}` |
| `show ip route vrf RED` | CE1 | `O IA` or `O E2` 10.2.2.0/24 from PE1 |
| `show bgp vrf RED` (or `show ip bgp vpnv4 vrf RED`) | CE2 | 10.1.1.0/24 from AS 65000 |

## 10. Expected Output

```text
PE1# show ip route vrf BLUE

Routing Table: BLUE
      10.0.0.0/8 is variably subnetted, 4 subnets, 3 masks
O        10.1.1.0/24 [110/2] via 10.255.101.1, 00:15:21, GigabitEthernet0/0.20
B        10.2.2.0/24 [200/0] via 10.0.0.3, 00:09:02
C        10.255.101.0/30 is directly connected, GigabitEthernet0/0.20
L        10.255.101.2/32 is directly connected, GigabitEthernet0/0.20
```

```text
PE1# show bgp vpnv4 unicast vrf RED 10.2.2.0/24
BGP routing table entry for 65000:10:10.2.2.0/24, version 11
Paths: (1 available, best #1, table RED)
  Not advertised to any peer
  Refresh Epoch 1
  65002
    10.0.0.3 (metric 3) (via default) from 10.0.0.3 (10.0.0.3)
      Origin IGP, metric 0, localpref 100, valid, internal, best
      Extended Community: RT:65000:10
      mpls labels in/nolabel out:22
```

```text
PE1# show ip cef vrf RED 10.2.2.0/24 detail
10.2.2.0/24, epoch 0, flags [rib defined all labels]
  recursive via 10.0.0.3 label 22
    nexthop 10.255.12.2 GigabitEthernet0/1 label 17
```

Outer label 17 (P's LDP label for 10.0.0.3/32) is swapped/popped in the core; inner
label 22 tells PE2 to look up the packet in VRF RED.

```text
CE1# ping vrf RED 10.2.2.1 source Loopback10
!!!!!
Success rate is 100 percent (5/5)
CE1# ping vrf BLUE 10.2.2.1 source Loopback20
.....
Success rate is 0 percent (0/5)
```

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Command → evidence | Root cause | Fix |
|---|---|---|---|---|---|
| A | CE1: `interface Gi0/0.20`, `vrf forwarding BLUE` re-entered | BLUE OSPF neighbor lost | `show ip interface brief \| i 0/0.20` → `unassigned` | Re-applying the VRF removed the address | Re-enter `ip address 10.255.101.1 255.255.255.252` |
| B | PE1: Gi0/0.20 `encapsulation dot1Q 30` | No BLUE neighbor; RED fine | `show ip ospf 20 neighbor` empty; `show interfaces Gi0/0.20 \| i Encap` → VLAN 30 | VLAN mismatch between CE and PE | `encapsulation dot1Q 20` |
| C | Engineer tests with `ping 10.1.1.1` on PE1 | "Unreachable" ticket | `show ip route 10.1.1.1` → not in global table; `ping vrf RED 10.1.1.1` works | Global table used | Use VRF-aware commands |
| D (suppl.) | PE2 VRF BLUE: `route-target import 65000:10` | Site 2 BLUE receives RED routes — a **leak** | CE2 `show bgp vrf BLUE` contains RED's 10.1.1.0/24 from RD 65000:10; `show vrf detail BLUE` on PE2 lists import RT 65000:10 | Wrong import RT | `no route-target import 65000:10`, `route-target import 65000:20` |
| E (suppl.) | PE1: `no neighbor 10.0.0.3 send-community extended` under vpnv4 | PE2 receives VPNv4 routes but imports none | PE2 `show bgp vpnv4 unicast all` → no `Extended Community` line; `show ip route vrf RED` lacks 10.1.1.0/24 | RTs not sent | Restore `send-community extended` (or `both`) |
| F (suppl.) | P: `no mpls ip` on Gi0/1 | VPN traffic dropped, VPNv4 routes present | PE1 `show ip cef vrf RED 10.2.2.0/24 detail` still shows two labels, but P `show mpls forwarding-table 10.0.0.3` → `No Label`; P forwards unlabeled VPN packets it cannot route | Broken LSP | Re-enable LDP on the link |
| G (suppl.) | CE1: remove `capability vrf-lite` from OSPF 20 | BLUE site 1 loses site 2 routes | CE1 `show ip ospf 20 database external` → LSA from PE1 present, but not in `show ip route vrf BLUE` | DN-bit check on a VRF OSPF process | Restore `capability vrf-lite` |

## 12. Final Solution

CE1 separates RED and BLUE with VRF-Lite on dot1Q subinterfaces and loopbacks, one
OSPF process per VRF with `capability vrf-lite`. PE1 and PE2 hold VRFs RED
(RD/RT 65000:10) and BLUE (65000:20), exchange them over MP-BGP VPNv4 between
loopbacks across an OSPF + LDP core, and use OSPF (site 1) and eBGP to AS 65002
(site 2) as PE-CE protocols. Configs: [CE1](configs/final/CE1.cfg) ·
[PE1](configs/final/PE1.cfg) · [P](configs/final/P.cfg) · [PE2](configs/final/PE2.cfg) ·
[CE2](configs/final/CE2.cfg).

## 13. Lessons Learned

- Configure `vrf forwarding` before the IP address — the order matters on IOS.
- Every VRF needs its own interface and routing process on every VRF-Lite hop.
- Use `ping vrf`/`show ip route vrf` reflexively; the global table lies about VRF reachability.
- RDs make prefixes unique; RTs decide where they go — leaks are almost always RT mistakes.
- L3VPN depends on an intact LSP between PE loopbacks and on extended communities.
- Overlapping address space is a feature of VRFs, not a problem — but it makes VRF-unaware troubleshooting misleading.

> **ملاحظة:** الأمر `vrf forwarding` يحذف عنوان IP من الواجهة؛ أعد إدخال العنوان دائماً بعده.

## 14. Cleanup and Reset

VRFs are removed with `no vrf definition RED` / `no vrf definition BLUE`, which also strips the IP
addresses from every interface in the VRF — useful if you want to rebuild Part A from scratch. To reset fully,
`write erase` and `reload` each router, or stop, wipe and delete the CML lab (GNS3/EVE-NG: delete the project).
If you stopped after Part A, remember that Part B adds LDP and VPNv4 on PE1, P and PE2; re-paste
`configs/final/` to get back to a known-good state before repeating the troubleshooting scenarios.
