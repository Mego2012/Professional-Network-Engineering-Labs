# Lab 08-08 — LISP in Production Shape: IPv6 EIDs over IPv4 RLOCs, a Multihomed Site and PxTR Interworking

**Scope:** Exam — ENCOR 350-401 v1.2 (2.3.a LISP)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-08-08-lisp-ipv6-eid-multihoming-pxtr` |
| Track / Module | CCNP ENCOR — [08 Virtualization: VRF, GRE, IPsec, LISP and VXLAN](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | CML, GNS3, EVE-NG |
| Requirements | 5 × Catalyst 8000V 17.9+ (CML-Free reference image or own licensed copy, ~20 GB host RAM); Wireshark (free) |
| Exam mapping | ENCOR 350-401 v1.2 — 2.3.a |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Carry **IPv6 EIDs over an IPv4-only RLOC underlay** (address-family independence of LISP).
- Multihome a site with two RLOCs and control ingress traffic with **priority** (active/standby) and **weight** (load sharing).
- Connect LISP sites to a non-LISP site with a **proxy ITR (PITR)** and **proxy ETR (PETR)**.
- Prove each behaviour from `show lisp` output, statistics and captures.

## 2. Scenario

Following the pilot in Lab 08-07, the retailer wants three more things before
rollout: the new IPv6 store network must work although the WAN is IPv4-only;
the flagship store (site 2) has two WAN links and wants to decide how other sites
send traffic into it; and the old head-office data centre (NONLISP) will not run
LISP for another year but must reach every store.

## 3. Required Devices

| Device | Role | Image | Free option | Qty |
|---|---|---|---|---|
| MSMR | Underlay core + map-server/map-resolver | Catalyst 8000V 17.9+ | CML-Free reference image | 1 |
| XTR1 | Site 1 xTR | Catalyst 8000V 17.9+ | CML-Free reference image | 1 |
| XTR2 | Site 2 xTR, two uplinks, two RLOCs | Catalyst 8000V 17.9+ | CML-Free reference image | 1 |
| PXTR | Proxy ITR / proxy ETR | Catalyst 8000V 17.9+ | CML-Free reference image | 1 |
| NONLISP | Legacy site router | Catalyst 8000V 17.9+ (IOSv also fine) | CML-Free reference image | 1 |

Loopback1 on XTR1, XTR2 and NONLISP stands in for each site LAN so the lab stays within five nodes.

## 4. Topology

```mermaid
flowchart LR
    X1["XTR1<br/>RLOC 10.0.0.11<br/>EID Lo1 10.100.1.1/24<br/>2001:db8:100:1::1/64"] -- "Gi1 — Gi1<br/>10.255.1.0/30" --- MS["MSMR<br/>10.0.0.1 MS/MR"]
    MS -- "Gi2 — Gi1<br/>10.255.2.0/30" --- X2["XTR2<br/>RLOCs 10.0.0.12 / 10.0.0.22<br/>EID Lo1 10.100.2.1/24<br/>2001:db8:100:2::1/64"]
    MS -- "Gi3 — Gi3<br/>10.255.3.0/30" --- X2
    MS -- "Gi4 — Gi1<br/>10.255.4.0/30" --- PX["PXTR<br/>RLOC 10.0.0.4<br/>PITR + PETR"]
    PX -- "Gi2 — Gi1<br/>172.20.0.0/30" --- NL["NONLISP<br/>Lo1 172.20.50.1/24"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | Space |
|---|---|---|---|---|
| MSMR | Lo0 | 10.0.0.1/32 | — | RLOC |
| MSMR | Gi1 / Gi2 / Gi3 / Gi4 | 10.255.1.2 / 10.255.2.2 / 10.255.3.2 / 10.255.4.2 (/30) | — | RLOC |
| XTR1 | Lo0 | 10.0.0.11/32 | — | RLOC |
| XTR1 | Gi1 | 10.255.1.1/30 | — | RLOC |
| XTR1 | Lo1 | 10.100.1.1/24 | 2001:db8:100:1::1/64 | EID |
| XTR2 | Lo0 / Lo2 | 10.0.0.12/32 / 10.0.0.22/32 | — | RLOCs |
| XTR2 | Gi1 / Gi3 | 10.255.2.1/30 / 10.255.3.1/30 | — | RLOC |
| XTR2 | Lo1 | 10.100.2.1/24 | 2001:db8:100:2::1/64 | EID |
| PXTR | Lo0 | 10.0.0.4/32 | — | RLOC |
| PXTR | Gi1 | 10.255.4.1/30 | — | RLOC |
| PXTR | Gi2 | 172.20.0.1/30 | — | Non-LISP |
| NONLISP | Gi1 | 172.20.0.2/30 | — | Non-LISP |
| NONLISP | Lo1 | 172.20.50.1/24 | — | Non-LISP site |

## 6. VLAN Table

Not applicable — routed links only.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| MSMR | [configs/final/MSMR.cfg](configs/final/MSMR.cfg) |
| XTR1 | [configs/final/XTR1.cfg](configs/final/XTR1.cfg) |
| XTR2 | [configs/final/XTR2.cfg](configs/final/XTR2.cfg) |
| PXTR | [configs/final/PXTR.cfg](configs/final/PXTR.cfg) |
| NONLISP | [configs/final/NONLISP.cfg](configs/final/NONLISP.cfg) |

You can start from the Lab 08-07 configs (renaming Gi2 LANs to Loopback1) or from bare routers.

## 8. Implementation Steps

**Task 1 — Underlay and IPv4 LISP baseline.** Configure OSPF area 0 on all RLOC links and
loopbacks (Lo0 on every LISP router, Lo2 on XTR2) and the IPv4 LISP sections from Lab 08-07
on MSMR, XTR1 and XTR2 (Loopback1 = EID). Verify `show lisp site` and
`ping 10.100.2.1 source Loopback1` from XTR1.

**Task 2 — IPv6 EIDs over IPv4 RLOCs.** On XTR1/XTR2 enable `ipv6 unicast-routing`,
add the IPv6 address to Loopback1 and the IPv6 services:

```text
router lisp
 service ipv6
  itr map-resolver 10.0.0.1
  itr
  etr map-server 10.0.0.1 key CHANGE_ME_LAB_ONLY
  etr
 instance-id 100
  service ipv6
   eid-table default
   database-mapping 2001:DB8:100:1::/64 locator-set RLOC     ! :2::/64 on XTR2
```

On MSMR add `service ipv6` → `map-server`, `map-resolver` and the IPv6 `eid-record`s for both
sites. Verify: `show lisp instance-id 100 ipv6 database`, `show lisp site` (four entries),
`ping 2001:DB8:100:2::1 source Loopback1` from XTR1, then
`show lisp instance-id 100 ipv6 map-cache`. Note that `show ipv6 route` on MSMR shows nothing at all:
the core has no IPv6.

Capture on XTR1 Gi1 during the IPv6 ping and record the outer header (IPv4, UDP 4341) and the
inner header (IPv6) — the LISP header in between is identical for both address families.

**Task 3 — Multihoming with weight (load sharing).** XTR2 already has both RLOCs in its
locator set with priority 1 / weight 50 each:

```text
router lisp
 locator-set RLOC
  IPv4-interface Loopback0 priority 1 weight 50
  IPv4-interface Loopback2 priority 1 weight 50
```

On XTR1: `clear lisp instance-id 100 map-cache`, generate several flows
(`ping 10.100.2.1 source Loopback1`, `ping 2001:DB8:100:2::1 source Loopback1`, `telnet 10.100.2.1 /source-interface Loopback1`),
then `show lisp instance-id 100 ipv4 map-cache 10.100.2.0/24` shows both locators 1/50.
On MSMR compare `show interfaces Gi2 | include packets output` and `Gi3` before and after
— the ITR hashes flows over both RLOCs (each loopback is reached via the shortest OSPF path).

**Task 4 — Active/standby with priority.** Make Lo2 a backup (lower value = more preferred):

```text
router lisp
 locator-set RLOC
  IPv4-interface Loopback0 priority 1 weight 100
  IPv4-interface Loopback2 priority 2 weight 100
```

The ETR re-registers; on XTR1 clear the cache, resend traffic and confirm `Pri/Wgt 1/100`
for 10.0.0.12 and `2/100` for 10.0.0.22. Fail the primary: on XTR2 `interface Loopback0` →
`shutdown`. Measure (with `ping 10.100.2.1 source Loopback1 repeat 200`) how long until traffic
uses 10.0.0.22, and check the locator state in the map-cache. If the ITR keeps the stale locator,
`clear lisp instance-id 100 map-cache` and discuss RLOC probing / locator-status bits in your notes.
Restore Lo0 and the 50/50 weights at the end.

**Task 5 — PxTR interworking.** On PXTR:

```text
router lisp
 locator-set PXTR
  IPv4-interface Loopback0 priority 1 weight 100
 service ipv4
  itr map-resolver 10.0.0.1
  proxy-etr
  proxy-itr 10.0.0.4
 instance-id 100
  service ipv4
   eid-table default
   map-cache 10.100.0.0/16 map-request
ip route 172.20.50.0 255.255.255.0 172.20.0.2
```

On XTR1 and XTR2 add `use-petr 10.0.0.4` under `router lisp` → `service ipv4`.
On NONLISP add `ip route 10.100.0.0 255.255.0.0 172.20.0.1` (the only thing the legacy site
must know is "all EIDs are behind the PxTR").

Verify both directions and fill in the table:

| Flow | ITR / encapsulator | ETR / decapsulator | Evidence |
|---|---|---|---|
| XTR1 Lo1 → 172.20.50.1 | XTR1 (negative map-reply → PETR) | PXTR | `show lisp instance-id 100 ipv4 map-cache 172.20.50.1` on XTR1 |
| NONLISP Lo1 → 10.100.2.1 | PXTR (PITR, map-request for 10.100.2.1) | XTR2 | `show lisp instance-id 100 ipv4 map-cache` on PXTR |

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show lisp site` | MSMR | 4 registrations (IPv4 + IPv6 for each site), SITE2 from two RLOCs |
| `show lisp instance-id 100 ipv6 map-cache` | XTR1 | 2001:DB8:100:2::/64 → IPv4 locators |
| `show ipv6 route` | MSMR | Empty — the core is IPv4-only |
| `show lisp instance-id 100 ipv4 map-cache 10.100.2.0/24` | XTR1 | Two locators with the configured priority/weight |
| `show lisp instance-id 100 ipv4 database` | XTR2 | Both locators listed, state up |
| `show lisp instance-id 100 ipv4 map-cache` | PXTR | EID entries learned by map-request (PITR role) |
| `ping 10.100.1.1 source Loopback1` | NONLISP | Legacy site reaches LISP EIDs via PxTR |
| `show lisp instance-id 100 ipv4 statistics` | PXTR | Encapsulation and decapsulation counters increasing |

## 10. Expected Output

Representative output (timers and column layout vary by release):

```text
XTR1# show lisp instance-id 100 ipv4 map-cache 10.100.2.0/24
LISP IPv4 Mapping Cache for LISP 0 EID-table default (IID 100), 4 entries

10.100.2.0/24, uptime: 00:01:12, expires: 23:58:47, via map-reply, complete
  Sources: map-reply
  State: complete, last modified: 00:01:12, map-source: 10.0.0.12
  Active, Packets out: 25(2500 bytes), counters are not accurate (~ 00:00:05 ago)
  Locator    Uptime    State  Pri/Wgt     Encap-IID
  10.0.0.12  00:01:12  up       1/50        -
  10.0.0.22  00:01:12  up       1/50        -
```

```text
XTR1# show lisp instance-id 100 ipv6 map-cache
LISP IPv6 Mapping Cache for LISP 0 EID-table default (IID 100), 2 entries

::/0, uptime: 00:20:31, expires: never, via static-send-map-request
  Negative cache entry, action: send-map-request
2001:DB8:100:2::/64, uptime: 00:00:44, expires: 23:59:15, via map-reply, complete
  Locator    Uptime    State  Pri/Wgt     Encap-IID
  10.0.0.12  00:00:44  up       1/50        -
  10.0.0.22  00:00:44  up       1/50        -
```

```text
XTR1# show lisp instance-id 100 ipv4 map-cache 172.20.50.1
172.20.0.0/16, uptime: 00:00:12, expires: 00:14:47, via map-reply, forward-native
  Encapsulating to proxy ETR
```

The negative map-reply covers the largest prefix that contains no EID (the exact prefix depends on the registered EIDs).

## 11. Troubleshooting Scenarios

**Fault A — IPv6 EID not registered.**

- *Break it:* on MSMR remove `eid-record instance-id 100 2001:DB8:100:2::/64` from SITE2.
- *Symptoms:* IPv4 still works; IPv6 ping XTR1 → site 2 fails; `show lisp site` lacks the IPv6 row.
- *Fix:* the MS only accepts prefixes configured in the site; add the record back.

**Fault B — Priority used the wrong way round.**

- *Break it:* set Lo0 to priority 2 and Lo2 to priority 1 on XTR2.
- *Symptoms:* all ingress traffic arrives via 10.0.0.22 / MSMR Gi3, opposite to the design.
- *Diagnose:* `show lisp instance-id 100 ipv4 database` on XTR2; interface counters on MSMR.
- *Fix:* lower priority value wins in LISP; swap the values.

**Fault C — Legacy site cannot reach the stores.**

- *Break it:* remove `proxy-itr 10.0.0.4` on PXTR.
- *Symptoms:* XTR1 → NONLISP works (PETR still decapsulates), NONLISP → XTR1 fails; PXTR's map-cache stays empty.
- *Fix:* the PITR role must be enabled for traffic entering the LISP domain from non-LISP sites.

## 12. Final Solution

OSPF carries only RLOC prefixes. MSMR serves IPv4 and IPv6 EIDs of SITE1 and SITE2
(instance 100). XTR2 registers both EID prefixes with locators 10.0.0.12 and 10.0.0.22
(priority 1, weight 50/50 in the final configs). PXTR acts as PITR (map-cache 10.100.0.0/16)
and PETR, and the xTRs use it with `use-petr 10.0.0.4`. NONLISP reaches all EIDs with one static route.
Configs: [MSMR](configs/final/MSMR.cfg) · [XTR1](configs/final/XTR1.cfg) · [XTR2](configs/final/XTR2.cfg) ·
[PXTR](configs/final/PXTR.cfg) · [NONLISP](configs/final/NONLISP.cfg).

## 13. Lessons Learned

- LISP is address-family agnostic: IPv6 EIDs can ride an IPv4 RLOC network (and vice versa) with no IPv6 in the core.
- The *destination* site controls how others reach it: priority selects active locators (lower wins), weight shares load among equal-priority locators.
- PITR attracts traffic from non-LISP sites into the LISP domain; PETR carries LISP traffic out to non-LISP sites.
- A negative map-reply tells the ITR "this is not an EID" — with a PETR configured, the ITR encapsulates to it instead of dropping.

> **ملاحظة:** في LISP الموقع الهدف هو الذي يحدّد عبر الأولوية والوزن أي رابط يستخدمه الآخرون للوصول إليه.

## 14. Cleanup and Reset

- Restore XTR2 to priority 1/weight 50 on both locators and `no shutdown` Loopback0 if you left it down.
- To rebuild: `no router lisp` on all LISP routers, `no ipv6 unicast-routing` on the xTRs, remove the static routes on PXTR and NONLISP.
- Keep the lab saved if you continue with Lab 08-09 (same topology); otherwise wipe/delete it in CML, GNS3 or EVE-NG.
