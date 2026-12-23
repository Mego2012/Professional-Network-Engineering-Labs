# Lab 03-04 — Dual-Provider BGP Policy Fault Hunt: Filtering, Maximum-Prefix, Local Preference, Prepending, Communities and a VRF-Lite Guest Session

**Scope:** Exam — ENARSI 300-410 v1.1 (1.11.a–e BGP, 1.2 route maps, 1.7 VRF-Lite).

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-03-04-dual-isp-policy-vrf-lite-fault-hunt` |
| Track / Module | CCNP ENARSI — [03 BGP Policy and Path Selection](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Expert |
| Estimated time | 180 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Catalyst 8000V IOS XE 17.9+ (CML reference image, ~4 GB RAM each, 20 GB total; CML-Free uses IOL-XE). 5 nodes — exactly the CML-Free limit |
| Exam mapping | ENARSI 300-410 v1.1 — 1.11.a, 1.11.b, 1.11.c, 1.11.d, 1.11.e, 1.2, 1.7 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

Prerequisites: [03-02](../enarsi-lab-03-02-ibgp-route-reflector-dual-stack-af/README.md) (RR and AFs) and [03-01](../enarsi-lab-03-01-bgp-path-selection/README.md) (attributes).

## 1. Objective

- Audit a dual-provider BGP edge against a written policy, AF by AF, and prove each requirement with BGP table evidence from **both** sides of each session.
- Troubleshoot route-map logic (deny/permit sequences, multiple prefix lists in one `match`, `set` clauses) and per-AF policy differences.
- Troubleshoot maximum-prefix session shutdowns, weight-versus-local-preference scope, AS-path prepending and community propagation.
- Configure and verify a BGP session inside a VRF (VRF-Lite) and explain why it needs a route distinguisher.

## 2. Scenario

AS 65001's Internet policy (both AFs unless stated):

| # | Requirement | Mechanism |
|---|---|---|
| P1 | All outbound traffic exits via ISP-A; ISP-B only if ISP-A fails | LP 200 on ISP-A routes at R2 (AS-wide via the RR) |
| P2 | Inbound traffic arrives via ISP-A; ISP-B only as backup | Towards ISP-B: IPv4 prepend `65001 65001` **and** community 64501:80; IPv6 community 64501:80 only (ISP-B sets LP 80) |
| P3 | Accept only the default and prefixes /24 (IPv6 /48) or shorter; never RFC 1918, ULA or our own prefixes | Route maps `ISPx-IN4/6`: deny BOGONS, permit DEFAULT or UPTO24/UPTO48 |
| P4 | Never transit | Outbound `prefix-list OWN4/OWN6` plus `filter-list 1` (`^$`) |
| P5 | Protect the routers from provider leaks | `maximum-prefix 50 80` on the ISP-A sessions |
| P6 | Guests use ISP-B only, in their own table, announcing 203.0.113.128/25 | VRF GUEST on R3, eBGP to ISP-B over dot1Q 100, default route in only |

After an audit-driven "clean-up", the help desk reports: IPv4 Internet leaves through ISP-B, R3's IPv6 traffic also uses ISP-B, ISP-A's NOC complains about AS 65010 in
our announcements, the guest network is offline, and the monitoring system shows 10.99.0.0/16 in our routing table on some days.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Route reflector | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |
| R2 | Border to ISP-A | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |
| R3 | Border to ISP-B, VRF GUEST | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |
| ISPA | Provider AS 64500 | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |
| ISPB | Provider AS 64501 | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |

## 4. Topology

```mermaid
flowchart TB
    ISPA["ISPA AS 64500<br/>198.51.100.0/26, .64/26 · 2001:db8:5100::/48<br/>leaks 10.99.0.0/16"] -- "Gi2 — Gi2 peering<br/>203.0.113.12/30 · 2001:db8:ffff:ab::/64" --- ISPB["ISPB AS 64501<br/>198.51.100.128/26, .192/26 · 2001:db8:5200::/48<br/>64501:80 → LP 80"]
    R2["R2 border A (LP 200)"] -- "Gi2 — Gi1<br/>203.0.113.0/30 · 2001:db8:ffff:a2::/64" --- ISPA
    R3["R3 border B<br/>VRF GUEST Lo200 203.0.113.128/25"] -- "Gi2 — Gi1 untagged: 203.0.113.4/30 · 2001:db8:ffff:b3::/64<br/>Gi2.100 — Gi1.100 (VRF GUEST): 203.0.113.8/30" --- ISPB
    R1["R1 route reflector AS 65001<br/>192.0.2.0/24 · 2001:db8:100::/48"] -- "Gi1 — Gi1 · 10.255.12.0/30" --- R2
    R1 -- "Gi2 — Gi1 · 10.255.13.0/30" --- R3
