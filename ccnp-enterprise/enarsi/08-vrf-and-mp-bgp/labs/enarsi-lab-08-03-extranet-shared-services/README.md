# Lab 08-03 — Extranet and Shared-Services MPLS L3VPN: Design and Policy Audit

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-08-03-extranet-shared-services` |
| Track / Module | CCNP ENARSI — [08 VRF and MP-BGP](../../README.md) |
| Level | Advanced (lab.yaml `level`) |
| Difficulty | Expert |
| Estimated time | 180 minutes |
| Platforms | CML, GNS3, EVE-NG (IOSv 15.9(3)M) |
| Requirements | 5 × IOSv (free option: CML-Free with IOL — exactly the 5-node limit) |
| Exam mapping | ENARSI 300-410 v1.1 — 2.2; ENCOR 350-401 v1.2 — 2.2.a |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

**Scope:** Exam — ENARSI 300-410 v1.1 (2.2 Describe MPLS Layer 3 VPN). Route-target design is the part of L3VPN
that decides *who can talk to whom*; this lab treats it as a security design and audits it.

## 1. Objective

- Design an extranet route-target matrix: two tenants share a services VRF without learning each other's routes.
- Use an `import map` to restrict which tenant prefixes a VRF accepts, and explain why imported routes are not
  re-exported to a third VRF.
- Connect two sites of the same customer that reuse one private AS with `as-override`, and read the AS-path evidence.
- Audit a running L3VPN against the design: find leaks (too much imported) and gaps (too little imported).
- Prove isolation with tests that must **fail**, not only tests that must succeed.

## 2. Scenario

A provider sells a "shared services" product: DNS, NTP and patch servers (simulated by 10.99.0.0/24 in VRF SHARED
on PE1). Tenant RED (sites A and B, both private AS 65010) and tenant GREEN (AS 65020) subscribe to it. The
contract says:

1. RED site A ↔ RED site B: full reachability.
2. RED and GREEN user LANs ↔ SHARED: reachability.
3. RED ↔ GREEN: **no** reachability, not even one-way.
4. RED's management LAN 10.10.250.0/24 must **not** be visible in SHARED (the shared servers are multi-tenant).

A junior engineer implemented the service. Customers report that RED site B "sees nothing from site A", GREEN cannot
reach the patch server, and RED site A cannot resolve DNS. Nobody has reported the isolation breach yet — you must
find it.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| PE1 | PE with VRFs RED and SHARED | IOSv 15.9(3)M (CML-Free: IOL) | 1 |
| PE2 | PE with VRFs RED and GREEN | IOSv 15.9(3)M | 1 |
| CE1, CE2 | RED sites A and B (AS 65010) | IOSv 15.9(3)M | 2 |
| CE3 | GREEN (AS 65020) | IOSv 15.9(3)M | 1 |

The PEs are directly connected: LDP still runs and the VPN label is the only label on the wire (PHP removes the
transport label), which is a good moment to look at `show mpls forwarding-table vrf`.

## 4. Topology

```mermaid
flowchart LR
    CE1["CE1 RED-A AS 65010<br/>Lo1 10.10.1.1/24<br/>Lo250 10.10.250.1/24 (mgmt)"]
    PE1["PE1 Lo0 10.0.0.1<br/>VRF RED, VRF SHARED<br/>Lo99 10.99.0.1/24 (SHARED)"]
    PE2["PE2 Lo0 10.0.0.2<br/>VRF RED, VRF GREEN"]
    CE2["CE2 RED-B AS 65010<br/>Lo1 10.10.2.1/24"]
    CE3["CE3 GREEN AS 65020<br/>Lo1 10.20.1.1/24"]
    CE1 -- "Gi0/0 10.255.101.0/30 Gi0/0 (eBGP)" --- PE1
    PE1 -- "Gi0/1 10.255.12.0/30 Gi0/1<br/>OSPF + LDP, VPNv4" --- PE2
    PE2 -- "Gi0/0 10.255.102.0/30 Gi0/0 (eBGP)" --- CE2
    PE2 -- "Gi0/2 10.255.103.0/30 Gi0/0 (eBGP)" --- CE3
