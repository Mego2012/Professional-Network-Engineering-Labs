# Lab 04-02 — Route-Map and Prefix-List Fault Hunt: Redistribution Tags, Distribute Lists and BGP Inbound Policy

**Scope:** Exam — ENARSI 300-410 v1.1 (1.2 route maps, 1.3 loop prevention, 1.4 redistribution, 1.11.e BGP policy).

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-04-02-route-map-prefix-list-fault-hunt` |
| Track / Module | CCNP ENARSI — [04 Route Maps and Prefix Lists](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 100 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9(3)M (CML reference image; CML-Free uses IOL-XE). 4 nodes — fits CML-Free |
| Exam mapping | ENARSI 300-410 v1.1 — 1.2, 1.3, 1.4, 1.11.e |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

Prerequisite: [04-01](../enarsi-lab-04-01-route-maps-prefix-lists/README.md) (prefix-list and route-map evaluation). Next: [04-03](../enarsi-lab-04-03-policy-split-horizon-poisoning-fault-hunt/README.md).

## 1. Objective

- Predict, then prove with hit counters, what each prefix list and route-map sequence matches.
- Troubleshoot redistribution route maps that set and match tags (OSPF ⇄ EIGRP, BGP → IGPs).
- Recognise the four most common policy mistakes: missing `le`/`ge`, implicit deny at the end of a route map, an ACL where prefix length matters, and a prefix list with no permit.
- Separate RIB filtering (OSPF `distribute-list in`) from advertisement filtering.

## 2. Scenario

R1 is the policy hub of a merged company:

| # | Policy | Implementation on R1 (R2 for P5) |
|---|---|---|
| P1 | EIGRP site prefixes 10.30.0.0/16 (subnets up to /24) enter OSPF as E1 with tag 30 | `redistribute eigrp 100 subnets route-map EIGRP-TO-OSPF` |
| P2 | All OSPF routes enter EIGRP with tag 110, except anything tagged 30 (it came from EIGRP — loop prevention for the second boundary router planned next quarter) | `redistribute ospf 1 … route-map OSPF-TO-EIGRP` |
| P3 | From partner AS 65004 accept only 172.20.0.0/16 and subnets up to /24 | `route-map PARTNER-IN in` |
| P4 | Partner routes enter both IGPs with tag 65004; only 10.0.0.0/8 is announced to the partner | `route-map BGP-TO-IGP`, `prefix-list TO-PARTNER out` |
| P5 | R2 must never use the site lab network 10.30.99.0/24 | `distribute-list prefix NO-LABNET in` on R2 |

After the merge weekend: R2 has an empty routing table except its connected routes, R3 knows nothing about the OSPF side, the EIGRP site is missing in OSPF,
and the partner's /25 shows up in the routing tables.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Policy hub (OSPF, EIGRP, BGP) | IOSv 15.9(3)M | 1 |
| R2 | OSPF internal router | IOSv 15.9(3)M | 1 |
| R3 | EIGRP site | IOSv 15.9(3)M | 1 |
| R4 | Partner AS 65004 | IOSv 15.9(3)M | 1 |

## 4. Topology

```mermaid
flowchart LR
    R2["R2 (OSPF)<br/>Lo1 10.20.0.0/24<br/>distribute-list NO-LABNET in"] -- "Gi0/0 — Gi0/0<br/>10.255.12.0/30 OSPF area 0" --- R1["R1 policy hub<br/>Lo0 10.0.0.1<br/>OSPF ⇄ EIGRP, BGP → IGPs"]
    R1 -- "Gi0/1 — Gi0/0<br/>10.255.13.0/30 EIGRP 100" --- R3["R3 (EIGRP)<br/>10.30.1.0/24, 10.30.2.0/24<br/>lab 10.30.99.0/24"]
    R1 -- "Gi0/2 — Gi0/0<br/>203.0.113.0/30 eBGP" --- R4["R4 AS 65004<br/>172.20.1.0/24 ✓ · 172.20.5.0/25 ✗ · 172.21.0.0/16 ✗"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Lo0 / Gi0/0 / Gi0/1 / Gi0/2 | 10.0.0.1/32, 10.255.12.1/30, 10.255.13.1/30, 203.0.113.1/30 | Static 10.0.0.0/8 → Null0 anchors the BGP aggregate |
| R2 | Lo0 / Lo1 / Gi0/0 | 10.0.0.2/32, 10.20.0.1/24, 10.255.12.2/30 | OSPF |
| R3 | Lo0 / Lo1 / Lo2 / Lo99 / Gi0/0 | 10.0.0.3/32, 10.30.1.1/24, 10.30.2.1/24, 10.30.99.1/24, 10.255.13.2/30 | EIGRP |
| R4 | Lo1 / Lo2 / Lo3 / Gi0/0 | 172.20.1.1/24, 172.20.5.1/25, 172.21.0.1/16, 203.0.113.2/30 | BGP AS 65004 |

## 6. VLAN Table

Not applicable — routed links only.

## 7. Configuration Files

| Device | Start state (faulty) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/initial/R3.cfg](configs/initial/R3.cfg) (no faults) | [configs/final/R3.cfg](configs/final/R3.cfg) |
| R4 | [configs/initial/R4.cfg](configs/initial/R4.cfg) (no faults) | [configs/final/R4.cfg](configs/final/R4.cfg) |

