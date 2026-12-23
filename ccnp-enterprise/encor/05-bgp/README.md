# Module 05 — BGP Fundamentals

**Scope:** Exam — ENCOR 350-401 v1.2 (Infrastructure: Layer 3 — configure and verify eBGP between directly connected neighbours, best-path selection algorithm and neighbour relationships). iBGP design, loopback peering, next-hop-self and policy tuning are marked **Beyond the exam** and continue in [ENARSI 03 — BGP Policy and Path Selection](../../enarsi/03-bgp-policy-and-path-selection/README.md).

BGP is the routing protocol between autonomous systems and, increasingly,
inside large enterprises and data centres. This module explains how BGP
sessions form, how routes enter the BGP table, how the best path is chosen and
how an enterprise connects to one or two providers. Architecture background is
in [docs/architecture/bgp-architecture.md](../../../docs/architecture/bgp-architecture.md).

## Learning Objectives

- Explain BGP as a path-vector protocol and distinguish eBGP from iBGP.
- Describe the BGP finite-state machine and diagnose sessions stuck in Idle, Active or OpenSent.
- Configure eBGP between directly connected neighbours and advertise prefixes with `network` statements.
- List the best-path selection steps in order and predict the chosen path.
- Use weight and local preference to influence outbound traffic and AS-path prepending to influence inbound traffic (supplementary).
- Explain iBGP split horizon, the next-hop issue and why loopback peering needs `update-source` and `next-hop-self` (supplementary).
- Explain private ASNs and `remove-private-as`.

## Exam Mapping

| ENCOR v1.2 topic (Infrastructure → Layer 3) | Depth | Covered in |
|---|---|---|
| Configure and verify eBGP between directly connected neighbours | Exam | Configuration Reference; Lab 05-01 tasks 1–3 |
| Best-path selection algorithm | Exam | Key Concepts → Best-path selection |
| Neighbour relationships (states, requirements) | Exam | Key Concepts → Sessions |
| iBGP, loopback peering, next-hop-self, local preference, prepending | Supplementary (ENARSI) | Beyond the exam; Lab 05-01 tasks 4–6 |

> Objective wording follows the published ENCOR blueprint; v1.2 (live since
> 2026-03-19) removed wireless items, so numbering may differ — confirm on the
> official Cisco exam page.

## Key Concepts

### Path-vector, eBGP and iBGP

BGP (RFC 4271) runs over **TCP port 179** and carries prefixes with *path
attributes*. The AS_PATH attribute lists every AS a route has crossed; a router
rejects any route containing its own ASN, which is BGP's inter-AS loop
prevention.

| | eBGP | iBGP |
|---|---|---|
| Peers | Different ASNs | Same ASN |
| Default TTL | 1 (directly connected) | 255 |
| AD | 20 | 200 |
| Next hop when advertising | Set to self | Unchanged (from eBGP) |
| AS_PATH | Own ASN prepended | Unchanged |
| Re-advertise learned routes to | All peers | eBGP peers only (iBGP split horizon) |

Because of iBGP split horizon, iBGP routers need a **full mesh** (or route
reflectors / confederations — ENARSI topics).

### Sessions

```mermaid
stateDiagram-v2
    [*] --> Idle
    Idle --> Connect: start, TCP initiated
    Connect --> OpenSent: TCP up, OPEN sent
    Connect --> Active: TCP failed, retry
    Active --> OpenSent: TCP up
    Active --> Idle: error
    OpenSent --> OpenConfirm: valid OPEN received
    OpenConfirm --> Established: KEEPALIVE received
    Established --> Idle: error / hold timer expired / NOTIFICATION
```

- **Idle** — no route to the neighbour, or administratively shut, or waiting after an error.
- **Active** — TCP connection attempts failing (wrong neighbour IP, ACL blocking 179, the peer has no matching `neighbor` statement, wrong source address).
- **OpenSent/OpenConfirm** problems — ASN mismatch (`%BGP-3-NOTIFICATION ... bad remote-as`), authentication failure, router-ID conflict.

Requirements: reachability to the configured neighbour address, matching
`remote-as` on each side, the TCP session sourced from the address the peer
expects, MD5 password if configured, and TTL sufficient for the hop count
(`ebgp-multihop` or `ttl-security` for non-adjacent eBGP).

