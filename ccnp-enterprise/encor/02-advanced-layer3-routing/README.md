# Module 02 — Advanced Layer 3 Routing Concepts

**Scope:** Exam — ENCOR 350-401 v1.2 (Architecture: hardware and software switching mechanisms — CEF, CAM, TCAM, FIB, RIB, adjacency table; Infrastructure: Layer 3 — routing concepts and policy-based routing)

This module explains *how* a router or multilayer switch actually forwards a
packet once routing protocols have done their job: the split between the control
plane (RIB) and data plane (FIB, adjacency table), what CAM and TCAM are used
for, how administrative distance and metrics decide what enters the RIB, and how
policy-based routing (PBR) overrides destination-based forwarding.

## Learning Objectives

- Describe process switching, fast switching and Cisco Express Forwarding (CEF), and why CEF is the default.
- Explain the roles of the RIB, FIB, adjacency table, CAM and TCAM on routers and multilayer switches.
- Predict which route is installed using longest match, administrative distance and metric, in that order.
- Configure floating static routes and explain recursive and fully specified static routes.
- Explain equal-cost multipath (ECMP) and CEF per-destination load sharing.
- Configure and verify policy-based routing with route maps, `set ip next-hop verify-availability` and object tracking.

## Exam Mapping

| ENCOR v1.2 topic | Depth | Covered in |
|---|---|---|
| Architecture — describe hardware and software switching mechanisms (CEF, CAM, TCAM, FIB, RIB, adjacency tables) | Describe | Key Concepts → Forwarding architecture |
| Infrastructure / Layer 3 — compare routing concepts (path selection, metrics, load balancing) | Explain | Key Concepts → Route selection |
| Infrastructure / Layer 3 — describe policy-based routing | Describe | Key Concepts → PBR; Lab 02-01 |

> Objective wording follows the published ENCOR blueprint; v1.2 (live since
> 2026-03-19) removed wireless items, so numbering may differ — confirm on the
> official Cisco exam page. PBR *configuration* with tracking is beyond the
> "describe" level and is marked **Beyond the exam** where relevant; it is
> examined more deeply in ENARSI ([route maps](../../enarsi/04-route-maps-and-prefix-lists/README.md)).

## Key Concepts

### Control plane vs data plane

```mermaid
flowchart LR
    subgraph CP["Control plane (CPU)"]
        OSPF["OSPF LSDB"] --> RIB
        EIGRP["EIGRP topology"] --> RIB
        BGP["BGP table"] --> RIB
        STATIC["Static / connected"] --> RIB["RIB<br/>show ip route"]
        ARP["ARP / ND cache"] --> ADJ
    end
    subgraph DP["Data plane (CEF / ASIC)"]
        FIB["FIB<br/>show ip cef"]
        ADJ["Adjacency table<br/>show adjacency detail"]
    end
    RIB --> FIB
    FIB --> ADJ
    ADJ --> OUT["Rewrite L2 header,<br/>forward out interface"]
```

| Table | Built from | Holds | Where |
|---|---|---|---|
| RIB | Routing protocols, static, connected | Best routes per prefix, possibly recursive next hops | Control plane (software) |
| FIB | RIB, with recursion resolved | Prefix → adjacency, pre-computed | Data plane (software CEF or hardware TCAM) |
| Adjacency table | ARP / IPv6 ND / L2 info | Pre-built Layer 2 rewrite string per next hop | Data plane |
| CAM (MAC address table) | Source-MAC learning | Exact-match MAC → port/VLAN | Switch ASIC (binary CAM) |
| TCAM | FIB, ACLs, QoS policies | Value/mask/result entries with "don't care" bits | Switch/router ASIC (ternary CAM) |

### Switching methods

| Method | How the forwarding decision is made | Notes |
|---|---|---|
| Process switching | CPU looks up the RIB for every packet | Slow; used for packets punted to the CPU (TTL expiry, packets to the router, unsupported features) |
| Fast switching | First packet process-switched, result cached per destination | Historical; cache invalidation caused instability |
| CEF | FIB and adjacency table built *before* traffic arrives | Default on IOS/IOS-XE; implemented in hardware on Catalyst switches |