## 8. Implementation Steps

**Task 1 — Write your predictions.** Before loading anything, read P1–P5 and write, for each of these prefixes, where it should appear (R1 BGP table, R2 RIB, R3 RIB) and with which tag:
10.30.1.0/24, 10.30.99.0/24, 10.20.0.0/24, 172.20.1.0/24, 172.20.5.0/25, 172.21.0.0/16.

**Task 2 — Load and collect evidence.** Load the initial configs. On R1:

```text
show ip route | include ^[ODEB]
show ip protocols | section Redistributing
show route-map
show ip prefix-list detail
show bgp ipv4 unicast
```

On R2 `show ip route ospf` and `show ip ospf database external`; on R3 `show ip route eigrp`. Compare with your predictions; mark every difference as a ticket.

**Task 3 — R2's empty RIB (P5).** R2 has a full LSDB (`show ip ospf database` lists the type-5 LSAs) but no OSPF routes. `show ip prefix-list detail NO-LABNET` shows one deny entry and its hit count.
A prefix list ends with an implicit deny, so a list with only `deny` lines filters everything. Add `seq 10 permit 0.0.0.0/0 le 32` and `clear ip route *` on R2.
Then show that the filter only affects R2: R1 and the LSDB still have 10.30.99.0/24.

**Task 4 — EIGRP site missing in OSPF (P1).** On R1 `show route-map EIGRP-TO-OSPF` — zero matches. `show ip prefix-list detail EIGRP-SITE`: `permit 10.30.0.0/16` without `le` matches only a /16 route,
which does not exist. Re-create the entry with `le 24`. Verify on R2: `O E1 10.30.1.0/24` with `show ip route 10.30.1.0` → "Route tag 30".

**Task 5 — R3 knows nothing about OSPF (P2).** `show route-map OSPF-TO-EIGRP` has only sequence 10 (deny tag 30). Every route that does not match sequence 10 falls into the implicit deny at the end of the route map.
Add `route-map OSPF-TO-EIGRP permit 20` with `set tag 110`. Verify on R3: `D EX 10.20.0.0/24 … tag 110` and that 10.30.x routes are **not** echoed back (they never were OSPF routes on R1,
but sequence 10 is the guard for the second boundary router).

**Task 6 — Partner leaks (P3).** `show bgp ipv4 unicast` on R1 shows 172.20.5.0/25 accepted. `show route-map PARTNER-IN` matches `ip address 1`; `show access-lists 1` → `permit 172.20.0.0, wildcard bits 0.0.255.255`.
A standard ACL in a route map matches the **network address only**, never the prefix length. Replace it with `match ip address prefix-list PARTNER`, then `clear bgp ipv4 unicast 203.0.113.2 soft in`.

**Task 7 — Acceptance.** Re-run Task 2 and fill this table:

| Prefix | R1 BGP | R2 RIB | R3 RIB |
|---|---|---|---|
| 172.20.1.0/24 | `*>` from 65004 | `O E2 … tag 65004` | `D EX … tag 65004` |
| 172.20.5.0/25, 172.21.0.0/16 | absent | absent | absent |
| 10.30.1.0/24 | — | `O E1 … tag 30` | `D` (internal) |
| 10.30.99.0/24 | — | absent (distribute list) | `C` on R3 |

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip prefix-list detail` | R1, R2 | Each entry's hit count matches the expected prefixes |
| `show route-map` | R1 | Policy matches per sequence (EIGRP-TO-OSPF, OSPF-TO-EIGRP, BGP-TO-IGP, PARTNER-IN) |
| `show ip route 10.30.1.0` | R2 | External type 1, route tag 30 |
| `show ip route 10.30.99.0` | R2 | `% Subnet not in table` — filtered from the RIB only |
| `show ip ospf database external 10.30.99.0` | R2 | LSA present — the distribute list does not filter the LSDB |
| `show ip route eigrp` | R3 | `D EX` routes for 10.20.0.0/24 (tag 110) and 172.20.1.0/24 (tag 65004) |
| `show bgp ipv4 unicast neighbors 203.0.113.2 routes` | R1 | Only 172.20.1.0/24 accepted |
| `show bgp ipv4 unicast neighbors 203.0.113.2 advertised-routes` | R1 | Only 10.0.0.0/8 |

## 10. Expected Output

Representative output after all fixes:

```text
R1# show route-map OSPF-TO-EIGRP
route-map OSPF-TO-EIGRP, deny, sequence 10
  Match clauses:
    tag 30
  Set clauses:
  Policy routing matches: 0 packets, 0 bytes
