# Module 21 — RIP, RIPv2 and RIPng (Distance-Vector Routing)

**Scope:** Supplementary — beyond the current exam blueprint

> RIP is not an objective of CCNA 200-301 v1.1. It is taught here, in **Phase 3** of the
> [routing-before-switching learning path](../../docs/learning-path/NETWORKING-ROUTING-FIRST.md),
> because it is the simplest dynamic routing protocol: the distance-vector ideas it
> exposes (hop counts, timers, split horizon, counting to infinity, summarization)
> make OSPF, EIGRP and BGP far easier to understand. It also still appears on small
> sites, legacy WANs, industrial networks and as an exchange protocol on firewalls and
> load balancers.

Prerequisites: [Module 05 — Subnetting and VLSM](../05-subnetting-and-vlsm/README.md)
and [Module 09 — Static Routing](../09-static-routing/README.md) (routing table,
administrative distance, longest match). Continue with
[Module 10 — OSPF](../10-ospf/README.md) afterwards.

## Learning Objectives

After this module you will be able to:

- Explain how a distance-vector protocol learns routes "by rumour" and why that makes it slow and loop-prone.
- Compare RIPv1 and RIPv2: classful versus classless updates, broadcast versus multicast 224.0.0.9, authentication.
- Explain the four IOS RIP timers (update, invalid, hold-down, flush) and calculate how long a silent failure takes to repair.
- Describe the loop-prevention mechanisms: maximum metric 15/infinity 16, split horizon, route poisoning, poison reverse, hold-down and triggered updates.
- Explain auto-summary, why it breaks discontiguous networks, and disable it.
- Configure RIPv2 with `network`, `passive-interface`, `default-information originate`, MD5 authentication and manual summarization.
- Configure RIPng for IPv6 (FF02::9, UDP 521, per-interface process).
- Read `show ip protocols`, `show ip rip database`, `show ip route rip` and `debug ip rip` output.
- Troubleshoot version mismatches, authentication failures, split-horizon problems on hub-and-spoke networks, auto-summary faults and hop-count limits.
- Compare RIP with OSPF and EIGRP and say when RIP is still acceptable.

## Exam Mapping

| Blueprint item | Relationship to this module |
|---|---|
| RIP, RIPv2, RIPng configuration and operation | **Supplementary — not on the current CCNA 200-301 v1.1 blueprint** |
| CCNA 200-301 v1.1 **3.1.a** Routing protocol code, **3.1.e** administrative distance, **3.1.f** metric, **3.1.g** gateway of last resort | Practised on `R` routes in Labs 21-01 and 21-02 |
| CCNA 200-301 v1.1 **3.2.b** Administrative distance | Lab 21-01 compares RIP (120) with static routes |

> **CCNA v2.0 note:** Cisco announced that v2.0 of the exam goes live on
> 2027-02-03. RIP is not expected to return to the blueprint; confirm on the official
> Cisco exam page. ENARSI and ENCOR do not test RIP either.

## Key Concepts

### Distance-vector routing

A distance-vector router knows only two things about each destination: the
**distance** (metric) and the **vector** (the neighbour to send traffic to). It
periodically sends its whole routing table to its directly connected neighbours, and
each neighbour adds its own cost to every entry. No router ever sees the topology —
every route is a rumour passed hop by hop. This is the opposite of OSPF, where every
router builds the full map itself.

```mermaid
flowchart LR
    R1["R1<br/>10.0.10.0/24 connected<br/>metric 0"] -- "update: 10.0.10.0/24, 1 hop" --> R2["R2<br/>10.0.10.0/24 via R1<br/>metric 1"]
    R2 -- "update: 10.0.10.0/24, 2 hops" --> R3["R3<br/>10.0.10.0/24 via R2<br/>metric 2"]
```

The RIP algorithm is Bellman-Ford: for each destination, keep the neighbour that
advertised the lowest metric; replace it only if the same neighbour sends a new
metric, or another neighbour offers a better one.

### RIP at a glance

