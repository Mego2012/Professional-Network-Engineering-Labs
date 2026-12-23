# Lab 06-02 — Single-Point Redistribution: Seed Metrics, E1 vs E2 and External Summaries

**Scope:** Supplementary — beyond the current ENCOR 350-401 v1.2 blueprint; redistribution is examined in ENARSI 300-410 v1.1 ([ENARSI 05](../../../../enarsi/05-route-redistribution/README.md)).

| Item | Value |
|---|---|
| Lab ID | `encor-lab-06-02-single-point-redistribution-seed-metrics` |
| Track / Module | CCNP ENCOR — [06 Route Redistribution](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 75 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9(3)M on all routers (CML reference image; CML-Free uses IOL-XE). 3 nodes — fits CML-Free |
| Exam mapping | Supplementary — ENARSI 300-410 v1.1 — 1.2, 1.4, 1.5 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Redistribute selected connected and static routes with route maps (`match interface`, `match ip address prefix-list`).
- Prove that routes redistributed into EIGRP need a seed metric, while OSPF uses 20 (type E2) by default.
- Set the OSPF external type and metric with a route map and compare E1 and E2 metrics at an internal router.
- Explain the `subnets` keyword on IOS 15.x and what happens without it.
- Summarize external routes on the ASBR with `summary-address` and identify the discard route.

## 2. Scenario

Head office (R1) runs OSPF. A small acquired site (R3) runs named-mode EIGRP. During the integration there is only **one**
boundary router (R2), so no feedback loops are possible yet — this is the right place to learn the mechanics before the
two-boundary design in [Lab 06-01](../encor-lab-06-01-ospf-eigrp-mutual-redistribution/README.md). The requirements:

- Every head-office and acquired-site prefix must be reachable from both sides.
- Of R1's two lab LANs, only 10.0.11.0/24 may be advertised; 10.0.12.0/24 must stay local.
- A partner network (172.16.20.0/24, a static route on R2) must appear in OSPF with a cost that grows with distance (E1).
- The acquired site's four subnets 10.30.0.0–10.30.3.0/24 must appear in OSPF as one /22.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | OSPF internal router (HQ) | IOSv 15.9(3)M | 1 |
| R2 | ASBR — the only redistribution point; owns the partner static route | IOSv 15.9(3)M | 1 |
| R3 | EIGRP internal router (acquired site, named mode) | IOSv 15.9(3)M | 1 |

## 4. Topology

```mermaid
flowchart LR
    subgraph OSPF["OSPF area 0"]
        R1["R1<br/>Lo1 10.0.10.0/24 (OSPF)<br/>Lo11 10.0.11.0/24 (redistributed)<br/>Lo12 10.0.12.0/24 (local only)"]
    end
    R2["R2 — ASBR<br/>static 172.16.20.0/24 → Null0"]
    subgraph EIGRP["EIGRP AS 100 (named ENTERPRISE)"]
        R3["R3<br/>Lo1 10.3.10.0/24<br/>Lo20–23 10.30.0.0–10.30.3.0/24"]
    end
    R1 -- "Gi0/1 — Gi0/1<br/>10.255.12.0/30" --- R2
    R2 -- "Gi0/2 — Gi0/1<br/>10.255.23.0/30" --- R3
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | Router ID (OSPF) |
| R1 | Lo1 | 10.0.10.1/24 | HQ users (OSPF network statement) |
| R1 | Lo11 | 10.0.11.1/24 | Lab LAN A — `redistribute connected` |
| R1 | Lo12 | 10.0.12.1/24 | Lab LAN B — must not be advertised |
| R1 | Gi0/1 | 10.255.12.1/30 | To R2 |
| R2 | Lo0 | 10.0.0.2/32 | Router ID (OSPF) |
| R2 | Gi0/1 | 10.255.12.2/30 | To R1 (OSPF) |
| R2 | Gi0/2 | 10.255.23.1/30 | To R3 (EIGRP) |
| R2 | static | 172.16.20.0/24 → Null0 | Partner placeholder route |
| R3 | Lo0 | 10.0.0.3/32 | Router ID (EIGRP) |
| R3 | Lo1 | 10.3.10.1/24 | Acquired-site users |
| R3 | Lo20–Lo23 | 10.30.0.1/24 … 10.30.3.1/24 | Acquired-site block 10.30.0.0/22 |
| R3 | Gi0/1 | 10.255.23.2/30 | To R2 |

## 6. VLAN Table

Not applicable — routed interfaces only; LANs are simulated with loopbacks.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/final/R3.cfg](configs/final/R3.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Build the two domains without redistribution**

Configure addressing, OSPF process 1 area 0 on R1 (Lo0, Lo1, Gi0/1) and on R2 (Lo0, Gi0/1), and named-mode EIGRP on R2
(Gi0/2) and R3 (all interfaces):

```text
router eigrp ENTERPRISE
 address-family ipv4 unicast autonomous-system 100
  network 10.255.23.0 0.0.0.3
  eigrp router-id 10.0.0.2
```

Record the baseline: R1 `show ip route` has no 10.3.x or 10.30.x prefixes; R3 has no 10.0.x prefixes.

**Task 2 — Redistribute into EIGRP without a seed metric (deliberately wrong)**

```text
R2(config)# router eigrp ENTERPRISE
R2(config-router)# address-family ipv4 unicast autonomous-system 100
R2(config-router-af)# topology base
R2(config-router-af-topology)# redistribute ospf 1
```

On R3 `show ip route eigrp | include EX` — empty. On R2 `show ip eigrp topology 10.0.10.0/24` — the entry is missing or shows
an infinite metric. Write down the rule: OSPF (and any non-EIGRP source except connected/static) enters EIGRP with an
**infinite** seed metric unless you set one.

**Task 3 — Fix the seed metric**

```text
R2(config-router-af-topology)# redistribute ospf 1 metric 1000000 10 255 1 1500
R2(config-router-af-topology)# redistribute static metric 1000000 10 255 1 1500
```

The five values are bandwidth (kbit/s), delay (tens of µs), reliability, load and MTU. R3 now shows `D EX` for 10.0.0.1/32,
10.0.10.0/24, 10.255.12.0/30 (R2's own OSPF link, redistributed because OSPF runs on it) and 172.16.20.0/24.
Note on R3 (`show ip eigrp topology 10.0.10.0/24`) the *External data* block: originating router 10.0.0.2, external protocol
OSPF. If R3 also shows a `D EX 10.30.0.0/22` after Task 7, that is R2's OSPF summary discard route being redistributed;
explain why it is harmless here (R3 has the more specific /24s).

**Task 4 — Redistribute EIGRP into OSPF and observe `subnets`**

First without the keyword:

```text
R2(config)# router ospf 1
R2(config-router)# redistribute eigrp 100
```

IOS 15.9 warns that only classful networks will be redistributed. On R1 `show ip route ospf` — none of the /24 subnets of
10.0.0.0/8 appear. Then replace it:

```text
R2(config-router)# no redistribute eigrp 100
R2(config-router)# redistribute eigrp 100 subnets
```

R1 now has `O E2 … [110/20]` routes for 10.3.10.0/24, 10.30.0.0–3.0/24, 10.0.0.3/32 and 10.255.23.0/30. (IOS XE 16.x and
later add `subnets` automatically; the explicit keyword is harmless there.) Named-mode EIGRP is still referenced by its AS
number: `redistribute eigrp 100`.

**Task 5 — Selective connected redistribution on R1**

```text
route-map CONNECTED-INTO-OSPF permit 10
 match interface Loopback11
router ospf 1
 redistribute connected subnets route-map CONNECTED-INTO-OSPF
```

R2 and R3 must learn 10.0.11.0/24 (E2 on R2, D EX on R3) and **not** 10.0.12.0/24. A route map without a final permit
denies everything that does not match — that is exactly what keeps Lo12 local. R1 is now an ASBR as well
(`show ip ospf | include ASBR`).

**Task 6 — Static route as OSPF E1 with a seed metric of 50**

```text
ip prefix-list PARTNER seq 5 permit 172.16.20.0/24
route-map STATIC-INTO-OSPF permit 10
 match ip address prefix-list PARTNER
 set metric 50
 set metric-type type-1
router ospf 1
 redistribute static subnets route-map STATIC-INTO-OSPF
```

Measure on R1 and fill in the table:

| Prefix | Type on R1 | Metric on R1 | How it is calculated |
|---|---|---|---|
| 172.16.20.0/24 | O E1 | 51 | seed 50 + internal cost to the ASBR (Gi0/1 cost 1 with the default 100 Mb/s reference) |
| 10.3.10.0/24 | O E2 | 20 | seed 20, internal cost ignored (but kept as the forward metric tie-breaker) |

Use `show ip ospf database external 172.16.20.0` to see `Metric Type: 1` and `show ip ospf border-routers` for the cost to
the ASBR 10.0.0.2.

**Task 7 — Summarize the externals on the ASBR**

```text
R2(config)# router ospf 1
R2(config-router)# summary-address 10.30.0.0 255.255.252.0
```

R1 now has a single `O E2 10.30.0.0/22` instead of four /24s. R2 installs a discard route
`O 10.30.0.0/22 is a summary, … Null0` so that traffic for unused addresses in the /22 is dropped instead of looping
towards the default route. `summary-address` only works on the router that originates the Type 5 LSAs (the ASBR);
`area range` would not work here because these are external routes.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip protocols` | R2 | OSPF redistributes eigrp 100 (subnets) and static (route map); EIGRP redistributes ospf 1 and static with a metric |
| `show ip route ospf` | R1 | `O E2 10.3.10.0/24 [110/20]`, `O E2 10.30.0.0/22 [110/20]`, `O E1 172.16.20.0/24 [110/51]`, no 10.30.x /24s |
| `show ip ospf database external 172.16.20.0` | R1 | Metric Type 1, metric 50, advertising router 10.0.0.2 |
| `show ip route eigrp` | R3 | `D EX 10.0.10.0/24`, `D EX 10.0.11.0/24`, `D EX 172.16.20.0/24`; no 10.0.12.0/24 |
| `show ip eigrp topology 10.0.11.0/24` | R3 | External data: originating router 10.0.0.2, external protocol OSPF |
| `show ip route \| include Null0` | R2 | Summary discard route 10.30.0.0/22 to Null0 |
| `show route-map CONNECTED-INTO-OSPF` | R1 | One permit sequence matching only Loopback11; no catch-all permit |
| `ping 10.30.2.1 source 10.0.10.1` | R1 | End-to-end reachability across the redistribution point |

## 10. Expected Output

Representative output:

```text
R1# show ip route ospf
      10.0.0.0/8 is variably subnetted, 12 subnets, 4 masks
O        10.0.0.2/32 [110/2] via 10.255.12.2, 00:12:40, GigabitEthernet0/1
O E2     10.0.0.3/32 [110/20] via 10.255.12.2, 00:09:02, GigabitEthernet0/1
O E2     10.3.10.0/24 [110/20] via 10.255.12.2, 00:09:02, GigabitEthernet0/1
O E2     10.30.0.0/22 [110/20] via 10.255.12.2, 00:01:15, GigabitEthernet0/1
O E2     10.255.23.0/30 [110/20] via 10.255.12.2, 00:09:02, GigabitEthernet0/1
      172.16.0.0/24 is subnetted, 1 subnets
O E1     172.16.20.0 [110/51] via 10.255.12.2, 00:04:30, GigabitEthernet0/1
```

```text
R1# show ip ospf database external 172.16.20.0

            OSPF Router with ID (10.0.0.1) (Process ID 1)

                Type-5 AS External Link States

  LS age: 271
  Options: (No TOS-capability, DC, Upward)
  LS Type: AS External Link
  Link State ID: 172.16.20.0 (External Network Number )
  Advertising Router: 10.0.0.2
  Network Mask: /24
        Metric Type: 1 (Comparable directly to link state metric)
        MTID: 0
        Metric: 50
        Forward Address: 0.0.0.0
        External Route Tag: 0
```

```text
R2# show ip route | include Null0
O        10.30.0.0/22 is a summary, 00:01:15, Null0
S        172.16.20.0 is directly connected, Null0
```

## 11. Troubleshooting Scenarios

**Fault A — Acquired site cannot reach HQ**

- *Break it:* on R2, in the EIGRP topology base, `redistribute ospf 1` without `metric`.
- *Symptoms:* R1 has all the E2 routes (one-way works), R3 has no `D EX` routes; pings from R3 to 10.0.10.1 fail.
- *Diagnose:* `show ip protocols` on R2 (no default metric), `show ip eigrp topology | include 10.0.10` on R2.
- *Root cause:* infinite seed metric into EIGRP.
- *Fix:* add `metric 1000000 10 255 1 1500` or `default-metric 1000000 10 255 1 1500`.

**Fault B — Lab LAN B leaks into the acquired site**

- *Break it:* on R1 `route-map CONNECTED-INTO-OSPF permit 20` (no match clause).
- *Symptoms:* R2 shows `O E2 10.0.12.0/24` and R3 shows `D EX 10.0.12.0/24`.
- *Diagnose:* `show route-map CONNECTED-INTO-OSPF` (sequence 20 matching), `show ip ospf database external` on R2.
- *Fix:* `no route-map CONNECTED-INTO-OSPF permit 20`. A route map with no matching sequence denies — rely on that.

**Fault C — Summary configured on the wrong router**

- *Break it:* move the summary: on R2 `no summary-address 10.30.0.0 255.255.252.0`; on R1 `summary-address 10.30.0.0 255.255.252.0`.
- *Symptoms:* R1 still shows the four /24s; nothing changes in the LSDB.
- *Diagnose:* `show ip ospf database external` — the Type 5 LSAs are originated by 10.0.0.2; `show ip ospf summary-address` on R1.
- *Root cause:* only the ASBR that originates the Type 5 LSAs can summarize them.
- *Fix:* configure the summary on R2 only.

**Fault D — Partner route is E2 again**

- *Break it:* on R2 `route-map STATIC-INTO-OSPF permit 10` → `no set metric-type type-1`.
- *Symptoms:* R1 shows `O E2 172.16.20.0/24 [110/50]`; the metric no longer grows with distance.
- *Fix:* restore `set metric-type type-1`.

## 12. Final Solution

R2 is the single redistribution point: EIGRP → OSPF with `subnets` (E2, metric 20), OSPF and static → EIGRP with an explicit
seed metric, the partner static into OSPF as E1 metric 50 through a prefix-list route map, and an external summary
10.30.0.0/22 with a discard route. R1 redistributes only Loopback11 with `match interface`.
Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg).

