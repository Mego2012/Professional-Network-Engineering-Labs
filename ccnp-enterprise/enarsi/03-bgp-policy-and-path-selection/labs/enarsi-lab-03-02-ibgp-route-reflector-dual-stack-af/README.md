# Lab 03-02 — iBGP Route Reflector with IPv4 and IPv6 Address Families

**Scope:** Exam — ENARSI 300-410 v1.1 (1.11.a–e BGP); ENCOR 350-401 v1.2 3.2.c.

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-03-02-ibgp-route-reflector-dual-stack-af` |
| Track / Module | CCNP ENARSI — [03 BGP Policy and Path Selection](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Catalyst 8000V IOS XE 17.9+ (CML reference image, ~4 GB RAM each; CML-Free uses IOL-XE). 4 nodes — fits CML-Free |
| Exam mapping | ENARSI 300-410 v1.1 — 1.11.a, 1.11.b, 1.11.c, 1.11.d, 1.11.e; ENCOR 350-401 v1.2 — 3.2.c |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

The module's **fundamentals** lab. [03-03](../enarsi-lab-03-03-bgp-rr-ipv6-bfd-fault-hunt/README.md) breaks this design;
[03-01](../enarsi-lab-03-01-bgp-path-selection/README.md) and [03-04](../enarsi-lab-03-04-dual-isp-policy-vrf-lite-fault-hunt/README.md) add dual-provider policy.

## 1. Objective

- Build iBGP between loopbacks for IPv4 and IPv6 as **separate sessions in separate address families**, with `no bgp default ipv4-unicast`, peer groups and `update-source`.
- Configure a route reflector and its clients, and read ORIGINATOR_ID and CLUSTER_LIST in the BGP table.
- Build eBGP with TCP MD5 authentication and solve the eBGP next-hop problem with `next-hop-self`.
- Filter inbound (accept only what the contract says) and outbound (advertise only your own prefixes) with prefix lists, and apply policy changes with route refresh.
- Choose the exit point with local preference and explain each step of the best-path decision on every router.

## 2. Scenario

AS 65001 has two Internet border routers (R2, R3) and a core router (R1). A full iBGP mesh would need three sessions per AF today and many more later,
so R1 becomes a route reflector. The provider (AS 64500) sends a default route and its content prefix 198.51.100.0/24 (2001:db8:5100::/48), but its
configuration also leaks 10.99.0.0/16 and 2001:db8:5199::/48, which AS 65001 must not accept. AS 65001 advertises only 192.0.2.0/24 and 2001:db8:100::/48.
R2 is the primary exit for both address families; R3 is used only if R2 loses its provider session.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Route reflector (cluster ID = router ID 10.0.0.1) | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |
| R2 | RR client, primary border | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |
| R3 | RR client, secondary border | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |
| ISP | Provider AS 64500 | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |

## 4. Topology

```mermaid
flowchart TB
    ISP["ISP AS 64500<br/>Lo1 198.51.100.0/24 · 2001:db8:5100::/48<br/>Lo2 10.99.0.0/16 · 2001:db8:5199::/48 (must be filtered)"]
    R2["R2 RR client (LP 200)<br/>Lo0 10.0.0.2 · 2001:db8::2"] -- "Gi2 — Gi1 eBGP MD5<br/>203.0.113.0/30 · 2001:db8:ffff:a2::/64" --- ISP
    R3["R3 RR client<br/>Lo0 10.0.0.3 · 2001:db8::3"] -- "Gi2 — Gi2 eBGP MD5<br/>203.0.113.4/30 · 2001:db8:ffff:a3::/64" --- ISP
    R1["R1 route reflector AS 65001<br/>Lo0 10.0.0.1 · 2001:db8::1<br/>Lo100 192.0.2.0/24 · 2001:db8:100::/48"] -- "Gi1 — Gi1 OSPFv3<br/>10.255.12.0/30 · 2001:db8:ffff:12::/64" --- R2
    R1 -- "Gi2 — Gi1 OSPFv3<br/>10.255.13.0/30 · 2001:db8:ffff:13::/64" --- R3