| Property | RIPv1 (RFC 1058) | RIPv2 (RFC 2453) | RIPng (RFC 2080) |
|---|---|---|---|
| Address family | IPv4 | IPv4 | IPv6 |
| Transport | UDP 520 | UDP 520 | UDP **521** |
| Updates sent to | Broadcast 255.255.255.255 | Multicast **224.0.0.9** | Multicast **FF02::9**, source link-local |
| Subnet mask in updates | No — **classful** | Yes — **classless**, VLSM and CIDR | Prefix length |
| Next-hop field | No | Yes | Yes (separate next-hop entry) |
| Route tag | No | Yes | Yes |
| Authentication | No | Plain text or MD5 (Cisco key chain) | None in the protocol; relies on IPsec |
| Metric | Hop count, 1–15; 16 = unreachable | Same | Same |
| Administrative distance (IOS) | 120 | 120 | 120 |
| Routes per message | 25 | 25 (24 with authentication) | Limited by the link MTU |

### Timers

| Timer | IOS default | What happens |
|---|---|---|
| **Update** | 30 s (with a small random jitter) | Every router sends its full table to its neighbours |
| **Invalid** | 180 s | No update for a route in this time → route marked *possibly down*, metric 16, advertised as unreachable |
| **Hold-down** | 180 s | Starts when the route becomes invalid: updates with an **equal or worse** metric for that route are ignored (Cisco extension; not in RFC 2453) |
| **Flush** | 240 s | No update in this time since the last valid one → route removed from the table |

Change them only consistently on all routers: `timers basic 30 180 180 240` under
`router rip`. RIPng's IOS defaults are update 30, expire (invalid) 180, hold-down 0,
garbage-collection 120 (`timers 30 180 0 120` under `ipv6 router rip`).

**Link-down versus silent failure.** If a directly connected interface goes down,
the router removes the connected route and sends a **triggered (flash) update**
immediately — convergence takes seconds. If a neighbour simply stops sending (a
filtered link, a hung process, a fault on a switch in between), nothing is triggered:
the route survives until the invalid timer expires (180 s) and, because of hold-down,
a worse backup path is not accepted until the route is flushed. A silent failure can
take **about four minutes** to repair with default timers. Lab 21-01 measures this.

### Loop prevention

Because every router trusts its neighbour, a lost route can circulate forever with an
increasing metric (**counting to infinity**). RIP limits the damage with several
mechanisms:

| Mechanism | How it works |
|---|---|
| **Maximum hop count** | 15 is the largest usable metric; 16 means unreachable, so counting to infinity stops at 16. It also limits RIP networks to 15 router hops in diameter. |
| **Split horizon** | Never advertise a route out of the interface through which it was learned. Enabled by default on IOS interfaces (`ip split-horizon`). |
| **Route poisoning** | When a route fails, advertise it with metric 16 instead of just dropping it, so neighbours learn the failure quickly. |
| **Poison reverse** | A router that hears a poisoned route answers back toward the sender with the route at metric 16, overriding split horizon for that one route, so both sides agree it is dead. |
| **Hold-down** | For 180 s after a route goes invalid, ignore equal-or-worse news about it, so stale information from a neighbour that has not heard yet cannot resurrect it. |
| **Triggered updates** | Send a change immediately instead of waiting for the next 30 s update. |

```mermaid
sequenceDiagram
    participant R1
    participant R2
    participant R3
    Note over R3: LAN 10.0.30.0/24 fails
    R3->>R2: Triggered update: 10.0.30.0/24 metric 16 (route poisoning)
    R2->>R3: 10.0.30.0/24 metric 16 (poison reverse)
    R2->>R1: Triggered update: 10.0.30.0/24 metric 16
    Note over R1,R2: Hold-down: ignore worse news for 180 s
    Note over R1,R3: Split horizon: R1 never tells R2 about routes it learned from R2
```

**Split horizon on hub-and-spoke networks.** On a non-broadcast multi-access (NBMA)
network — Frame Relay, a DMVPN mGRE tunnel, or any segment where the spokes cannot
hear each other — the hub learns every spoke route on **one** interface. Split horizon
then forbids it to send those routes back out of the same interface, so spokes never
learn each other's networks. The fix is `no ip split-horizon` on the hub's multipoint
interface only (IOS disables it by default on Frame Relay main interfaces). Lab 21-03
reproduces this.

### RIPv1 versus RIPv2

