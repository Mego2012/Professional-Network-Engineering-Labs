# Module 04 — Route Maps, Prefix Lists and Route Filtering

**Scope:** Exam — ENARSI 300-410 v1.1 (1.2 Troubleshoot route maps; 1.3 loop prevention by filtering; 1.6 policy-based routing; 1.11.e BGP policies)

Almost every ENARSI routing ticket ends at a filter: a prefix list with a wrong
`le`, a route map with no permit clause, an AS-path regular expression that
matches too much. This module treats the matching and filtering toolkit as a
language and teaches you to read it precisely.

## Learning Objectives

- Write and evaluate IPv4/IPv6 prefix lists with `ge` and `le` exactly.
- Explain route-map logic: sequence order, permit/deny, multiple `match` statements (AND across types, OR within a type), `continue`, and the implicit deny.
- Apply distribute lists in EIGRP, OSPF and BGP and know what each one filters.
- Write AS-path access lists using Cisco regular expressions (`^`, `$`, `_`, `.`, `*`, `+`, `[ ]`).
- Use route maps for redistribution, BGP attribute setting, tagging and policy-based routing (PBR).
- Troubleshoot filters with `show ip prefix-list detail`, `show route-map` counters and BGP `regexp` tools.

## Exam Mapping

| ENARSI v1.1 objective | Section |
|---|---|
| 1.2 Route map for any routing protocol (attributes, tagging, filtering) | Route maps |
| 1.3 Loop prevention (filtering, tagging, split horizon, route poisoning) | Distribute lists, tags; lab 04-03 (split horizon, poisoning) |
| 1.4 Redistribution (route maps at the boundary) | Labs 04-02, 04-03; Module 05 |
| 1.6 Policy-based routing | PBR |
| 1.11.e BGP inbound/outbound filtering, path manipulation | AS-path ACLs, BGP filter order |

## Key Concepts

### ACLs vs prefix lists

A standard ACL used as a route filter matches the **network address** only (the
wildcard is applied to the prefix, not its length). An extended ACL used in a
distribute list for IGP can match prefix and mask (`permit ip 10.0.0.0 0.0.0.0 255.255.255.0 0.0.0.0`
matches exactly 10.0.0.0/24), but it is awkward. Prefix lists match **prefix and length** natively.

### Prefix-list evaluation

`ip prefix-list NAME seq N permit|deny A.B.C.D/len [ge X] [le Y]`

1. The first `len` bits of the candidate must equal the first `len` bits of A.B.C.D.
2. The candidate prefix length must be:
   - exactly `len` if neither `ge` nor `le` is given;
   - between `ge` and 32 if only `ge`;
   - between `len` and `le` if only `le`;
   - between `ge` and `le` if both.
3. Rule: `len < ge ≤ le ≤ 32` (IOS rejects violations).
4. First match wins; an **implicit deny** ends every list; an empty or non-existent list referenced by a route map *permits all* in some contexts — always create lists before referencing them.

| Entry | Matches | Does not match |
|---|---|---|
| `10.0.0.0/8` | 10.0.0.0/8 only | 10.1.0.0/16 |
| `10.0.0.0/8 le 24` | 10.0.0.0/8 … any /24 inside 10/8 | 10.1.1.0/25 |
| `10.0.0.0/8 ge 24` | Any /24–/32 inside 10/8 | 10.1.0.0/16 |
| `10.0.0.0/8 ge 16 le 24` | /16 through /24 inside 10/8 | 10.0.0.0/8, 10.1.1.0/25 |
| `0.0.0.0/0` | Default route only | Everything else |
| `0.0.0.0/0 le 32` | Every prefix | — |
| `0.0.0.0/0 ge 25` | Every prefix /25 or longer | /24 and shorter |
| `172.16.0.0/16 ge 25 le 26` | /25 and /26 inside 172.16/16 | 172.16.4.0/28 |

### Route-map logic

```mermaid
flowchart TD
    A[Route enters route-map] --> B{seq 10 matches?}
    B -- yes, permit --> P1[Apply set, ACCEPT]
    B -- yes, deny --> D1[REJECT]
    B -- no --> C{seq 20 matches?}
    C -- yes --> P2[permit/deny as configured]
    C -- no --> E[... next sequence]
    E --> F[No match anywhere: implicit DENY]
```