CEF special adjacencies: **glean** (directly connected subnet, ARP entry missing —
packet punted to trigger ARP), **punt** (send to CPU), **drop**, **discard**
(e.g. Null0) and **null**.

**CAM vs TCAM.** A CAM performs an exact match and returns a result in one
lookup — ideal for MAC addresses. A TCAM stores each entry as value + mask, so
a single lookup returns the first matching entry for longest-prefix match, ACLs
and QoS classification at line rate. TCAM space is finite and partitioned by
SDM templates on Catalyst switches (`show sdm prefer`).

### Route selection

A router decides what to install in the RIB and what to forward with three
different rules — learn which applies when:

1. **Longest prefix match** (forwarding time): the most specific matching FIB entry wins, regardless of protocol.
2. **Administrative distance** (RIB installation): if two sources offer the *same prefix and length*, the lower AD wins.
3. **Metric** (within one protocol): the protocol picks its best path; equal metrics give ECMP.

| Source | Default AD |
|---|---|
| Connected | 0 |
| Static (to next hop or interface) | 1 |
| EIGRP summary | 5 |
| eBGP | 20 |
| EIGRP internal | 90 |
| OSPF | 110 |
| IS-IS | 115 |
| RIP | 120 |
| EIGRP external | 170 |
| iBGP | 200 |
| Unknown / unusable | 255 |

A **floating static route** has an AD higher than the dynamic protocol (e.g.
`ip route 10.0.100.0 255.255.255.0 10.255.2.2 250`) so it only enters the RIB
when the dynamic route disappears.

Static route forms:

- **Recursive** (`ip route P M 10.255.1.2`): the next hop must itself be resolved.
- **Directly attached** (`ip route P M Gi0/1`): only safe on point-to-point links; on Ethernet it relies on proxy ARP.
- **Fully specified** (`ip route P M Gi0/1 10.255.1.2`): recommended on multi-access links.

### ECMP and CEF load sharing

When a protocol installs several equal-cost paths (OSPF and EIGRP default 4,
configurable with `maximum-paths`), CEF shares load **per destination** by
default: a hash of source and destination IP (plus a per-router universal ID)
maps each flow to one path, keeping packets in order. Per-packet load sharing
(`ip load-share per-packet`) causes reordering and is rarely appropriate.
EIGRP additionally supports **unequal-cost** load sharing with `variance` (see
[Module 04](../04-eigrp/README.md)).

### Policy-based routing

PBR forwards packets based on criteria other than the destination address — the
source subnet, protocol, port, DSCP or packet length. A route map is applied
**inbound** on the interface where packets arrive (`ip policy route-map`); it does
not affect locally generated traffic unless `ip local policy route-map` is set.

```mermaid
flowchart TD
    P["Packet arrives on interface<br/>with ip policy route-map"] --> M{"Matches a permit<br/>sequence?"}
    M -- No --> N["Normal destination-based<br/>forwarding (FIB)"]
    M -- Yes --> S{"set ip next-hop<br/>reachable / tracked up?"}
    S -- Yes --> F["Forward to policy next hop"]
    S -- No --> N
```

| `set` clause | Behaviour |
|---|---|
| `set ip next-hop A.B.C.D` | Use this next hop if it is directly connected (in the adjacency table); otherwise fall back to normal routing |
| `set ip next-hop verify-availability A.B.C.D <seq> track <n>` | Use the next hop only while the tracked object is up |
| `set ip default next-hop A.B.C.D` | Only if the RIB has **no** explicit route (default route does not count) |
| `set interface Gi0/2` | Point-to-point interfaces; avoid on Ethernet |
| `set ip next-hop recursive A.B.C.D` | Next hop need not be directly connected |

A `deny` sequence or no match means "route normally" — PBR never drops traffic by itself.

### Beyond the exam

- **CEF polarisation:** with the same hash on every hop, flows can all choose the
  same link downstream; IOS adds a per-router universal ID to the hash to avoid this.
