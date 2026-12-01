# Module 03 — BGP Policy and Path Selection

**Scope:** Exam — ENARSI 300-410 v1.1 (1.11 Troubleshoot BGP; 1.2 route maps)

ENARSI expects you to troubleshoot iBGP and eBGP sessions and to explain *why* a
router chose a particular path. This module covers session establishment issues,
next-hop and reachability rules, the best-path algorithm and the policy tools
(weight, local preference, AS-path prepending, MED, communities) used to steer
outbound and inbound traffic in a dual-homed enterprise. Background:
[ENCOR 05 — BGP](../../encor/05-bgp/README.md).

## Learning Objectives

- Troubleshoot BGP neighbor states (Idle, Connect, Active, OpenSent, OpenConfirm, Established) and their causes.
- Fix iBGP next-hop reachability with `next-hop-self` and loopback peering with `update-source` and `ebgp-multihop`/`disable-connected-check`.
- Recite and apply the BGP best-path algorithm in order.
- Manipulate outbound traffic with weight and local preference, and inbound traffic with AS-path prepending, MED and communities.
- Configure standard, extended and well-known communities (`no-export`, `no-advertise`, `local-AS`) and `send-community`.
- Use route refresh / soft reconfiguration correctly and know when a policy change takes effect.
- Explain route reflector basics, peer groups, 4-byte ASNs and private AS removal.

## Exam Mapping

| ENARSI v1.1 objective | Section |
|---|---|
| 1.11.a Address families | Configuration Reference (ipv4/ipv6 AF) |
| 1.11.b Neighbor relationship and authentication (next hop, multihop, 4-byte AS, private AS, route refresh, synchronization, peer group, states and timers) | Session troubleshooting |
| 1.11.c Path preference (attributes and best-path) | Best-path algorithm |
| 1.11.d Route reflector | Route reflectors |
| 1.11.e Policies (inbound/outbound filtering, path manipulation) | Traffic engineering, Module 04 |
| 1.2 Route maps (attributes, tagging, filtering) | Configuration Reference |

## Key Concepts

### Session states and failure causes

| State | Meaning | Stuck here because |
|---|---|---|
| Idle | Not trying, or waiting after error | No route to peer, `neighbor shutdown`, maximum-prefix exceeded, admin reset |
| Connect | TCP SYN sent | Waiting for TCP |
| Active | TCP failed, retrying | Wrong neighbor IP, peer has no matching `neighbor` statement, ACL blocking TCP 179, source address mismatch (`update-source` missing), eBGP peer not directly connected without multihop |
| OpenSent / OpenConfirm | OPEN exchanged | Wrong `remote-as` (NOTIFICATION "bad peer AS"), duplicate router ID, hold-time unacceptable, MD5 mismatch (TCP never completes — `%TCP-6-BADAUTH`) |
| Established | Updates exchanged | — |

eBGP defaults to TTL 1 and requires the peer to be on a connected subnet; peering
between loopbacks needs `ebgp-multihop 2` (or `disable-connected-check` for
directly connected neighbors) plus `update-source`.

### Next hop and reachability

- eBGP sets the next hop to its own address. iBGP does **not** change it, so iBGP peers must reach the external next hop — use `next-hop-self` on the border router or advertise the external link into the IGP.
- A route whose next hop is unreachable is shown without `>` (not best) and is not advertised.
- Synchronization (off by default since IOS 12.2(8)T) would require the prefix in the IGP before iBGP routes are used; mention it only for legacy designs.
- iBGP split horizon: a route learned from an iBGP peer is not advertised to other iBGP peers — full mesh or route reflectors are required.

### Best-path algorithm (Cisco order)

| # | Attribute | Prefer | Scope |
|---|---|---|---|
| 0 | Next hop reachable, path valid (not suppressed, synchronized) | — | Prerequisite |
| 1 | **Weight** | Highest | Local to router (Cisco) |
| 2 | **Local preference** | Highest (default 100) | Whole AS |
| 3 | Locally originated (network, aggregate, redistribute) | Local | — |
| 4 | **AS-path length** | Shortest | Propagates |
| 5 | Origin | IGP < EGP < incomplete | — |
| 6 | **MED** | Lowest | Compared only between paths from the same neighbor AS (unless `bgp always-compare-med`) |
| 7 | eBGP over iBGP | eBGP | — |
| 8 | Lowest IGP metric to next hop | Lowest | — |
| 9 | Multipath check (`maximum-paths`) | — | — |
| 10 | Oldest eBGP path | Oldest | Stability |
| 11 | Lowest router ID | Lowest | — |
| 12 | Shortest cluster list | — | RR |
| 13 | Lowest neighbor address | — | — |