- A clause with **no match** statement matches everything (use it as the final "permit the rest").
- Multiple values on one `match` line are ORed: `match ip address prefix-list A B`.
- Different `match` types in the same clause are ANDed: `match ip address prefix-list A` + `match community X`.
- A `deny` clause's `set` statements are ignored.
- The **permit/deny of the ACL or prefix list** decides whether the route *matches*; the **permit/deny of the route-map clause** decides what happens. A prefix-list `deny` entry inside a `route-map deny` clause means "does not match this clause" — the route continues to the next sequence.
- `continue [seq]` (BGP) evaluates further clauses after a match to apply additional `set` actions.

### Distribute lists by protocol

| Protocol | `distribute-list ... in` | `distribute-list ... out` |
|---|---|---|
| EIGRP | Filters received updates before the topology table | Filters advertised updates (per interface optional), also redistributed routes when `out <protocol>` |
| OSPF | Filters SPF results going into the **local RIB** only; LSDB unchanged | Only on ASBR for redistributed routes (`distribute-list out bgp 65001`) |
| BGP | `neighbor x distribute-list ACL in|out` — standard ACL on prefix; prefer `prefix-list` | Same |

### AS-path access lists and regular expressions

| Regex | Meaning | Example match |
|---|---|---|
| `^$` | Empty AS path — locally originated | Our own prefixes |
| `^65003$` | Originated by directly connected AS 65003 | `65003` |
| `^65003_` | Learned from AS 65003 (any origin) | `65003 64512` |
| `_65003$` | Originated by AS 65003 (anywhere) | `65002 65003` |
| `_65003_` | AS 65003 anywhere in the path | `65002 65003 64512` |
| `^65002(_[0-9]+)*$` | Neighbor 65002 and anything behind it | `65002`, `65002 64600` |
| `^[0-9]+$` | Exactly one AS (direct customers/peers) | `64500` |
| `^(65002_)+$` | 65002 with prepends only | `65002 65002 65002` |

`_` matches a space, comma, braces, start or end of string. Test with `show ip bgp regexp <expr>` before applying: it shows exactly what the filter will see.

### BGP filter order

Inbound: `distribute-list`/`prefix-list` → `filter-list` (AS path) → `route-map`. All configured filters must permit the route. Outbound applies the same order. Only one of `distribute-list` and `prefix-list` may be used per neighbor per direction.

### Tags and policy-based routing

Route maps can `set tag` on redistribution and `match tag` elsewhere — the main loop-prevention tool in Module 05. PBR uses a route map on an ingress interface (`ip policy route-map PBR`) with `match ip address <ACL>` and `set ip next-hop` / `set ip next-hop verify-availability` / `set interface` / `set ip default next-hop` (used only when no explicit RIB route exists, i.e. only the default). Packets not matching are routed normally. Locally generated traffic needs `ip local policy route-map`.

## Configuration Reference

```text
! Prefix lists
ip prefix-list R2-SHORT seq 5 permit 172.16.0.0/16 le 24
ip prefix-list R2-LONG  seq 5 permit 172.16.0.0/16 ge 25 le 26
ip prefix-list LOCAL-OUT seq 5 permit 10.4.0.0/16
!
! AS-path lists
ip as-path access-list 10 permit ^65003$
ip as-path access-list 20 permit ^65002(_[0-9]+)*$
!
! BGP inbound policy with tiers
route-map R2-IN permit 10
 match ip address prefix-list R2-SHORT
 set local-preference 150
route-map R2-IN permit 20
 match ip address prefix-list R2-LONG
 set local-preference 50
!
router bgp 65001
 address-family ipv4
  neighbor 10.255.12.2 filter-list 20 in
  neighbor 10.255.12.2 route-map R2-IN in
  neighbor 10.255.12.2 route-map TO-EBGP out
!
! OSPF local RIB filter
router ospf 1
 distribute-list prefix NO-LAB in
!
! EIGRP outbound per-interface filter (named mode)
router eigrp ENT
 address-family ipv4 unicast autonomous-system 100
  topology base
   distribute-list prefix HIDE-MGMT out GigabitEthernet0/1
!
! PBR
ip access-list extended GUEST-WEB
 permit tcp 10.0.30.0 0.0.0.255 any eq 443
route-map PBR-GUEST permit 10
 match ip address GUEST-WEB
 set ip next-hop verify-availability 203.0.113.9 1 track 10
interface GigabitEthernet0/3
 ip policy route-map PBR-GUEST
```