```

iBGP sessions (dotted in your notes): R1↔R2 and R1↔R3, once over IPv4 loopbacks (IPv4 AF) and once over IPv6 loopbacks (IPv6 AF). There is no R2↔R3 session.

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 / link-local | Notes |
|---|---|---|---|---|
| R1 | Lo0 | 10.0.0.1/32 | 2001:db8::1/128 | OSPFv3, iBGP source |
| R1 | Lo100 | 192.0.2.1/24 | 2001:db8:100::1/48 | Enterprise prefix (BGP `network`) |
| R1 | Gi1 / Gi2 | 10.255.12.1/30, 10.255.13.1/30 | 2001:db8:ffff:12::1/64, 2001:db8:ffff:13::1/64, FE80::1 | OSPFv3 P2P |
| R2 | Lo0 | 10.0.0.2/32 | 2001:db8::2/128 | |
| R2 | Gi1 / Gi2 | 10.255.12.2/30, 203.0.113.2/30 | 2001:db8:ffff:12::2/64, 2001:db8:ffff:a2::2/64, FE80::2 | Gi2 not in OSPF |
| R3 | Lo0 | 10.0.0.3/32 | 2001:db8::3/128 | |
| R3 | Gi1 / Gi2 | 10.255.13.2/30, 203.0.113.6/30 | 2001:db8:ffff:13::2/64, 2001:db8:ffff:a3::2/64, FE80::3 | Gi2 not in OSPF |
| ISP | Lo1 / Lo2 | 198.51.100.1/24, 10.99.0.1/16 | 2001:db8:5100::1/48, 2001:db8:5199::1/48 | |
| ISP | Gi1 / Gi2 | 203.0.113.1/30, 203.0.113.5/30 | 2001:db8:ffff:a2::1/64, 2001:db8:ffff:a3::1/64, FE80::A | |

## 6. VLAN Table

Not applicable — routed links only.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/final/R3.cfg](configs/final/R3.cfg) |
| ISP | [configs/final/ISP.cfg](configs/final/ISP.cfg) |

Start with addressing only; paste the ISP config whole (it is the "provider" and not part of the exercise), then build AS 65001.

## 8. Implementation Steps

**Task 1 — Underlay.** OSPFv3 with both AFs on R1–R2 and R1–R3 and on the Lo0 interfaces only (see the final configs). Verify that each router can
`ping 2001:db8::1 source Loopback0` and `ping 10.0.0.1 source Loopback0`. The provider links are **not** in OSPF.

**Task 2 — iBGP with peer groups (R1).**

```text
router bgp 65001
 bgp router-id 10.0.0.1
 no bgp default ipv4-unicast
 neighbor IBGP4 peer-group
 neighbor IBGP4 remote-as 65001
 neighbor IBGP4 update-source Loopback0
 neighbor 10.0.0.2 peer-group IBGP4
 neighbor 10.0.0.3 peer-group IBGP4
 address-family ipv4
  neighbor IBGP4 activate
