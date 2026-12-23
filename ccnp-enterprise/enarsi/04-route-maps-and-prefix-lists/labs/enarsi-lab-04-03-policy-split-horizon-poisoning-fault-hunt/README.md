# Lab 04-03 — Policy Fault Hunt: Route-Map Continue, Tags, AS-Path Regex, Communities, Split Horizon and Route Poisoning

**Scope:** Exam — ENARSI 300-410 v1.1 (1.2 route maps, 1.3 loop prevention, 1.4 redistribution, 1.11.e BGP policy).

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-04-03-policy-split-horizon-poisoning-fault-hunt` |
| Track / Module | CCNP ENARSI — [04 Route Maps and Prefix Lists](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Expert |
| Estimated time | 150 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9(3)M (CML reference image; CML-Free uses IOL-XE). 5 routers + 1 unmanaged switch — fits CML-Free. Wireshark for Task 7 |
| Exam mapping | ENARSI 300-410 v1.1 — 1.2, 1.3, 1.4, 1.11.e |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

Prerequisites: [04-01](../enarsi-lab-04-01-route-maps-prefix-lists/README.md) and [04-02](../enarsi-lab-04-02-route-map-prefix-list-fault-hunt/README.md).

## 1. Objective

- Troubleshoot multi-sequence route maps that combine `match` types (prefix list AND AS path), community matching, tag setting and `continue`.
- Troubleshoot AS-path regular expressions against real AS paths.
- Troubleshoot tag-based filtering on a downstream router.
- Explain and fix split horizon on a hub whose spokes share one segment but peer only with the hub.
- Capture route poisoning (an EIGRP update with infinite delay) and relate it to split horizon and poison reverse.

## 2. Scenario

A retail chain's edge router R1 (AS 65001) receives from its provider: a default route, the payment partner's network 198.51.100.0/24 (originated by the provider's customer AS 64510 and tagged
by the provider with community 64500:100) and other routes it does not want. Stores (R3) and kiosks (R4) connect to hub R2 over one shared metro-Ethernet segment, but the provider of that
segment blocks multicast, so EIGRP uses unicast `neighbor` statements towards the hub only.

| # | Policy |
|---|---|
| P1 | Accept from the ISP only the default and 198.51.100.0/24, and only with AS path `64500` or `64500 64510` (`ISP-IN`: prefix list AND AS-path list) |
| P2 | Redistribute BGP into EIGRP: partner routes (community 64500:100) get tag 64500, the default gets tag 100, and every redistributed route gets the seed metric in one shared sequence (`continue 30`) |
| P3 | Stores and kiosks reach each other through the hub |
| P4 | Kiosks never receive partner routes (R4 denies tag 64500 inbound) but receive everything else |
| P5 | Announce only 10.40.0.0/16 to the ISP |

Symptoms reported: no store can reach the payment partner, kiosks have no routes at all, stores cannot reach kiosks.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| ISP | Provider AS 64500 | IOSv 15.9(3)M | 1 |
| R1 | Edge AS 65001 | IOSv 15.9(3)M | 1 |
| R2 | EIGRP hub | IOSv 15.9(3)M | 1 |
| R3, R4 | Spokes | IOSv 15.9(3)M | 2 |
| SW1 | Shared segment | Unmanaged emulator switch (GNS3 Ethernet switch / CML unmanaged switch) | 1 |

## 4. Topology

```mermaid
flowchart LR
    ISP["ISP AS 64500<br/>0.0.0.0/0 · 198.51.100.0/24 (64500 64510, 64500:100)<br/>192.0.2.0/24 (unwanted)"] -- "Gi0/0 — Gi0/1<br/>203.0.113.0/30 eBGP" --- R1["R1 edge AS 65001<br/>Lo0 10.0.0.1<br/>BGP → EIGRP tags"]
    R1 -- "Gi0/0 — Gi0/0<br/>10.255.12.0/30" --- R2["R2 hub<br/>no split-horizon on Gi0/1"]
    R2 -- "Gi0/1 .2" --- SW1(("SW1<br/>10.255.100.0/24"))
    SW1 -- "Gi0/0 .3" --- R3["R3 store<br/>10.40.3.0/24"]
    SW1 -- "Gi0/0 .4" --- R4["R4 kiosk<br/>10.40.4.0/24<br/>deny tag 64500 in"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Notes |
|---|---|---|---|
| ISP | Lo1 / Lo2 / Gi0/0 | 198.51.100.1/24, 192.0.2.1/24, 203.0.113.2/30 | |
| R1 | Lo0 / Gi0/0 / Gi0/1 | 10.0.0.1/32, 10.255.12.1/30, 203.0.113.1/30 | Static 10.40.0.0/16 → Null0 |
| R2 | Lo0 / Gi0/0 / Gi0/1 | 10.0.0.2/32, 10.255.12.2/30, 10.255.100.2/24 | Unicast neighbors .3 and .4 |
| R3 | Lo0 / Lo1 / Gi0/0 | 10.0.0.3/32, 10.40.3.1/24, 10.255.100.3/24 | Neighbor .2 only |
| R4 | Lo0 / Lo1 / Gi0/0 | 10.0.0.4/32, 10.40.4.1/24, 10.255.100.4/24 | Neighbor .2 only |

## 6. VLAN Table

Not applicable — SW1 is an unmanaged switch (one flat segment, 10.255.100.0/24); no 802.1Q.

## 7. Configuration Files

| Device | Start state (faulty) | Final solution |
|---|---|---|
| ISP | [configs/initial/ISP.cfg](configs/initial/ISP.cfg) (no faults) | [configs/final/ISP.cfg](configs/final/ISP.cfg) |
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/initial/R3.cfg](configs/initial/R3.cfg) (no faults) | [configs/final/R3.cfg](configs/final/R3.cfg) |
| R4 | [configs/initial/R4.cfg](configs/initial/R4.cfg) | [configs/final/R4.cfg](configs/final/R4.cfg) |