```

## 5. IP Addressing Table

| Device | Interface | VRF | IPv4 | IPv6 / link-local |
|---|---|---|---|---|
| R1 | Lo0 / Lo100 | global | 10.0.0.1/32, 192.0.2.1/24 | 2001:db8::1/128, 2001:db8:100::1/48 |
| R1 | Gi1 / Gi2 | global | 10.255.12.1/30, 10.255.13.1/30 | 2001:db8:ffff:12::1/64, 2001:db8:ffff:13::1/64, FE80::1 |
| R2 | Lo0 / Gi1 / Gi2 | global | 10.0.0.2/32, 10.255.12.2/30, 203.0.113.2/30 | 2001:db8::2/128, 2001:db8:ffff:12::2/64, 2001:db8:ffff:a2::2/64 |
| R3 | Lo0 / Gi1 / Gi2 | global | 10.0.0.3/32, 10.255.13.2/30, 203.0.113.6/30 | 2001:db8::3/128, 2001:db8:ffff:13::2/64, 2001:db8:ffff:b3::2/64 |
| R3 | Gi2.100 / Lo200 | GUEST | 203.0.113.10/30, 203.0.113.129/25 | — |
| ISPA | Lo1 / Lo2 / Lo99 | global | 198.51.100.1/26, 198.51.100.65/26, 10.99.0.1/16 | 2001:db8:5100::1/48 (Lo1) |
| ISPA | Gi1 / Gi2 | global | 203.0.113.1/30, 203.0.113.13/30 | 2001:db8:ffff:a2::1/64, 2001:db8:ffff:ab::1/64, FE80::A |
| ISPB | Lo1 / Lo2 | global | 198.51.100.129/26, 198.51.100.193/26 | 2001:db8:5200::1/48 (Lo1) |
| ISPB | Gi1 / Gi1.100 / Gi2 | global | 203.0.113.5/30, 203.0.113.9/30, 203.0.113.14/30 | 2001:db8:ffff:b3::1/64, —, 2001:db8:ffff:ab::2/64, FE80::B |

## 6. VLAN Table

| 802.1Q tag | Use | Interfaces |
|---|---|---|
| untagged | Corporate (global table) eBGP to ISP-B | R3 Gi2, ISPB Gi1 |
| 100 | Guest service (VRF GUEST on R3) | R3 Gi2.100, ISPB Gi1.100 |

## 7. Configuration Files

| Device | Start state (faulty) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) (no faults) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/initial/R3.cfg](configs/initial/R3.cfg) | [configs/final/R3.cfg](configs/final/R3.cfg) |
| ISPA | [configs/initial/ISPA.cfg](configs/initial/ISPA.cfg) (no faults) | [configs/final/ISPA.cfg](configs/final/ISPA.cfg) |
| ISPB | [configs/initial/ISPB.cfg](configs/initial/ISPB.cfg) (no faults) | [configs/final/ISPB.cfg](configs/final/ISPB.cfg) |

The provider routers are correct; every fault is inside AS 65001. While pasting R3's initial config, note which BGP lines IOS rejects and why.

## 8. Implementation Steps

**Task 1 — Sessions.** `show bgp ipv4 unicast summary`, `show bgp ipv6 unicast summary` and `show bgp vpnv4 unicast all summary` (or `show bgp ipv4 unicast vrf GUEST summary`) on R2 and R3.
On R2 the IPv4 session to ISP-A is `Idle (PfxCt)`: read `show logging | include MAXPFX` and `show bgp ipv4 unicast neighbors 203.0.113.1 | include prefix`. How many prefixes does ISP-A legitimately send?
Fix the limit (P5) and restart the session with `clear bgp ipv4 unicast 203.0.113.1` — a session shut by maximum-prefix does not come back on its own unless `restart` is configured.

**Task 2 — Inbound filtering (P3).**

1. On R2 `show bgp ipv4 unicast neighbors 203.0.113.1 routes` — is 10.99.0.0/16 there? `show route-map ISPA-IN4` shows the policy hit counts per sequence.
2. Read the route map as IOS does: the first sequence whose `match` succeeds decides; `permit` + match = accept (and apply that sequence's `set`). What does sequence 10 do to a bogon?
3. Fix, `clear bgp ipv4 unicast 203.0.113.1 soft in`, and confirm the bogon is gone everywhere (`show ip route 10.99.0.0` on R1).

**Task 3 — Outbound path preference (P1).**

1. On R1 and R3: `show bgp ipv4 unicast 0.0.0.0` and `show bgp ipv6 unicast ::/0`. For each, list the candidate paths with weight, LP, AS path and next hop, and state which best-path step decides.
2. IPv4 is now correct (LP 200 via R2). IPv6 is not: on R3 its own eBGP path wins. On R2 `show bgp ipv6 unicast ::/0` shows **weight** 200 and LP 100 — weight never leaves the router,
   so R1 and R3 see LP 100 from both clients and R3 prefers its eBGP path. Fix `ISPA-IN6` and soft-clear inbound.
3. Route reflector check: on R1 `show bgp ipv6 unicast neighbors 2001:db8::3 advertised-routes` — R1 now reflects R2's LP 200 default to R3. On R3 the best path shows
   `Originator: 10.0.0.2, Cluster list: 10.0.0.1`.

**Task 4 — Inbound path preference (P2).** Look from the providers' side:

1. ISPA: `show bgp ipv4 unicast 192.0.2.0/24` — the direct path (AS path `65001`) and the path via ISPB. What AS path does ISPB's copy carry? AS 65010 appears because R3 prepends someone else's AS. A foreign AS in the path would make AS 65010 drop our prefix (loop prevention) and is a policy violation.
2. ISPB: `show bgp ipv4 unicast 192.0.2.0/24` — the direct path has `localpref 80` (community 64501:80 received) and loses to the path via ISPA. Check `show bgp ipv4 unicast 192.0.2.0/24` for the `Community:` line.
3. ISPB: `show bgp ipv6 unicast 2001:db8:100::/48` — the direct path has LP 100 and no community, so IPv6 inbound traffic arrives via ISP-B. On R3 compare the IPv4 and IPv6 neighbor configuration: communities are stripped unless `send-community` is configured **per neighbor per AF**.
4. Fix both, `clear bgp ipv4 unicast 203.0.113.5 soft out` and the IPv6 equivalent, and re-check on both providers.

**Task 5 — VRF-Lite guest session (P6).**

1. `show vrf detail GUEST` on R3: no route distinguisher. `show running-config | section address-family ipv4 vrf` is empty because IOS refused the BGP VRF address family when the
   config was pasted ("VRF GUEST does not have an RD configured" or similar).
2. Add `rd 65001:100` under `vrf definition GUEST`, then re-enter the `address-family ipv4 vrf GUEST` block from the final config.
3. Verify: `show bgp ipv4 unicast vrf GUEST summary` (Established, 1 prefix received — the default), `show ip route vrf GUEST` (`B* 0.0.0.0/0` via 203.0.113.9),
   `ping vrf GUEST 198.51.100.129 source Loopback200`.
4. Isolation: `show ip route 203.0.113.128` in the global table on R3 shows nothing from the GUEST VRF; the corporate table learns 203.0.113.128/25 only from the providers
   (AS path `… 64501 65001` arrives at R3 with its own AS in the path and is rejected — find it with `show bgp ipv4 unicast neighbors 203.0.113.5 received-routes` only if soft-reconfiguration is enabled, otherwise reason from ISPB's advertised-routes).

**Task 6 — No-transit proof (P4).** On ISPA `show bgp ipv4 unicast neighbors 203.0.113.2 routes` → only 192.0.2.0/24; on ISPB → only 192.0.2.0/24 (global) and 203.0.113.128/25 (guest).

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show bgp ipv4 unicast summary` | R2 | ISP-A session Established, prefixes accepted within the limit |
| `show route-map ISPA-IN4` | R2 | Sequence 10 denies and has hits for 10.99.0.0/16 |
| `show bgp ipv4 unicast 0.0.0.0` / `show bgp ipv6 unicast ::/0` | R3 | Best path via R2 (LP 200, reflected), own eBGP path not best |
| `show bgp ipv4 unicast 192.0.2.0/24` | ISPA | Direct path best; copy via ISPB has AS path `64501 65001 65001 65001` |
| `show bgp ipv4 unicast 192.0.2.0/24` / `show bgp ipv6 unicast 2001:db8:100::/48` | ISPB | Direct path LP 80, community 64501:80; best via ISPA |
| `show vrf detail GUEST` | R3 | RD 65001:100, interfaces Gi2.100 and Lo200 |
| `show bgp ipv4 unicast vrf GUEST summary` | R3 | Session to 203.0.113.9 Established |
| `show ip route vrf GUEST` | R3 | `B* 0.0.0.0/0 [20/0] via 203.0.113.9` |
| `show bgp ipv4 unicast neighbors 203.0.113.2 routes` | ISPA | Only 192.0.2.0/24 — no transit |

