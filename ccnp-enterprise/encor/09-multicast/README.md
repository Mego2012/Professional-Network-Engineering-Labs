# Module 09 — IP Multicast

**Scope:** Exam — ENCOR 350-401 v1.2 (Infrastructure: IP Services — describe multicast protocols such as RPF check, PIM SM, IGMP v2/v3, SSM, bidir and MSDP). The exam level is *describe*; the hands-on configuration in this module's lab is included to make the concepts concrete.

Multicast delivers one stream to many receivers without the sender duplicating
packets and without flooding every segment. This module explains multicast
addressing, how hosts signal interest with IGMP, how routers build distribution
trees with PIM, why the RPF check is central to loop prevention, and where SSM,
Bidir-PIM and MSDP fit.

## Learning Objectives

- Explain multicast addressing (IPv4 and MAC) and the address ranges reserved for specific uses.
- Describe IGMPv2 and IGMPv3 operation and IGMP snooping on switches.
- Explain shared trees (*,G) and source trees (S,G), and the role of the rendezvous point (RP).
- Describe PIM sparse mode join, register and SPT-switchover procedures.
- Explain the RPF check and predict which interface passes it.
- Describe SSM, Bidir-PIM and MSDP and when each is used.
- Configure and verify PIM-SM with a static RP and IGMP (supplementary depth).

## Exam Mapping

| ENCOR v1.2 topic (Infrastructure → IP Services) | Depth | Covered in |
|---|---|---|
| Describe multicast protocols: RPF check | Describe | Key Concepts → RPF |
| PIM SM | Describe | Key Concepts → PIM sparse mode |
| IGMP v2/v3 | Describe | Key Concepts → IGMP |
| SSM, bidir, MSDP | Describe | Key Concepts → SSM, Bidir, MSDP |
| PIM-SM / static RP configuration | Supplementary hands-on | Configuration Reference; Lab 09-01 |

> Objective wording follows the published ENCOR blueprint; v1.2 (live since
> 2026-03-19) removed wireless items, so numbering may differ — confirm on the
> official Cisco exam page.

## Key Concepts

### Addressing

| Range | Use |
|---|---|
| 224.0.0.0/24 | Local network control (TTL 1, never routed): 224.0.0.1 all hosts, .2 all routers, .5/.6 OSPF, .9 RIPv2, .10 EIGRP, .13 PIMv2, .18 VRRP, .22 IGMPv3, .102 HSRPv2 |
| 224.0.1.0/24 | Internetwork control (routed): 224.0.1.39/.40 Auto-RP |
| 232.0.0.0/8 | Source-Specific Multicast (SSM) |
| 233.0.0.0/8 | GLOP (AS-based allocation) |
| 239.0.0.0/8 | Administratively scoped (private, like RFC 1918) |

**MAC mapping:** the multicast MAC prefix is `01:00:5e` followed by the low 23
bits of the group address. Because 5 bits of the 28-bit group are lost, 32 IP
groups map to the same MAC (e.g. 224.1.1.1 and 239.129.1.1 both map to
`01:00:5e:01:01:01`).

### IGMP

| Version | Key behaviour |
|---|---|
| IGMPv1 | Membership reports and general queries; no leave message (timeout) |
| IGMPv2 | Adds **leave group** (to 224.0.0.2), group-specific query, querier election (lowest IP), max response time |
| IGMPv3 | Adds **source filtering** (INCLUDE/EXCLUDE source lists) — required for SSM; reports sent to 224.0.0.22 |

The router with the lowest IP on a segment is the IGMP **querier**; general
queries go to 224.0.0.1 every 60 seconds by default.

**IGMP snooping** lets a Layer 2 switch listen to IGMP reports and forward a
group only to ports with receivers (and to multicast-router ports) instead of
flooding it to the whole VLAN.

### Distribution trees

| Tree | Notation | Root | Pros / cons |
|---|---|---|---|
| Source tree / shortest-path tree (SPT) | (S,G) | Source | Optimal path; state per source |
| Shared tree (RPT) | (*,G) | Rendezvous point | Less state; possibly suboptimal path via RP |

### RPF check

A router accepts a multicast packet only if it arrives on the interface it
would use to send **unicast** traffic back towards the source (or towards the RP
for the shared tree). Packets failing the check are dropped silently. This
prevents loops and duplicates. The RPF interface is derived from the unicast RIB
(or from static mroutes / MBGP if configured); with ECMP, the path with the
highest PIM neighbour IP is chosen.

### PIM sparse mode

```mermaid
sequenceDiagram
    participant RCV as Receiver
    participant LHR as Last-hop router (R3)
    participant RP as RP (R2)
    participant FHR as First-hop router (R1)
    participant SRC as Source
    RCV->>LHR: IGMP report (*,239.1.1.1)
    LHR->>RP: PIM (*,G) Join hop by hop
    SRC->>FHR: Multicast data
    FHR->>RP: PIM Register (data unicast-encapsulated)
    RP->>FHR: (S,G) Join towards source
    RP->>FHR: Register-Stop once native traffic arrives
    RP->>LHR: Data down the shared tree
    LHR->>FHR: (S,G) Join (SPT switchover, threshold 0)
    LHR->>RP: (S,G,RPT) Prune
```

