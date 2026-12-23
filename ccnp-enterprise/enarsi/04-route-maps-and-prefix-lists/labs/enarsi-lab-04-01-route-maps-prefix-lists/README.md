# Lab 04-01 — Route Maps, Prefix Lists, Distribute Lists and AS-Path Filters

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-04-01-route-maps-prefix-lists` |
| Track / Module | CCNP ENARSI — [04 Route Maps and Prefix Lists](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML (IOSv 15.9(3)M) |
| Requirements | IOSv 15.9(3)M (CML reference image; CML-Free uses IOL-XE). 4 nodes — fits CML-Free |
| Exam mapping | ENARSI 300-410 v1.1 — 1.2, 1.3, 1.11.e |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

**Scope:** Exam — ENARSI 300-410 v1.1 (1.2 route maps, 1.3 filtering)

## 1. Objective

- Predict exactly which prefixes a prefix list with `ge`/`le` matches, then prove it with hit counts.
- Build a tiered inbound route map that sets different local preferences per prefix-length band and drops the rest.
- Filter BGP routes by origin AS with anchored AS-path regular expressions.
- Prevent transit with an outbound prefix list plus an `^$` filter list.
- Use an OSPF `distribute-list in` and demonstrate that it affects only the local RIB.

## 2. Scenario

R1 is the edge router of AS 65001. Partner AS 65002 (R2) announces its block
172.16.0.0/16 plus a mix of more-specific prefixes, some of which are too long for
the enterprise's policy. AS 65003 (R3) is a customer network that must be
reachable only through its own link — routes from AS 65002 relayed by R3 must
not be accepted from R3, and AS 65003 routes relayed by R2 must not be accepted
from R2. Internally, R1 runs OSPF with R4; R4's lab network 10.4.99.0/24 must not
be used by R1.

| Policy | Rule |
|---|---|
| P1 | From R2 accept only routes *originated by* AS 65002 |
| P2 | From R2: /16–/24 → local preference 150; /25–/26 → local preference 50; longer → drop |
| P3 | From R3 accept only routes originated by AS 65003, set local preference 120 (customer routes preferred over any other source) |
| P4 | Advertise only 10.4.0.0/16 to both neighbors, and only if locally originated |
| P5 | 10.4.99.0/24 must not appear in R1's routing table |

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Enterprise edge, AS 65001, OSPF | IOSv 15.9(3)M | 1 |
| R2 | Partner, AS 65002 | IOSv 15.9(3)M | 1 |
| R3 | Customer, AS 65003 | IOSv 15.9(3)M | 1 |
| R4 | Internal OSPF router | IOSv 15.9(3)M | 1 |

## 4. Topology

```mermaid
flowchart LR
    R4["R4 OSPF<br/>10.4.1.0/24, 10.4.2.0/24<br/>10.4.99.0/24"] -- "Gi0/0 10.255.14.0/30 Gi0/2<br/>OSPF area 0" --- R1["R1 AS 65001<br/>Lo0 10.0.0.1"]
    R1 -- "Gi0/0 10.255.12.0/30 Gi0/0" --- R2["R2 AS 65002<br/>172.16.0.0/16 + specifics"]
    R1 -- "Gi0/1 10.255.13.0/30 Gi0/0" --- R3["R3 AS 65003<br/>192.168.30.0/24, 192.168.31.0/24"]
    R2 -- "Gi0/1 10.255.23.0/30 Gi0/1" --- R3
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | Router ID |
| R1 | Gi0/0 | 10.255.12.1/30 | To R2 |
| R1 | Gi0/1 | 10.255.13.1/30 | To R3 |
| R1 | Gi0/2 | 10.255.14.1/30 | To R4 |
| R2 | Lo0 | 10.0.0.2/32 | Router ID |
| R2 | Gi0/0 | 10.255.12.2/30 | To R1 |
| R2 | Gi0/1 | 10.255.23.1/30 | To R3 |
| R3 | Lo0 | 10.0.0.3/32 | Router ID |
| R3 | Lo30 / Lo31 | 192.168.30.1/24, 192.168.31.1/24 | Customer blocks |
| R3 | Gi0/0 | 10.255.13.2/30 | To R1 |
| R3 | Gi0/1 | 10.255.23.2/30 | To R2 |
| R4 | Lo0 | 10.0.0.4/32 | Router ID |
| R4 | Lo1 / Lo2 / Lo99 | 10.4.1.1/24, 10.4.2.1/24, 10.4.99.1/24 | Site and lab networks |
| R4 | Gi0/0 | 10.255.14.2/30 | To R1 |

R2 originates (via Null0 statics): 172.16.0.0/16, 172.16.1.0/24, 172.16.2.0/25, 172.16.3.0/26, 172.16.4.0/28.

