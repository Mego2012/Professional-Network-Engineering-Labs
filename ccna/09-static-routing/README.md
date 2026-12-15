# Module 09 — Static Routing

**Scope:** Exam — CCNA 200-301 v1.1 (3.1, 3.2, 3.3)

Routers forward packets by consulting a routing table. This module explains how
to read every part of an IOS routing table, the exact order in which a router
chooses between routes (longest prefix match, then administrative distance,
then metric), and how to configure and verify IPv4 and IPv6 static routes —
network, default, host and floating static routes — including the pitfalls of
next-hop versus exit-interface routes.

## Learning Objectives

- Interpret the components of an IPv4 and IPv6 routing table: route source code, prefix, mask, next hop, administrative distance, metric, outgoing interface and gateway of last resort.
- Determine the forwarding decision using longest prefix match, administrative distance and metric.
- Configure IPv4 and IPv6 static network, default, host and floating static routes with next-hop, exit-interface and fully specified syntax.
- Explain recursive route lookup and why exit-interface-only routes on Ethernet are discouraged.
- Design a primary/backup path with a floating static route and verify failover.
- Troubleshoot missing return routes, wrong next hops, recursive failures and floating routes that never install.

## Exam Mapping

| Blueprint item (CCNA 200-301 v1.1) | Covered in |
|---|---|
| 3.1 Interpret the components of routing table (protocol code, prefix, mask, next hop, AD, metric, gateway of last resort) | Key Concepts — Reading the routing table |
| 3.2 Determine how a router makes a forwarding decision by default (longest prefix match, AD, routing protocol metric) | Key Concepts — Forwarding decision |
| 3.3 Configure and verify IPv4 and IPv6 static routing (default route, network route, host route, floating static) | Configuration Reference; Labs 09-01, 09-02 and 09-03 |

> Dynamic routing with OSPF follows in [Module 10](../10-ospf/README.md). Confirm the
> v2.0 objectives (live 2027-02-03) on Cisco's exam page.

## Key Concepts

### Reading the routing table

```text
R1# show ip route
Codes: L - local, C - connected, S - static, R - RIP, O - OSPF, D - EIGRP, B - BGP
       * - candidate default, ...

Gateway of last resort is 10.255.1.2 to network 0.0.0.0

S*    0.0.0.0/0 [1/0] via 10.255.1.2
      10.0.0.0/8 is variably subnetted, 4 subnets, 2 masks
C        10.1.10.0/24 is directly connected, GigabitEthernet0/0
L        10.1.10.1/32 is directly connected, GigabitEthernet0/0
S        10.0.10.0/24 [1/0] via 10.255.1.2
O        10.0.20.0/24 [110/2] via 10.255.1.2, 00:12:31, GigabitEthernet0/1
```

| Element | Example | Meaning |
|---|---|---|
| Route source code | `S`, `O`, `C`, `L`, `S*` | How the route was learned; `*` = candidate default |
| Prefix / mask | `10.0.10.0/24` | Destination network and its length |
| `[AD/metric]` | `[110/2]` | Administrative distance (trustworthiness of the source) / metric (cost within that source) |
| Next hop | `via 10.255.1.2` | Address of the next router |
| Age | `00:12:31` | Time since learned (dynamic routes) |
| Outgoing interface | `GigabitEthernet0/1` | Exit interface |
| Gateway of last resort | `10.255.1.2 to network 0.0.0.0` | Default route in use |
| Local route `L` | `/32` (IPv4) or `/128` (IPv6) | The router's own address on an interface |

### Administrative distance (IOS defaults)

| Source | AD |
|---|---|
| Connected | 0 |
| Static | 1 |
| EIGRP summary | 5 |
| eBGP | 20 |
| EIGRP (internal) | 90 |
| OSPF | 110 |
| IS-IS | 115 |
| RIP | 120 |
| EIGRP external | 170 |
| iBGP | 200 |
| Unusable (never installed) | 255 |

### The forwarding decision

```mermaid
flowchart TD
    A["Packet for destination D arrives"] --> B["Find ALL routes whose prefix contains D"]
    B --> C{"Any match?"}
    C -- No --> X["Drop, send ICMP unreachable"]
    C -- Yes --> D["Use the LONGEST prefix (most specific) — always wins"]
    D --> E["(Route installation earlier chose, for each exact prefix, the lowest AD source, then the lowest metric; equal metrics = ECMP)"]
    E --> F["Recursive lookup of next hop if needed, then forward out the exit interface"]
```

Two different processes are often confused:

1. **Route installation** (control plane): for the *same prefix and length* learned from several sources, the lowest AD wins; within one source, the lowest metric wins; equal metrics can be load-shared (ECMP).
2. **Packet forwarding** (data plane): among *different* installed prefixes that match the destination, the **longest prefix** wins — regardless of AD or metric.

Example: routes `S 10.0.0.0/16 [1/0]`, `O 10.0.10.0/24 [110/2]`, `S* 0.0.0.0/0`.
A packet to 10.0.10.5 uses the OSPF /24 (longest), even though static has a
lower AD — they are different prefixes.

### Static route types

| Type | IPv4 example | IPv6 example |
|---|---|---|
| Network route | `ip route 10.0.10.0 255.255.255.0 10.255.1.1` | `ipv6 route 2001:db8:0:10::/64 2001:db8:ffff:1::1` |
| Default route | `ip route 0.0.0.0 0.0.0.0 10.255.1.1` | `ipv6 route ::/0 2001:db8:ffff:1::1` |
| Host route | `ip route 10.0.0.1 255.255.255.255 10.255.1.1` | `ipv6 route 2001:db8::1/128 2001:db8:ffff:1::1` |
| Floating static (backup) | `ip route 0.0.0.0 0.0.0.0 10.255.2.1 10` | `ipv6 route ::/0 2001:db8:ffff:2::1 10` |
| Summary / discard | `ip route 10.0.0.0 255.255.0.0 Null0` | `ipv6 route 2001:db8::/48 Null0` |

**Next-hop styles:**

| Style | Syntax | Behaviour |
|---|---|---|
| Next hop only (recursive) | `ip route P M 10.255.1.1` | Router looks up 10.255.1.1 in its table to find the exit interface. Works for any next hop, even several hops away |
| Exit interface only | `ip route P M GigabitEthernet0/1` | Route appears as "directly connected". On Ethernet the router ARPs for **every destination** and relies on proxy ARP — avoid; acceptable on point-to-point serial links |
| Fully specified | `ip route P M GigabitEthernet0/1 10.255.1.1` | No recursion, no proxy ARP; route is removed if the interface goes down. **Required** for IPv6 link-local next hops |