RIPv1 updates carry no mask. A RIPv1 router assumes the classful mask at a major
network boundary, and inside the same major network assumes the mask of the
interface the update arrived on. That makes VLSM and discontiguous networks
impossible. RIPv2 adds the mask, a next-hop field, route tags, multicast and
authentication.

| IOS configuration | Sends | Accepts |
|---|---|---|
| `router rip` only (no `version`) | v1 | v1 and v2 |
| `version 2` | v2 | v2 only |
| `version 1` | v1 | v1 only |
| Interface `ip rip send version 1 2` / `ip rip receive version 1 2` | Overrides per interface | Overrides per interface |

A v2-only router silently ignores v1 updates; `debug ip rip` shows
`ignored v1 packet from ... (illegal version)`.

### Auto-summary and discontiguous networks

With **auto-summary**, a router that sends an update out of an interface in a
different major (classful) network summarises its subnets to the classful boundary:
172.16.2.0/24 is advertised as 172.16.0.0/16 out of a 10.x link. RIPv1 always does
this; RIPv2 does it unless you configure `no auto-summary`. (The IOS default for RIPv2
has varied between releases; configure it explicitly and check
`show ip protocols` → "Automatic network summarization is (not) in effect".)

```mermaid
flowchart LR
    R2["R2<br/>LAN 172.16.2.0/24"] -- "advertises 172.16.0.0/16" --> HUB["Hub<br/>10.0.123.0/24<br/>172.16.0.0/16 via R2 AND R3<br/>(equal cost — wrong half the time)"]
    R3["R3<br/>LAN 172.16.3.0/24"] -- "advertises 172.16.0.0/16" --> HUB
```

When subnets of one major network are separated by a different major network
(**discontiguous network**), both sides advertise the same classful summary and the
receiver load-balances between them, so part of the traffic (depending on the CEF
hash of source and destination) goes to the wrong side and is dropped. Always use `no auto-summary` and summarise manually where you actually want it.

### Passive interfaces

`passive-interface` stops RIP **sending** updates on an interface, but the router
still **receives and processes** updates there and still advertises the connected
subnet if a `network` statement covers it. (This differs from OSPF, where passive
stops Hellos completely and no neighbour can form.) Use it on LANs facing hosts;
`passive-interface default` followed by `no passive-interface` on transit links is the
safest pattern. To send unicast updates to a specific router on a passive interface,
add `neighbor <ip>`.

### Default route origination

`default-information originate` under `router rip` advertises 0.0.0.0/0 to
neighbours. IOS RIP originates it whether or not the router itself has a default route,
so pair it with a static default toward the provider (or use a route-map to make it
conditional). Receivers install `R* 0.0.0.0/0 [120/1]` and set their **gateway of last
resort**.

### Manual summarization

```text
interface GigabitEthernet0/0
 ip summary-address rip 10.3.10.0 255.255.254.0
```

The summary is advertised out of that interface with the lowest metric of its
component routes, and the component routes are suppressed on that interface. RIPv2
on IOS cannot summarise beyond the classful boundary (no supernet such as
172.16.0.0/12 with `ip summary-address rip`). Auto-summary must be off for manual
summaries to behave predictably.

### Authentication (RIPv2)

```text
key chain RIP-KEYS
 key 1
  key-string CHANGE_ME_LAB_ONLY
!
interface GigabitEthernet0/0
 ip rip authentication mode md5
 ip rip authentication key-chain RIP-KEYS
```

Without `mode md5`, IOS uses plain-text authentication (the key is visible in a
packet capture). For MD5 both sides must use the same **key ID** and key string; a
mismatch makes the receiver drop the update (`invalid authentication` in
`debug ip rip`). Authentication uses the first route entry of each message, so an
authenticated update carries 24 routes instead of 25.

### RIPng (RIP next generation) for IPv6

RIPng is configured per interface and identified by a **process name** that is only
locally significant:

```text
ipv6 unicast-routing
ipv6 router rip RIPNG
!
interface GigabitEthernet0/0
 ipv6 address 2001:db8:ffff:12::1/64
 ipv6 rip RIPNG enable
 ipv6 rip RIPNG default-information originate
```