## 6. VLAN Table

Not applicable — routed links only.

## 7. Configuration Files

| Device | Final |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/final/R3.cfg](configs/final/R3.cfg) |
| R4 | [configs/final/R4.cfg](configs/final/R4.cfg) |

Metadata: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Baseline without policy.** Configure addressing, OSPF R1–R4 and plain
eBGP sessions (no filters). Record `show ip bgp` on R1: you should see every R2
prefix twice (direct and via R3, path `65003 65002`) and R3's prefixes twice.

**Task 2 — Predict, then build, the prefix lists.** Fill in this table *before* configuring:

| Prefix from R2 | `R2-SHORT` (172.16.0.0/16 le 24) | `R2-LONG` (172.16.0.0/16 ge 25 le 26) | Result |
|---|---|---|---|
| 172.16.0.0/16 | match | — | LP 150 |
| 172.16.1.0/24 | match | — | LP 150 |
| 172.16.2.0/25 | — | match | LP 50 |
| 172.16.3.0/26 | — | match | LP 50 |
| 172.16.4.0/28 | — | — | dropped (implicit deny) |

**Task 3 — AS-path lists (P1, P3, P4).**

```text
ip as-path access-list 1 permit ^$
ip as-path access-list 10 permit ^65003$
ip as-path access-list 20 permit ^65002$
```

Test first: `show ip bgp regexp ^65003$` must list only 192.168.30.0 and 192.168.31.0 via 10.255.13.2.

**Task 4 — Route maps.** `R2-IN` (seq 10 short → LP 150, seq 20 long → LP 50),
`R3-IN` (match as-path 10, `set local-preference 120`), `TO-EBGP`
(prefix-list LOCAL-OUT).

**Task 5 — Apply to neighbors.** Under `address-family ipv4`:
`filter-list 20 in` + `route-map R2-IN in` for R2; `route-map R3-IN in` for R3;
`filter-list 1 out` + `route-map TO-EBGP out` for both. Enable
`soft-reconfiguration inbound` to compare received and accepted routes, then
`clear ip bgp * soft`.

**Task 6 — OSPF distribute list (P5).** On R1: `router ospf 1` →
`distribute-list prefix NO-LAB in`. Then compare the LSDB with the RIB.

## 9. Verification

| Command | Device | Proves |
|---|---|---|
| `show ip bgp neighbors 10.255.12.2 received-routes` | R1 | Everything R2 sent (5 own + 2 relayed from R3) |
| `show ip bgp neighbors 10.255.12.2 routes` | R1 | Only 4 accepted prefixes (P1, P2) |
| `show ip prefix-list detail R2-LONG` | R1 | Hit counts on seq 5 |
| `show ip bgp 172.16.2.0/25` | R1 | LocPrf 50 |
| `show ip bgp regexp ^65003$` | R1 | Exactly R3's two prefixes, LocPrf 120 (P3) |
| `show ip bgp neighbors 10.255.13.2 advertised-routes` | R1 | Only 10.4.0.0/16 (P4) |
| `show ip ospf database router 10.0.0.4` | R1 | 10.4.99.0/24 stub link still present in LSDB |
| `show ip route 10.4.99.0` | R1 | `% Subnet not in table` (P5) |
| `show ip bgp` | R2 | Receives only 10.4.0.0/16 from R1 |

## 10. Expected Output

```text
R1# show ip bgp
     Network          Next Hop            Metric LocPrf Weight Path
 *>  10.4.0.0/16      0.0.0.0                  0         32768 i
 *>  172.16.0.0       10.255.12.2              0    150      0 65002 i
 *>  172.16.1.0/24    10.255.12.2              0    150      0 65002 i
 *>  172.16.2.0/25    10.255.12.2              0     50      0 65002 i
 *>  172.16.3.0/26    10.255.12.2              0     50      0 65002 i
 *>  192.168.30.0     10.255.13.2              0    120      0 65003 i
 *>  192.168.31.0     10.255.13.2              0    120      0 65003 i
```

```text
R1# show ip prefix-list detail R2-LONG
ip prefix-list R2-LONG:
   count: 1, range entries: 1, sequences: 5 - 5, refcount: 3
   seq 5 permit 172.16.0.0/16 ge 25 le 26 (hit count: 4, refcount: 1)
```

```text
R1# show route-map R2-IN
route-map R2-IN, permit, sequence 10
  Match clauses:
    ip address prefix-lists: R2-SHORT
  Set clauses:
    local-preference 150
  Policy routing matches: 0 packets, 0 bytes
route-map R2-IN, permit, sequence 20
  Match clauses:
    ip address prefix-lists: R2-LONG
  Set clauses:
    local-preference 50
  Policy routing matches: 0 packets, 0 bytes
```