```

## 5. IP Addressing Table

| Device | Interface | VRF | IPv4 | Notes |
|---|---|---|---|---|
| PE1 | Lo0 / Gi0/1 | global | 10.0.0.1/32 / 10.255.12.1/30 | VPNv4 source / core |
| PE1 | Gi0/0 | RED | 10.255.101.1/30 | eBGP to CE1 |
| PE1 | Lo99 | SHARED | 10.99.0.1/24 | Shared-services subnet |
| PE2 | Lo0 / Gi0/1 | global | 10.0.0.2/32 / 10.255.12.2/30 | |
| PE2 | Gi0/0 / Gi0/2 | RED / GREEN | 10.255.102.1/30 / 10.255.103.1/30 | eBGP to CE2 / CE3 |
| CE1 | Gi0/0 / Lo1 / Lo250 | — | 10.255.101.2/30 / 10.10.1.1/24 / 10.10.250.1/24 | AS 65010 |
| CE2 | Gi0/0 / Lo1 | — | 10.255.102.2/30 / 10.10.2.1/24 | AS 65010 |
| CE3 | Gi0/0 / Lo1 | — | 10.255.103.2/30 / 10.20.1.1/24 | AS 65020 |

## 6. VLAN Table

Not applicable — PE-CE links are routed interfaces placed in a VRF; there is no 802.1Q segmentation in this lab.

## 7. Configuration Files

| Device | Initial (faulty) | Final |
|---|---|---|
| PE1 | [configs/initial/PE1.cfg](configs/initial/PE1.cfg) | [configs/final/PE1.cfg](configs/final/PE1.cfg) |
| PE2 | [configs/initial/PE2.cfg](configs/initial/PE2.cfg) | [configs/final/PE2.cfg](configs/final/PE2.cfg) |
| CE1 | [configs/initial/CE1.cfg](configs/initial/CE1.cfg) | [configs/final/CE1.cfg](configs/final/CE1.cfg) |
| CE2 | [configs/initial/CE2.cfg](configs/initial/CE2.cfg) | [configs/final/CE2.cfg](configs/final/CE2.cfg) |
| CE3 | [configs/initial/CE3.cfg](configs/initial/CE3.cfg) | [configs/final/CE3.cfg](configs/final/CE3.cfg) |

Metadata: [lab.yaml](lab.yaml). Section 11 is the answer key.

## 8. Implementation Steps

**Task 1 — Design deliverable (before the CLI).** Write the route-target matrix for the four contract rules using
these exports: RED exports 65000:10, GREEN 65000:20, SHARED 65000:99. Fill in:

| VRF (PE) | RD | Export RT | Import RTs | Import filter |
|---|---|---|---|---|
| RED (PE1, PE2) | 65000:10 | ? | ? | — |
| GREEN (PE2) | 65000:20 | ? | ? | — |
| SHARED (PE1) | 65000:99 | ? | ? | which prefixes? |

Check your matrix against these criteria — each must be answered "yes" with a reason:
(a) Does any VRF import both 65000:10 and 65000:20 *and* export to a VRF that imports its export? (It may, because
IOS does not re-export imported routes — explain.) (b) Does RED import 65000:20 or GREEN import 65000:10? (Must be
no.) (c) Can 10.10.250.0/24 enter SHARED? (Must be no — name the mechanism.) Then paste `configs/initial/`.

**Task 2 — Baseline the provider plumbing.**

```text
PE1# show mpls ldp neighbor
PE1# show bgp vpnv4 unicast all summary
PE1# show bgp vpnv4 unicast vrf RED summary
PE2# show bgp vpnv4 unicast vrf GREEN summary
```

**Task 3 — Ticket "RED site B sees nothing from site A" (as-override).**

```text
PE2# show bgp vpnv4 unicast vrf RED 10.10.1.0/24
PE2# show bgp vpnv4 unicast vrf RED neighbors 10.255.102.2 advertised-routes
CE2# show ip bgp
CE2# debug ip bgp updates      ! then on PE2: clear bgp vpnv4 unicast vrf RED 10.255.102.2 soft out
```

PE2 advertises 10.10.1.0/24 with AS path `65000 65010`; CE2 is AS 65010 and rejects it as a loop
(`DENIED due to: AS-PATH contains our own AS`). Configure `neighbor 10.255.102.2 as-override` on PE2 and verify the
path on CE2 becomes `65000 65000`. Explain why `allowas-in 1` on CE2 would also work and why the provider prefers
as-override. `undebug all`.

**Task 4 — Ticket "RED site A cannot reach shared services".** Compare VRF RED on both PEs:

```text
PE1# show ip route vrf RED 10.99.0.0
PE2# show ip route vrf RED 10.99.0.0
PE1# show vrf detail RED | begin Import
```

PE2's RED has the SHARED route, PE1's does not, although SHARED lives on PE1 itself: local import between VRFs on the
same PE follows the same RT rules as remote import. Add `route-target import 65000:99` to RED on PE1.

**Task 5 — Ticket "GREEN cannot reach the patch server".**

```text
CE3# show ip route 10.99.0.0
CE3# ping 10.99.0.1 source Loopback1
PE1# show ip route vrf SHARED
PE1# show route-map RM-SHARED-IMPORT
PE1# show ip prefix-list PL-SHARED-CLIENTS
```

GREEN has a route to 10.99.0.0/24, but SHARED has no route back to 10.20.1.0/24: the import map's prefix list only
permits the RED LANs. Add 10.20.1.0/24, then re-run the ping. Also confirm `show ip route vrf SHARED 10.10.250.0`
returns `% Network not in table` (contract rule 4).

**Task 6 — Isolation audit (no ticket was opened).** For each pair of tenants, test both the routing table and
the data plane:

```text
CE2# show ip route 10.20.1.0
CE2# ping 10.20.1.1 source Loopback1
CE3# show ip route 10.10.2.0
PE2# show vrf detail RED | begin Import
PE2# show bgp vpnv4 unicast vrf RED 10.20.1.0/24
```

CE2 has a route to GREEN's LAN: VRF RED on PE2 imports 65000:20. The ping still fails (GREEN has no return route),
so nobody noticed — but RED can already deliver one-way traffic (for example UDP floods or spoofed-source packets)
into GREEN. Remove the extra import, then repeat every isolation test: they must all fail with *no route*.

**Task 7 — Look at the VPN labels.**

```text
PE1# show bgp vpnv4 unicast vrf RED 10.10.2.0/24 | include label|RT
PE1# show mpls forwarding-table vrf RED
PE1# traceroute vrf RED 10.10.2.1 source 10.255.101.1
```

Record the VPN label PE2 advertised for 10.10.2.0/24 and observe that the traceroute shows a single label: on a
directly connected PE pair the transport label is popped by PHP before it is ever pushed onto the wire.

## 9. Verification

| Test | From | Expected | Contract rule |
|---|---|---|---|
| `ping 10.10.2.1 source Loopback1` | CE1 | Success | 1 |
| `show ip bgp 10.10.1.0` | CE2 | Path `65000 65000` (as-override) | 1 |
| `ping 10.99.0.1 source Loopback1` | CE1, CE2, CE3 | Success | 2 |
| `show ip route vrf SHARED` | PE1 | 10.10.1.0/24, 10.10.2.0/24, 10.20.1.0/24 and the local 10.99.0.0/24 only | 2, 4 |
| `show ip route 10.20.1.0` | CE1, CE2 | `% Network not in table` | 3 |
| `show ip route 10.10.1.0` | CE3 | `% Network not in table` | 3 |
| `show ip route vrf SHARED 10.10.250.0` | PE1 | `% Network not in table` | 4 |
| `show ip route 10.10.250.0` | CE2 | Present (RED-internal) | 1 |
| `show vrf detail RED` | PE2 | Import RTs 65000:10 and 65000:99 only | 3 |

## 10. Expected Output

Representative output after the repair.

```text
PE1# show vrf detail SHARED | begin Export
  Export VPN route-target communities
    RT:65000:99
  Import VPN route-target communities
    RT:65000:10              RT:65000:20
  Import route-map: RM-SHARED-IMPORT
  No global export route-map
  No export route-map