- **PBR in hardware:** Catalyst switches program PBR into TCAM; check the SDM
  template and `show platform` resources, and avoid `set interface` there.
- **IPv6 PBR:** `ipv6 policy route-map` with `match ipv6 address` and `set ipv6 next-hop`.
- **Route recursion loops:** a static route whose next hop resolves through itself is rejected; recursive routing through a GRE tunnel causes `%TUN-5-RECURDOWN` (see [Module 08](../08-vrf-gre-and-ipsec/README.md)).

## Configuration Reference

Floating static route (AD 250) behind OSPF:

```text
ip route 10.0.100.0 255.255.255.0 GigabitEthernet0/2 10.255.2.2 250 name BACKUP-VIA-R3
```

ECMP tuning:

```text
router ospf 1
 maximum-paths 4
ip cef load-sharing algorithm universal
```

PBR with tracked next hop (IOS 15.x / IOS-XE):

```text
ip sla 1
 icmp-echo 10.255.2.2 source-interface GigabitEthernet0/2
 frequency 5
ip sla schedule 1 life forever start-time now
track 1 ip sla 1 reachability
!
ip access-list extended ACL-GUEST
 permit ip 10.1.20.0 0.0.0.255 any
route-map PBR-GUEST permit 10
 match ip address ACL-GUEST
 set ip next-hop verify-availability 10.255.2.2 1 track 1
!
interface GigabitEthernet0/3
 ip policy route-map PBR-GUEST
```

## Verification Commands

| Command | What to look for |
|---|---|
| `show ip route 10.0.100.0` | Source, AD/metric `[110/3]`, all next hops, "traffic share count" |
| `show ip cef 10.0.100.0/24 detail` | FIB entry, recursive resolution, next hops and output interfaces |
| `show ip cef exact-route 10.1.10.11 10.0.100.10` | Which ECMP path a specific flow uses |
| `show adjacency detail` | Rewrite MAC string and packet counters per adjacency |
| `show ip cef switching statistics` | Reasons for packets punted or dropped by CEF |
| `show route-map PBR-GUEST` | Policy routing matches (packets/bytes) per sequence |
| `show ip policy` | Which interfaces have PBR applied |
| `show track 1` / `show ip sla statistics 1` | Tracking state and SLA results |
| `debug ip policy` (lab only, with ACL) | "policy match", "policy routed" or "policy rejected -- normal forwarding" |

## Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Static route in config but not in RIB | Next hop unresolved, or a better-AD route exists | `show ip route <next-hop>`; `show ip route <prefix>` |
| Floating static never takes over | AD not higher than *all* other sources, or the primary route is still present via another path | Compare `[AD/metric]` values |
| Traffic uses only one of two equal paths | Per-destination CEF hashing with few flows | `show ip cef exact-route` for several source/destination pairs |
| PBR counters stay at zero | Policy applied outbound or on the wrong interface; ACL does not match | `show ip policy`; apply `ip policy` on the ingress interface |
| PBR matches but packets follow normal routing | Next hop not directly connected, or tracked object down | `show track`; `show adjacency`; `debug ip policy` |
| Locally generated pings ignore PBR | PBR applies to transit traffic only | `ip local policy route-map` if required |
| High CPU, packets punted | Glean/punt adjacencies, ACL logging, TTL expiry | `show ip cef switching statistics`, `show processes cpu sorted` |

## Knowledge Check

**Q1.** A router has `10.0.0.0/8` via OSPF and `10.0.100.0/24` via a static route with AD 250. Which is used for a packet to 10.0.100.5?

<details><summary>Answer</summary>

The static /24. Longest prefix match is applied first at forwarding time; AD only compares routes for the *same* prefix and length.

</details>

**Q2.** What is the difference between the RIB and the FIB?

<details><summary>Answer</summary>

The RIB is the control-plane routing table with possibly recursive next hops. The FIB is derived from it with recursion resolved and is used by CEF/hardware to forward packets, linked to pre-built adjacencies.

</details>

**Q3.** Why is TCAM used for ACLs and longest-prefix lookups instead of a binary CAM?