Mnemonic: **W**e **L**ove **O**ranges **AS** **O**ranges **M**ean **P**ure **R**efreshment (Weight, Local pref, Originated, AS path, Origin, MED, Paths eBGP>iBGP, Router-ID).

### Traffic engineering in a dual-homed enterprise

```mermaid
flowchart LR
    subgraph AS65001["AS 65001 enterprise"]
        CE1 --- CE2
    end
    CE1 -- "primary link" --- ISPA["ISP-A AS 64500"]
    CE2 -- "second link" --- ISPA
    CE2 -- "backup" --- ISPB["ISP-B AS 64501"]
    ISPA --- ISPB
```

| Goal | Direction | Tool | Where applied |
|---|---|---|---|
| Use ISP-A for outbound traffic | Outbound | Local preference 200 on routes from ISP-A | Inbound route-map on CE eBGP sessions |
| One router prefers a specific exit regardless of iBGP | Outbound | Weight | Inbound route-map, local router only |
| Make ISP-B a backup for inbound traffic | Inbound | AS-path prepend (3×) | Outbound route-map toward ISP-B |
| Choose which of two links into the *same* ISP is used per prefix | Inbound | MED | Outbound route-map toward ISP-A |
| Ask the ISP to lower its own local preference | Inbound | Provider-defined community (e.g. `64501:70`) | Outbound route-map + `send-community` |
| Prevent becoming a transit AS | Both | Outbound prefix-list / AS-path `^$` filter | All eBGP sessions |

Outbound traffic follows the *routes you receive* (manipulated with weight / local
preference); inbound traffic follows the *routes you advertise* (manipulated with
prepend, MED, communities, more-specific prefixes).

### Communities

| Community | Effect |
|---|---|
| `no-export` (65535:65281) | Do not advertise outside the AS (or confederation) |
| `no-advertise` (65535:65282) | Do not advertise to any peer |
| `local-AS` (65535:65283) | Do not advertise outside the sub-AS |
| `internet` | Advertise to all (match-all) |
| `AA:NN` | Provider or enterprise-defined action/tag |

Communities are **not** sent by default on IOS; configure `neighbor x send-community [both|extended]`. Use `ip bgp-community new-format` so they display as `AA:NN`. Match them with `ip community-list` and set with `set community ... additive` (without `additive` existing communities are replaced).

### Route reflectors, peer groups, AS details

- A route reflector (RR) reflects iBGP routes to clients; attributes ORIGINATOR_ID and CLUSTER_LIST prevent loops. Next hop is not changed by reflection.
- Peer groups / peer templates share outbound policy and reduce update generation.
- 4-byte ASNs (RFC 6793) are shown as asplain (`4200000000`) or asdot (`64086.59904`); `bgp asnotation dot` changes display. Old speakers see `AS_TRANS` 23456.
- `neighbor x remove-private-as [all]` strips private ASNs (64512–65534) toward a provider.
- Route refresh (RFC 2918) lets `clear ip bgp x soft in` work without stored copies; `soft-reconfiguration inbound` stores an unmodified copy (`show ip bgp neighbors x received-routes`).

## Configuration Reference

```text
router bgp 65001
 bgp router-id 10.0.0.2
 bgp log-neighbor-changes
 neighbor 10.0.0.1 remote-as 65001
 neighbor 10.0.0.1 update-source Loopback0
 neighbor 203.0.113.5 remote-as 64500
 neighbor 203.0.113.5 password CHANGE_ME_LAB_ONLY        ! TCP MD5 (RFC 2385)
 neighbor 203.0.113.9 remote-as 64501
 address-family ipv4
  network 192.0.2.0 mask 255.255.255.0
  neighbor 10.0.0.1 activate
  neighbor 10.0.0.1 next-hop-self
  neighbor 203.0.113.5 activate
  neighbor 203.0.113.5 route-map ISPA-IN in
  neighbor 203.0.113.5 route-map ISPA-OUT out
  neighbor 203.0.113.9 activate
  neighbor 203.0.113.9 send-community
  neighbor 203.0.113.9 route-map ISPB-OUT out
!
route-map ISPA-IN permit 10
 set local-preference 200
!
route-map ISPB-OUT permit 10
 match ip address prefix-list OUR-PREFIXES
 set as-path prepend 65001 65001 65001
 set community 64501:70
!
route-map ISPA-OUT permit 10
 match ip address prefix-list LOW-HALF
 set metric 150
route-map ISPA-OUT permit 20
 match ip address prefix-list OUR-PREFIXES
```