- **Explicit join model:** traffic only flows where downstream routers have joined.
- **DR:** on each LAN the PIM router with the highest priority (then highest IP) is the designated router; the DR on the source LAN registers sources, the DR on the receiver LAN sends joins.
- **SPT switchover:** by default Cisco last-hop routers join the source tree as soon as the first packet arrives (`ip pim spt-threshold 0`); `infinity` keeps traffic on the shared tree.
- **RP discovery:** static (`ip pim rp-address`), Auto-RP (Cisco), or BSR (standard). The RP address must be identical on all routers and reachable via unicast.
- **PIM dense mode** floods and prunes — obsolete for most enterprise designs.

### SSM, Bidir and MSDP

| Feature | What it does | When to use |
|---|---|---|
| SSM (232/8) | Receivers specify (S,G) with IGMPv3; LHR joins the SPT directly — no RP, no shared tree | One-to-many with known sources (IPTV, market data) |
| Bidir-PIM | Single bidirectional shared tree per group through the RP; no (S,G) state, no registers | Many-to-many with many sources (collaboration, trading floors) |
| MSDP | RPs in different PIM domains exchange Source-Active messages over TCP 639 | Inter-domain multicast; **Anycast RP** redundancy inside one domain |

### Beyond the exam

- **Anycast RP** with MSDP (or PIM Anycast RP, RFC 4610) for RP redundancy.
- **Multicast boundaries** (`ip multicast boundary`) and TTL scoping.
- **PIM over GRE/DMVPN** and multicast VPN (mVPN) in MPLS networks.
- **IPv6 multicast:** MLD replaces IGMP; embedded-RP addresses.

## Configuration Reference

PIM-SM with a static RP (IOS 15.x; on IOS-XE some platforms require `ip multicast-routing distributed`):

```text
ip multicast-routing
ip pim rp-address 10.0.0.2
interface GigabitEthernet0/1
 ip pim sparse-mode
interface Loopback0
 ip pim sparse-mode            ! required on the RP's RP address interface
```

Receiver-side LAN with IGMPv3 and SSM:

```text
ip pim ssm default             ! enables SSM for 232.0.0.0/8
interface GigabitEthernet0/0
 ip pim sparse-mode
 ip igmp version 3
```

Simulating a receiver on a router for testing:

```text
interface GigabitEthernet0/0
 ip igmp join-group 239.1.1.1
```

Keep traffic on the shared tree (for testing or Bidir-like behaviour):

```text
ip pim spt-threshold infinity
```

## Verification Commands

| Command | What to look for |
|---|---|
| `show ip pim neighbor` | PIM neighbours per interface, DR priority |
| `show ip pim interface` | PIM mode, neighbour count, DR address |
| `show ip pim rp mapping` | RP for each group range and how it was learned (static, Auto-RP, BSR) |
| `show ip igmp groups` | Groups joined on each interface, last reporter |
| `show ip igmp interface Gi0/0` | IGMP version, querier, timers |
| `show ip mroute` | (*,G) and (S,G) entries, flags (`S` sparse, `C` connected, `T` SPT, `J` join SPT, `F` register, `P` pruned), incoming interface and RPF neighbour, outgoing interface list |
| `show ip rpf 10.0.100.10` | RPF interface and neighbour towards a source |
| `show ip mroute count` | Packet counts per (S,G) — proves forwarding |
| `mtrace 10.0.100.10 10.0.10.10 239.1.1.1` | Reverse-path trace from receiver to source |

## Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| No (*,G) on the RP | LHR has no RP mapping, PIM not enabled on a hop, IGMP not received | `show ip pim rp mapping`, `show ip pim neighbor` along the path |
| (S,G) on FHR with `F` (register) flag but RP never forwards | RP cannot reach the source (RPF failure) or `ip pim sparse-mode` missing on the RP loopback | `show ip rpf <source>` on the RP |
| Traffic arrives but is dropped | RPF failure: multicast arrives on an interface that is not the unicast path to the source | `show ip mroute count` (RPF failed counter), `show ip rpf`; fix unicast routing or add `ip mroute` |
| Only some receivers get the stream | IGMP snooping without a querier, or TTL too low | `show ip igmp snooping`; increase source TTL |
| SSM group not forwarded | Receiver uses IGMPv2 | `ip igmp version 3` on receiver interfaces |
| Different RP on different routers | Static RP mismatch | Use the same `ip pim rp-address` everywhere |

## Knowledge Check

**Q1.** What is the RPF check?

<details><summary>Answer</summary>

A router accepts a multicast packet only if it arrives on the interface that the unicast routing table uses to reach the packet's source (or the RP for shared-tree traffic). Otherwise the packet is dropped, preventing loops.

</details>

**Q2.** What does IGMPv3 add over IGMPv2, and why does SSM need it?

<details><summary>Answer</summary>