Message types: OPEN, UPDATE, KEEPALIVE (60 s default, hold time 180 s), NOTIFICATION, ROUTE-REFRESH.

### Getting routes into BGP

- `network 192.0.2.0 mask 255.255.255.0` — advertised only if an **exact** match exists in the RIB (often a static route to Null0 for aggregates).
- `redistribute` — from an IGP or static (use a route map).
- `aggregate-address` — summary, optionally `summary-only`.

The `show ip bgp` table lists every received path; `>` marks the best path,
which is offered to the RIB (and wins if its AD is lowest).

### Best-path selection

BGP compares paths for the same prefix in this order (Cisco implementation).
Mnemonic: **"We Love Oranges AS Oranges Mean Pure Refreshment"**.

| Step | Attribute | Preference | Scope |
|---|---|---|---|
| 0 | Next hop reachable | Required | — |
| 1 | **W**eight | Highest | Local router only (Cisco) |
| 2 | **L**ocal preference | Highest (default 100) | Whole AS (iBGP) |
| 3 | **O**riginated locally | `network`/`redistribute`/aggregate preferred | Local |
| 4 | **AS** path length | Shortest | Inter-AS |
| 5 | **O**rigin | IGP (`i`) < EGP (`e`) < incomplete (`?`) | Inter-AS |
| 6 | **M**ED | Lowest (compared only from the same neighbour AS by default) | Between two ASes |
| 7 | **P**aths: eBGP over iBGP | eBGP preferred | — |
| 8 | IGP metric to next hop | Lowest | — |
| 9 | Oldest eBGP path, then lowest **R**outer ID, then lowest neighbour address | Tie breakers | — |

Rules of thumb: **outbound** traffic (how you leave your AS) is controlled with
weight (one router) or local preference (whole AS); **inbound** traffic (how
others reach you) is influenced with AS-path prepending, MED, or more-specific
prefixes / communities agreed with the provider.

### Private ASNs

16-bit private ASNs are 64512–65534; 32-bit private ASNs are
4200000000–4294967294. RFC 5398 reserves 64496–64511 and 65536–65551 for
documentation. A provider strips private ASNs before sending routes to the
Internet with `neighbor X remove-private-as`.

### Enterprise connectivity models

```mermaid
flowchart LR
    subgraph AS65001["Enterprise AS 65001"]
        CE1["CE1"] === |"iBGP via loopbacks<br/>next-hop-self"| CE2["CE2"]
    end
    CE1 -- "eBGP" --- ISP1["ISP1<br/>AS 65101"]
    CE2 -- "eBGP" --- ISP2["ISP2<br/>AS 65102"]
    ISP1 -- "eBGP" --- ISP2
```

| Model | Description |
|---|---|
| Single-homed | One link, one ISP — a default route is usually enough |
| Dual-homed | Two links to one ISP |
| Multihomed | Links to two or more ISPs — needs BGP and policy |
| Dual-multihomed | Two links to each of two ISPs |

### Beyond the exam

- **Loopback peering for iBGP:** `neighbor 10.0.0.2 update-source Loopback0`
  makes the session survive the failure of any single physical link, provided
  the IGP carries the loopbacks.
- **Next-hop-self:** routes learned from eBGP keep the external next hop when
  passed to iBGP peers; if the IGP does not carry the external link,
  `neighbor X next-hop-self` on the border router fixes the "next hop
  inaccessible" problem.
- **Synchronization** is disabled by default since IOS 12.2(8)T.
- **Communities, route reflectors, conditional advertisement, BFD** — ENARSI and
  [Project 06 — BGP multihomed enterprise](../../../projects/06-bgp-multihomed-enterprise/README.md).

## Configuration Reference

eBGP between directly connected neighbours (exam level):

```text
router bgp 65001
 bgp router-id 10.0.0.1
 bgp log-neighbor-changes
 neighbor 203.0.113.1 remote-as 65101
 neighbor 203.0.113.1 description ISP1
 address-family ipv4
  network 192.0.2.0 mask 255.255.255.0
  neighbor 203.0.113.1 activate
 exit-address-family
ip route 192.0.2.0 255.255.255.0 Null0
```