route-map OSPF-TO-EIGRP, permit, sequence 20
  Match clauses:
  Set clauses:
    tag 110
  Policy routing matches: 0 packets, 0 bytes
```

```text
R2# show ip route 10.30.1.0
Routing entry for 10.30.1.0/24
  Known via "ospf 1", distance 110, metric 21
  Tag 30, type extern 1
  Last update from 10.255.12.1 on GigabitEthernet0/0, 00:01:12 ago
```

```text
R1# show ip prefix-list detail PARTNER
ip prefix-list PARTNER:
   count: 1, range entries: 1, sequences: 5 - 5, refcount: 4
   seq 5 permit 172.20.0.0/16 le 24 (hit count: 9, refcount: 2)
```

## 11. Troubleshooting Scenarios

Answer key:

| # | Device | Symptom | Root cause | Fix |
|---|---|---|---|---|
| 1 | R2 | No OSPF routes at all on R2; LSDB complete | `NO-LABNET` has only a deny entry (implicit deny for the rest) | `ip prefix-list NO-LABNET seq 10 permit 0.0.0.0/0 le 32` |
| 2 | R1 | EIGRP site absent from OSPF | `EIGRP-SITE` lacks `le 24` — matches only an exact /16 | `ip prefix-list EIGRP-SITE seq 5 permit 10.30.0.0/16 le 24` |
| 3 | R1 | No OSPF routes in EIGRP | `OSPF-TO-EIGRP` has only the deny sequence | Add `permit 20` with `set tag 110` |
| 4 | R1 | Partner /25 accepted | `PARTNER-IN` matches standard ACL 1, which ignores prefix length | `match ip address prefix-list PARTNER` (and `no match ip address 1`) |

**Extra scenario — undefined list.**
*Break:* change R2's distribute list to `distribute-list prefix NO-LABNETS in` (a list that does not exist). *Observe:* `show ip protocols` shows the reference, but IOS treats the
undefined prefix list as permit-all, so 10.30.99.0/24 is back (confirm the behaviour on your release — it is exactly what you are testing). *Lesson:* IOS does not reject references to undefined lists; a typo silently disables a filter. Always check `show ip prefix-list` hit counters after a change.

## 12. Final Solution

Prefix lists with explicit `le` ranges and a final permit where a deny-list is intended; route maps with an explicit permit sequence after every deny sequence; tags 30/110/65004 set at
redistribution; BGP inbound policy matched with a prefix list. Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) · [R4](configs/final/R4.cfg).

## 13. Lessons Learned

- Prefix lists and route maps both end in an implicit deny; a deny-only object filters everything.
- Without `le`/`ge` a prefix list matches one exact length.
- A standard ACL matches addresses, not prefix lengths — use prefix lists for routes.
- Tag at every redistribution point and deny your own tags on the way back; it costs nothing until the day a second boundary router is added.
- Hit counters (`show ip prefix-list detail`, `show route-map`) are the fastest evidence that a policy does what you think.

> **ملاحظة:** الـ Route Map والـ Prefix List ينتهيان دائماً برفض ضمني (implicit deny)؛ لذلك يجب إضافة سطر permit صريح بعد أسطر deny.

## 14. Cleanup and Reset

1. On R1 remove redistribution first (`no redistribute …` under OSPF and EIGRP), then `no router bgp 65001`, `no router eigrp 100`, `no router ospf 1`, the route maps, prefix lists, `access-list 1` and the Null0 static.
2. On R2 `no router ospf 1` and `no ip prefix-list NO-LABNET`; on R3 and R4 remove their routing processes.
3. To repeat the hunt: `write erase`, `reload` without saving and paste the `configs/initial` files.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/enarsi/04-route-maps-and-prefix-lists/labs/enarsi-lab-04-02-route-map-prefix-list-fault-hunt --replace`. CML: Stop → Wipe → Delete the lab.