## Verification Commands

| Command | Look for |
|---|---|
| `show ip prefix-list detail NAME` | `hit count` per sequence — proves which entry matched |
| `show route-map NAME` | `Policy routing matches: N packets` / per-clause match counts |
| `show ip bgp prefix-list NAME` | Which BGP prefixes a list would match |
| `show ip bgp regexp ^65003$` / `show ip bgp filter-list 10` | AS-path matches |
| `show ip bgp neighbors x routes` vs `received-routes` | Effect of inbound filtering (needs `soft-reconfiguration inbound`) |
| `show ip protocols` | Distribute lists applied per protocol and direction |
| `show ip ospf database` vs `show ip route ospf` | LSDB present but RIB filtered = OSPF distribute-list in |
| `show ip policy`, `debug ip policy` | PBR interface binding and per-packet decisions |

## Troubleshooting

| Symptom | Command | Representative output | Root cause | Fix |
|---|---|---|---|---|
| Only 172.16.0.0/16 accepted, subnets dropped | `show ip prefix-list detail R2-SHORT` | `seq 5 permit 172.16.0.0/16 (hit count: 1)` | Missing `le 24` — exact-length match | `permit 172.16.0.0/16 le 24` |
| All routes from neighbor gone after adding route-map | `show route-map R2-IN` | Only `deny` clauses or permit clause matching nothing | Implicit deny at end | Add final `route-map R2-IN permit 100` with no match (if intended) |
| Prefix denied although prefix list "denies" it inside a `route-map deny` | `show route-map` | Route passes to later permit clause | Prefix-list deny = no match for that clause | Use prefix-list permit for the routes the deny clause should catch |
| Transit routes accepted from R3 | `show ip bgp regexp _65003_` | Paths `65003 65002` | Regex `_65003_` matches AS anywhere | Anchor: `^65003$` |
| OSPF route still reaches downstream routers | `show ip ospf database external` on downstream | LSA present | `distribute-list in` is local only | Filter at ABR/ASBR (filter-list, summary not-advertise, redistribution route-map) |
| Policy change has no effect | `show ip bgp x` attributes unchanged | — | No soft reset | `clear ip bgp x soft in|out` |
| Route-map references missing prefix list | `show route-map` | `match ip address prefix-list R2-LNG` (typo) | Non-existent list (behaviour varies by feature — may match all) | Correct the name |
| PBR not applied to router's own pings | `debug ip policy` | No output | PBR is ingress-only | `ip local policy route-map` |
| `ge`/`le` command rejected | CLI | `% Invalid prefix range for 10.0.0.0/24, make sure: len < ge-value <= le-value` | Bad range | Correct values |

## Knowledge Check

**Q1.** Which of 10.1.0.0/16, 10.1.1.0/24, 10.1.1.0/25, 10.0.0.0/8 match `ip prefix-list X permit 10.0.0.0/8 ge 16 le 24`?

<details><summary>Answer</summary>

10.1.0.0/16 and 10.1.1.0/24. The /25 is too long and the /8 is shorter than `ge 16`.

</details>

**Q2.** What does `ip prefix-list ANY permit 0.0.0.0/0 le 32` match?

<details><summary>Answer</summary>

Every IPv4 prefix, including the default route.

</details>

**Q3.** A route map has one clause: `route-map RM deny 10` / `match ip address prefix-list BAD`. What happens to routes not in BAD?

<details><summary>Answer</summary>

They are denied by the implicit deny at the end. A `route-map RM permit 20` with no match is needed to accept them.

</details>

**Q4.** Two `match` lines of different types in one clause — AND or OR?

