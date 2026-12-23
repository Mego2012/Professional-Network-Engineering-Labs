# Lab 06-03 — Internet Edge Redistribution: OSPF ↔ eBGP with Prefix Lists, MED, Default Route and Aggregation

**Scope:** Supplementary — redistribution is beyond the current ENCOR 350-401 v1.2 blueprint (ENARSI 300-410 v1.1); the eBGP neighbor part practises ENCOR 3.2.c.

| Item | Value |
|---|---|
| Lab ID | `encor-lab-06-03-bgp-ospf-edge-redistribution` |
| Track / Module | CCNP ENCOR — [06 Route Redistribution](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 90 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9(3)M on all routers (CML reference image; CML-Free uses IOL-XE). 4 nodes — fits CML-Free |
| Exam mapping | ENCOR 350-401 v1.2 — 3.2.c; ENARSI 300-410 v1.1 — 1.2, 1.4, 1.5, 1.11.e |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Configure and verify an eBGP session between directly connected neighbors and read the received paths.
- Redistribute OSPF into BGP selectively: the right `match internal external` keywords, a prefix-list route map, MED and origin code.
- Add defence in depth with an outbound prefix list and replace the /25s with an aggregate (`aggregate-address … summary-only`).
- Redistribute one BGP prefix into OSPF (seed metric 1, E2) and propagate the BGP default route with `default-information originate`.
- Troubleshoot a private-prefix leak, a missing default route and a broken aggregate.

## 2. Scenario

The company owns the public block 192.0.2.0/24. Half of it (192.0.2.0/25) is on R1 and runs in OSPF; the DMZ half
(192.0.2.128/25) sits behind R3 and is injected into OSPF as an external route. The new edge router R2 must:

- advertise **only** the public block to ISP1 (AS 64500) — never 10.0.0.0/8 — and preferably as a single /24;
- give every OSPF router a default route towards the Internet;
- make the provider's cloud-services prefix 203.0.113.0/24 visible as a specific route inside OSPF (it is used for a
  monitoring rule), but **not** a full Internet table.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | OSPF internal router, 192.0.2.0/25 and 10.0.10.0/24 | IOSv 15.9(3)M | 1 |
| R2 | Internet edge: OSPF ASBR and eBGP AS 65001 | IOSv 15.9(3)M | 1 |
| R3 | OSPF internal router, DMZ 192.0.2.128/25 (E2) and 10.0.20.0/24 | IOSv 15.9(3)M | 1 |
| ISP1 | Simulated provider, AS 64500 | IOSv 15.9(3)M | 1 |

## 4. Topology

```mermaid
flowchart LR
    R1["R1<br/>Lo1 10.0.10.0/24<br/>Lo2 192.0.2.0/25 (OSPF)"] -- "Gi0/1 — Gi0/1<br/>10.255.12.0/30" --- R2["R2 — edge<br/>OSPF 1 + BGP 65001"]
    R3["R3<br/>Lo1 10.0.20.0/24<br/>Lo2 192.0.2.128/25 (E2)"] -- "Gi0/1 — Gi0/2<br/>10.255.23.0/30" --- R2
    R2 -- "Gi0/3 — Gi0/1<br/>198.51.100.0/30<br/>eBGP" --- ISP1["ISP1 AS 64500<br/>203.0.113.0/24 + default"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Lo0 / Lo1 / Lo2 | 10.0.0.1/32, 10.0.10.1/24, 192.0.2.1/25 | Router ID, users, public services |
| R1 | Gi0/1 | 10.255.12.1/30 | To R2 |
| R2 | Lo0 | 10.0.0.2/32 | Router ID |
| R2 | Gi0/1 / Gi0/2 | 10.255.12.2/30, 10.255.23.1/30 | To R1 / to R3 |
| R2 | Gi0/3 | 198.51.100.2/30 | To ISP1 |
| R3 | Lo0 / Lo1 / Lo2 | 10.0.0.3/32, 10.0.20.1/24, 192.0.2.129/25 | Router ID, users, DMZ (redistributed connected) |
| R3 | Gi0/1 | 10.255.23.2/30 | To R2 |
| ISP1 | Lo0 / Lo1 | 203.0.113.254/32, 203.0.113.1/25 | Router ID, service network |
| ISP1 | Gi0/1 | 198.51.100.1/30 | To R2 |

## 6. VLAN Table

Not applicable — routed interfaces only.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/final/R3.cfg](configs/final/R3.cfg) |
| ISP1 | [configs/final/ISP1.cfg](configs/final/ISP1.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — OSPF inside, ISP1 outside**

Apply R1, R3 and ISP1 from the final configs and configure R2's interfaces and OSPF (Lo0, Gi0/1, Gi0/2 in area 0, no BGP
yet). On R2 `show ip route ospf` must list `O 192.0.2.0/25` and `O E2 192.0.2.128/25` (R3 is an ASBR because of its
`redistribute connected` route map).

**Task 2 — eBGP between directly connected neighbors**

```text
router bgp 65001
 bgp router-id 10.0.0.2
 bgp log-neighbor-changes
 neighbor 198.51.100.1 remote-as 64500
 neighbor 198.51.100.1 description ISP1
