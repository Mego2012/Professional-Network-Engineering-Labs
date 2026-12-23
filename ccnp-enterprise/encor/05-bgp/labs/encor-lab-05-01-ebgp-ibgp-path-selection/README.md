# Lab 05-01 — eBGP Multihoming, iBGP Loopback Peering and Path Selection

**Scope:** Exam — ENCOR 350-401 v1.2 (eBGP between directly connected neighbours, best-path selection). Tasks 4–6 (iBGP, next-hop-self, local preference, prepending) are **supplementary** depth leading to ENARSI.

| Item | Value |
|---|---|
| Lab ID | `encor-lab-05-01-ebgp-ibgp-path-selection` |
| Track / Module | CCNP ENCOR — [05 BGP Fundamentals](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | IOSv 15.9 (CML reference image; CML-Free uses IOL-XE). 4 nodes — fits CML-Free |
| Image | Cisco IOSv 15.9(3)M (all routers) |
| Exam mapping | ENCOR 350-401 v1.2 — Infrastructure / Layer 3: eBGP between directly connected neighbours, best-path selection, neighbour relationships |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Establish eBGP sessions between directly connected interfaces of an enterprise and two providers.
- Advertise the enterprise prefix 192.0.2.0/24 with a `network` statement backed by a Null0 route.
- Build iBGP between the two enterprise edge routers over loopbacks with `update-source` and `next-hop-self`.
- Compare weight (local) and local preference (AS-wide) for outbound path control.
- Use AS-path prepending so that inbound traffic prefers ISP1.
- Read `show ip bgp` and explain which best-path step selected each route.

## 2. Scenario

The enterprise (private AS 65001) owns the documentation prefix 192.0.2.0/24 and
connects to ISP1 (AS 65101) through CE1 and to ISP2 (AS 65102) through CE2. ISP1
is the contracted primary: both outbound and inbound traffic must use ISP1 while
it is available, and ISP2 must take over automatically if ISP1 fails. The
providers originate 198.51.100.0/25 (ISP1) and 198.51.100.128/25 (ISP2) to
represent "Internet" destinations and peer with each other.

## 3. Required Devices

| Device | Role | ASN | Image | Qty |
|---|---|---|---|---|
| CE1 | Enterprise edge, primary | 65001 | IOSv 15.9 | 1 |
| CE2 | Enterprise edge, backup | 65001 | IOSv 15.9 | 1 |
| ISP1 | Primary provider | 65101 | IOSv 15.9 | 1 |
| ISP2 | Backup provider | 65102 | IOSv 15.9 | 1 |

## 4. Topology

```mermaid
flowchart LR
    subgraph AS65001["AS 65001 — enterprise (OSPF area 0 inside)"]
        CE1["CE1<br/>Lo0 10.0.0.1<br/>Lo1 192.0.2.1"] -- "Gi0/2 — Gi0/2<br/>10.255.1.0/30<br/>iBGP Lo0↔Lo0" --- CE2["CE2<br/>Lo0 10.0.0.2<br/>Lo1 192.0.2.2"]
        LAN["LAN 10.0.10.0/24"] --- CE1
    end
    CE1 -- "Gi0/1 — Gi0/1<br/>203.0.113.0/30" --- ISP1["ISP1 AS 65101<br/>Lo1 198.51.100.1/25"]
    CE2 -- "Gi0/1 — Gi0/1<br/>203.0.113.4/30" --- ISP2["ISP2 AS 65102<br/>Lo1 198.51.100.129/25"]
    ISP1 -- "Gi0/2 — Gi0/2<br/>203.0.113.8/30" --- ISP2
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Purpose |
|---|---|---|---|
| CE1 | Lo0 | 10.0.0.1/32 | Router ID, iBGP source |
| CE1 | Lo1 | 192.0.2.1/32 | Public test address inside 192.0.2.0/24 |
| CE1 | Gi0/0 | 10.0.10.1/24 | Enterprise LAN |
| CE1 | Gi0/1 | 203.0.113.2/30 | eBGP to ISP1 |
| CE1 | Gi0/2 | 10.255.1.1/30 | To CE2 (OSPF) |
| CE2 | Lo0 | 10.0.0.2/32 | Router ID, iBGP source |
| CE2 | Lo1 | 192.0.2.2/32 | Public test address |
| CE2 | Gi0/1 | 203.0.113.6/30 | eBGP to ISP2 |
| CE2 | Gi0/2 | 10.255.1.2/30 | To CE1 (OSPF) |
| ISP1 | Lo1 | 198.51.100.1/25 | Originated prefix 198.51.100.0/25 |
| ISP1 | Gi0/1 | 203.0.113.1/30 | eBGP to CE1 |
| ISP1 | Gi0/2 | 203.0.113.9/30 | eBGP to ISP2 |
| ISP2 | Lo1 | 198.51.100.129/25 | Originated prefix 198.51.100.128/25 |
| ISP2 | Gi0/1 | 203.0.113.5/30 | eBGP to CE2 |
| ISP2 | Gi0/2 | 203.0.113.10/30 | eBGP to ISP1 |

The 203.0.113.x provider links are deliberately **not** in the enterprise IGP,
which is what makes `next-hop-self` necessary.

## 6. VLAN Table

Not applicable — routed interfaces only.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| CE1 | [configs/final/CE1.cfg](configs/final/CE1.cfg) |
| CE2 | [configs/final/CE2.cfg](configs/final/CE2.cfg) |
| ISP1 | [configs/final/ISP1.cfg](configs/final/ISP1.cfg) |
| ISP2 | [configs/final/ISP2.cfg](configs/final/ISP2.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml). The device names `ISP1`/`ISP2`
follow the academy naming standard for simulated providers.

## 8. Implementation Steps

**Task 1 — Provider routers (ISP1, ISP2)**

```text
router bgp 65101
 bgp router-id 198.51.100.1
 bgp log-neighbor-changes
 neighbor 203.0.113.2 remote-as 65001
 neighbor 203.0.113.10 remote-as 65102
 address-family ipv4
  network 198.51.100.0 mask 255.255.255.128
  neighbor 203.0.113.2 activate
  neighbor 203.0.113.10 activate
```

**Task 2 — Enterprise IGP and eBGP (CE1, CE2)**

OSPF area 0 carries Lo0, Lo1, the CE1–CE2 link and the LAN. Then eBGP, e.g. CE1:

```text
ip route 192.0.2.0 255.255.255.0 Null0 name BGP-ANCHOR
router bgp 65001
 bgp router-id 10.0.0.1
 bgp log-neighbor-changes
 neighbor 203.0.113.1 remote-as 65101
 neighbor 203.0.113.1 description ISP1
 address-family ipv4
  network 192.0.2.0 mask 255.255.255.0
  neighbor 203.0.113.1 activate
```

The Null0 static gives the `network` statement its required exact RIB match;
the /32 loopbacks inside the block are still reachable through OSPF because
longer prefixes win.

**Task 3 — Verify eBGP (exam checkpoint)**

`show ip bgp summary` on every router must show numeric PfxRcd values;
`show ip bgp` on ISP1 must list 192.0.2.0/24 from both 203.0.113.2 and (via ISP2) 203.0.113.10.

**Task 4 — iBGP over loopbacks with next-hop-self (supplementary)**

```text
router bgp 65001
 neighbor 10.0.0.2 remote-as 65001
 neighbor 10.0.0.2 description iBGP-CE2
 neighbor 10.0.0.2 update-source Loopback0
 address-family ipv4
  neighbor 10.0.0.2 activate
  neighbor 10.0.0.2 next-hop-self
```

Before adding `next-hop-self`, CE2 shows CE1's routes with next hop 203.0.113.1,
which is unreachable inside the AS, so they are not marked best.

**Task 5 — Weight vs local preference (supplementary)**

First try weight on CE1: `neighbor 203.0.113.1 weight 200`. CE1 prefers ISP1,
but CE2 still exits via ISP2 for 198.51.100.128/25 because weight is never
advertised. Remove it and use local preference instead:

```text
route-map FROM-ISP1 permit 10
 set local-preference 200
router bgp 65001
 address-family ipv4
  no neighbor 203.0.113.1 weight 200
  neighbor 203.0.113.1 route-map FROM-ISP1 in
do clear ip bgp 203.0.113.1 soft in
```

Now CE2 also prefers the iBGP path via CE1 (LP 200 beats LP 100 before AS-path length is even compared).

**Task 6 — Inbound control with prepending (CE2, supplementary)**

```text
route-map TO-ISP2 permit 10
 set as-path prepend 65001 65001
router bgp 65001
 address-family ipv4
  neighbor 203.0.113.5 route-map TO-ISP2 out
do clear ip bgp 203.0.113.5 soft out
```

ISP2 now prefers 192.0.2.0/24 via ISP1 (path `65101 65001`) over the direct path (`65001 65001 65001`).

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip bgp summary` | all | Sessions Established, prefixes received |
| `show ip bgp` | CE1 | 198.51.100.0/25 and .128/25 best via 203.0.113.1 with LocPrf 200 |
| `show ip bgp` | CE2 | `*>i` paths via 10.0.0.1 (LP 200) beat the eBGP paths from ISP2 |
| `show ip bgp 198.51.100.128/25` | CE2 | Best path reason: higher local preference |
| `show ip bgp 192.0.2.0` | ISP2 | Best path via 203.0.113.9 (shorter AS path); direct path shows `65001 65001 65001` |
| `show ip route bgp` | CE2 | `B` routes with AD 200 via 10.0.0.1 |
| `traceroute 198.51.100.129 source 192.0.2.2` | CE2 | Path CE2 → CE1 → ISP1 → ISP2 |
| Shut CE1 Gi0/1, repeat | CE2 | Paths fall back to ISP2 directly |

## 10. Expected Output

Representative output:

```text
CE1# show ip bgp summary
BGP router identifier 10.0.0.1, local AS number 65001
Neighbor        V    AS MsgRcvd MsgSent   TblVer  InQ OutQ Up/Down  State/PfxRcd
10.0.0.2        4 65001      24      27        7    0    0 00:12:40        1
203.0.113.1     4 65101      31      29        7    0    0 00:18:02        2
```

```text
CE2# show ip bgp
BGP table version is 9, local router ID is 10.0.0.2
Status codes: s suppressed, d damped, h history, * valid, > best, i - internal
Origin codes: i - IGP, e - EGP, ? - incomplete

     Network          Next Hop            Metric LocPrf Weight Path
 *>  192.0.2.0        0.0.0.0                  0         32768 i
 * i                  10.0.0.1                 0    100      0 i
 *   198.51.100.0/25  203.0.113.5                            0 65102 65101 i
 *>i                  10.0.0.1                 0    200      0 65101 i
 *   198.51.100.128/25
                      203.0.113.5              0             0 65102 i
 *>i                  10.0.0.1                      200      0 65101 65102 i
```

```text
ISP2# show ip bgp 192.0.2.0
BGP routing table entry for 192.0.2.0/24, version 11
Paths: (2 available, best #2, table default)
  65001 65001 65001
    203.0.113.6 from 203.0.113.6 (10.0.0.2)
      Origin IGP, metric 0, localpref 100, valid, external
  65101 65001
    203.0.113.9 from 203.0.113.9 (198.51.100.1)
      Origin IGP, localpref 100, valid, external, best
```

## 11. Troubleshooting Scenarios

**Fault A — iBGP stuck in Active (missing update-source)**

- *Break it:* on CE2 `no neighbor 10.0.0.1 update-source Loopback0`.
- *Symptoms:* `show ip bgp summary` on both CEs shows the iBGP neighbour as `Active` or `Idle`.
- *Diagnose:* `show ip bgp neighbors 10.0.0.1` on CE2; `show tcp brief` — CE2 sources the session from 10.255.1.2, but CE1 only accepts connections from its configured neighbour 10.0.0.2.
- *Root cause:* TCP source address must match the peer's `neighbor` statement.
- *Fix:* restore `neighbor 10.0.0.1 update-source Loopback0`.

**Fault B — Next hop inaccessible**

- *Break it:* on CE1 `no neighbor 10.0.0.2 next-hop-self`.
- *Symptoms:* CE2 still lists the CE1-learned paths but without `>`; `show ip bgp 198.51.100.0/25` on CE2 shows `203.0.113.1 (inaccessible)`. CE2 falls back to ISP2.
- *Diagnose:* `show ip route 203.0.113.1` on CE2 — no route.
- *Fix:* re-add `next-hop-self` (alternative: advertise the provider link into OSPF as passive).

**Fault C — Wrong remote-as**

- *Break it:* on ISP2 `neighbor 203.0.113.6 remote-as 65002`.
- *Symptoms:* CE2 logs `%BGP-3-NOTIFICATION: received from neighbor 203.0.113.5 active 2/2 (peer in wrong AS) 2 bytes FDE9`; session cycles between Idle and Active.
- *Diagnose:* `show ip bgp neighbors 203.0.113.5 | include Last reset`.
- *Fix:* `neighbor 203.0.113.6 remote-as 65001` on ISP2.

**Fault D — Prefix not advertised**

- *Break it:* on CE1 `no ip route 192.0.2.0 255.255.255.0 Null0`.
- *Symptoms:* CE1 no longer originates 192.0.2.0/24; ISP1 learns it only via ISP2 (CE2 still originates it), so inbound traffic shifts to ISP2.
- *Diagnose:* `show ip bgp neighbors 203.0.113.1 advertised-routes` on CE1; `show ip route 192.0.2.0 255.255.255.0` — only /32 OSPF routes exist, no exact /24 match.
- *Fix:* restore the Null0 anchor route.

## 12. Final Solution

Four eBGP sessions run between directly connected interfaces; CE1 and CE2 form
iBGP over loopbacks reachable via OSPF with `next-hop-self`. Local preference
200 on routes from ISP1 makes the whole AS exit via ISP1; CE2 prepends 65001
twice towards ISP2 so inbound traffic enters via ISP1. Failure of ISP1 or CE1
automatically moves traffic to ISP2.
Configs: [CE1](configs/final/CE1.cfg) · [CE2](configs/final/CE2.cfg) ·
[ISP1](configs/final/ISP1.cfg) · [ISP2](configs/final/ISP2.cfg).

## 13. Lessons Learned

- Learn to read `show ip bgp summary`: a number is good, a word is a problem.
- `network` needs an exact RIB match — a Null0 anchor route is the standard pattern.
- Weight is local and Cisco-specific; local preference is the AS-wide outbound tool.
- Outbound and inbound are controlled with different attributes; prepending is a request, not a guarantee — providers may override it with local preference.
- iBGP over loopbacks needs the loopbacks in the IGP, `update-source`, and usually `next-hop-self`.

> **ملاحظة:** الـ Weight يؤثر على الراوتر المحلي فقط، أما الـ Local Preference فينتقل عبر iBGP إلى كل الراوترات داخل الـ AS.

## 14. Cleanup and Reset

1. Remove the path-selection policy first (weight, local preference and prepend route-maps), then run `clear ip bgp * soft` so the table returns to defaults.
2. Remove BGP completely with `no router bgp 65001` on the enterprise routers and `no router bgp 65101` / `no router bgp 65102` on the ISP routers, and delete the route-maps and prefix-lists the lab created.
3. Full reset: `write erase` and `reload` without saving on all routers.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/encor/05-bgp/labs/encor-lab-05-01-ebgp-ibgp-path-selection --replace`. CML: Stop → Wipe → Delete the lab.