<details><summary>Answer</summary>

TCAM entries have a mask (don't-care bits), so one lookup can match ranges and prefixes and return the first/longest match. A binary CAM only does exact matches.

</details>

**Q4.** What is a glean adjacency?

<details><summary>Answer</summary>

A CEF adjacency for a directly connected subnet whose host has no ARP entry yet; packets are punted to the CPU to trigger ARP resolution.

</details>

**Q5.** What is the default AD of eBGP, iBGP and EIGRP external routes?

<details><summary>Answer</summary>

20, 200 and 170 respectively.

</details>

**Q6.** On which interface and in which direction is `ip policy route-map` applied?

<details><summary>Answer</summary>

Inbound, on the interface where the traffic to be policy-routed arrives. It does not apply to locally originated traffic unless `ip local policy` is configured.

</details>

**Q7.** What happens to traffic that matches a PBR `permit` sequence whose `set ip next-hop` is unreachable?

<details><summary>Answer</summary>

It falls back to normal destination-based forwarding. PBR does not drop traffic on its own.

</details>

**Q8.** How does `set ip default next-hop` differ from `set ip next-hop`?

<details><summary>Answer</summary>

`set ip default next-hop` is used only when the RIB has no explicit route for the destination (a default route is ignored for this decision); `set ip next-hop` takes priority over the RIB.

</details>

**Q9.** Why does CEF share load per destination by default rather than per packet?

<details><summary>Answer</summary>

Per-destination (per-flow) hashing keeps packets of the same flow on one path, avoiding reordering that hurts TCP and real-time traffic.

</details>

## Labs

| Lab | Scope | Topics |
|---|---|---|
| [encor-lab-02-01-cef-ad-pbr](labs/encor-lab-02-01-cef-ad-pbr/README.md) | Exam | CEF/FIB/adjacency inspection, ECMP, floating static route, PBR with IP SLA tracking |

## References

- Cisco, *Cisco Express Forwarding Overview* — <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/ipswitch_cef/configuration/xe-16/isw-cef-xe-16-book.html>
- Cisco, *Policy-Based Routing* configuration guide — <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/iproute_pi/configuration/xe-16/iri-xe-16-book/iri-pbr.html>
- Cisco, *What Is Administrative Distance?* — <https://www.cisco.com/c/en/us/support/docs/ip/border-gateway-protocol-bgp/15986-admin-distance.html>
- RFC 2992, *Analysis of an Equal-Cost Multi-Path Algorithm* — <https://www.rfc-editor.org/rfc/rfc2992>

## ملخص بالعربية

يشرح هذا الموديول كيف يمرّر الراوتر الحزم فعلياً. مستوى التحكم (control plane) يبني جدول
التوجيه RIB من البروتوكولات والمسارات الثابتة، ثم يُشتق منه جدول FIB الذي تستخدمه تقنية
CEF مع جدول الـ adjacency الذي يحتوي ترويسة الطبقة الثانية الجاهزة. في المبدّلات تُخزَّن
جداول MAC في ذاكرة CAM (تطابق تام)، بينما تُخزَّن الـ FIB والـ ACL والـ QoS في ذاكرة TCAM
التي تدعم القيمة والقناع معاً.

اختيار المسار يتم بثلاث قواعد: أطول تطابق للبادئة (longest match) عند التمرير، ثم
المسافة الإدارية AD عند المقارنة بين مصادر مختلفة لنفس البادئة، ثم الـ metric داخل
البروتوكول نفسه. المسار الثابت العائم (floating static) له AD أعلى فلا يظهر إلا عند
اختفاء المسار الديناميكي.

التوجيه المبني على السياسة PBR يوجّه الحزم حسب المصدر أو البروتوكول بدلاً من الوجهة،
ويُطبَّق باتجاه الدخول على الواجهة عبر `ip policy route-map`. إذا لم يتطابق شيء أو كان
الـ next-hop غير متاح يعود الراوتر للتوجيه العادي، ويمكن ربطه بـ IP SLA و track للتحقق
من توفر المسار.