## 13. Lessons Learned

| Into | Default seed metric | Must remember |
|---|---|---|
| EIGRP | Infinity (except connected, static and another EIGRP AS) | `metric` or `default-metric` |
| OSPF | 20, type E2 (1 for BGP) | `subnets` on IOS 15.x; `metric-type 1` when distance matters |

- Redistribution takes what is in the RIB for that source **plus** the connected networks the source protocol runs on.
- Route maps make redistribution explicit; an unmatched route is denied.
- External summaries belong on the ASBR (`summary-address`); inter-area summaries on the ABR (`area range`).

> **ملاحظة:** مع نقطة توزيع واحدة لا تحدث حلقات، لذلك هذا المختبر يركز على الآليات: قيمة metric الابتدائية، الفرق بين E1 و E2، وكلمة `subnets`، والتلخيص على الـ ASBR.

## 14. Cleanup and Reset

1. Undo the faults: restore the EIGRP seed metric, remove `route-map CONNECTED-INTO-OSPF permit 20`, keep `summary-address` only on R2, restore `set metric-type type-1`.
2. To remove redistribution only: on R2 `router ospf 1` → `no redistribute eigrp 100`, `no redistribute static`, `no summary-address 10.30.0.0 255.255.252.0`; EIGRP topology base → `no redistribute ospf 1`, `no redistribute static`; on R1 `no redistribute connected`.
3. Full reset: `write erase` and `reload` without saving on R1–R3.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/06-route-redistribution/labs/encor-lab-06-02-single-point-redistribution-seed-metrics --replace`. CML: Stop → Wipe → Delete the lab.