- Updates go to **FF02::9** on UDP **521**, sourced from the link-local address; the
  next hop in the IPv6 routing table is therefore a `FE80::` address.
- There is no `network` command and no auto-summary; every interface is enabled
  explicitly. Summaries use `ipv6 rip <name> summary-address <prefix>/<len>`.
- Metric handling on IOS: the receiving router adds the interface `metric-offset`
  (default 1) to every received route, so a prefix one router away usually shows
  `[120/2]` — different from RIPv2's `[120/1]` for the same position. Do not compare
  RIPv2 and RIPng metrics directly.
- `default-information originate` advertises ::/0 in addition to other routes;
  `default-information only` advertises ::/0 alone.
- RIPng has no protocol authentication; RFC 2080 relies on IPsec.

### RIP compared with OSPF and EIGRP

| | RIPv2 | OSPFv2 | EIGRP |
|---|---|---|---|
| Algorithm | Distance-vector (Bellman-Ford) | Link-state (Dijkstra SPF) | Advanced distance-vector (DUAL) |
| Metric | Hop count (max 15) | Cost from bandwidth | Composite (bandwidth, delay) |
| Updates | Full table every 30 s | Event-driven LSAs, refresh every 30 min | Event-driven, partial, bounded |
| Convergence | Slow: seconds (link down) to minutes (silent failure) | Fast (seconds) | Very fast with feasible successors |
| Neighbour relationship | None — just listens | Hellos, adjacencies | Hellos, adjacencies |
| Scale | ≤ 15 hops, small networks | Hierarchical areas, large networks | Large networks |
| AD (IOS) | 120 | 110 | 90 internal / 170 external |
| Standard | Open | Open | Cisco, published as RFC 7868 |

RIP is acceptable for small, stable, low-change networks or where a simple, widely
supported protocol is needed to exchange a few routes with a non-Cisco device. Use
OSPF or EIGRP for anything larger.

## Configuration Reference

### RIPv2 for IPv4

```text
router rip
 version 2                                   ! send and receive v2 only
 no auto-summary                             ! advertise real subnets
 passive-interface default                   ! no updates anywhere...
 no passive-interface GigabitEthernet0/0     ! ...except on transit links
 network 10.0.0.0                            ! classful: enables RIP on every 10.x interface
 default-information originate               ! advertise 0.0.0.0/0
 timers basic 30 180 180 240                 ! defaults shown; keep consistent everywhere
 maximum-paths 4                             ! equal-hop load sharing (default 4)
!
ip route 0.0.0.0 0.0.0.0 203.0.113.1
```

The `network` command takes a **classful** network: `network 10.1.2.0` is stored as
`network 10.0.0.0`. To leave one 10.x interface out of RIP, make it passive (it
is still advertised) or filter it with a `distribute-list`.

### Interface-level options

```text
interface GigabitEthernet0/0
 ip rip authentication mode md5
 ip rip authentication key-chain RIP-KEYS
 ip summary-address rip 10.3.10.0 255.255.254.0
 no ip split-horizon                         ! only on a hub's multipoint interface
 ip rip send version 1 2                     ! migration from v1
 ip rip receive version 1 2
```

### Unicast updates and metric manipulation

```text
router rip
 passive-interface GigabitEthernet0/0
 neighbor 10.0.123.1                         ! unicast updates to one router
 offset-list 10 in 2 GigabitEthernet0/1      ! add 2 hops to routes matching ACL 10
!
access-list 10 permit 10.0.30.0 0.0.0.255
```

### RIPng

```text
ipv6 unicast-routing
ipv6 router rip RIPNG
 maximum-paths 4
!
interface Loopback1
 ipv6 address 2001:db8:3:10::1/64
 ipv6 rip RIPNG enable
interface GigabitEthernet0/0
 ipv6 address FE80::3 link-local
 ipv6 address 2001:db8:ffff:23::2/64
 ipv6 rip RIPNG enable
 ipv6 rip RIPNG summary-address 2001:db8:3:10::/63
```

### Operational commands

```text
clear ip route *                             ! flush and relearn (disruptive, lab use)
debug ip rip                                 ! updates sent and received
debug ip rip events                          ! summary events only
debug ipv6 rip
undebug all
```

## Verification Commands