## 10. Expected Output

Representative output after all fixes:

```text
ISPB# show bgp ipv4 unicast 192.0.2.0/24
BGP routing table entry for 192.0.2.0/24, version 31
Paths: (2 available, best #2, table default)
  65001 65001 65001
    203.0.113.6 from 203.0.113.6 (10.0.0.3)
      Origin IGP, metric 0, localpref 80, valid, external
      Community: 64501:80
  64500 65001
    203.0.113.13 from 203.0.113.13 (198.51.100.1)
      Origin IGP, localpref 100, valid, external, best
```

```text
R3# show bgp ipv6 unicast ::/0
BGP routing table entry for ::/0, version 14
Paths: (2 available, best #1, table default)
  64500
    2001:DB8::2 (metric 2) from 2001:DB8::1 (10.0.0.1)
      Origin IGP, metric 0, localpref 200, valid, internal, best
      Originator: 10.0.0.2, Cluster list: 10.0.0.1
  64501
    2001:DB8:FFFF:B3::1 (FE80::B) from 2001:DB8:FFFF:B3::1 (198.51.100.129)
      Origin IGP, metric 0, localpref 100, valid, external
```

```text
R3# show ip route vrf GUEST

Routing Table: GUEST
Gateway of last resort is 203.0.113.9 to network 0.0.0.0

B*    0.0.0.0/0 [20/0] via 203.0.113.9, 00:02:18
      203.0.113.0/24 is variably subnetted, 4 subnets, 3 masks
C        203.0.113.8/30 is directly connected, GigabitEthernet2.100
C        203.0.113.128/25 is directly connected, Loopback200
```