```

Verify with `show ip bgp summary` (State/PfxRcd = 2), then `show ip bgp` and `show ip bgp 0.0.0.0`. Answer: why is the
next hop 198.51.100.1 reachable without an IGP (directly connected, TTL 1 is enough for eBGP)? Which path is marked
best (`>`) and why is it the only candidate? Note that R2 installs `B* 0.0.0.0/0 [20/0]` — eBGP AD 20.

**Task 3 — Redistribute OSPF into BGP the naive way, and see the problem**

```text
router bgp 65001
 address-family ipv4
  redistribute ospf 1
```

On ISP1 `show ip bgp`: 10.0.0.1/32, 10.0.10.0/24, 10.255.x.x and 192.0.2.0/25 — private addresses are leaking, and the
E2 route 192.0.2.128/25 is missing. Two lessons in one output:

1. Without a filter, every OSPF route (and R2's OSPF-enabled connected networks) is advertised to the Internet.
2. `redistribute ospf` into BGP takes **only internal** OSPF routes by default.

Remove the command before continuing (`no redistribute ospf 1`).

**Task 4 — Selective redistribution with a route map**

```text
ip prefix-list ENTERPRISE-PUBLIC seq 5 permit 192.0.2.0/24 le 25
route-map OSPF-TO-BGP permit 10
 match ip address prefix-list ENTERPRISE-PUBLIC
router bgp 65001
 address-family ipv4
  redistribute ospf 1 match internal external 2 route-map OSPF-TO-BGP
```

On R2 `show ip bgp` — fill in the table and explain each value:

| Prefix | Next hop | Metric (MED) | Origin | Why |
|---|---|---|---|---|
| 192.0.2.0/25 | 10.255.12.1 | 2 | `?` | OSPF metric copied to MED; redistributed routes are *incomplete* |
| 192.0.2.128/25 | 10.255.23.2 | 20 | `?` | E2 metric 20 copied to MED |

**Task 5 — Defence in depth: outbound prefix list**

```text
router bgp 65001
 address-family ipv4
  neighbor 198.51.100.1 prefix-list ENTERPRISE-PUBLIC out
```

`clear ip bgp 198.51.100.1 soft out`, then `show ip bgp neighbors 198.51.100.1 advertised-routes`. Even if someone edits
the redistribution route map later, only 192.0.2.0/24 (or longer up to /25) can leave AS 65001.

**Task 6 — Aggregate the public block**

```text
router bgp 65001
 address-family ipv4
  aggregate-address 192.0.2.0 255.255.255.0 summary-only
```

ISP1 now sees one prefix, `192.0.2.0/24`, with origin `i`; on R2 the two /25s are marked `s` (suppressed). The aggregate
exists only because at least one component is in the BGP table — shut R1 Lo2 **and** R3 Lo2 and watch it disappear
from ISP1, then bring them back.

**Task 7 — BGP into OSPF: one prefix and the default route**

```text
ip prefix-list ISP-SERVICES seq 5 permit 203.0.113.0/24
route-map BGP-TO-OSPF permit 10
 match ip address prefix-list ISP-SERVICES