| Command | What to look for |
|---|---|
| `show ip protocols` | "Routing Protocol is rip", timers and when the next update is due, send/receive version per interface, key chain, "Automatic network summarization is not in effect", networks, passive interfaces, routing information sources with last update time, distance 120 |
| `show ip route rip` | `R` routes with `[120/hops]`, next hop and age (reset every 30 s while updates arrive) |
| `show ip route 0.0.0.0` / `show ip route \| include Gateway` | `R*` default and the gateway of last resort |
| `show ip rip database` | Every prefix RIP knows, including summaries and directly connected networks, with the advertising neighbour |
| `debug ip rip` | `sending v2 update to 224.0.0.9 via ...`, received updates with metrics, `ignored ... (illegal version)`, `(invalid authentication)` |
| `show ipv6 protocols` / `show ipv6 rip RIPNG` | RIPng process, port 521, multicast group FF02::9, timers, interfaces |
| `show ipv6 rip RIPNG database` | IPv6 prefixes with metric and link-local next hop |
| `show ipv6 route rip` | `R` IPv6 routes `[120/n]` via `FE80::...` |
| `show key chain` | Key IDs and lifetimes in the key chain |

## Troubleshooting

```mermaid
flowchart TD
    A["Missing RIP route"] --> B{"Route in neighbour's<br/>show ip rip database?"}
    B -- No --> B1["Originator: network statement,<br/>interface up, not filtered"]
    B -- Yes --> C{"debug ip rip on receiver:<br/>update arrives?"}
    C -- "Nothing received" --> C1["Sender interface passive? ACL on UDP 520?<br/>Split horizon on hub? Layer 1/2"]
    C -- "ignored ... illegal version" --> C2["Version mismatch: version 2 on both<br/>or ip rip send/receive version"]
    C -- "ignored ... invalid authentication" --> C3["Key chain: mode, key ID, key string"]
    C -- "Received, metric 16" --> C4["Unreachable: more than 15 hops,<br/>offset-list, or poisoned route"]
    C -- "Received, not installed" --> D{"Better source?"}
    D --> D1["Lower AD (static, OSPF, EIGRP) or longer prefix"]
    A --> E{"Classful summary 172.16.0.0/16<br/>from two directions?"}
    E -- Yes --> E1["Auto-summary + discontiguous network → no auto-summary"]
```

| Symptom | Likely cause | Check / fix |
|---|---|---|
| No RIP routes at all | `network` statement missing, interface passive on the sending side, UDP 520 blocked | `show ip protocols`, `show access-lists` |
| Routes only in one direction | One side `version 1`, other `version 2`; interface `ip rip receive version` | `show ip protocols` (send/recv columns), `debug ip rip` |
| `invalid authentication` in debug | Key ID, key string or mode differs | `show key chain`, `show run interface` |
| Pings to a remote subnet work from some sources and fail from others | Auto-summary with a discontiguous network | `show ip route` shows a classful summary via two next hops; `no auto-summary` |
| Spokes cannot reach each other through the hub | Split horizon on a hub multipoint interface | `no ip split-horizon` on the hub interface |
| Far routes missing, near routes present | Hop count above 15 (large network or `offset-list`) | `show ip rip database` shows metric 16 / `inaccessible` |
| Route takes 4 minutes to fail over | Silent failure: invalid + hold-down + flush timers | Expected RIP behaviour; tune timers consistently or move to OSPF/EIGRP |
| RIP route in database but not in table | Better AD route (static 1, OSPF 110) | `show ip route <prefix>` |

### Common mistakes

- Forgetting `version 2` (the router sends v1, classful).
- Forgetting `no auto-summary` on RIPv2.
- Typing a subnet in `network` and expecting only that interface to be enabled — RIP enables the whole classful network.
- Making a transit interface passive: the router still hears its neighbour, so the problem is one-way and confusing.
- Changing timers on one router only.
- Enabling `no ip split-horizon` on point-to-point links "to be safe" — it invites loops.
- Expecting RIPng to use `network` statements or to authenticate updates.

## Knowledge Check

**Q1.** What multicast address and UDP port does RIPv2 use, and which does RIPng use?

<details><summary>Answer</summary>

