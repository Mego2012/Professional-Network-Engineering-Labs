# Lab 12-05 — Fabric Border as LISP Proxy xTR to a Traditional Campus: Build, Packet Walk and Troubleshooting

**Scope:** Exam — ENCOR 350-401 v1.2 (1.3.a SD-Access control and data plane elements; 1.3.b Traditional campus interoperating with SD-Access; 2.3.a LISP)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-12-05-lisp-border-pxtr-legacy-interworking` |
| Track / Module | CCNP ENCOR — [12 SD-Access](../../README.md) |
| Level | 3 Advanced (lab.yaml `level`) |
| Difficulty | Expert |
| Estimated time | 180 minutes |
| Platforms | CML (Personal), EVE-NG, GNS3 — Cat8000v + IOSv + VPCS |
| Requirements | Catalyst 8000V 17.9+ and IOSv 15.9 (CML reference platforms or your own licensed images), VPCS (free) — 6 nodes, above the CML-Free limit |
| Exam mapping | ENCOR 350-401 v1.2 — 1.3.a, 1.3.b, 2.3.a |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

> **Honest scope statement.** In SD-Access the border node connects the fabric to non-fabric
> networks; with the LISP control plane it registers external prefixes and acts as the default
> exit for unknown destinations. Catalyst 9000 borders do this with VXLAN and Catalyst Center
> templates. Cat8000v supports the original LISP roles that implement the same idea —
> **proxy ETR** (decapsulates fabric traffic towards non-LISP space) and **proxy ITR** (encapsulates
> non-LISP traffic towards EIDs) — over the native LISP data plane. This lab uses those roles.

## 1. Objective

- Extend a co-located control-plane/border node into a LISP proxy ITR/ETR.
- Make fabric edges send traffic for unknown (non-fabric) destinations to the border with `use-petr`.
- Attract traditional-campus traffic to the fabric with an EID aggregate in OSPF, and resolve the
  exact EID location on demand at the proxy ITR.
- Walk a packet in both directions and name the control plane and data plane element involved at each hop.
- Diagnose and fix four independent faults from LISP, routing and registration state.

## 2. Scenario

The fabric site from Labs 12-01/12-02 must now talk to the main building, which runs a traditional
OSPF campus and will not migrate for a year. The border must make the two worlds reachable without
leaking EID host routes into the legacy IGP or legacy routes into the fabric underlay. A contractor
started the work and left four faults; you inherit the initial configurations.

## 3. Required Devices

| Device | Role | Image | Free option | Qty |
|---|---|---|---|---|
| CP-BN1 | MS/MR + border proxy xTR | Cat8000v 17.9+ | CML-Free reference platform | 1 |
| EDGE1, EDGE2 | Edge nodes (xTR) | Cat8000v 17.9+ | CML-Free reference platform | 2 |
| LEGACY | Traditional campus core | IOSv 15.9 | CML-Free reference platform | 1 |
| H1, H2 | Fabric endpoints | VPCS / Alpine | Free | 2 |

## 4. Topology

```mermaid
flowchart TB
    L["LEGACY (non-LISP)<br/>Lo10 10.5.10.1/24"] -- "Gi0/0 10.255.50.1/30 — Gi3 .2<br/>OSPF area 0" --- CP["CP-BN1<br/>RLOC 10.0.0.1<br/>MS/MR + PITR/PETR"]
    CP -- "Gi1 10.255.12.1 — Gi1 10.255.12.0/31<br/>IS-IS" --- E1["EDGE1<br/>RLOC 10.0.0.11"]
    CP -- "Gi2 10.255.12.3 — Gi1 10.255.12.2/31<br/>IS-IS" --- E2["EDGE2<br/>RLOC 10.0.0.12"]
    E1 -- "Gi2 10.0.10.1/24 (EID)" --- H1["H1 10.0.10.10"]
    E2 -- "Gi2 10.0.20.1/24 (EID)" --- H2["H2 10.0.20.10"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Routing domain | Description |
|---|---|---|---|---|
| CP-BN1 | Loopback0 | 10.0.0.1/32 | IS-IS | RLOC, MS/MR, PxTR locator |
| CP-BN1 | Gi1 / Gi2 | 10.255.12.1/31, 10.255.12.3/31 | IS-IS | To EDGE1 / EDGE2 |
| CP-BN1 | Gi3 | 10.255.50.2/30 | OSPF 50 | To LEGACY |
| EDGE1 | Loopback0 / Gi1 / Gi2 | 10.0.0.11/32, 10.255.12.0/31, 10.0.10.1/24 | IS-IS / IS-IS / EID | |
| EDGE2 | Loopback0 / Gi1 / Gi2 | 10.0.0.12/32, 10.255.12.2/31, 10.0.20.1/24 | IS-IS / IS-IS / EID | |
| LEGACY | Loopback0 / Lo10 / Gi0/0 | 10.5.0.1/32, 10.5.10.1/24, 10.255.50.1/30 | OSPF | Legacy core and users |
| H1 / H2 | eth0 | 10.0.10.10/24, 10.0.20.10/24 | — | Fabric endpoints |

EID aggregate advertised to the legacy campus: **10.0.0.0/19** (covers both host pools).

## 6. VLAN Table

Not applicable — every link is routed and EID pools are untagged routed interfaces. In a Catalyst
9000 fabric each pool would be an anycast-gateway SVI on every edge.

## 7. Configuration Files

| Device | Start here (faults) | Solution |
|---|---|---|
| CP-BN1 | [configs/initial/CP-BN1.cfg](configs/initial/CP-BN1.cfg) | [configs/final/CP-BN1.cfg](configs/final/CP-BN1.cfg) |
| EDGE1 | [configs/initial/EDGE1.cfg](configs/initial/EDGE1.cfg) | [configs/final/EDGE1.cfg](configs/final/EDGE1.cfg) |
| EDGE2 | [configs/initial/EDGE2.cfg](configs/initial/EDGE2.cfg) | [configs/final/EDGE2.cfg](configs/final/EDGE2.cfg) |
| LEGACY | [configs/initial/LEGACY.cfg](configs/initial/LEGACY.cfg) | [configs/final/LEGACY.cfg](configs/final/LEGACY.cfg) |

VPCS: `ip 10.0.10.10/24 10.0.10.1` (H1), `ip 10.0.20.10/24 10.0.20.1` (H2).

## 8. Implementation Steps

### Part A — Understand the design before touching anything

**Task 1 — Read the final CP-BN1 config** and write, for each block, the SD-Access function it
implements:

| Block | Function |
|---|---|
| `site FABRIC-SITE` + `map-server` / `map-resolver` | Control-plane node: host tracking database |
| `proxy-etr` | Border decapsulates fabric traffic towards non-fabric destinations |
| `proxy-itr 10.0.0.1` + `map-cache <EID> map-request` | Border encapsulates non-fabric traffic towards EIDs, resolving them on demand |
| `ip route 10.0.0.0/19 Null0` + OSPF redistribution | Border attracts legacy traffic with one aggregate, never host routes |
| `use-petr 10.0.0.1` on edges | Edges send traffic for non-EID destinations to the border |

**Task 2 — Predict both packet walks.** On paper:
(a) H1 → 10.5.10.1: what does EDGE1 do when the Map-Resolver has no mapping? (b) LEGACY Lo10 →
H2: which router encapsulates, which RLOC is the outer destination, who decapsulates?

### Part B — Load the faulty configs and troubleshoot

Load `configs/initial`. Verify the underlay first (`show isis neighbors` on CP-BN1: two UP;
`show ip ospf neighbor` on LEGACY: FULL). Then run the acceptance tests and work each failure to a
root cause. Use only show/debug evidence; do not diff against the final configs.

**Acceptance tests**

```text
H1> ping 10.0.20.10            ! fabric <-> fabric
H1> ping 10.5.10.1             ! fabric -> legacy
H2> ping 10.5.10.1             ! fabric -> legacy
LEGACY# ping 10.0.10.10 source Loopback10
LEGACY# ping 10.0.20.10 source Loopback10
```

**Task 3 — Fault hunt toolkit** (use as needed):

```text
CP-BN1# show lisp site
CP-BN1# show lisp site detail
CP-BN1# show ip lisp instance-id 4099 map-cache
CP-BN1# show ip ospf database external
CP-BN1# show ip prefix-list PL-EID-AGGREGATE
EDGEx#  show ip lisp instance-id 4099 map-cache
EDGEx#  show lisp service ipv4 summary
EDGEx#  show running-config | section router lisp
LEGACY# show ip route 10.0.20.10
CP-BN1# debug lisp control-plane map-request      ! lab only, undebug all afterwards
```

For each fault record: failing test(s), evidence, root cause, fix, re-test. There are four.

**Task 4 — Apply the fixes** you derived, then re-run every acceptance test; all five must pass.

**Task 5 — Prove the packet walk.** With everything working:

1. On EDGE1 `clear ip lisp instance-id 4099 map-cache`, ping 10.5.10.1 from H1, then show the
   map-cache entry for the legacy destination: it is a **negative** entry whose action is to
   forward to the proxy-ETR 10.0.0.1.
2. On CP-BN1 `clear ip lisp instance-id 4099 map-cache`, ping H2 from LEGACY, then show CP-BN1's
   map-cache: 10.0.20.0/24 (or the /24 registration) resolved to RLOC 10.0.0.12.
3. On LEGACY `show ip route 10.0.20.10`: only the /19 aggregate — no host routes, no IS-IS routes.
4. On EDGE1 `show ip route 10.5.10.0`: no route — the underlay never learns legacy prefixes.

## 9. Verification

| Check | Pass criterion |
|---|---|
| `show lisp site` (CP-BN1) | 10.0.10.0/24 and 10.0.20.0/24 registered `yes` |
| `show lisp service ipv4 summary` (EDGE1/EDGE2) | ITR/ETR enabled, proxy-ETR 10.0.0.1 listed for both edges |
| `show ip lisp instance-id 4099 map-cache` (EDGE1, after pinging legacy) | Negative entry covering 10.5.10.0, action forward-native via PETR |
| `show ip lisp instance-id 4099 map-cache` (CP-BN1) | Configured `map-request` entries for both pools, resolved to the correct RLOCs after traffic |
| `show ip route ospf` (LEGACY) | `O E2 10.0.0.0/19` via 10.255.50.2 and nothing more specific in 10.0.0.0/19 |
| Acceptance tests | All five succeed |

## 10. Expected Output

Representative output after the fixes (values vary):

```text
CP-BN1# show lisp site
Site Name      Last      Up     Who Last             Inst     EID Prefix
               Register         Registered           ID
FABRIC-SITE    00:00:22  yes    10.0.0.11:4342       4099     10.0.10.0/24
               00:00:31  yes    10.0.0.12:4342       4099     10.0.20.0/24

EDGE1# show ip lisp instance-id 4099 map-cache
LISP IPv4 Mapping Cache for EID-table default (IID 4099), 3 entries

0.0.0.0/0, uptime: 01:10:22, expires: never, via static-send-map-request
  Negative cache entry, action: send-map-request
10.0.20.0/24, uptime: 00:02:01, expires: 23:57:58, via map-reply, complete
  Locator    Uptime    State  Pri/Wgt  Encap-IID
  10.0.0.12  00:02:01  up      10/10        -
10.4.0.0/14, uptime: 00:00:12, expires: 00:14:47, via map-reply, forward-native
  Encapsulating to proxy ETR

LEGACY# show ip route ospf
      10.0.0.0/8 is variably subnetted, 6 subnets, 4 masks
O E2     10.0.0.0/19 [110/20] via 10.255.50.2, 00:20:11, GigabitEthernet0/0
```

The negative prefix length (10.4.0.0/14 above) is computed by the Map-Server as the largest prefix
that contains the destination and no registered EID; your value may differ.

Fault key (check only after you have written your own analysis):

| # | Failing tests | Evidence | Root cause | Fix |
|---|---|---|---|---|
| F1 | H2 → legacy only | EDGE2 negative entry for 10.5.10.0 with action *drop*/*send-map-request*, no "proxy ETR" in `show lisp service ipv4 summary` | EDGE2 lacks `use-petr 10.0.0.1` | Add `use-petr 10.0.0.1` under `service ipv4` |
| F2 | Legacy → fabric (both) | LEGACY has no 10.0.0.0/19; CP-BN1 has the static but no type-5 LSA; prefix-list hit count 0 | `PL-EID-AGGREGATE` permits 10.0.0.0/16 (exact match), not /19 | `ip prefix-list PL-EID-AGGREGATE seq 5 permit 10.0.0.0/19` |
| F3 | H1 ↔ H2, legacy → H2 | `show lisp site` lacks 10.0.20.0/24; `show lisp site detail` / debug shows EDGE2 registrations rejected (no matching EID record) | Site has no `eid-record` for 10.0.20.0/24 | Add the eid-record with `accept-more-specifics` |
| F4 | Legacy → H2 (after F2/F3) | CP-BN1 map-cache has no entry for 10.0.20.0/24; packets hit the Null0 aggregate | Proxy-ITR missing `map-cache 10.0.20.0/24 map-request` | Add the map-cache entry |

## 11. Troubleshooting Scenarios

The four faults in Part B are the core troubleshooting exercise. Two extra breaks for a second pass:

**Scenario A — legacy prefixes leak into the underlay.** On CP-BN1 add
`router isis UNDERLAY` / `redistribute ospf 50 level-2`. Symptom: EDGE1 now has 10.5.10.0/24 in its
routing table and sends legacy traffic natively, bypassing LISP and any fabric policy. Root cause:
mixing the external routing domain with the underlay. Fix: remove the redistribution — the PETR is
the only path out.

**Scenario B — host routes towards legacy.** Replace the /19 aggregate with
`redistribute lisp`-style host routes (simulate with two /24 statics to Null0). Symptom: works, but
every new pool needs a change on the border and the legacy IGP grows with the fabric. Lesson:
advertise a summary and let the proxy ITR resolve the exact location.

## 12. Final Solution

CP-BN1 is MS/MR, proxy-ETR and proxy-ITR; it advertises one EID aggregate (10.0.0.0/19) into OSPF
towards the traditional campus and resolves fabric EIDs on demand with per-pool `map-request`
entries. Edges register their pools and send unknown destinations to the proxy-ETR with `use-petr`.
Underlay (IS-IS) and legacy (OSPF) routing never exchange prefixes. Configs in
[configs/final](configs/final/CP-BN1.cfg).

## 13. Lessons Learned

- The border is the meeting point of the fabric control plane (LISP) and traditional routing (OSPF/BGP).
- Fabric → outside: negative map-reply + proxy-ETR. Outside → fabric: aggregate attraction + proxy-ITR resolution.
- Keep the underlay free of external prefixes; otherwise traffic bypasses the overlay and its policy.
- A registration is accepted only if the site has a matching EID record — check `show lisp site` first.
- Troubleshoot in layers: underlay adjacency, registration, resolution (map-cache), then forwarding.

> **ملاحظة:** الـ border في هذا المختبر يعمل كـ proxy-ETR لحركة الـ fabric الخارجة وكـ proxy-ITR لحركة الحرم التقليدي الداخلة، ويعلن مساراً مُجمَّعاً واحداً فقط (10.0.0.0/19) إلى OSPF.

## 14. Cleanup and Reset

1. `undebug all` on every router.
2. To repeat the troubleshooting, reload `configs/initial`; otherwise keep `configs/final`.
3. To reuse the routers: `no router lisp`, `no router isis UNDERLAY`, `no router ospf 50`, remove the Null0 static, prefix-list and route-map on CP-BN1.
4. Delete the CML/GNS3/EVE-NG project when finished.