## 11. Troubleshooting Scenarios

Answer key (six faults):

| # | Device | Symptom | Evidence | Root cause | Fix |
|---|---|---|---|---|---|
| 1 | R2 | IPv4 session to ISP-A `Idle (PfxCt)`; IPv4 Internet via ISP-B | `%BGP-3-MAXPFXEXCEED` / `MAXPFX` log; neighbor output shows the limit | `maximum-prefix 2` | `maximum-prefix 50 80`, then hard-clear the neighbor |
| 2 | R2 | 10.99.0.0/16 accepted | `show route-map ISPA-IN4`: sequence 10 is **permit** | Bogon sequence permits instead of denies | `route-map ISPA-IN4 deny 10` (re-create the sequence) |
| 3 | R2 | IPv6: R3 exits via ISP-B | R2's IPv6 paths carry weight 200, LP 100 | `set weight 200` in ISPA-IN6 — local to R2 only | `set local-preference 200`, `no set weight` |
| 4 | R3 | ISP-A sees AS 65010 in our path via ISP-B | ISPA: AS path `64501 65001 65010 65010` | Prepend with a foreign AS | `set as-path prepend 65001 65001` |
| 5 | R3 | IPv6 inbound traffic via ISP-B | ISPB: no `Community:` on the IPv6 path, LP 100 | `send-community` missing for the IPv6 neighbor | `neighbor 2001:db8:ffff:b3::1 send-community` (IPv6 AF) |
| 6 | R3 | Guest network offline | `show vrf detail GUEST`: no RD; no VRF AF under BGP | VRF without RD — IOS refuses `address-family ipv4 vrf GUEST` | Add `rd 65001:100`, re-enter the VRF address family |