```

```text
PE1# show ip route vrf SHARED

Routing Table: SHARED
      10.0.0.0/8 is variably subnetted, 5 subnets, 2 masks
B        10.10.1.0/24 [20/0] via 10.255.101.2 (RED), 00:03:12
B        10.10.2.0/24 [200/0] via 10.0.0.2, 00:03:12
B        10.20.1.0/24 [200/0] via 10.0.0.2, 00:01:05
C        10.99.0.0/24 is directly connected, Loopback99
L        10.99.0.1/32 is directly connected, Loopback99
```

```text
CE2# show ip bgp
     Network          Next Hop            Metric LocPrf Weight Path
 *>  10.10.1.0/24     10.255.102.1                           0 65000 65000 i
 *>  10.10.2.0/24     0.0.0.0                  0         32768 i
 *>  10.10.250.0/24   10.255.102.1                           0 65000 65000 i
 *>  10.99.0.0/24     10.255.102.1                           0 65000 i
```

Before the fix (Task 3) the debug on CE2 showed:

```text
BGP(0): 10.255.102.1 rcv UPDATE about 10.10.1.0/24 -- DENIED due to: AS-PATH contains our own AS;
```

Isolation breach before the fix (Task 6):

```text
CE2# show ip route 10.20.1.0
Routing entry for 10.20.1.0/24
  Known via "bgp 65010", distance 20, metric 0
  Last update from 10.255.102.1 00:07:44 ago