```

Repeat with peer group `IBGP6` and the IPv6 loopbacks under `address-family ipv6`. On R2 and R3 configure the matching single neighbors with `update-source Loopback0`.
`no bgp default ipv4-unicast` means a neighbor exchanges nothing until it is activated in an AF — `show bgp ipv6 unicast summary` lists only IPv6-activated peers.
Without `update-source` the TCP session is sourced from the outgoing interface address and the peer rejects it (the session sticks in Active).

**Task 3 — Route reflector.** On R1 add `neighbor IBGP4 route-reflector-client` (IPv4 AF) and `neighbor IBGP6 route-reflector-client` (IPv6 AF).
Clients need no special configuration. Before you add it, note that R3 never learns what R2 learns from the provider (iBGP split horizon); after it, R3 does.

**Task 4 — eBGP with MD5 (R2, R3; ISP already done).** `neighbor 203.0.113.1 remote-as 64500`, `neighbor 203.0.113.1 password CHANGE_ME_LAB_ONLY`, the same for
the IPv6 provider address, and activate each in its own AF. Configure R2 first without the password and read the log on the ISP: TCP MD5 failures are reported by TCP
(`%TCP-6-BADAUTH … no MD5 digest`), not by BGP, and the session stays in Active/Connect.

**Task 5 — Next hop.** On R1 `show bgp ipv4 unicast 198.51.100.0/24`: the next hop is 203.0.113.1 and the path is marked inaccessible because the provider subnet
is not in OSPF. Configure `neighbor 10.0.0.1 next-hop-self` (and `neighbor 2001:db8::1 next-hop-self` in the IPv6 AF) on R2 and R3. The RR does **not** change the
next hop when it reflects — the client that learned the route from eBGP must.

**Task 6 — Filtering and route refresh.**

1. Before filtering: `show bgp ipv4 unicast neighbors 203.0.113.1 routes` on R2 lists 0.0.0.0/0, 10.99.0.0/16 and 198.51.100.0/24.
2. Create prefix lists ISP-IN4/ISP-IN6 (default + content prefix) and OUT4/OUT6 (own prefix only), and route maps ISP-IN4/ISP-IN6 that match them (final configs).
3. Apply inbound route maps and outbound prefix lists, then `clear bgp ipv4 unicast 203.0.113.1 soft in` and `… soft out` (repeat for IPv6). Route refresh (RFC 2918,
   shown as "Route refresh: advertised and received" in the neighbor output) lets you re-apply policy without resetting the session.
4. Verify: R2 no longer has 10.99.0.0/16; `show bgp ipv4 unicast neighbors 203.0.113.1 advertised-routes` shows only 192.0.2.0/24.

**Task 7 — Path preference.**

1. Without local preference, on R1 `show bgp ipv4 unicast 198.51.100.0/24` shows two paths (via R2 and via R3) — equal weight, LP, AS-path length, origin and MED, both iBGP,
   equal IGP metric to next hop; the tie is broken by the lowest router ID / ORIGINATOR_ID → R2. On R3 its own eBGP path wins (eBGP over iBGP).
2. Set `local-preference 200` in R2's ISP-IN4/ISP-IN6 route maps, soft-clear inbound. Now R3 also prefers R2's path (LP is compared before eBGP-vs-iBGP).
3. Verify on R3 `traceroute 198.51.100.1 source Loopback0` → via R1 and R2.
4. Read the reflected path on R3: `Originator: 10.0.0.2, Cluster list: 10.0.0.1`. These attributes prevent reflection loops.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show bgp ipv4 unicast summary` / `show bgp ipv6 unicast summary` | R1 | Two iBGP peers per AF, prefixes received |
| `show bgp ipv4 unicast neighbors 10.0.0.2 \| include BGP state\|Route-Reflector\|refresh` | R1 | Established, RR client, route refresh capability |
| `show bgp ipv4 unicast 198.51.100.0/24` | R3 | Best path via 10.0.0.2, LP 200, Originator 10.0.0.2, Cluster list 10.0.0.1 |
| `show bgp ipv6 unicast 2001:db8:5100::/48` | R1 | Next hop 2001:db8::2 (next-hop-self), LP 200 |
| `show bgp ipv4 unicast neighbors 203.0.113.1 received-routes` or `routes` | R2 | 10.99.0.0/16 not accepted |
| `show bgp ipv4 unicast neighbors 203.0.113.1 advertised-routes` | R2 | Only 192.0.2.0/24 |
| `show bgp ipv4 unicast neighbors 203.0.113.1 \| include MD5\|password` | R2 | Session protected with TCP MD5 (wording varies) |
| `show ip route bgp` / `show ipv6 route bgp` | R1 | Default and content prefixes via R2's loopback |

## 10. Expected Output

Representative output:

```text
R3# show bgp ipv4 unicast 198.51.100.0/24
BGP routing table entry for 198.51.100.0/24, version 12
Paths: (2 available, best #1, table default)
  Advertised to update-groups:
     2
  Refresh Epoch 2
  64500
    10.0.0.2 (metric 2) from 10.0.0.1 (10.0.0.1)
      Origin IGP, metric 0, localpref 200, valid, internal, best
      Originator: 10.0.0.2, Cluster list: 10.0.0.1
  Refresh Epoch 1
  64500
    203.0.113.5 from 203.0.113.5 (198.51.100.1)
      Origin IGP, metric 0, localpref 100, valid, external
```

```text
R1# show bgp ipv6 unicast summary
BGP router identifier 10.0.0.1, local AS number 65001
Neighbor        V           AS MsgRcvd MsgSent   TblVer  InQ OutQ Up/Down  State/PfxRcd
2001:db8::2     4        65001      38      41       11    0    0 00:21:07        2
2001:db8::3     4        65001      36      40       11    0    0 00:20:55        2
```

## 11. Troubleshooting Scenarios

**Scenario A — Peer never activated.**
*Break:* on R3 `address-family ipv6` → `no neighbor 2001:db8::1 activate`. *Symptom:* R1's IPv6 summary shows the peer as Idle or with no AF; IPv4 is unaffected.
*Diagnose:* `show bgp ipv6 unicast summary` on R3 does not list R1. *Fix:* activate the neighbor in the AF.

**Scenario B — Reflection disabled.**
*Break:* on R1 `no neighbor IBGP4 route-reflector-client`. *Symptom:* R3 loses R2's paths; it now exits through its own provider link (LP 100).
*Diagnose:* `show bgp ipv4 unicast neighbors 10.0.0.3 advertised-routes` on R1 lists only 192.0.2.0/24. *Fix:* restore the command and soft-clear outbound.

**Scenario C — Missing next-hop-self.**
*Break:* remove `next-hop-self` on R2 (IPv4 AF). *Symptom:* R1 and R3 keep the paths in the table but not in the RIB; R3 falls back to its own provider path.
*Diagnose:* `show bgp ipv4 unicast 0.0.0.0` on R1 shows `203.0.113.1 (inaccessible)`. *Fix:* restore it.

## 12. Final Solution

R1 reflects for two clients in both AFs using peer groups IBGP4/IBGP6 and loopback-sourced sessions; R2 and R3 authenticate their eBGP sessions with MD5, rewrite the
next hop towards the RR, accept only the default and the content prefix, advertise only the enterprise prefix, and R2 marks its provider routes LP 200.
Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) · [ISP](configs/final/ISP.cfg).

## 13. Lessons Learned

- IPv4 and IPv6 are separate BGP address families; with `no bgp default ipv4-unicast` nothing is exchanged until `activate`.
- A route reflector removes the full-mesh requirement but does not touch the next hop; next-hop-self is the border router's job.
- ORIGINATOR_ID and CLUSTER_LIST are loop prevention for reflection and a tie-breaker in the best-path algorithm.
- Inbound filters protect you from your provider's mistakes; outbound filters protect the Internet from yours.
- Local preference is AS-wide and is compared before "eBGP over iBGP"; weight would affect only the local router.

> **ملاحظة:** عاكس المسارات (Route Reflector) لا يغير قيمة Next-Hop عند عكس المسار؛ لذلك يجب ضبط `next-hop-self` على الموجّه الحدودي الذي تعلم المسار من eBGP.

## 14. Cleanup and Reset

1. Remove BGP on all routers (`no router bgp 65001`, `no router bgp 64500`), then the route maps and prefix lists (`show running-config | include prefix-list|route-map`).
2. `no router ospfv3 1` and the interface OSPFv3 lines on R1–R3.
3. To rebuild: `write erase` and `reload` without saving.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/enarsi/03-bgp-policy-and-path-selection/labs/enarsi-lab-03-02-ibgp-route-reflector-dual-stack-af --replace`. CML: Stop → Wipe → Delete the lab.