**Floating static.** A static route with an AD higher than the primary route's
source (static 1, or a dynamic protocol's AD) stays out of the routing table
while the primary exists and installs automatically when the primary is
withdrawn. A primary static route is withdrawn only when its exit interface goes
down or the next hop becomes unresolvable — a far-end failure behind a switch
leaves the interface up and does **not** trigger failover. Production designs
add IP SLA tracking (`ip route … track 1`) or use a routing protocol.

### Routing is per direction

Every path needs a route on each router in **both** directions. The most common
static-routing fault is a missing return route: pings fail although the forward
path is perfect.

## Configuration Reference

```text
! IPv4 static routes on a branch router (R1)
ip route 0.0.0.0 0.0.0.0 10.255.1.2                          ! primary default, AD 1
ip route 0.0.0.0 0.0.0.0 10.255.2.2 10                       ! floating default, AD 10
ip route 10.0.0.2 255.255.255.255 GigabitEthernet0/1 10.255.1.2   ! fully specified host route
ip route 10.0.0.0 255.255.0.0 10.255.1.2 name HQ-SUMMARY     ! named route (documentation)
!
! IPv6
ipv6 unicast-routing
ipv6 route ::/0 GigabitEthernet0/1 fe80::2                   ! link-local next hop needs interface
ipv6 route ::/0 GigabitEthernet0/2 fe80::2 10                ! floating
ipv6 route 2001:db8::2/128 2001:db8:ffff:1::2                ! host route via global next hop
!
! Permanent route (stays even if the next hop interface goes down) - rarely wise
ip route 192.0.2.0 255.255.255.0 10.255.1.2 permanent
!
! Tracked static (beyond CCNA, shown for context)
ip sla 1
 icmp-echo 10.255.1.2 source-interface GigabitEthernet0/1
 frequency 5
ip sla schedule 1 life forever start-time now
track 1 ip sla 1 reachability
ip route 0.0.0.0 0.0.0.0 10.255.1.2 track 1
```

## Verification Commands

| Command | What to look for |
|---|---|
| `show ip route` | Codes, `[AD/metric]`, next hops, "Gateway of last resort" |
| `show ip route static` | Only static routes — floating routes are **absent** while the primary is up |
| `show ip route 10.0.10.5` | The single entry used for a destination (longest match), with AD, metric and next hop |
| `show ip route 0.0.0.0` | Which default route is installed and its AD |
| `show running-config \| include ip route` | All configured static routes, including inactive floating routes |
| `show ip cef 10.0.10.5` | The forwarding entry actually programmed |
| `show ipv6 route static` / `show ipv6 route ::/0` | IPv6 equivalents |
| `show ip static route` (IOS-XE/15.x) | Static routes with state (active/inactive) |
| `traceroute` / `ping … source` | Path taken and return-path verification |

## Troubleshooting

```mermaid
flowchart TD
    A["Remote network unreachable"] --> B{"show ip route DEST on the first router"}
    B -- "No match" --> B1["Add a static/default route"]
    B -- "Match" --> C{"Next hop reachable? ping next hop / show ip route NEXTHOP"}
    C -- No --> C1["Wrong next-hop address, interface down, recursive failure"]
    C -- Yes --> D{"Traceroute: where does it stop?"}
    D --> E["On the last responding router: missing route onward or missing RETURN route on the next router"]
    E --> F["Check the reverse direction: ping DEST source LAN-interface"]
```

| Fault | Symptom | Diagnose | Fix |
|---|---|---|---|
| Missing return route | One-way connectivity; traceroute stops after the far router | `show ip route <source-LAN>` on the far router | Add route back |
| Wrong next hop (not on a connected subnet and not reachable) | Route not installed (stays inactive) | `show running-config \| include ip route` vs `show ip route static` | Correct next hop |
| Wrong mask | Some hosts in the destination reachable, others not | `show ip route static` | Correct mask |
| Floating route AD lower than primary | Backup path used all the time | `show ip route 0.0.0.0` shows the backup next hop | Raise AD of backup (e.g. 10) |
| Floating route never installs | Failover does not happen when the far end fails | Primary route still present because exit interface is up | Use IP SLA tracking or a routing protocol; in the lab, shut the interface |
| Exit-interface-only route on Ethernet | High ARP table, slow, works only with proxy ARP | `show ip arp` full of remote addresses | Use next-hop or fully specified route |
| IPv6 link-local next hop without interface | `% Interface has to be specified for a link-local nexthop` | — | Add exit interface |

## Knowledge Check

**Q1.** A router has `S 10.1.0.0/16 [1/0]` and `O 10.1.1.0/24 [110/20]`. Which route forwards a packet to 10.1.1.50, and why?

<details><summary>Answer</summary>

The OSPF /24 — longest prefix match always wins between different prefixes; AD only compares routes for the same prefix.

</details>

**Q2.** What do the numbers in `[110/2]` mean?

<details><summary>Answer</summary>

110 is the administrative distance (OSPF) and 2 is the metric (OSPF cost) to the destination.

</details>

**Q3.** Write an IPv4 floating static default route via 203.0.113.1 that is used only if a primary static default route fails.

<details><summary>Answer</summary>

`ip route 0.0.0.0 0.0.0.0 203.0.113.1 5` (any AD greater than 1, e.g. 5 or 10). The primary static has AD 1.

</details>

**Q4.** Write an IPv6 default route through link-local next hop fe80::2 on Gi0/1.

<details><summary>Answer</summary>

`ipv6 route ::/0 GigabitEthernet0/1 fe80::2` — the interface is mandatory with a link-local next hop.

</details>

**Q5.** What is a host route and when is it used?

<details><summary>Answer</summary>

A route to a single address: /32 in IPv4 (`255.255.255.255`) or /128 in IPv6. Used for loopbacks/router IDs, specific servers, or to steer traffic for one host along a different path.

</details>

**Q6.** Why might a floating static route not install even though the primary path is broken?

<details><summary>Answer</summary>

A primary static route stays installed as long as its exit interface is up and its next hop resolves. If the failure is beyond a switch (far-end router down, provider issue), the local interface stays up, so the primary is not withdrawn. IP SLA tracking or a dynamic routing protocol is needed.

</details>

**Q7.** What is the gateway of last resort?

<details><summary>Answer</summary>

The next hop of the default route (0.0.0.0/0 or ::/0) that the router uses when no more specific route matches the destination.

</details>

**Q8.** What is the difference between a recursive static route and a fully specified static route?

<details><summary>Answer</summary>

A recursive route specifies only the next-hop IP; the router performs a second lookup to find the exit interface. A fully specified route gives both exit interface and next hop, so no recursion is needed and it is withdrawn immediately if the interface goes down.

</details>

**Q9.** Which administrative distance values do connected, static, OSPF and eBGP routes have?

<details><summary>Answer</summary>

Connected 0, static 1, eBGP 20, OSPF 110.

</details>

**Q10.** In `show ip route`, what does the `L` code represent?

<details><summary>Answer</summary>

A local route: the router's own interface address as a /32 (IPv4) or /128 (IPv6), used to deliver packets addressed to the router itself.

</details>

## Labs

| Lab | Level | Purpose | Difficulty |
|---|---|---|---|
| [ccna-lab-09-01-static-floating-routes](labs/ccna-lab-09-01-static-floating-routes/README.md) | Fundamentals | IPv4/IPv6 network, default, host and floating static routes with a primary and backup WAN path | Intermediate |
| [ccna-lab-09-02-multisite-summary-routes](labs/ccna-lab-09-02-multisite-summary-routes/README.md) | Intermediate | Hub-and-spoke company: per-site summary routes, default routes, Null0 discard routes and an ISP aggregate (IPv4/IPv6) | Intermediate |
| [ccna-lab-09-03-static-failover-troubleshooting](labs/ccna-lab-09-03-static-failover-troubleshooting/README.md) | Advanced | Five next-hop and failover faults; floating statics behind a carrier switch fixed with IP SLA tracking | Advanced |
| [ccna-lab-09-04-floating-static-backup-for-ospf](labs/ccna-lab-09-04-floating-static-backup-for-ospf/README.md) | Intermediate | IPv4/IPv6 floating statics (AD 130) backing OSPFv2/OSPFv3, failover timing for link-down and silent failures, timer tuning, AD/prefix/return-path mistakes | Intermediate |
| [ccna-lab-09-05-host-route-steering-and-blackholing](labs/ccna-lab-09-05-host-route-steering-and-blackholing/README.md) | Advanced | Symmetric /32 and /128 host routes steering one flow, management and probe host routes, Null0 quarantine, tracked host routes, three host-route faults | Advanced |

Previous: [08 — STP and EtherChannel](../08-stp-and-etherchannel/README.md) · Next: [10 — OSPF](../10-ospf/README.md)

### References

- Cisco — IP Routing: Static Routing Configuration Guide: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/iproute_static/configuration/xe-16/irs-xe-16-book.html>
- Cisco — What Is Administrative Distance?: <https://www.cisco.com/c/en/us/support/docs/ip/border-gateway-protocol-bgp/15986-admin-distance.html>
- Cisco — Route Selection in Cisco Routers: <https://www.cisco.com/c/en/us/support/docs/ip/enhanced-interior-gateway-routing-protocol-eigrp/8651-21.html>
- Cisco — IPv6 Static Routing: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/iproute_static/configuration/xe-16/irs-xe-16-book/ip6-route-static-xe.html>

## ملخص بالعربية

جدول التوجيه هو أساس قرار الراوتر. كل سطر فيه يحتوي رمز المصدر (C متصل، L محلي، S ثابت، O لـ OSPF)،
والبادئة وطولها، وقيمتين بين قوسين [AD/Metric]: المسافة الإدارية (مدى الثقة بالمصدر) والمقياس (التكلفة
داخل نفس المصدر)، ثم عنوان القفزة التالية والواجهة. الـ Gateway of last resort هو المسار الافتراضي
المستخدم عندما لا يوجد تطابق أدق.

قرار التوجيه يتم بترتيب محدد: أولاً أطول تطابق للبادئة (Longest prefix match) ويفوز دائماً بين البادئات
المختلفة، أما المسافة الإدارية فتُستخدم فقط عند تثبيت المسارات للبادئة نفسها من مصادر مختلفة (المتصل 0،
الثابت 1، OSPF 110)، ثم المقياس داخل نفس البروتوكول.

أنواع المسارات الثابتة: مسار شبكة، ومسار افتراضي (0.0.0.0/0 أو ::/0)، ومسار مضيف (/32 أو /128)،
ومسار عائم (Floating static) بمسافة إدارية أعلى يعمل كاحتياطي ولا يظهر في الجدول إلا عند سقوط المسار
الأساسي. يمكن تحديد القفزة التالية بعنوان IP (بحث تكراري) أو بالواجهة والعنوان معاً (Fully specified)
وهو إلزامي مع عناوين IPv6 من نوع Link-local. انتبه: المسار الثابت لا يسقط إلا إذا سقطت الواجهة، ولا بد
دائماً من مسار عودة في الاتجاه المعاكس. للتحقق: `show ip route` و`show ip route static` و`traceroute`.