<details><summary>Answer</summary>

AND. Multiple values on a single match line are ORed.

</details>

**Q5.** Write a regex matching routes originated by directly connected AS 65003 only.

<details><summary>Answer</summary>

`^65003$`.

</details>

**Q6.** What does `distribute-list prefix NO-LAB in` under `router ospf` change?

<details><summary>Answer</summary>

Only the local routing table. The LSDB and flooding are unchanged.

</details>

**Q7.** In what order are BGP inbound filters applied?

<details><summary>Answer</summary>

Distribute-list or prefix-list, then filter-list, then route-map; all must permit.

</details>

**Q8.** When is `set ip default next-hop` used in PBR?

<details><summary>Answer</summary>

Only when the routing table has no explicit route for the destination (only a default route or none).

</details>

**Q9.** What does `^$` match in an AS-path list and why is it useful outbound?

<details><summary>Answer</summary>

Locally originated routes (empty AS path). Permitting only `^$` outbound prevents an enterprise from becoming a transit AS.

</details>

## Labs

| Lab | Level | Topic |
|---|---|---|
| [enarsi-lab-04-01-route-maps-prefix-lists](labs/enarsi-lab-04-01-route-maps-prefix-lists/README.md) | Fundamentals | Prefix lists with ge/le, tiered route maps, AS-path filters, OSPF distribute list |
| [enarsi-lab-04-02-route-map-prefix-list-fault-hunt](labs/enarsi-lab-04-02-route-map-prefix-list-fault-hunt/README.md) | Intermediate | Four faults: missing `le`, implicit deny in a redistribution route map, ACL instead of prefix list, deny-only distribute list |
| [enarsi-lab-04-03-policy-split-horizon-poisoning-fault-hunt](labs/enarsi-lab-04-03-policy-split-horizon-poisoning-fault-hunt/README.md) | Advanced | `continue`, tags, AS-path regex and communities in BGP → EIGRP policy; split horizon on a hub; route-poisoning capture |

Previous: [03 — BGP Policy and Path Selection](../03-bgp-policy-and-path-selection/README.md) · Next: [05 — Route Redistribution](../05-route-redistribution/README.md)

### References

- Cisco, *IP Routing: BGP Configuration Guide — Connecting to a Service Provider Using External BGP* (filtering chapter): https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/iproute_bgp/configuration/15-mt/irg-15-mt-book.html
- Cisco, *Using Regular Expressions in BGP* — https://www.cisco.com/c/en/us/support/docs/ip/border-gateway-protocol-bgp/13754-26.html
- Cisco, *Policy-Based Routing* configuration guide — https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/iproute_pi/configuration/15-mt/iri-15-mt-book.html

## ملخص بالعربية

قوائم البادئات (Prefix Lists) تطابق عنوان الشبكة وطول القناع معاً: بدون `ge` أو `le` تكون المطابقة على الطول نفسه فقط، و`le` تحدد الحد الأقصى للطول، و`ge` الحد الأدنى، ويجب أن يتحقق الشرط len < ge ≤ le. تنتهي كل قائمة برفض ضمني.

خرائط المسارات (Route Maps) تُقيَّم بالتسلسل وأول تطابق يُطبَّق؛ عبارات match من أنواع مختلفة تُجمع بعلاقة AND، والقيم في السطر نفسه بعلاقة OR، والفقرة التي ليس فيها match تطابق كل شيء. نتيجة الـ ACL أو قائمة البادئات تحدد هل يطابق المسار الفقرة، بينما permit/deny في الفقرة نفسها يحدد قبول المسار أو رفضه.

أداة `distribute-list in` في OSPF تؤثر على جدول التوجيه المحلي فقط ولا تمنع نشر LSA، بينما في EIGRP تمنع دخول التحديثات إلى جدول الطوبولوجيا. قوائم AS-Path تستخدم التعابير النمطية: `^$` للمسارات المحلية و`^65003$` للمسارات التي أنشأها الجار المباشر 65003. يطبق BGP الفلاتر بالترتيب: prefix-list ثم filter-list ثم route-map. أما PBR فيوجه الحزم حسب سياسة على واجهة الدخول.
