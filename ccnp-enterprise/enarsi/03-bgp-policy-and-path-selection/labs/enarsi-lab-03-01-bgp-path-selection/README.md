# Lab 03-01 — BGP Path Selection for a Dual-Homed Enterprise

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-03-01-bgp-path-selection` |
| Track / Module | CCNP ENARSI — [03 BGP Policy and Path Selection](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | GNS3, EVE-NG, CML (IOSv 15.9(3)M) |
| Requirements | IOSv 15.9(3)M (CML reference image; CML-Free uses IOL-XE). 4 nodes — fits CML-Free |
| Exam mapping | ENARSI 300-410 v1.1 — 1.11.b, 1.11.c, 1.11.e, 1.2 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

**Scope:** Exam — ENARSI 300-410 v1.1 (1.11 BGP)

## 1. Objective

- Build iBGP between loopbacks over OSPF with `update-source` and `next-hop-self`.
- Steer **outbound** traffic: local preference 200 for ISP-A (AS-wide) and weight on CE2 only for a partner prefix.
- Steer **inbound** traffic: MED to choose between the two ISP-A links per /25, AS-path prepend and a provider community to make ISP-B a backup.
- Prevent the enterprise from becoming a transit AS.
- Read `show ip bgp` path details and explain every best-path decision.

## 2. Scenario

AS 65001 owns 192.0.2.0/24 (documentation range standing in for a provider-independent
block). Its two border routers are both connected to ISP-A (AS 64500); CE2 also has a
cheaper backup circuit to ISP-B (AS 64501). Requirements:

| # | Requirement | Mechanism |
|---|---|---|
| R1 | All outbound Internet traffic exits via ISP-A | Local preference 200 on ISP-A routes |
| R2 | CE2 sends traffic for the partner network 198.51.100.128/25 straight to ISP-B; CE1 is unaffected | Weight 500 on CE2 only |
| R3 | Inbound traffic for 192.0.2.0/25 arrives on CE1, for 192.0.2.128/25 on CE2 | MED towards ISP-A (lower wins) |
| R4 | ISP-B carries inbound traffic only if both ISP-A links fail | Prepend ×3 + community 64501:70 (ISP-B sets local preference 70) |
| R5 | AS 65001 never transits ISP traffic | Outbound route-maps permit only 192.0.2.0/24 and its /25s |

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| CE1, CE2 | Enterprise border routers, AS 65001 | IOSv 15.9(3)M | 2 |
| ISPA | Primary provider, AS 64500 | IOSv 15.9(3)M | 1 |
| ISPB | Backup provider, AS 64501 | IOSv 15.9(3)M | 1 |

Optional: attach a VPCS host to each CE LAN for end-to-end traceroutes.

## 4. Topology

```mermaid
flowchart TB
    subgraph AS65001["AS 65001 — OSPF area 0 + iBGP Lo0-Lo0"]
        CE1["CE1<br/>Lo0 10.0.0.1<br/>LAN 192.0.2.0/25"] -- "Gi0/1 10.255.12.0/30 Gi0/2" --- CE2["CE2<br/>Lo0 10.0.0.2<br/>LAN 192.0.2.128/25"]
    end
    CE1 -- "Gi0/0 203.0.113.0/30 Gi0/0" --- ISPA["ISPA AS 64500<br/>Lo1 198.51.100.0/25"]
    CE2 -- "Gi0/0 203.0.113.4/30 Gi0/1" --- ISPA
    CE2 -- "Gi0/1 203.0.113.8/30 Gi0/0" --- ISPB["ISPB AS 64501<br/>Lo1 198.51.100.128/25"]
    ISPA -- "Gi0/2 203.0.113.12/30 Gi0/2" --- ISPB
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| CE1 | Lo0 | 10.0.0.1/32 | Router ID, iBGP source |
| CE1 | Gi0/0 | 203.0.113.2/30 | To ISPA |
| CE1 | Gi0/1 | 10.255.12.1/30 | To CE2 |
| CE1 | Gi0/2 | 192.0.2.1/25 | LAN low half |
| CE2 | Lo0 | 10.0.0.2/32 | Router ID, iBGP source |
| CE2 | Gi0/0 | 203.0.113.6/30 | To ISPA |
| CE2 | Gi0/1 | 203.0.113.10/30 | To ISPB |
| CE2 | Gi0/2 | 10.255.12.2/30 | To CE1 |
| CE2 | Gi0/3 | 192.0.2.129/25 | LAN high half |
| ISPA | Gi0/0 / Gi0/1 / Gi0/2 | 203.0.113.1 / .5 / .13 (/30) | CE1 / CE2 / ISPB |
| ISPA | Lo1 | 198.51.100.1/25 | "Internet content" |
| ISPB | Gi0/0 / Gi0/2 | 203.0.113.9 / .14 (/30) | CE2 / ISPA |
| ISPB | Lo1 | 198.51.100.129/25 | Partner network |