## 8. Implementation Steps

**Task 1 — Baseline.** Load the initial configs. Record `show bgp ipv4 unicast` and `show route-map` on R1, `show ip route eigrp` on R2, R3 and R4, and
`show eigrp address-family ipv4 neighbors` on R2 (two unicast neighbors, R3 and R4). Note that R3 and R4 are **not** neighbors of each other.

**Task 2 — The partner never enters BGP (P1).**

1. `show bgp ipv4 unicast neighbors 203.0.113.2 routes` lists only the default. Enable `debug bgp ipv4 unicast updates in` briefly, or temporarily add `neighbor 203.0.113.2 soft-reconfiguration inbound`
   and compare `received-routes` with `routes`: 198.51.100.0/24 arrives with AS path `64500 64510` and is denied.
2. Test the regex: `show ip as-path-access-list 10` and `show bgp ipv4 unicast regexp ^64500$` versus `show bgp ipv4 unicast regexp ^64500_64510$` (with soft reconfiguration the received table is searched too).
3. Fix the list to `^64500(_64510)?$`, soft-clear inbound. Remember that two different `match` commands in one sequence are ANDed; several values in one `match` are ORed.

**Task 3 — The partner is in BGP but not in EIGRP (P2).**

1. `show ip route 198.51.100.0` on R2: missing. On R1 `show route-map BGP-TO-EIGRP` — sequence 10 matches the partner but has no `continue`, so the route never reaches sequence 30 and is redistributed **without a seed metric**, which EIGRP treats as unreachable.
2. Compare with the default route: sequence 20 continues to 30 and the default appears on R2 as `D*EX`.
3. Also check the tag: `show eigrp address-family ipv4 topology 198.51.100.0/24` on R2 after fixing `continue` — the external data shows the administrator tag. Does it equal what R4 filters on?
4. Fix sequence 10 (`set tag 64500`, `continue 30`).

**Task 4 — Kiosks have no routes (P4).** On R4 `show eigrp address-family ipv4 topology` lists routes, `show ip route eigrp` is empty. `show route-map NO-PARTNER`: one deny sequence; everything else hits the implicit deny.
Add `route-map NO-PARTNER permit 20`. Verify: R4 has the default (tag 100) and the store LAN but not 198.51.100.0/24.

**Task 5 — Stores cannot reach kiosks (P3).**