"Policy routing matches" counts PBR packets only; for BGP use prefix-list hit counts.

```text
R1# show ip route 10.4.99.0
% Subnet not in table
R1# show ip ospf database router 10.0.0.4 | include 10.4.99
     (Link ID) Network/subnet number: 10.4.99.0
```

## 11. Troubleshooting Scenarios

| # | Break it (on R1) | Symptom | Command → evidence | Root cause | Fix |
|---|---|---|---|---|---|
| A | `ip prefix-list R2-SHORT seq 5 permit 172.16.0.0/16` (drop `le 24`) | 172.16.1.0/24 missing | `show ip prefix-list detail R2-SHORT` → only 1 hit; `show ip bgp neighbors 10.255.12.2 received-routes` shows it was received | Exact-length match only | Re-add `le 24`, soft clear |
| B | `ip as-path access-list 10 permit _65003_` | R1 accepts 172.16.x via R3 (path `65003 65002`) as backups | `show ip bgp regexp _65003_` → includes relayed paths | Unanchored regex matches AS anywhere | `^65003$` |
| C | Delete `route-map R2-IN permit 10` | All /16–/24 prefixes from R2 vanish | `show route-map R2-IN` → only seq 20 | Implicit deny drops everything not matching seq 20 | Restore seq 10 |
| D | Change seq 20 to `route-map R2-IN deny 20` with prefix-list R2-LONG | Expectation "deny the long ones" works, but people then add `deny 172.16.4.0/28` *inside* R2-LONG expecting to drop it | `show ip bgp` → /28 still absent for a different reason | Prefix-list deny ⇒ "no match", route falls to implicit deny anyway; logic is easy to misread | Write policies as positive matches per clause; document intent |
| E | Remove `filter-list 1 out` and `route-map TO-EBGP out` toward R3 | R3 learns 172.16.0.0/16 via AS 65001 — AS 65001 offers transit | R3 `show ip bgp 172.16.0.0` → path `65001 65002` | No outbound filter | Restore both filters |
| F | Apply `distribute-list prefix NO-LAB out` under OSPF instead of `in` | 10.4.99.0/24 back in R1's RIB | `show ip protocols` → `Outgoing update filter list for all interfaces is (prefix-list) NO-LAB` | OSPF `out` filters only redistributed routes on an ASBR | Use `in` (or filter at the source) |
| G | Forget `clear ip bgp * soft in` after editing R2-IN | Old local preferences persist | `show ip bgp 172.16.2.0/25` → LocPrf 150 | Policy not re-evaluated | Soft clear |

**Fault D reasoning drill.** A route map clause catches a route only if the
referenced list *permits* it. A `deny` entry in the list means "this clause does
not apply"; evaluation continues with the next sequence. If no later clause
permits it, the implicit deny drops it — so the outcome may look correct for the
wrong reason, and breaks as soon as someone appends `route-map R2-IN permit 100`.

## 12. Final Solution

R1 applies `filter-list 20` + `R2-IN` (LP 150 for /16–/24, LP 50 for /25–/26,
implicit drop of longer prefixes) to R2; `R3-IN` (only `^65003$`, local preference 120)
to R3; `filter-list 1` (`^$`) + `TO-EBGP` (10.4.0.0/16) outbound; and an OSPF
`distribute-list prefix NO-LAB in`. Configs: [R1](configs/final/R1.cfg) ·
[R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) · [R4](configs/final/R4.cfg).

## 13. Lessons Learned

- Write the expected match table before the prefix list; verify with hit counts.
- Anchor AS-path regexes (`^...$`) unless you truly mean "anywhere".
- Every route map ends in an implicit deny — decide explicitly what happens to "everything else".
- Layer outbound protection: prefix list *and* `^$` filter list.
- OSPF `distribute-list in` hides routes locally but never stops LSA flooding.
- `soft-reconfiguration inbound` (or route refresh) makes policy debugging measurable: received vs accepted.

> **ملاحظة:** في Prefix List بدون `le` أو `ge` تتم المطابقة على طول القناع نفسه فقط؛ هذا أكثر خطأ شائع في الامتحان.

## 14. Cleanup and Reset

1. On R1 `clear ip prefix-list` resets the hit counters you used for verification.
2. Remove the policy on R1: `no router bgp 65001`, `no router ospf 1`, then every `route-map`, `ip prefix-list` and `ip as-path access-list` the lab created (`show running-config | include route-map|prefix-list|as-path`).
3. To repeat the lab: `write erase`, `reload` without saving and start again from section 8 Task 1.
4. GNS3: stop the nodes (R1–R4) and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/enarsi/04-route-maps-and-prefix-lists/labs/enarsi-lab-04-01-route-maps-prefix-lists --replace`. CML: Stop → Wipe → Delete the lab.