router ospf 1
 redistribute bgp 65001 subnets route-map BGP-TO-OSPF
 default-information originate
```

On R1: `O E2 203.0.113.0/24 [110/1]` (seed metric **1** for BGP-sourced routes) and `O*E2 0.0.0.0/0 [110/1]`. Explain why
the route map alone is not enough for the default: `redistribute` never injects 0.0.0.0/0 into OSPF; only
`default-information originate` does, and without `always` it advertises the default only while R2 has one in its RIB
(here from BGP). Test it: `shutdown` R2 Gi0/3 → the default disappears from R1 after the BGP session drops; `no shutdown`.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip bgp summary` | R2 | Neighbor 198.51.100.1 AS 64500 Established, 2 prefixes received |
| `show ip bgp` | R2 | 0.0.0.0 and 203.0.113.0/24 from ISP1 (best `>`), 192.0.2.0/24 aggregate, /25s suppressed `s` with MED 2 and 20, origin `?` |
| `show ip bgp neighbors 198.51.100.1 advertised-routes` | R2 | Only 192.0.2.0/24 is advertised |
| `show ip bgp` | ISP1 | 192.0.2.0/24 via 198.51.100.2, path 65001 i; no 10.x prefixes |
| `show ip route ospf` | R1 | `O*E2 0.0.0.0/0 [110/1]`, `O E2 203.0.113.0/24 [110/1]`, `O E2 192.0.2.128/25 [110/20]` |
| `show ip ospf database external 203.0.113.0` | R1 | Advertising router 10.0.0.2, metric 1, type 2 |
| `show ip protocols` | R2 | Redistribution in both directions with route maps; `default-information originate` |
| `traceroute 203.0.113.1 source 192.0.2.1` | R1 | Path R1 → R2 → ISP1 |

## 10. Expected Output

Representative output:

```text
R2# show ip bgp
BGP table version is 9, local router ID is 10.0.0.2
Status codes: s suppressed, d damped, h history, * valid, > best, i - internal,
              r RIB-failure, S Stale, m multipath, b backup-path, f RT-Filter,
              x best-external, a additional-path, c RIB-compressed,
Origin codes: i - IGP, e - EGP, ? - incomplete

     Network          Next Hop            Metric LocPrf Weight Path
 *>  0.0.0.0          198.51.100.1                           0 64500 i
 *>  192.0.2.0        0.0.0.0                            32768 i
 s>  192.0.2.0/25     10.255.12.1              2         32768 ?
 s>  192.0.2.128/25   10.255.23.2             20         32768 ?
 *>  203.0.113.0      198.51.100.1             0             0 64500 i
```

```text
ISP1# show ip bgp
     Network          Next Hop            Metric LocPrf Weight Path
 *>  192.0.2.0        198.51.100.2             0             0 65001 i
 *>  203.0.113.0      0.0.0.0                  0         32768 i
```

```text
R1# show ip route ospf
Gateway of last resort is 10.255.12.2 to network 0.0.0.0

O*E2  0.0.0.0/0 [110/1] via 10.255.12.2, 00:02:05, GigabitEthernet0/1
      10.0.0.0/8 is variably subnetted, 9 subnets, 3 masks
O        10.0.0.2/32 [110/2] via 10.255.12.2, 00:20:11, GigabitEthernet0/1
O        10.0.0.3/32 [110/3] via 10.255.12.2, 00:20:11, GigabitEthernet0/1
O        10.0.20.0/24 [110/3] via 10.255.12.2, 00:20:11, GigabitEthernet0/1
O        10.255.23.0/30 [110/2] via 10.255.12.2, 00:20:11, GigabitEthernet0/1
      192.0.2.0/24 is variably subnetted, 3 subnets, 2 masks
O E2     192.0.2.128/25 [110/20] via 10.255.12.2, 00:20:11, GigabitEthernet0/1
      203.0.113.0/24 is subnetted, 1 subnets
O E2     203.0.113.0 [110/1] via 10.255.12.2, 00:02:05, GigabitEthernet0/1
```

## 11. Troubleshooting Scenarios

**Fault A — Private prefixes at the ISP**