| BGP prefix | Originated by | Advertised to |
|---|---|---|
| 192.0.2.0/24 | CE1, CE2 (Null0 anchor) | ISPA (MED 100), ISPB (prepend + community) |
| 192.0.2.0/25 | CE1, CE2 (connected via OSPF) | ISPA only (MED 50 from CE1, 150 from CE2) |
| 192.0.2.128/25 | CE1, CE2 | ISPA only (MED 150 from CE1, 50 from CE2) |

## 6. VLAN Table

Not applicable — all links are routed interfaces; no VLANs are used.

## 7. Configuration Files

| Device | Final |
|---|---|
| CE1 | [configs/final/CE1.cfg](configs/final/CE1.cfg) |
| CE2 | [configs/final/CE2.cfg](configs/final/CE2.cfg) |
| ISPA | [configs/final/ISPA.cfg](configs/final/ISPA.cfg) |
| ISPB | [configs/final/ISPB.cfg](configs/final/ISPB.cfg) |

This is a build lab; the faults in section 11 are introduced by hand. Metadata: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Addressing and IGP.** Configure interfaces and OSPF area 0 on CE1/CE2
(loopbacks, the internal link and LANs; LANs passive). Verify `ping 10.0.0.2 source Lo0` from CE1.

**Task 2 — Provider routers.** Configure ISPA and ISPB with their loopbacks and
eBGP to each other. ISPA filters customer routes with prefix-list CUST-65001
(`192.0.2.0/24 le 25`); ISPB implements its documented community policy
(`64501:70` → local preference 70).

**Task 3 — iBGP.**

```text
router bgp 65001
 neighbor 10.0.0.2 remote-as 65001
 neighbor 10.0.0.2 update-source Loopback0
 address-family ipv4
  neighbor 10.0.0.2 activate
  neighbor 10.0.0.2 next-hop-self
  neighbor 10.0.0.2 send-community
```

**Task 4 — Originate prefixes.** On both CEs: `ip route 192.0.2.0 255.255.255.0 Null0`
and `network` statements for the /24 and both /25s (the /25s are in the RIB via
connected or OSPF). `network` requires an exact RIB match.

**Task 5 — Outbound policy (R1, R2).** `route-map ISPA-IN` sets local preference 200 on
both CEs. On CE2, `route-map ISPB-IN` sets weight 500 for 198.51.100.128/25 only and
permits everything else unchanged (seq 20 with no match).

**Task 6 — Inbound policy (R3, R4, R5).** `route-map ISPA-OUT` sets MED per /25
(opposite values on CE1 and CE2). `route-map ISPB-OUT` on CE2 permits only the /24,
prepends `65001 65001 65001` and sets community 64501:70; enable
`neighbor 203.0.113.9 send-community`. Because each outbound route-map permits only
our prefixes, the implicit deny blocks transit (R5).

**Task 7 — Apply.** After every policy change run `clear ip bgp * soft` (route refresh) and re-verify.

## 9. Verification