iBGP over loopbacks and policy (supplementary):

```text
router bgp 65001
 neighbor 10.0.0.2 remote-as 65001
 neighbor 10.0.0.2 update-source Loopback0
 address-family ipv4
  neighbor 10.0.0.2 activate
  neighbor 10.0.0.2 next-hop-self
  neighbor 203.0.113.1 route-map FROM-ISP1 in
!
route-map FROM-ISP1 permit 10
 set local-preference 200
```

AS-path prepending towards a backup provider:

```text
route-map TO-ISP2 permit 10
 set as-path prepend 65001 65001
router bgp 65001
 address-family ipv4
  neighbor 203.0.113.5 route-map TO-ISP2 out
```

Apply policy changes without resetting the session: `clear ip bgp 203.0.113.1 soft in` / `soft out`.

## Verification Commands

| Command | What to look for |
|---|---|
| `show ip bgp summary` | Neighbour, AS, uptime; a number in State/PfxRcd means Established and prefixes received; a word (Idle, Active) means not established |
| `show ip bgp neighbors 203.0.113.1` | BGP state, hold/keepalive timers, last reset reason, TCP ports |
| `show ip bgp` | All paths; `*` valid, `>` best, `i` internal; Next Hop, Metric (MED), LocPrf, Weight, Path, Origin code |
| `show ip bgp 198.51.100.0/25` | Every path with attributes and "best #N" |
| `show ip bgp neighbors X advertised-routes` | What you send to a peer |
| `show ip bgp neighbors X received-routes` | Pre-policy view (needs `soft-reconfiguration inbound`) |
| `show ip route bgp` | `B` routes, AD 20 (eBGP) or 200 (iBGP) |

## Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Neighbour stuck in Active | No TCP: wrong neighbour IP, missing reverse `neighbor`, ACL on 179, source address mismatch | `show ip bgp neighbors`, `ping` with source, `debug ip bgp` |
| Neighbour Idle | No route to peer, `neighbor shutdown`, max-prefix exceeded | `show ip route <peer>`; `show ip bgp neighbors` reset reason |
| `bad remote-as` NOTIFICATION | `remote-as` mismatch | Correct `remote-as` |
| Loopback iBGP never comes up | Missing `update-source`, loopback not in IGP | `show tcp brief`; add `update-source Loopback0` |
| eBGP over loopbacks fails | TTL 1 | `ebgp-multihop 2` or `ttl-security hops 1` + static routes |
| Prefix not advertised | No exact RIB match for `network` | `show ip route 192.0.2.0 255.255.255.0`; add Null0 static |
| Route in BGP table but not best / not in RIB | Next hop unreachable (iBGP) | `show ip bgp <prefix>` "inaccessible"; `next-hop-self` |
| Policy change has no effect | Session not refreshed | `clear ip bgp * soft` |

## Knowledge Check

**Q1.** What does a numeric value in the State/PfxRcd column of `show ip bgp summary` mean?

<details><summary>Answer</summary>

The session is Established and that many prefixes have been received. A word such as Idle or Active means the session is not established.

</details>

**Q2.** Which BGP state indicates repeated TCP connection failures?

<details><summary>Answer</summary>

Active — the router is trying to (re)open the TCP session to the neighbour and failing.

</details>

**Q3.** Put these in best-path order: local preference, AS-path length, weight, MED.

<details><summary>Answer</summary>

Weight, local preference, AS-path length, MED.

</details>

**Q4.** What is the scope of weight versus local preference?

<details><summary>Answer</summary>

Weight is Cisco-specific and local to the router; it is never advertised. Local preference is carried to all iBGP peers and influences the whole AS.

</details>

**Q5.** A `network 192.0.2.0 mask 255.255.255.0` statement does not advertise anything. Why?

<details><summary>Answer</summary>

There is no exact match for 192.0.2.0/24 in the RIB. Add a route (often `ip route 192.0.2.0 255.255.255.0 Null0`).

</details>

**Q6.** Why does an iBGP peer show an eBGP-learned route as "inaccessible"?

<details><summary>Answer</summary>