RIPv2: 224.0.0.9 on UDP 520. RIPng: FF02::9 on UDP 521, sourced from the link-local address.

</details>

**Q2.** Why can RIPv1 not support VLSM?

<details><summary>Answer</summary>

Its updates carry no subnet mask. The receiver has to assume the classful mask or the mask of the receiving interface, so subnets of different lengths in the same major network cannot be described correctly.

</details>

**Q3.** A neighbour stops sending updates without any interface going down. With default IOS timers, roughly when does the route disappear from the routing table, and when is a worse backup route accepted?

<details><summary>Answer</summary>

The route is marked invalid (possibly down) 180 s after the last update and flushed at 240 s. Hold-down (180 s from invalidation) would block a worse route until 360 s, but the flush at 240 s removes the route and hold-down state, so in practice the backup is installed after about 240 s.

</details>

**Q4.** What is the difference between route poisoning and poison reverse?

<details><summary>Answer</summary>

Route poisoning is the originator advertising a failed route with metric 16. Poison reverse is a neighbour that receives the poisoned route sending it back toward the source with metric 16, overriding split horizon for that route, so both agree it is unreachable.

</details>

**Q5.** Two branch routers advertise 172.16.2.0/24 and 172.16.3.0/24 over 10.x links, and the hub shows `R 172.16.0.0/16` via both. What is wrong and how do you fix it?

<details><summary>Answer</summary>

Auto-summary is active and 172.16.0.0 is discontiguous (separated by network 10.0.0.0). Both branches summarise to 172.16.0.0/16. Configure `no auto-summary` on the branch routers (and on every RIPv2 router).

</details>

**Q6.** What does `passive-interface GigabitEthernet0/1` do in RIP, and how is that different from OSPF?

<details><summary>Answer</summary>

RIP stops sending updates out of Gi0/1 but still receives and processes updates there and still advertises the subnet. In OSPF a passive interface sends no Hellos, so no neighbour can form and nothing is received.

</details>

**Q7.** On a hub-and-spoke network the spokes learn the hub's LAN but not each other's. Which feature causes this, and where do you change it?

<details><summary>Answer</summary>

Split horizon on the hub's multipoint interface: it learned both spoke routes on that interface and may not advertise them back out of it. Configure `no ip split-horizon` on the hub's interface only.

</details>

**Q8.** Router R1 has `version 2`; R2 has only `router rip` and `network 10.0.0.0`. Which routes does each learn?

<details><summary>Answer</summary>

R2 sends v1 and accepts v1 and v2, so R2 learns R1's routes. R1 accepts only v2, ignores R2's v1 updates and learns nothing from R2.

</details>

**Q9.** A route appears in `show ip rip database` with metric 16. What does that mean?

<details><summary>Answer</summary>

It is unreachable: either the destination is more than 15 hops away (often because of an `offset-list`) or the route is being poisoned after a failure.

</details>

**Q10.** Which command advertises a default route into RIP, and does the router need its own default route first?

<details><summary>Answer</summary>

`default-information originate` under `router rip`. IOS RIP originates 0.0.0.0/0 even without a local default route, so configure the static default toward the provider as well or traffic is black-holed.

</details>

**Q11.** In an RIPng routing table the next hop is `FE80::1`. Why not a global address?

<details><summary>Answer</summary>

RIPng sends updates from the interface's link-local address, and receivers use that source as the next hop.

</details>

## Labs

| Lab | Level | Purpose | Difficulty |
|---|---|---|---|
| [ccna-lab-21-01-ripv2-basics](labs/ccna-lab-21-01-ripv2-basics/README.md) | Fundamentals | RIPv2 on three routers: version, `no auto-summary`, passive LANs, hop-count path choice, `show ip rip database`, `debug ip rip`, AD versus static routes, link-down versus silent-failure convergence | Beginner |
| [ccna-lab-21-02-ripv2-auth-default-ripng](labs/ccna-lab-21-02-ripv2-auth-default-ripng/README.md) | Intermediate | MD5 authentication with key chains, `passive-interface default`, default route origination, manual summarization, dual-stack with RIPng | Intermediate |
| [ccna-lab-21-03-rip-troubleshooting](labs/ccna-lab-21-03-rip-troubleshooting/README.md) | Advanced | Five-fault hunt: auto-summary with discontiguous networks, receive-version mismatch, MD5 key-ID mismatch, split horizon on hub-and-spoke, hop-count limit through an offset-list | Advanced |