| Command | Device | Proves |
|---|---|---|
| `show ip bgp summary` | all | All sessions Established (CE1: 2, CE2: 3, ISPA: 3, ISPB: 2) |
| `show ip bgp 198.51.100.0/25` | CE1, CE2 | Best path via ISPA, LocPrf 200 (R1) |
| `show ip bgp 198.51.100.128/25` | CE2 | Best via ISPB with weight 500 although LocPrf 100 (R2) |
| `show ip bgp 198.51.100.128/25` | CE1 | Best via ISPA (LocPrf 200) — weight did not propagate (R2) |
| `show ip bgp 192.0.2.0/25` | ISPA | Two paths from AS 65001; best via 203.0.113.2 with MED 50 (R3) |
| `show ip bgp 192.0.2.0/24` | ISPB | Direct path has LocPrf 70, community 64501:70, AS path `65001 65001 65001 65001`; best via ISPA (R4) |
| `show ip bgp neighbors 203.0.113.9 advertised-routes` | CE2 | Only 192.0.2.0/24 (R5) |
| `traceroute 192.0.2.129 source Lo1` | ISPB | Path ISPB → ISPA → CE2 |

## 10. Expected Output

```text
CE2# show ip bgp 198.51.100.128/25
BGP routing table entry for 198.51.100.128/25, version 14
Paths: (3 available, best #1, table default)
  Advertised to update-groups:
     2          3
  Refresh Epoch 1
  64501
    203.0.113.9 from 203.0.113.9 (198.51.100.129)
      Origin IGP, metric 0, localpref 100, weight 500, valid, external, best
  Refresh Epoch 1
  64500 64501
    203.0.113.5 from 203.0.113.5 (198.51.100.1)
      Origin IGP, localpref 200, valid, external
  Refresh Epoch 1
  64500 64501
    10.0.0.1 (metric 2) from 10.0.0.1 (10.0.0.1)
      Origin IGP, metric 0, localpref 200, valid, internal
```

```text
ISPA# show ip bgp 192.0.2.0/25
BGP routing table entry for 192.0.2.0/25, version 22
Paths: (2 available, best #2, table default)
  65001
    203.0.113.6 from 203.0.113.6 (10.0.0.2)
      Origin IGP, metric 150, localpref 100, valid, external
  65001
    203.0.113.2 from 203.0.113.2 (10.0.0.1)
      Origin IGP, metric 50, localpref 100, valid, external, best
```

```text
ISPB# show ip bgp 192.0.2.0/24
BGP routing table entry for 192.0.2.0/24, version 9
Paths: (2 available, best #1, table default)
  64500 65001
    203.0.113.13 from 203.0.113.13 (198.51.100.1)
      Origin IGP, metric 0, localpref 100, valid, external, best
  65001 65001 65001 65001
    203.0.113.10 from 203.0.113.10 (10.0.0.2)
      Origin IGP, metric 0, localpref 70, valid, external
      Community: 64501:70
```

The `Community: 64501:70` display relies on `ip bgp-community new-format`, which is set in global configuration on CE1, CE2 and ISPB (without it IOS prints the 32-bit value 4227137606).

Note on CE2 for 198.51.100.0/25: the direct ISPA path wins over CE1's iBGP path
(both LocPrf 200, same AS-path length) at step 7, *eBGP over iBGP*.

## 11. Troubleshooting Scenarios

Introduce each fault on the final configuration, observe, then revert.