## Verification Commands

| Command | Look for |
|---|---|
| `show ip bgp summary` | State/PfxRcd column: a number = Established; text = state |
| `show ip bgp neighbors x` | BGP state, hold time, capabilities (route refresh, 4-byte AS), last reset reason, `Community attribute sent to this neighbor` |
| `show ip bgp` | `*>` best, `i` internal, Next Hop, Metric (MED), LocPrf, Weight, Path, origin code |
| `show ip bgp 198.51.100.0/25` | All paths with attributes; reason in `best` marker; communities |
| `show ip bgp neighbors x advertised-routes` | What you actually send (after outbound policy) |
| `show ip bgp neighbors x routes` / `received-routes` | Accepted / all received (needs soft-reconfiguration) |
| `show ip bgp community 64501:70` | Prefixes carrying a community |
| `show ip bgp regexp ^64500_` | Paths matching an AS-path pattern |
| `show ip route bgp` | B routes, AD 20 (eBGP) / 200 (iBGP) |
| `debug ip bgp updates` / `debug ip bgp x events` | Policy application and state changes (lab only) |

## Troubleshooting

```mermaid
flowchart TD
    A[BGP problem] --> B{Established?}
    B -- No --> C{State?}
    C -- Idle/Active --> D[Ping peer from update-source; check neighbor IP, remote-as on peer, TCP 179 ACL, multihop/TTL]
    C -- OpenSent/flapping --> E[remote-as, router-id, hold time, MD5 password]
    B -- Yes --> F{Prefix received?}
    F -- No --> G[Peer advertising? outbound filter on peer; network statement matches RIB exactly]
    F -- Yes --> H{Best and installed?}
    H -- No --> I[Next hop reachable? higher-AD source? attribute order]
    H -- Yes --> J[Check advertisement to other peers: iBGP split horizon, communities no-export, outbound policy]
```

| Symptom | Command | Representative output | Root cause | Fix |
|---|---|---|---|---|
| iBGP stuck Active | `show ip bgp summary` | `10.0.0.1  4 65001  0  0  1  0  0 never  Active` | Peer sees source = physical IP, not loopback | `neighbor 10.0.0.1 update-source Loopback0` on both |
| eBGP flaps, NOTIFICATION | `show log` | `%BGP-3-NOTIFICATION: sent to neighbor 203.0.113.1 passive 2/2 (peer in wrong AS) 2 bytes FDE8` | Wrong `remote-as` | Correct ASN |
| Session never comes up, TCP errors | `show log` | `%TCP-6-BADAUTH: Invalid MD5 digest from 203.0.113.1(179) to 203.0.113.2(34567)` | MD5 password mismatch | Same `neighbor password` |
| Route present but not best | `show ip bgp 198.51.100.0` | `Paths: (1 available, no best path)` and `203.0.113.1 (inaccessible)` | iBGP next hop unreachable | `next-hop-self` on border router |
| Network not advertised | `show ip bgp 192.0.2.0` | `% Network not in table` | `network` statement mask not in RIB | Add matching route (e.g. Null0 static) or fix mask |
| Local preference not applied | `show ip bgp` | LocPrf 100 for ISP-A routes | Route-map applied `out` instead of `in`, or no soft refresh | Correct direction, `clear ip bgp * soft in` |
| ISP ignores community | `show ip bgp 192.0.2.0` on ISP | No `Community:` line | `send-community` missing | Add `neighbor x send-community` |
| MED has no effect | `show ip bgp x` | Paths from AS 64500 and 64501 | MED compared only within same neighbor AS | Use prepend/communities, or both links to same AS |
| Enterprise becomes transit | `show ip bgp neighbors ISP advertised-routes` | ISP-B prefixes sent to ISP-A | No outbound filter | Prefix-list or `as-path access-list 1 permit ^$` outbound |

## Knowledge Check

**Q1.** Which attribute is checked first, and is it advertised to peers?

<details><summary>Answer</summary>

Weight (Cisco-specific). It is local to the router and never advertised.

</details>

**Q2.** You want all routers in AS 65001 to prefer ISP-A for outbound traffic. Which attribute and direction?

<details><summary>Answer</summary>

Local preference, set inbound on routes received from ISP-A (higher wins, propagated to all iBGP peers).