1. R3 has no route to 10.40.4.0/24, R4 none to 10.40.3.0/24. On R2 both are in the topology table, learned on Gi0/1.
2. `show eigrp address-family ipv4 interfaces detail GigabitEthernet0/1` on R2: split horizon is enabled. A route learned on Gi0/1 is never advertised out of Gi0/1, and the spokes have no adjacency with each other.
3. Under `af-interface GigabitEthernet0/1` configure `no split-horizon`. Verify R3: `D 10.40.4.0/24 via 10.255.100.2`. `traceroute 10.40.4.1 source Loopback1` from R3 hairpins through R2 (`no ip redirects` on R2 Gi0/1 keeps R2 from redirecting the spokes to each other's address).

**Task 6 — Outbound policy (P5).** `show bgp ipv4 unicast neighbors 203.0.113.2 advertised-routes` on R1 → only 10.40.0.0/16.

**Task 7 — Capture route poisoning.**

1. Start a capture on the R2 Gi0/1 link (GNS3: right-click the link → Start capture; CML: link → Packet capture) with display filter `eigrp`.
2. On R3 `interface Loopback1` → `shutdown`.
3. In the capture find the update or query R3 sends for 10.40.3.0/24: the internal-route TLV carries delay **0xFFFFFFFF** (infinity in the classic TLV; the wide-metric TLV uses its own maximum value) — the route is *poisoned* rather than silently forgotten.
4. Find R2's reply/update towards R4 for the same prefix — also infinite. Explain why, with split horizon disabled, R2 must still never advertise the route back to R3 as reachable: poison reverse in the reply protects against that.
5. `no shutdown` Loopback1 and observe the normal update.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show bgp ipv4 unicast` | R1 | Exactly 0.0.0.0/0 and 198.51.100.0/24 from the ISP (192.0.2.0/24 rejected) |
| `show ip as-path-access-list 10` | R1 | `^64500(_64510)?$` |
| `show route-map BGP-TO-EIGRP` | R1 | Sequences 10 and 20 both with `continue 30`; tag 64500 / 100 |
| `show ip route 198.51.100.0` | R2, R3 | `D EX … tag 64500` |
| `show ip route eigrp` | R4 | Default (tag 100) and 10.40.3.0/24, **no** 198.51.100.0/24 |
| `show eigrp address-family ipv4 interfaces detail Gi0/1` | R2 | Split horizon is disabled |
| `ping 10.40.4.1 source Loopback1` | R3 | Store-to-kiosk reachability through the hub |
| `show bgp ipv4 unicast neighbors 203.0.113.2 advertised-routes` | R1 | Only 10.40.0.0/16 |

## 10. Expected Output

Representative output after all fixes:

```text
R1# show route-map BGP-TO-EIGRP
route-map BGP-TO-EIGRP, permit, sequence 10
  Match clauses:
    community (community-list filter): PARTNER
  Continue: sequence 30
  Set clauses:
    tag 64500
route-map BGP-TO-EIGRP, permit, sequence 20
  Match clauses:
    ip address prefix-lists: DEFAULT
  Continue: sequence 30
  Set clauses:
    tag 100
route-map BGP-TO-EIGRP, permit, sequence 30
  Match clauses:
  Set clauses:
    metric 1000000 10 255 1 1500
```

```text
R3# show ip route eigrp
Gateway of last resort is 10.255.100.2 to network 0.0.0.0

D*EX  0.0.0.0/0 [170/15360] via 10.255.100.2, 00:02:10, GigabitEthernet0/0
      10.0.0.0/8 is variably subnetted, 8 subnets, 3 masks
D        10.40.4.0/24 [90/1966080] via 10.255.100.2, 00:01:05, GigabitEthernet0/0
D EX  198.51.100.0/24 [170/15360] via 10.255.100.2, 00:02:10, GigabitEthernet0/0
```

## 11. Troubleshooting Scenarios

Answer key (five faults):

| # | Device | Symptom | Evidence | Root cause | Fix |
|---|---|---|---|---|---|
| 1 | R1 | Partner prefix never in BGP | AS path `64500 64510` does not match `^64500$` | Regex accepts only routes originated by AS 64500 | `ip as-path access-list 10 permit ^64500(_64510)?$` (remove the old line) |
| 2 | R1 | Partner in BGP, not in EIGRP; default works | Sequence 10 without `continue 30` | No seed metric for routes that stop at sequence 10 | Add `continue 30` |
| 3 | R1 | (after 2) kiosks receive the partner | Topology shows tag 64501 | `set tag 64501` instead of 64500 | `set tag 64500` |
| 4 | R4 | Kiosk RIB empty | `show route-map NO-PARTNER` has only the deny sequence | Implicit deny | `route-map NO-PARTNER permit 20` |
| 5 | R2 | Spokes do not learn each other | Split horizon enabled on Gi0/1 | Hub-and-spoke over one interface with unicast neighbors | `no split-horizon` under `af-interface GigabitEthernet0/1` |

**Extra scenario — `continue` to a lower sequence.** Try `continue 5` in sequence 10: IOS refuses because `continue` can only jump forward. *Lesson:* `continue` creates a forward chain of `set` actions; it never loops.

## 12. Final Solution

ISP-IN ANDs a prefix list with `^64500(_64510)?$`; BGP-TO-EIGRP tags partner (64500) and default (100) routes and continues to a shared metric sequence; R4 denies tag 64500 and permits the rest;
R2 disables split horizon on its shared spoke interface. Configs: [ISP](configs/final/ISP.cfg) · [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) · [R4](configs/final/R4.cfg).

## 13. Lessons Learned

- In a route map, different `match` statements are ANDed, values inside one `match` are ORed, and the first sequence that matches decides — unless `continue` passes the route on.
- Redistribution into EIGRP without a metric fails silently; a route map that sets the metric in a later sequence must be reached by every route.
- Test AS-path regexes with `show bgp … regexp` against the real paths before you deploy them.
- Split horizon prevents loops but breaks hub-and-spoke designs over one interface (multipoint Ethernet, DMVPN); disable it only on the hub interface.
- Route poisoning advertises a dead route with an infinite metric so neighbors remove it immediately; poison reverse is the reply that keeps the route from looping back.

> **ملاحظة:** في Route Map تُجمع أوامر `match` المختلفة بعلاقة AND، بينما القيم داخل الأمر الواحد بعلاقة OR؛ والأمر `continue` يسمح بتنفيذ أوامر `set` من تسلسل لاحق.

## 14. Cleanup and Reset

1. Stop packet captures; `undebug all`; `no shutdown` R3 Loopback1; remove temporary `soft-reconfiguration inbound`.
2. Remove the routing processes (`no router bgp …`, `no router eigrp ENT`) and the route maps, prefix lists, community list and AS-path list on R1, R4 and the ISP.
3. To repeat the hunt: `write erase`, `reload` without saving and paste the `configs/initial` files.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/enarsi/04-route-maps-and-prefix-lists/labs/enarsi-lab-04-03-policy-split-horizon-poisoning-fault-hunt --replace`. CML: Stop → Wipe → Delete the lab.
