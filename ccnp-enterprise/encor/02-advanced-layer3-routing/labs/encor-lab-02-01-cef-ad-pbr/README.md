# Lab 02-01 — CEF, Administrative Distance and Policy-Based Routing

**Scope:** Exam — ENCOR 350-401 v1.2 (Architecture: CEF/FIB/RIB; Infrastructure: Layer 3 — PBR). The IP SLA tracking part is supplementary depth.

| Item | Value |
|---|---|
| Lab ID | `encor-lab-02-01-cef-ad-pbr` |
| Track / Module | CCNP ENCOR — [02 Advanced Layer 3 Routing](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 75 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9 (CML reference image; CML-Free uses IOL-XE), VPCS (free). 7 nodes — drop GUEST1/PC1/SRV1 and test with sourced pings to fit CML-Free |
| Image | Cisco IOSv 15.9(3)M (all routers); VPCS for hosts |
| Exam mapping | ENCOR 350-401 v1.2 — switching mechanisms (CEF, RIB, FIB, adjacency); describe policy-based routing |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Inspect the RIB, FIB and adjacency table and relate each FIB entry to a RIB route and an ARP entry.
- Observe ECMP in the RIB and determine the CEF path chosen for a specific flow.
- Steer branch user traffic via the primary WAN with OSPF cost, and add a floating static backup route.
- Policy-route guest traffic via the secondary WAN with PBR, protected by an IP SLA–tracked next hop.

## 2. Scenario

Branch router R1 has two WAN paths to the HQ data centre (R4): a primary via R2
and a secondary via R3. Management wants:

- Staff (10.1.10.0/24) to use the primary path.
- Guest Wi-Fi users (10.1.20.0/24) to use the secondary path so they never consume primary bandwidth — but to fall back to the primary path automatically if the secondary next hop fails.
- A static safety-net route to the server subnet that only appears if OSPF fails completely.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Branch edge, PBR | IOSv 15.9 | 1 |
| R2 | Primary WAN transit | IOSv 15.9 | 1 |
| R3 | Secondary WAN transit | IOSv 15.9 | 1 |
| R4 | HQ data-centre router | IOSv 15.9 | 1 |
| PC1, GUEST1, SRV1 | Hosts | VPCS | 3 |

IOSv interfaces are `GigabitEthernet0/0`–`0/3`.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>10.1.10.11"] -- "Gi0/0 10.1.10.0/24" --- R1
    GUEST1["GUEST1<br/>10.1.20.11"] -- "Gi0/3 10.1.20.0/24" --- R1
    R1["R1<br/>Lo0 10.0.0.1"] -- "Gi0/1 — Gi0/1<br/>10.255.1.0/30 (primary)" --- R2["R2<br/>Lo0 10.0.0.2"]
    R1 -- "Gi0/2 — Gi0/1<br/>10.255.2.0/30 (secondary, cost 20)" --- R3["R3<br/>Lo0 10.0.0.3"]
    R2 -- "Gi0/2 — Gi0/1<br/>10.255.3.0/30" --- R4["R4<br/>Lo0 10.0.0.4"]
    R3 -- "Gi0/2 — Gi0/2<br/>10.255.4.0/30" --- R4
    R4 -- "Gi0/0 10.0.100.0/24" --- SRV1["SRV1<br/>10.0.100.10"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Gi0/0 | 10.1.10.1/24 | Staff LAN |
| R1 | Gi0/1 | 10.255.1.1/30 | To R2 (primary) |
| R1 | Gi0/2 | 10.255.2.1/30 | To R3 (secondary) |
| R1 | Gi0/3 | 10.1.20.1/24 | Guest LAN (PBR applied inbound) |
| R1 | Lo0 | 10.0.0.1/32 | Router ID |
| R2 | Gi0/1 | 10.255.1.2/30 | To R1 |
| R2 | Gi0/2 | 10.255.3.1/30 | To R4 |
| R2 | Lo0 | 10.0.0.2/32 | Router ID |
| R3 | Gi0/1 | 10.255.2.2/30 | To R1 |
| R3 | Gi0/2 | 10.255.4.1/30 | To R4 |
| R3 | Lo0 | 10.0.0.3/32 | Router ID |
| R4 | Gi0/0 | 10.0.100.1/24 | Server LAN |
| R4 | Gi0/1 | 10.255.3.2/30 | To R2 |
| R4 | Gi0/2 | 10.255.4.2/30 | To R3 |
| R4 | Lo0 | 10.0.0.4/32 | Router ID |
| PC1 | eth0 | 10.1.10.11/24, gw 10.1.10.1 | Staff |
| GUEST1 | eth0 | 10.1.20.11/24, gw 10.1.20.1 | Guest |
| SRV1 | eth0 | 10.0.100.10/24, gw 10.0.100.1 | Server |

## 6. VLAN Table

Not applicable — this lab is routed only; each LAN is a single routed interface without 802.1Q tagging.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/final/R3.cfg](configs/final/R3.cfg) |
| R4 | [configs/final/R4.cfg](configs/final/R4.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Addressing and OSPF (all routers)**

Configure interfaces per the table and run OSPF area 0 with passive LAN interfaces:

```text
router ospf 1
 router-id 10.0.0.1
 passive-interface GigabitEthernet0/0
 passive-interface GigabitEthernet0/3
 network 10.0.0.1 0.0.0.0 area 0
 network 10.1.10.0 0.0.0.255 area 0
 network 10.1.20.0 0.0.0.255 area 0
 network 10.255.1.0 0.0.0.3 area 0
 network 10.255.2.0 0.0.0.3 area 0
```

**Task 2 — Explore CEF before any policy**

At this point R1 has two equal-cost paths (cost 3) to 10.0.100.0/24. Run
`show ip route 10.0.100.0`, `show ip cef 10.0.100.0/24 detail` and
`show ip cef exact-route 10.1.10.11 10.0.100.10`. Note the two next hops and
which one this particular flow hashes to.

**Task 3 — Make R2 the primary path (R1)**

```text
interface GigabitEthernet0/2
 ip ospf cost 20
```

R1's path via R3 now costs 22, so only R2 remains in the RIB. R4 still has two
equal-cost return paths (cost 3) to the branch LANs, because OSPF cost is
applied outbound only — a good reminder that routing is decided hop by hop.

**Task 4 — Floating static route (R1)**

```text
ip route 10.0.100.0 255.255.255.0 GigabitEthernet0/2 10.255.2.2 250 name BACKUP-VIA-R3
```

AD 250 is higher than OSPF (110), so the route stays out of the RIB while OSPF
provides the prefix. The fully specified form avoids proxy-ARP dependence.

**Task 5 — IP SLA and tracking (R1, supplementary depth)**

```text
ip sla 1
 icmp-echo 10.255.2.2 source-interface GigabitEthernet0/2
 frequency 5
ip sla schedule 1 life forever start-time now
track 1 ip sla 1 reachability
 delay down 10 up 10
```

**Task 6 — PBR for guests (R1)**

```text
ip access-list extended ACL-GUEST-TO-ANY
 permit ip 10.1.20.0 0.0.0.255 any
route-map PBR-GUEST permit 10
 match ip address ACL-GUEST-TO-ANY
 set ip next-hop verify-availability 10.255.2.2 1 track 1
interface GigabitEthernet0/3
 ip policy route-map PBR-GUEST
```

The policy is applied **inbound on Gi0/3** — the interface where guest packets
arrive. Staff traffic on Gi0/0 is unaffected.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip route ospf` | R1 | 10.0.100.0/24 `[110/3]` via 10.255.1.2 only |
| `show ip route 10.1.10.0` | R4 | Two equal-cost paths, traffic share count 1 each |
| `show ip cef exact-route 10.0.100.10 10.1.10.11` | R4 | The single path chosen for this flow |
| `show adjacency GigabitEthernet0/1 detail` | R1 | Pre-built rewrite towards R2 with packet counters |
| `show ip route static` | R1 | Empty while OSPF is healthy (floating route hidden) |
| `show ip policy` | R1 | Gi0/3 → PBR-GUEST |
| `show route-map PBR-GUEST` | R1 | Policy routing matches increase when GUEST1 sends traffic |
| `show track 1` | R1 | Reachability Up |
| GUEST1 `trace 10.0.100.10` | GUEST1 | Second hop is 10.255.2.2 (R3) |
| PC1 `trace 10.0.100.10` | PC1 | Second hop is 10.255.1.2 (R2) |

## 10. Expected Output

Representative output:

```text
R1# show ip route 10.0.100.0
Routing entry for 10.0.100.0/24
  Known via "ospf 1", distance 110, metric 3, type intra area
  Last update from 10.255.1.2 on GigabitEthernet0/1, 00:04:12 ago
  Routing Descriptor Blocks:
  * 10.255.1.2, from 10.0.0.4, 00:04:12 ago, via GigabitEthernet0/1
      Route metric is 3, traffic share count is 1
```

```text
R4# show ip route 10.1.10.0
Routing entry for 10.1.10.0/24
  Known via "ospf 1", distance 110, metric 3, type intra area
  Routing Descriptor Blocks:
    10.255.4.1, from 10.0.0.1, 00:05:01 ago, via GigabitEthernet0/2
      Route metric is 3, traffic share count is 1
  * 10.255.3.1, from 10.0.0.1, 00:05:01 ago, via GigabitEthernet0/1
      Route metric is 3, traffic share count is 1

R4# show ip cef exact-route 10.0.100.10 10.1.10.11
10.0.100.10 -> 10.1.10.11 =>IP adj out of GigabitEthernet0/1, addr 10.255.3.1
```

```text
R1# show route-map PBR-GUEST
route-map PBR-GUEST, permit, sequence 10
  Match clauses:
    ip address (access-lists): ACL-GUEST-TO-ANY
  Set clauses:
    ip next-hop verify-availability 10.255.2.2 1 track 1  [up]
  Policy routing matches: 15 packets, 1590 bytes
```

```text
GUEST1> trace 10.0.100.10
trace to 10.0.100.10, 8 hops max, press Ctrl+C to stop
 1   10.1.20.1   1.512 ms
 2   10.255.2.2   2.634 ms
 3   10.255.4.2   3.120 ms
 4   *10.0.100.10   4.001 ms
```

## 11. Troubleshooting Scenarios

**Fault A — PBR applied in the wrong place**

- *Break it:* on R1 remove `ip policy route-map PBR-GUEST` from Gi0/3 and apply it on Gi0/2.
- *Symptoms:* guest traceroute goes via R2; `show route-map PBR-GUEST` counters stay at 0.
- *Diagnose:* `show ip policy` shows the policy on Gi0/2 (an egress interface for guest traffic); PBR only evaluates packets received on the interface.
- *Root cause:* PBR is an ingress feature.
- *Fix:* `no ip policy route-map PBR-GUEST` on Gi0/2; `ip policy route-map PBR-GUEST` on Gi0/3.

**Fault B — Tracked next hop down, silent fallback**

- *Break it:* on R3 `interface Gi0/1` → `shutdown`.
- *Symptoms:* guest traffic now follows R2 (expected fallback). `show route-map PBR-GUEST` shows `[down]` next to the next hop; staff are unaffected. Engineers sometimes mistake this for "PBR is broken".
- *Diagnose:* `show track 1` → `Reachability is Down`; `show ip sla statistics 1` → `Timeout`.
- *Root cause:* `verify-availability` removes an unreachable next hop so traffic falls back to the RIB.
- *Fix:* `no shutdown` on R3 Gi0/1; after the 10-second up delay the policy resumes.

**Fault C — Floating static route appears unexpectedly**

- *Break it:* on R1 change the static route's AD to 100: `ip route 10.0.100.0 255.255.255.0 GigabitEthernet0/2 10.255.2.2 100` (after removing the AD 250 version).
- *Symptoms:* staff traffic to servers now goes via R3; `show ip route 10.0.100.0` shows `Known via "static", distance 100`.
- *Diagnose:* compare `[AD/metric]`: static 100 beats OSPF 110 for the identical /24.
- *Fix:* restore AD 250 so the static route floats above OSPF.

**Fault D — ACL does not match guest traffic**

- *Break it:* edit ACL-GUEST-TO-ANY to `permit ip 10.1.2.0 0.0.0.255 any` (typo).
- *Symptoms:* guests use R2; route-map counters do not increase.
- *Diagnose:* `show access-lists ACL-GUEST-TO-ANY` — no matches; `debug ip policy` reports "policy rejected -- normal forwarding".
- *Fix:* correct the ACL to 10.1.20.0 0.0.0.255.

## 12. Final Solution

OSPF area 0 connects all routers; R1's secondary uplink has cost 20 so staff
traffic uses R2. A floating static route (AD 250) via R3 backs up the server
subnet. Guest traffic entering Gi0/3 is policy-routed to R3 while IP SLA 1 /
track 1 confirm that 10.255.2.2 is reachable; otherwise it follows the RIB.
Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) ·
[R3](configs/final/R3.cfg) · [R4](configs/final/R4.cfg).

## 13. Lessons Learned

- Longest match decides forwarding; AD only arbitrates between identical prefixes from different sources.
- The FIB is a pre-computed copy of the RIB with recursion resolved; `show ip cef exact-route` tells you the real path of one flow under ECMP.
- OSPF cost and PBR are local decisions — return traffic can (and here does) take a different path; stateful firewalls in the path would break on that asymmetry.
- Always pair PBR next hops with tracking in production; a bare `set ip next-hop` only checks that the next hop is in the adjacency table, not that the path beyond it works.

> **ملاحظة:** الـ PBR يُطبَّق على واجهة الدخول فقط ولا يؤثر على الحزم التي يولّدها الراوتر نفسه إلا مع `ip local policy route-map`.

## 14. Cleanup and Reset

1. On R1 remove the policy and its helpers: `interface GigabitEthernet0/3` → `no ip policy route-map PBR-GUEST`, then `no route-map PBR-GUEST`, `no ip access-list extended ACL-GUEST-TO-ANY`, `no track 1`, `no ip sla 1`.
2. Remove the floating route: `no ip route 10.0.100.0 255.255.255.0 GigabitEthernet0/2 10.255.2.2 250`.
3. Undo the cost change with `no ip ospf cost` on R1 Gi0/2 and reverse any troubleshooting break (R3 Gi0/1 `no shutdown`, ACL typo).
4. Full reset: `write erase` and `reload` without saving on R1–R4.
5. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/02-advanced-layer3-routing/labs/encor-lab-02-01-cef-ad-pbr --replace`. CML: Stop → Wipe → Delete the lab.