</details>

**Q3.** Why might MED sent to ISP-A and ISP-B not influence inbound traffic?

<details><summary>Answer</summary>

MED is compared only between paths received from the same neighboring AS; ISP-A never compares it against paths from a different AS unless `bgp always-compare-med` is used.

</details>

**Q4.** An iBGP route shows `(inaccessible)` next hop. Two fixes?

<details><summary>Answer</summary>

Configure `next-hop-self` on the border router toward its iBGP peers, or advertise the external link subnet into the IGP.

</details>

**Q5.** What is the default behaviour of IOS regarding sending communities?

<details><summary>Answer</summary>

Communities are stripped; `neighbor x send-community` is required.

</details>

**Q6.** A neighbor is in Active state. Name three possible causes.

<details><summary>Answer</summary>

No route to the peer or wrong neighbor address; missing `update-source` so the source IP does not match the peer's configuration; ACL blocking TCP 179; eBGP multihop needed; peer missing a neighbor statement.

</details>

**Q7.** Which BGP origin code is preferred?

<details><summary>Answer</summary>

IGP (`i`), then EGP (`e`), then incomplete (`?`, typically redistributed routes).

</details>

**Q8.** What does `set community 64501:70` do to existing communities without `additive`?

<details><summary>Answer</summary>

It replaces them; `additive` appends instead.

</details>

**Q9.** After changing an inbound route-map, nothing happens. Why?

<details><summary>Answer</summary>

Policy applies only to new updates; trigger `clear ip bgp <peer> soft in` (route refresh).

</details>

**Q10.** What prevents loops among route reflector clusters?

<details><summary>Answer</summary>

The ORIGINATOR_ID and CLUSTER_LIST attributes; an RR drops updates containing its own cluster ID.

</details>

## Labs

| Lab | Topic |
|---|---|
| [enarsi-lab-03-01-bgp-path-selection](labs/enarsi-lab-03-01-bgp-path-selection/README.md) | Dual-homed AS 65001: weight, local preference, MED, prepend, communities |

Previous: [02 — Advanced EIGRP](../02-advanced-eigrp/README.md) · Next: [04 — Route Maps and Prefix Lists](../04-route-maps-and-prefix-lists/README.md)

### References

- RFC 4271 — A Border Gateway Protocol 4 (BGP-4): https://www.rfc-editor.org/rfc/rfc4271
- RFC 1997 — BGP Communities Attribute: https://www.rfc-editor.org/rfc/rfc1997
- RFC 4456 — BGP Route Reflection: https://www.rfc-editor.org/rfc/rfc4456
- RFC 6793 — BGP Support for Four-Octet AS Number Space: https://www.rfc-editor.org/rfc/rfc6793
- RFC 5398 — AS Number Reservation for Documentation Use: https://www.rfc-editor.org/rfc/rfc5398
- Cisco, *BGP Best Path Selection Algorithm* — https://www.cisco.com/c/en/us/support/docs/ip/border-gateway-protocol-bgp/13753-25.html

## ملخص بالعربية

يتطلب استكشاف أعطال BGP فهم حالات الجلسة: Idle وActive تشيران غالباً إلى مشكلة في الوصول إلى الجار أو عنوان المصدر (`update-source`) أو حظر منفذ TCP 179، بينما OpenSent أو الانقطاع مع رسالة NOTIFICATION يشير إلى رقم AS خاطئ أو كلمة مرور MD5 مختلفة. في iBGP لا يتغير الـ Next Hop الخارجي، لذلك نستخدم `next-hop-self` على راوتر الحافة.

ترتيب اختيار أفضل مسار: Weight (محلي في الراوتر) ثم Local Preference (على مستوى الـ AS) ثم المسار المُنشأ محلياً ثم أقصر AS-Path ثم Origin ثم أقل MED ثم eBGP قبل iBGP ثم أقل تكلفة IGP ثم أقدم مسار ثم أقل Router ID.

للتحكم في **الحركة الخارجة** من المؤسسة نعدّل المسارات المستلمة (Weight وLocal Preference). وللتحكم في **الحركة الداخلة** نعدّل المسارات المُعلنة: إطالة AS-Path بالأمر prepend، أو MED (يُقارن فقط بين مسارات من نفس الـ AS المجاور)، أو Communities يحددها مزود الخدمة. لا تُرسل Communities افتراضياً ويجب تفعيل `send-community`. ويجب دائماً منع المؤسسة من أن تصبح AS عبور باستخدام فلاتر خارجة.