**Extra scenario — conditional backup.** Shut R2 Gi2. Within the hold time (or immediately, because the interface goes down) R1 and R3 install ISP-B's default; ISP-B's direct path becomes the only one
for 192.0.2.0/24 at ISP-A too. Restore it and watch LP 200 pull traffic back. Explain why no configuration change was needed: LP and prepending are *preferences*, not filters.

## 12. Final Solution

LP 200 (not weight) on ISP-A routes in both AFs; bogon-deny / default-and-aggregates-permit route maps on both borders; maximum-prefix 50 with a warning at 80 %; prepend of our own AS
and community 64501:80 towards ISP-B with `send-community` in both AFs; `^$` filter lists and own-prefix lists outbound; VRF GUEST with RD 65001:100 and its own eBGP session.
Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg) · [ISPA](configs/final/ISPA.cfg) · [ISPB](configs/final/ISPB.cfg).

## 13. Lessons Learned

- Audit BGP policy from the receiving side: the provider's table shows what you really announced.
- In a route map, `permit` with a match accepts — bogon sequences must be `deny`; an unmatched route hits the implicit deny.
- Weight is local to one router; AS-wide exit policy needs local preference.
- Only ever prepend your own AS; communities need `send-community` per neighbor and per AF.
- Maximum-prefix counts accepted prefixes and keeps the session down until cleared (or `restart` is configured).
- A BGP VRF address family needs an RD even in VRF-Lite, where the RD is never sent to anyone.

> **ملاحظة:** الـ Weight خاص بالموجّه المحلي فقط ولا يُرسل إلى أي جار، أما Local Preference فيُنقل داخل الـ AS كلها عبر iBGP وعاكس المسارات.

## 14. Cleanup and Reset

1. `no shutdown` any interface you shut; `undebug all`.
2. Remove BGP (`no router bgp …`) on all routers, then route maps, prefix lists, AS-path and community lists; on R3 `no interface GigabitEthernet2.100`, `no interface Loopback200`, `no vrf definition GUEST`; on ISPB `no interface GigabitEthernet1.100`.
3. To repeat the hunt: `write erase`, `reload` without saving and paste the `configs/initial` files.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/enarsi/03-bgp-policy-and-path-selection/labs/enarsi-lab-03-04-dual-isp-policy-vrf-lite-fault-hunt --replace`. CML: Stop → Wipe → Delete the lab.