```

## 11. Troubleshooting Scenarios

Answer key for `configs/initial`.

| # | Device | Fault | Effect | Evidence | Fix |
|---|---|---|---|---|---|
| 1 | PE2 | `as-override` missing for CE2 | RED site B rejects all routes whose path contains 65010 | CE2 debug: AS-PATH contains our own AS; PE2 advertised-routes shows them sent | `neighbor 10.255.102.2 as-override` |
| 2 | PE1 | VRF RED lacks `route-target import 65000:99` | RED site A has no shared services | PE1 `show ip route vrf RED 10.99.0.0` empty, PE2 has it | Add the import RT |
| 3 | PE1 | `PL-SHARED-CLIENTS` lacks 10.20.1.0/24 | GREEN → SHARED one-way only | SHARED VRF lacks 10.20.1.0/24; `show route-map RM-SHARED-IMPORT` | Add seq 30 for 10.20.1.0/24 |
| 4 | PE2 | VRF RED imports 65000:20 | RED learns GREEN's LAN: isolation breach, one-way traffic possible | CE2 has 10.20.1.0/24; `show vrf detail RED` on PE2 | Remove `route-target import 65000:20` |

**Why fault 4 is the most serious.** Faults 1–3 produced tickets because something stopped working. Fault 4 made
the network *more* permissive and no user complained. Always include negative tests (things that must fail) in your
acceptance checklist for any VRF, RT or ACL change.

**Optional drills.**

1. Replace the SHARED import map with `route-target import` only and observe 10.10.250.0/24 appearing in SHARED.
   Which contract rule breaks?
2. Configure `export map` on PE2 GREEN that adds RT 65000:999 (`set extcommunity rt 65000:999 additive`) only to
   10.20.1.0/24, and make SHARED import 65000:999 instead of 65000:20. Compare the two designs.

## 12. Final Solution

RED (RD 65000:10) exports 65000:10 and imports 65000:10 + 65000:99 on both PEs; GREEN (RD 65000:20) exports 65000:20
and imports 65000:20 + 65000:99; SHARED (RD 65000:99) exports 65000:99 and imports 65000:10 + 65000:20 through import
map RM-SHARED-IMPORT, which accepts only the three approved user LANs. Both PEs use `as-override` toward the RED
CEs that share AS 65010. Final configs: [PE1](configs/final/PE1.cfg) · [PE2](configs/final/PE2.cfg) ·
[CE1](configs/final/CE1.cfg) · [CE2](configs/final/CE2.cfg) · [CE3](configs/final/CE3.cfg).

## 13. Lessons Learned

- Route targets are an access-control policy; design them as a matrix and review them like firewall rules.
- Imported routes are not re-exported, so a shared VRF can import from many tenants without bridging them.
- Use import/export maps for prefix-level control inside an RT policy.
- Local VRF-to-VRF import on one PE obeys the same RT rules as remote import.
- Sites reusing a private AS need `as-override` on the PE (or `allowas-in` on the CE); consider site-of-origin to
  prevent loops when a site is multihomed.
- Acceptance tests must include negative tests; leaks rarely generate tickets.

> **ملاحظة:** الـ Route Target سياسة أمنية: اختبر دائماً ما يجب أن يفشل (العزل بين العملاء) وليس فقط ما يجب أن ينجح.

## 14. Cleanup and Reset

Disable debugs (`undebug all`). To repeat the audit, `write erase` + `reload` the five routers and paste
`configs/initial/`; to keep the repaired extranet paste `configs/final/` and run `clear bgp vpnv4 unicast * soft`.
Stop, wipe and delete the CML lab (or delete the GNS3/EVE-NG project) when you are done.