Related: [Module 09 — Static Routing](../09-static-routing/README.md) (administrative distance);
[Module 10 — OSPF](../10-ospf/README.md) (link-state contrast);
[ENCOR 04 — EIGRP](../../ccnp-enterprise/encor/04-eigrp/README.md).

### References

- RFC 1058 — Routing Information Protocol: <https://www.rfc-editor.org/rfc/rfc1058>
- RFC 2453 — RIP Version 2: <https://www.rfc-editor.org/rfc/rfc2453>
- RFC 2080 — RIPng for IPv6: <https://www.rfc-editor.org/rfc/rfc2080>
- RFC 2082 — RIP-2 MD5 Authentication: <https://www.rfc-editor.org/rfc/rfc2082>
- Cisco — Routing Information Protocol (RIP) support documents: <https://www.cisco.com/c/en/us/support/docs/ip/routing-information-protocol-rip/13788-3.html>
- Cisco CCNA 200-301 exam topics: <https://learningnetwork.cisco.com/s/ccna-exam-topics>

## ملخص بالعربية

بروتوكول RIP هو أبسط بروتوكولات التوجيه الديناميكي من نوع Distance-Vector: كل راوتر
يرسل جدول التوجيه كاملاً إلى جيرانه المباشرين كل 30 ثانية، ويضيف كل جار قفزة واحدة إلى
المقياس (Hop Count). لا يرى أي راوتر شكل الشبكة كاملاً، بل يعتمد على ما يخبره به جاره.
الموضوع ليس ضمن منهج CCNA 200-301 v1.1 الحالي، لكنه يشرح أفكاراً أساسية تسهّل فهم OSPF وEIGRP.

- **الإصدارات:** RIPv1 لا يرسل قناع الشبكة (Classful) ويستخدم Broadcast. أما RIPv2 فيرسل القناع (Classless) ويستخدم العنوان 224.0.0.9 ويدعم المصادقة. ويعمل RIPng مع IPv6 على العنوان FF02::9 والمنفذ UDP 521، ويُفعّل على كل واجهة على حدة.
- **المقياس:** أقصى قيمة 15 قفزة، والقيمة 16 تعني أن الشبكة غير قابلة للوصول. المسافة الإدارية 120.
- **المؤقتات:** Update كل 30 ثانية، وInvalid بعد 180، وHold-down لمدة 180، وFlush بعد 240 ثانية. لذلك قد يستغرق التعافي من عطل صامت نحو أربع دقائق.
- **منع الحلقات:** Split Horizon (لا تُعلن المسار من الواجهة التي تعلّمته منها)، وRoute Poisoning (إعلان المسار المعطّل بمقياس 16)، وPoison Reverse، وHold-down، والتحديثات الفورية Triggered Updates.
- **التلخيص التلقائي:** الأمر `auto-summary` يلخّص الشبكات إلى الحدود Classful ويسبب مشاكل مع الشبكات غير المتصلة (Discontiguous)، لذا نستخدم دائماً `no auto-summary` ونلخّص يدوياً بالأمر `ip summary-address rip`.
- **Passive Interface:** في RIP يوقف الإرسال فقط، ويبقى الراوتر يستقبل التحديثات ويعلن الشبكة، بخلاف OSPF.
- **المسار الافتراضي:** `default-information originate` يعلن المسار 0.0.0.0/0 حتى لو لم يملك الراوتر مساراً افتراضياً.
- **المصادقة:** في RIPv2 تُستخدم Key Chain مع `ip rip authentication mode md5`، ويجب تطابق رقم المفتاح (Key ID) والنص على الطرفين.
- **Hub-and-Spoke:** على الشبكات من نوع NBMA يجب تعطيل Split Horizon على واجهة الـ Hub فقط بالأمر `no ip split-horizon`.
- **أوامر التحقق:** `show ip protocols` و`show ip rip database` و`show ip route rip` و`debug ip rip`، ولـ IPv6: `show ipv6 rip` و`show ipv6 route rip`.