Source filtering (INCLUDE/EXCLUDE lists). SSM receivers must specify the source as well as the group so the last-hop router can join the (S,G) tree directly.

</details>

**Q3.** Which address range is reserved for SSM?

<details><summary>Answer</summary>

232.0.0.0/8.

</details>

**Q4.** What is the role of the RP in PIM-SM?

<details><summary>Answer</summary>

It is the root of the shared tree where sources (via register messages from the first-hop DR) and receivers (via (*,G) joins) meet.

</details>

**Q5.** Why do 32 IPv4 multicast groups map to one MAC address?

<details><summary>Answer</summary>

Only the low 23 bits of the 28-bit group ID are copied into the MAC (after `01:00:5e` and a 0 bit), so 5 bits — 32 combinations — are lost.

</details>

**Q6.** When does a Cisco last-hop router switch from the shared tree to the SPT by default?

<details><summary>Answer</summary>

Immediately after receiving the first packet (SPT threshold 0).

</details>

**Q7.** Which protocol lets RPs exchange information about active sources, and what transport does it use?

<details><summary>Answer</summary>

MSDP, using TCP port 639 with Source-Active messages.

</details>

**Q8.** What problem does Bidir-PIM solve?

<details><summary>Answer</summary>

It scales many-to-many applications by using one bidirectional shared tree per group with no (S,G) state and no register process.

</details>

**Q9.** What does IGMP snooping do on a switch?

<details><summary>Answer</summary>

It listens to IGMP messages and forwards multicast frames only to ports with interested receivers (and router ports) instead of flooding them to the whole VLAN.

</details>

## Labs

| Lab | Level | Scope | Topics |
|---|---|---|---|
| [encor-lab-09-02-igmp-snooping-querier-rpf-basics](labs/encor-lab-09-02-igmp-snooping-querier-rpf-basics/README.md) | Fundamentals | Exam (describe-level concepts made hands-on) | IGMPv2/v3 messages, querier vs PIM DR, IGMP snooping, RPF check and RPF failure |
| [encor-lab-09-03-msdp-interdomain-and-bidir](labs/encor-lab-09-03-msdp-interdomain-and-bidir/README.md) | Intermediate | Exam (describe-level concepts made hands-on) | Two PIM-SM domains joined by MSDP, SSM without an RP, PIM bidir with DF election |
| [encor-lab-09-01-pim-sm-static-rp-igmp](labs/encor-lab-09-01-pim-sm-static-rp-igmp/README.md) | Advanced | Exam (describe-level concepts made hands-on) | PIM-SM, static RP, IGMPv2/v3, RPF with ECMP, SPT switchover, SSM |

## References

- RFC 7761, *Protocol Independent Multicast — Sparse Mode (PIM-SM)* — <https://www.rfc-editor.org/rfc/rfc7761>
- RFC 3376, *Internet Group Management Protocol, Version 3* — <https://www.rfc-editor.org/rfc/rfc3376>
- RFC 4607, *Source-Specific Multicast for IP* — <https://www.rfc-editor.org/rfc/rfc4607>
- RFC 3618, *Multicast Source Discovery Protocol (MSDP)* — <https://www.rfc-editor.org/rfc/rfc3618>
- Cisco, *IP Multicast: PIM Configuration Guide* — <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/ipmulti_pim/configuration/xe-16/imc-pim-xe-16-book.html>

## ملخص بالعربية

الإرسال المتعدد (multicast) يوصل تدفقاً واحداً إلى عدة مستقبلين دون أن يكرر المصدر الحزم.
نطاق 224.0.0.0/24 للتحكم المحلي، و232.0.0.0/8 لتقنية SSM، و239.0.0.0/8 للاستخدام الخاص.
عنوان MAC يبدأ بـ `01:00:5e` ويأخذ آخر 23 بت من عنوان المجموعة، لذا تشترك 32 مجموعة في
نفس الـ MAC.

يُعلن المضيف اهتمامه بمجموعة عبر IGMP: الإصدار 2 أضاف رسالة leave واختيار الـ querier،
والإصدار 3 أضاف تحديد المصدر وهو ضروري لـ SSM. تقنية IGMP snooping تجعل المبدّل يرسل
المجموعة فقط إلى المنافذ المهتمة.

بروتوكول PIM sparse mode يبني شجرة مشتركة (*,G) جذرها الـ RP، ثم ينتقل الراوتر الأخير إلى
شجرة المصدر (S,G) فور وصول أول حزمة افتراضياً. فحص RPF يقبل الحزمة فقط إذا وصلت على الواجهة
التي يستخدمها جدول التوجيه العادي للوصول إلى المصدر، وهذا يمنع الحلقات والتكرار.

تقنية SSM لا تحتاج RP، وتقنية Bidir-PIM تستخدم شجرة مشتركة ثنائية الاتجاه للتطبيقات متعددة
المصادر، وبروتوكول MSDP يربط الـ RPs بين المجالات أو يوفر Anycast RP. المطلوب في الامتحان
هو الوصف (describe)، والمختبر يضيف تطبيقاً عملياً لترسيخ المفاهيم.