| # | Break it | Symptom | Command → evidence | Root cause | Fix |
|---|---|---|---|---|---|
| A | CE2: `no neighbor 10.0.0.1 update-source Loopback0` | iBGP down | `show ip bgp summary` → `10.0.0.1 ... Active`; CE1 `debug ip bgp` shows connection from 10.255.12.2 refused (`No such neighbor`) | TCP source 10.255.12.2 does not match CE1's neighbor 10.0.0.2 | Restore `update-source Loopback0` |
| B | CE1: `no neighbor 10.0.0.2 next-hop-self`, then on CE2 shut Gi0/0 | CE2 has CE1's paths but none is best | `show ip bgp 198.51.100.0/25` → `203.0.113.1 (inaccessible)` | iBGP keeps the eBGP next hop 203.0.113.1, not in OSPF | `next-hop-self` (or advertise the link into OSPF) |
| C | CE1: apply `route-map ISPA-IN out` instead of `in` | Outbound traffic from CE1 LAN leaves via CE2 sometimes, LocPrf 100 on CE1 | `show ip bgp` → LocPrf blank/100 for ISPA paths; `show ip bgp neighbors 203.0.113.1 \| i route-map` shows outbound | Wrong direction (local preference has no meaning on eBGP outbound anyway) | Apply `in`, `clear ip bgp 203.0.113.1 soft in` |
| D | CE2: `no neighbor 203.0.113.9 send-community` | Under an ISP-A failure ISPB is still fine, but in steady state ISPB shows LocPrf 100 for the direct path | ISPB `show ip bgp 192.0.2.0/24` → no `Community:` line, LocPrf 100 | Communities stripped by default | Re-add `send-community`, soft clear out |
| E | CE2: `route-map ISPA-OUT` MED values copied from CE1 | Inbound traffic for 192.0.2.128/25 enters via CE1 and crosses the internal link | ISPA `show ip bgp 192.0.2.128/25` → best via 203.0.113.2 MED 50 | Inverted MED policy | Restore CE2 MEDs (LOW 150, HIGH 50) |
| F | CE2: remove `route-map ISPB-OUT out` | AS 65001 advertises ISPA routes to ISPB — transit! | CE2 `show ip bgp neighbors 203.0.113.9 advertised-routes` → 198.51.100.0/25 listed | No outbound filter | Reapply route-map, or add `neighbor ... filter-list` with `ip as-path access-list 1 permit ^$` |
| G | ISPA: `neighbor 203.0.113.2 password` changed on one side only (lab exercise; keep placeholder text, add a suffix) | CE1 session down | `%TCP-6-BADAUTH: Invalid MD5 digest from 203.0.113.1` | TCP MD5 mismatch | Match passwords |

**Why weight cannot meet requirement R1.** Try setting weight 200 on CE1 for ISPA
routes instead of local preference: CE1 complies, but CE2 still picks its own
direct ISPA path or, for the partner prefix, its ISPB path — weight is never sent to
iBGP peers. Local preference is the AS-wide tool.

**Why MED is useless toward ISPB.** ISPB compares the direct path (AS 65001) with
the path via ISPA (AS 64500): different neighbor ASes, so MED is skipped. Prepend
and the community are the right tools.

## 12. Final Solution

CE1 and CE2 run OSPF area 0 for loopback reachability, iBGP between loopbacks with
next-hop-self, local preference 200 on ISP-A routes, MED steering per /25 toward
ISP-A, and CE2 adds weight 500 for the partner prefix plus a prepended,
community-tagged /24 toward ISP-B. Outbound route-maps permit only enterprise
prefixes. Configs: [CE1](configs/final/CE1.cfg) · [CE2](configs/final/CE2.cfg) ·
[ISPA](configs/final/ISPA.cfg) · [ISPB](configs/final/ISPB.cfg).

## 13. Lessons Learned

- Outbound traffic is controlled by what you *accept* (weight, local preference); inbound by what you *advertise* (MED, prepend, communities, specifics).
- Weight is local; local preference is AS-wide — choose based on scope.
- MED works only between paths from the same neighbor AS — perfect for two links to one ISP, useless across providers.
- Provider communities are often more effective than prepending; remember `send-community`.
- Every eBGP outbound policy needs an explicit permit list to avoid becoming transit.
- Always run a soft clear after changing policy, and confirm with `advertised-routes` / path details.

> **ملاحظة:** الـ Weight لا ينتقل إلى أي جار، لذلك لا يصلح لتوحيد سياسة الخروج على مستوى الـ AS؛ استخدم Local Preference.

## 14. Cleanup and Reset

1. Remove the BGP policy objects in reverse order of creation: `no router bgp <asn>` on each router, then the route-maps, prefix-lists, community-lists and AS-path lists the lab created (`show running-config | include route-map|prefix-list|community-list|as-path` lists them).
2. On CE1 and CE2 remove OSPF (`no router ospf 1`) if you want to rebuild the iBGP underlay from scratch.
3. To repeat the lab: `write erase`, `reload` without saving and start again from section 8 Task 1.
4. GNS3: stop the nodes (CE1, CE2, ISPA and ISPB) and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/enarsi/03-bgp-policy-and-path-selection/labs/enarsi-lab-03-01-bgp-path-selection --replace`. CML: Stop → Wipe → Delete the lab.