iBGP does not change the next hop, so the next hop is the external peer's address, which the IGP does not carry. Use `next-hop-self` on the border router or advertise the link into the IGP.

</details>

**Q7.** Which mechanism prevents routing loops between autonomous systems?

<details><summary>Answer</summary>

AS_PATH loop detection: a router discards updates that already contain its own ASN.

</details>

**Q8.** Which attribute would you change to influence how traffic from the Internet enters your AS?

<details><summary>Answer</summary>

AS-path prepending (or MED towards a single provider, or more-specific prefixes/communities). Weight and local preference only affect outbound traffic.

</details>

**Q9.** What is the default TTL of eBGP packets and why does it matter?

<details><summary>Answer</summary>

TTL 1, so eBGP peers must be directly connected unless `ebgp-multihop` or `ttl-security` is configured.

</details>

**Q10.** What range are 16-bit private ASNs in?

<details><summary>Answer</summary>

64512–65534.

</details>

## Labs

| Lab | Level | Scope | Topics |
|---|---|---|---|
| [encor-lab-05-02-ebgp-direct-neighbors-basics](labs/encor-lab-05-02-ebgp-direct-neighbors-basics/README.md) | Fundamentals | Exam | Directly connected eBGP sessions and states, `network` with a Null0 anchor, no-transit prefix-list, reading the BGP table |
| [encor-lab-05-03-ebgp-best-path-and-session-hardening](labs/encor-lab-05-03-ebgp-best-path-and-session-hardening/README.md) | Intermediate | Exam | Best-path algorithm one attribute at a time (weight, LP, AS path, origin, MED), inbound/outbound policy, MD5, GTSM, timers, maximum-prefix |
| [encor-lab-05-01-ebgp-ibgp-path-selection](labs/encor-lab-05-01-ebgp-ibgp-path-selection/README.md) | Advanced | Exam (tasks 4–6 supplementary) | eBGP with two ISPs, iBGP loopback peering, next-hop-self, weight vs local preference, AS-path prepending |

## References

- RFC 4271, *A Border Gateway Protocol 4 (BGP-4)* — <https://www.rfc-editor.org/rfc/rfc4271>
- RFC 6996, *Autonomous System (AS) Reservation for Private Use* — <https://www.rfc-editor.org/rfc/rfc6996>
- RFC 5398, *AS Number Reservation for Documentation Use* — <https://www.rfc-editor.org/rfc/rfc5398>
- Cisco, *BGP Best Path Selection Algorithm* — <https://www.cisco.com/c/en/us/support/docs/ip/border-gateway-protocol-bgp/13753-25.html>

## ملخص بالعربية

بروتوكول BGP هو بروتوكول path vector يعمل فوق TCP على المنفذ 179 ويحمل البادئات مع
خصائص (attributes). يمنع الحلقات بين الأنظمة المستقلة عبر الـ AS_PATH: يرفض الراوتر أي
مسار يحتوي رقم الـ AS الخاص به. الـ eBGP بين أنظمة مستقلة مختلفة (AD 20 و TTL 1)، والـ
iBGP داخل نفس النظام (AD 200) ولا يعيد نشر مسارات iBGP إلى جيران iBGP آخرين.

حالات الجلسة: Idle ثم Connect/Active ثم OpenSent ثم OpenConfirm ثم Established. البقاء في
Active يعني فشل اتصال TCP (عنوان خاطئ، ACL، عنوان مصدر غير متوقع).

اختيار أفضل مسار بالترتيب: Weight الأعلى (محلي)، ثم Local Preference الأعلى (لكل الـ AS)،
ثم المسار المُنشأ محلياً، ثم أقصر AS_PATH، ثم Origin، ثم أقل MED، ثم eBGP قبل iBGP، ثم
أقل IGP metric، ثم معايير كسر التعادل. الـ Weight و Local Preference يتحكمان في حركة
الخروج، أما AS-path prepending فيؤثر على حركة الدخول.

الأمر `network` لا ينشر البادئة إلا إذا وُجد تطابق تام في جدول التوجيه. في iBGP عبر
الـ loopback نحتاج `update-source` و `next-hop-self`، وهذه تفاصيل إضافية تُدرس بعمق في
ENARSI. أرقام الـ AS الخاصة 64512–65534.
