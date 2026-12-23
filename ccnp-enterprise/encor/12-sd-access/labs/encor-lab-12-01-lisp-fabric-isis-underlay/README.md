# Lab 12-01 — LISP Fabric over an IS-IS Routed Underlay

| Item | Value |
|---|---|
| Lab ID | `encor-lab-12-01-lisp-fabric-isis-underlay` |
| Track / Module | CCNP ENCOR — [12 SD-Access](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level`) |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | CML, EVE-NG, GNS3 (Cat8000v) |
| Requirements | See lab.yaml `requirements`: Cisco Catalyst 8000V 17.9+ (CML reference platform; GNS3/EVE-NG need a legally obtained image) - LISP is in the base feature set; Alpine Linux or VPCS hosts (free) |
| Exam mapping | ENCOR 350-401 v1.2 — Architecture: SD-Access control/data plane; Virtualization: LISP |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

> **Honest scope statement.** A real SD-Access fabric is provisioned by Catalyst Center
> on Catalyst 9000 switches with Cisco ISE, and uses VXLAN-GPO, anycast gateways,
> dynamic host (/32) registration and SGTs. None of that is available with free images.
> This lab builds the parts that *are* reproducible on Cat8000v: the routed IS-IS underlay
> with loopback RLOCs, and a LISP control plane (map-server/map-resolver and two xTRs)
> using the native LISP data plane (UDP 4341) for whole subnets. Section 8, Part C lists
> what needs the Catalyst Center DevNet sandbox or dCloud.

## 1. Objective

- Build a level-2 IS-IS routed underlay with /31 point-to-point links and loopback RLOCs.
- Keep endpoint (EID) subnets out of the underlay IGP — the core design principle of a fabric.
- Configure a LISP map-server/map-resolver (the SD-Access control-plane node role).
- Configure two LISP xTRs (the edge node role) that register their host pools and resolve remote EIDs on demand.
- Read `show lisp site`, the LISP database and the map-cache, and follow the map-request/reply flow.
- Map every device and feature to its SD-Access equivalent.

## 2. Scenario

A university campus plans to move to SD-Access next year. Before the Catalyst Center
appliance arrives, the network team wants engineers to understand how a fabric
separates **identity** (who/what the endpoint is) from **location** (which edge it sits
behind) and why the underlay only needs to know about loopbacks. You build a miniature
fabric: one control-plane/border node, one intermediate node and two edge nodes, each
with a host pool.

## 3. Required Devices

| Device | SD-Access role | Image | Qty |
|---|---|---|---|
| CP-BN1 | Control-plane node (LISP MS/MR); border position | Cat8000v 17.9+ | 1 |
| INT1 | Intermediate node (underlay only) | Cat8000v 17.9+ (IOSv works too, IS-IS only) | 1 |
| EDGE1, EDGE2 | Edge nodes (LISP xTR) | Cat8000v 17.9+ | 2 |
| H1, H2 | Endpoints | Alpine Linux or VPCS | 2 |

## 4. Topology

```mermaid
flowchart TB
    CP["CP-BN1<br/>Lo0 10.0.0.1<br/>LISP MS/MR"] -- "Gi1 10.255.12.4/31 — Gi3 .5" --- INT1["INT1<br/>Lo0 10.0.0.2<br/>intermediate"]
    INT1 -- "Gi1 .1 — Gi1 10.255.12.0/31" --- E1["EDGE1<br/>RLOC 10.0.0.11<br/>xTR"]
    INT1 -- "Gi2 .3 — Gi1 10.255.12.2/31" --- E2["EDGE2<br/>RLOC 10.0.0.12<br/>xTR"]
    E1 -- "Gi2 10.0.10.1/24 (EID)" --- H1["H1 10.0.10.10"]
    E2 -- "Gi2 10.0.20.1/24 (EID)" --- H2["H2 10.0.20.10"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | In IS-IS? | Description |
|---|---|---|---|---|
| CP-BN1 | Loopback0 | 10.0.0.1/32 | yes (passive) | RLOC, MS/MR address |
| CP-BN1 | Gi1 | 10.255.12.4/31 | yes | to INT1 Gi3 |
| INT1 | Loopback0 | 10.0.0.2/32 | yes (passive) | Router ID |
| INT1 | Gi1 / Gi2 / Gi3 | 10.255.12.1/31, 10.255.12.3/31, 10.255.12.5/31 | yes | to EDGE1, EDGE2, CP-BN1 |
| EDGE1 | Loopback0 | 10.0.0.11/32 | yes (passive) | RLOC |
| EDGE1 | Gi1 | 10.255.12.0/31 | yes | to INT1 Gi1 |
| EDGE1 | Gi2 | 10.0.10.1/24 | **no** | EID host pool gateway |
| EDGE2 | Loopback0 | 10.0.0.12/32 | yes (passive) | RLOC |
| EDGE2 | Gi1 | 10.255.12.2/31 | yes | to INT1 Gi2 |
| EDGE2 | Gi2 | 10.0.20.1/24 | **no** | EID host pool gateway |
| H1 | eth0 | 10.0.10.10/24, gw 10.0.10.1 | — | endpoint |
| H2 | eth0 | 10.0.20.10/24, gw 10.0.20.1 | — | endpoint |

IS-IS NETs encode the loopback: 10.0.0.11 → `0100.0000.0011`, area `49.0001`.

## 6. VLAN Table

Not applicable — the underlay is fully routed and each host pool is an untagged routed
interface. In SD-Access each host pool would be an SVI on every edge (anycast gateway)
mapped to an L2 VNI and a VN (VRF).

## 7. Configuration Files

| Device | Final solution |
|---|---|
| CP-BN1 | [configs/final/CP-BN1.cfg](configs/final/CP-BN1.cfg) |
| INT1 | [configs/final/INT1.cfg](configs/final/INT1.cfg) |
| EDGE1 | [configs/final/EDGE1.cfg](configs/final/EDGE1.cfg) |
| EDGE2 | [configs/final/EDGE2.cfg](configs/final/EDGE2.cfg) |

Topology metadata: [lab.yaml](lab.yaml).

## 8. Implementation Steps

### Part A — Underlay

**Task 1 — Loopbacks and point-to-point links.** Address every interface. /31 links
(RFC 3021) are what LAN Automation uses: no wasted addresses, no broadcast.

**Task 2 — IS-IS level 2.**

```text
router isis UNDERLAY
 net 49.0001.0100.0000.0011.00
 is-type level-2-only
 metric-style wide
 log-adjacency-changes
 passive-interface Loopback0
interface GigabitEthernet1
 ip router isis UNDERLAY
 isis network point-to-point
```

`isis network point-to-point` removes DIS election and pseudonode LSPs on links that only
ever have two routers. `metric-style wide` is required for metrics above 63 and for TE
extensions. Do **not** enable IS-IS on Gi2 of the edges.

**Task 3 — Verify RLOC reachability** before touching LISP:
`ping 10.0.0.12 source Loopback0` from EDGE1 must succeed.

### Part B — LISP overlay

**Task 4 — Control-plane node (MS/MR) on CP-BN1.**

```text
router lisp
 site FABRIC-SITE
  authentication-key CHANGE_ME_LAB_ONLY
  eid-record instance-id 4099 10.0.10.0/24 accept-more-specifics
  eid-record instance-id 4099 10.0.20.0/24 accept-more-specifics
  exit-site
 service ipv4
  map-server
  map-resolver
  exit-service-ipv4
```

A *site* is the MS's list of what it will accept registrations for and with which key.
`accept-more-specifics` allows /32 host registrations inside the pool, which is what
SD-Access edges actually register.

**Task 5 — Edge nodes (xTR).**

```text
router lisp
 locator-set RLOC
  IPv4-interface Loopback0 priority 10 weight 10
  exit-locator-set
 service ipv4
  itr map-resolver 10.0.0.1
  etr map-server 10.0.0.1 key CHANGE_ME_LAB_ONLY
  etr
  itr
  exit-service-ipv4
 instance-id 4099
  service ipv4
   eid-table default
   database-mapping 10.0.10.0/24 locator-set RLOC
   exit-service-ipv4
```

The **locator-set** says which RLOC(s) to advertise; the **database-mapping** says which
EIDs live behind them; **instance-id 4099** is the segment ID (in SD-Access it maps to a
VN/VRF — Catalyst Center starts L3 instance IDs at 4097+). `eid-table default` binds the
instance to the global routing table. On EDGE2 use `10.0.20.0/24`.

> Older IOS / IOS-XE 3.x used a flat syntax (`database-mapping 10.0.10.0/24 10.0.0.11 priority 10 weight 10`,
> `ipv4 itr map-resolver 10.0.0.1`, `ipv4 etr map-server 10.0.0.1 key ...`). Recent IOS-XE
> displays the hierarchical form; if your image rejects a command, check its LISP
> configuration guide.

**Task 6 — Test.** From H1 `ping 10.0.20.10`. The first packets may be lost while
EDGE1 sends a map-request and installs the map-cache entry; subsequent packets are
LISP-encapsulated to RLOC 10.0.0.12.

**Task 7 — Capture.** Run a packet capture on INT1 Gi1 (emulator capture or
`monitor capture`) and identify: UDP 4342 (LISP control: map-register, map-request,
map-reply) and UDP 4341 (LISP data, outer IP 10.0.0.11 → 10.0.0.12, inner 10.0.10.10 → 10.0.20.10).
INT1 forwards the outer packet without any knowledge of 10.0.10.0/24 — exactly the
intermediate-node behaviour.

### Part C — what requires Catalyst Center (DevNet sandbox / dCloud)

| SD-Access feature | Why it is not in this lab |
|---|---|
| VXLAN-GPO data plane with SGT in the header | Catalyst 9000 hardware/IOS-XE fabric feature set, provisioned by Catalyst Center |
| Anycast gateway, same subnet on every edge, /32 dynamic-EID host tracking | Needs fabric-capable switches and device-tracking integration |
| SGT assignment and SGACL enforcement | Needs Cisco ISE |
| Border hand-off with VRF-lite + BGP to fusion, LAN Automation, fabric wireless | Catalyst Center workflows |

Use the Catalyst Center always-on/reservable DevNet sandbox to explore the Design →
Policy → Provision → Assurance workflow and to read the configuration it generates.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show isis neighbors` | all | Every p2p adjacency UP, type L2 |
| `show ip route isis` | EDGE1 | Loopbacks /32 of all nodes present; **no** 10.0.20.0/24 route |
| `show lisp site` | CP-BN1 | Both prefixes registered, with the registering RLOC |
| `show lisp instance-id 4099 ipv4 database` | EDGE1 | Local EID 10.0.10.0/24 bound to locator 10.0.0.11 |
| `show lisp instance-id 4099 ipv4 map-cache` | EDGE1 | After the ping: 10.0.20.0/24 → 10.0.0.12 |
| `show lisp session` | EDGE1 | Session to the MS 10.0.0.1 Up |
| `traceroute 10.0.20.10` | H1 | Shows only the edges as hops — the underlay is hidden by encapsulation |

## 10. Expected Output

Representative output (exact formatting varies by IOS-XE release):

```text
EDGE1# show isis neighbors
Tag UNDERLAY:
System Id       Type Interface     IP Address      State Holdtime Circuit Id
INT1            L2   Gi1           10.255.12.1     UP    27       00
```

```text
EDGE1# show ip route isis | include /32
i L2     10.0.0.1/32 [115/20] via 10.255.12.1, 00:10:02, GigabitEthernet1
i L2     10.0.0.2/32 [115/10] via 10.255.12.1, 00:10:02, GigabitEthernet1
i L2     10.0.0.12/32 [115/20] via 10.255.12.1, 00:10:02, GigabitEthernet1
```

```text
CP-BN1# show lisp site
LISP Site Registration Information
* = Some locators are down or unreachable
Site Name      Last      Up     Who Last             Inst     EID Prefix
               Register         Registered           ID
FABRIC-SITE    00:00:41  yes#   10.0.0.11:4342       4099     10.0.10.0/24
               00:00:37  yes#   10.0.0.12:4342       4099     10.0.20.0/24
```

```text
EDGE1# show lisp instance-id 4099 ipv4 map-cache
LISP IPv4 Mapping Cache for LISP 0 EID-table default (IID 4099), 2 entries

0.0.0.0/0, uptime: 00:12:10, expires: never, via static-send-map-request
  Negative cache entry, action: send-map-request
10.0.20.0/24, uptime: 00:00:15, expires: 23:59:44, via map-reply, complete
  Locator    Uptime    State  Pri/Wgt     Encap-IID
  10.0.0.12  00:00:15  up      10/10        -
```

## 11. Troubleshooting Scenarios

**Fault A — EID subnet leaked into the underlay**

- *Break it:* on EDGE2 `interface Gi2` → `ip router isis UNDERLAY`.
- *Symptoms:* H1 ↔ H2 still works, but `show ip route 10.0.20.0` on EDGE1 now shows an IS-IS route and the map-cache entry ages out without being refreshed; captures show **native** (unencapsulated) packets crossing INT1.
- *Diagnose:* `show ip route isis`, `show lisp instance-id 4099 ipv4 map-cache`, packet capture.
- *Root cause:* the ITR only uses LISP when the RIB has no better route; leaking EIDs turns the fabric back into a flat routed network and the underlay must carry every host prefix.
- *Fix:* `no ip router isis UNDERLAY` on EDGE2 Gi2.

**Fault B — Registration rejected (key mismatch)**

- *Break it:* on EDGE2 change the key to a different value in `etr map-server 10.0.0.1 key ...`.
- *Symptoms:* `show lisp site` on CP-BN1 shows 10.0.20.0/24 with *Up = no*; H1 → H2 fails (EDGE1 receives a negative map-reply or none).
- *Diagnose:* `show lisp site detail` (last registration error), `debug lisp control-plane map-server-registration` on CP-BN1 (lab only).
- *Root cause:* map-registers are authenticated with HMAC; a mismatched key causes the MS to drop them.
- *Fix:* configure the same key as the site's `authentication-key` (CHANGE_ME_LAB_ONLY in the lab).

**Fault C — EID outside the site's accepted prefixes**

- *Break it:* on EDGE2 change the database-mapping to `10.0.21.0/24` (and readdress Gi2).
- *Symptoms:* EDGE2 registers but the MS ignores the prefix; `show lisp site` does not list it.
- *Root cause:* the MS accepts only EID records configured under the site.
- *Fix:* align `eid-record` on the MS and the database-mapping on the ETR.

**Fault D — RLOC not reachable**

- *Break it:* on EDGE2 under `router isis UNDERLAY` → `no passive-interface Loopback0` and on Loopback0 `no ip router isis UNDERLAY`.
- *Symptoms:* EDGE1's map-cache shows 10.0.20.0/24 with locator 10.0.0.12 state *down* or traffic is black-holed.
- *Diagnose:* `show ip route 10.0.0.12` on EDGE1 (missing), `show lisp instance-id 4099 ipv4 map-cache detail`.
- *Fix:* re-advertise Loopback0. The underlay's only job is RLOC reachability — never break it.

## 12. Final Solution

IS-IS level 2 connects four routers over /31 links and advertises only loopbacks. CP-BN1
is the LISP map-server/map-resolver for site FABRIC-SITE (instance 4099). EDGE1 and EDGE2
are xTRs that register 10.0.10.0/24 and 10.0.20.0/24 with RLOCs 10.0.0.11 and 10.0.0.12
and resolve each other on demand. Configs: [CP-BN1](configs/final/CP-BN1.cfg) ·
[INT1](configs/final/INT1.cfg) · [EDGE1](configs/final/EDGE1.cfg) · [EDGE2](configs/final/EDGE2.cfg).

## 13. Lessons Learned

- A fabric underlay should carry only RLOCs; endpoint prefixes live in the LISP mapping system.
- The control-plane node is a *database*, not a forwarding hop; data never transits it unless it is also a border.
- On-demand resolution means the first packet to a new destination can be delayed or lost; SD-Access mitigates this with proxy replies and the border as a default forwarder.
- The native LISP data plane cannot carry SGTs — the reason SD-Access uses VXLAN-GPO.
- Be explicit about which fabric features need Catalyst Center, Catalyst 9000 and ISE.

> **ملاحظة:** الـ underlay يعرف عناوين الـ Loopback فقط (RLOC)؛ شبكات المستخدمين (EID) تُسجَّل في الـ Map-Server ولا تدخل IS-IS أبداً.

## 14. Cleanup and Reset

1. Delete the GNS3/CML project, or remove `router lisp` from all four routers (`no router lisp`) and then `no router isis UNDERLAY`.
2. Clear any remaining map-cache with `clear ip lisp instance-id 4099 map-cache` if you keep the routers for another lab.
3. Restore `configs/final` if a troubleshooting scenario left a wrong key or EID record behind.