- *Break it:* on R2 remove both safeguards: `redistribute ospf 1 match internal external 2` (no route map) and `no neighbor 198.51.100.1 prefix-list ENTERPRISE-PUBLIC out`.
- *Symptoms:* ISP1 `show ip bgp` lists 10.0.10.0/24, 10.0.20.0/24, 10.255.x.x/30 and the loopbacks.
- *Diagnose:* `show ip bgp neighbors 198.51.100.1 advertised-routes` on R2; `show ip protocols` (no route map on the redistribution).
- *Fix:* restore the route map and the outbound prefix list. A real provider filters too — never rely on it.

**Fault B — No Internet from inside**

- *Break it:* on R2 `router ospf 1` → `no default-information originate`.
- *Symptoms:* R1 and R3 have no gateway of last resort; 203.0.113.0/24 still works (it is redistributed specifically).
- *Diagnose:* `show ip ospf database external 0.0.0.0` (missing); `show ip route 0.0.0.0` on R2 (present, via BGP).
- *Root cause:* `redistribute bgp` does not inject a default route into OSPF.
- *Fix:* `default-information originate`.

**Fault C — Provider prefix missing in OSPF**

- *Break it:* on R2 `no ip prefix-list ISP-SERVICES` then `ip prefix-list ISP-SERVICES seq 5 permit 203.0.113.0/25`.
- *Symptoms:* R1 loses `O E2 203.0.113.0/24`; the default route still works, so only the monitoring rule notices.
- *Diagnose:* `show ip prefix-list detail ISP-SERVICES` (hit count 0), `show route-map BGP-TO-OSPF`; compare with `show ip bgp 203.0.113.0` (a /24).
- *Fix:* match the exact /24.

**Fault D — Aggregate plus components at the ISP**

- *Break it:* on R2 `aggregate-address 192.0.2.0 255.255.255.0` (without `summary-only`).
- *Symptoms:* ISP1 sees 192.0.2.0/24, 192.0.2.0/25 and 192.0.2.128/25.
- *Diagnose:* `show ip bgp` on R2 — the /25s are no longer marked `s`.
- *Fix:* re-add `summary-only`.

## 12. Final Solution

R2 peers with ISP1 over a directly connected eBGP session, redistributes only the public block from OSPF (internal and
E2) into BGP through `OSPF-TO-BGP`, advertises a single 192.0.2.0/24 aggregate protected by an outbound prefix list,
redistributes only 203.0.113.0/24 into OSPF (E2, metric 1) and advertises the BGP-learned default with
`default-information originate`. Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) ·
[R3](configs/final/R3.cfg) · [ISP1](configs/final/ISP1.cfg).

## 13. Lessons Learned

- OSPF into BGP: internal routes only unless you add `match internal external 1 external 2`; MED = OSPF metric; origin `?`.
- BGP into OSPF: seed metric 1 (E2); never redistribute a full Internet table into an IGP — use a default route.
- The default route needs `default-information originate`; plain `redistribute` ignores 0.0.0.0/0.
- Filter twice at the edge: at the redistribution point and on the neighbor (`prefix-list … out`).
- `aggregate-address … summary-only` hides components and needs at least one component in the BGP table.

> **ملاحظة:** عند ربط الشبكة الداخلية بمزود الخدمة لا تُوزّع كل مسارات OSPF إلى BGP؛ استخدم route-map و prefix-list معاً، ولا تُدخل جدول الإنترنت إلى OSPF بل مسار افتراضي عبر `default-information originate`.

## 14. Cleanup and Reset

1. Undo the faults: restore the route maps, the outbound prefix list, `default-information originate`, the /24 prefix list entry and `summary-only`; `no shutdown` any interface shut in Tasks 6–7.
2. To remove redistribution only: on R2 `router bgp 65001` → `address-family ipv4` → `no redistribute ospf 1`, `no aggregate-address 192.0.2.0 255.255.255.0`; `router ospf 1` → `no redistribute bgp 65001`, `no default-information originate`.
3. Full reset: `write erase` and `reload` without saving on R1, R2, R3 and ISP1.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/06-route-redistribution/labs/encor-lab-06-03-bgp-ospf-edge-redistribution --replace`. CML: Stop → Wipe → Delete the lab.
