# Module 06 — MPLS Fundamentals

**Scope:** Exam — ENARSI 300-410 v1.1 (2.1 Describe MPLS operations: LSR, LDP, label switching, LSP)

ENARSI asks you to *describe* MPLS operations, but every enterprise engineer who
buys an MPLS WAN or runs a campus MPLS core will eventually have to read a label
table. This module explains the label, the forwarding planes, LDP and label
distribution, and then teaches the handful of commands needed to prove that an
LSP works end to end.

## Learning Objectives

- Describe the MPLS label stack entry (label, TC, S, TTL) and where it sits in a frame.
- Distinguish LSR roles: ingress LER (push), transit LSR (swap), egress LER (pop), and penultimate hop popping (PHP).
- Explain the control plane (IGP + LDP → LIB → LFIB) and data plane (CEF FIB/LFIB).
- Describe LDP discovery, session establishment, label advertisement modes and retention.
- Configure LDP on IOS (`mpls ip`, `mpls ldp router-id ... force`, autoconfig, LDP-IGP sync, session protection).
- Verify and troubleshoot LDP neighbors, bindings and the LFIB.
- Explain why a "BGP-free core" works with MPLS.

## Exam Mapping

| ENARSI v1.1 objective | Section |
|---|---|
| 2.1 Describe MPLS operations (LSR, LDP, label switching, LSP) | All sections |
| 2.2 Describe MPLS Layer 3 VPN | Introduced here, detailed in [Module 08](../08-vrf-and-mp-bgp/README.md) |

## Key Concepts

### The label

```text
 0                   1                   2                   3
 0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1
+---------------------------------------+-----+-+---------------+
|                 Label (20)            | TC  |S|    TTL (8)    |
+---------------------------------------+-----+-+---------------+
```

- **Label** 0–1,048,575; values 0–15 reserved: 0 = IPv4 explicit null, 1 = router alert, 2 = IPv6 explicit null, **3 = implicit null** (signalled, never on the wire — means "pop").
- **TC** (formerly EXP) — 3 bits for QoS.
- **S** — bottom of stack; VPN and other services use two or more labels.
- **TTL** — copied from IP at ingress by default (`mpls ip propagate-ttl`); disable to hide the core from traceroute.

The label stack sits between the Layer 2 header and the IP header ("shim"), EtherType 0x8847. Each label adds 4 bytes, so a two-label VPN packet needs 8 extra bytes of MTU (`mpls mtu`).

### Router roles and operations

```mermaid
flowchart LR
    CE1["CE / source<br/>IP packet"] --> PE1["PE1 ingress LER<br/>PUSH 2001"]
    PE1 -- "label 2001" --> P1["P1 LSR<br/>SWAP 2001→3001"]
    P1 -- "label 3001" --> P2["P2 penultimate LSR<br/>POP (implicit null from PE2)"]
    P2 -- "plain IP" --> PE2["PE2 egress LER<br/>IP lookup"]
```

| Term | Meaning |
|---|---|
| LSR | Label switch router — any router forwarding on labels |
| LER / edge LSR | Imposes or disposes labels at the MPLS domain edge |
| FEC | Forwarding equivalence class — set of packets treated the same (in LDP: one IGP prefix) |
| LSP | Label switched path — unidirectional path for one FEC |
| PHP | Penultimate hop popping: egress advertises implicit null (3) so the previous hop pops, saving the egress one lookup |
| Explicit null | Egress advertises label 0 to keep TC bits to the last hop (`mpls ldp explicit-null`) |

### Planes and tables

| Table | Plane | Built from | Show command |
|---|---|---|---|
| RIB | Control | IGP / BGP | `show ip route` |
| LIB | Control | All label bindings from all LDP neighbors + local | `show mpls ldp bindings` |
| FIB | Data | RIB + adjacency (CEF) with outgoing label for IP packets | `show ip cef 10.0.0.4 detail` |
| LFIB | Data | Local label → outgoing label + next hop (only from the IGP next-hop neighbor) | `show mpls forwarding-table` |

LDP uses **liberal label retention** (keeps all received bindings in the LIB) and,
on Ethernet with Cisco IOS, **unsolicited downstream** advertisement with
**independent control**. The LFIB uses only the binding from the neighbor that is
the IGP next hop — that is why MPLS converges as fast as the IGP when an alternate
binding is already stored.

### LDP operation

1. **Discovery:** Hellos to 224.0.0.2 UDP 646 on every `mpls ip` interface every 5 s (hold 15 s). Hellos carry the LDP router ID and an optional *transport address* (default = LDP router ID).
2. **Session:** The router with the higher transport address opens TCP 646 to the other. The transport address must be **reachable** — the most common LDP failure is a router ID (loopback) not advertised in the IGP.
3. **Initialization:** keepalive (default 180 s hold), label space, authentication (TCP MD5, `mpls ldp neighbor x password`).
4. **Advertisement:** each LSR assigns a local label for every IGP prefix in its RIB (except BGP prefixes by default) and sends it to all neighbors.

The LDP router ID is chosen like OSPF's (highest loopback, then highest physical),
but a change only takes effect after the session resets; use
`mpls ldp router-id Loopback0 force`.

### LDP-IGP synchronization and session protection

- **LDP-IGP sync** (`mpls ldp sync` under OSPF/IS-IS): the IGP advertises max metric on a link until LDP is up on it, avoiding black holes when the IGP converges before labels exist.
- **Session protection:** keeps a targeted LDP session (and bindings) alive via an alternate path while a link flaps.
- **Label filtering:** `mpls ldp label allocate global host-routes` limits label allocation to /32 loopbacks — enough for PE-to-PE LSPs and good for scale.

### Why the loopback must be a /32 everywhere

PE loopbacks are the BGP next hops and the FECs. If OSPF advertises a loopback as
/24 (Cisco loopbacks are advertised as /32 only because OSPF treats them as
"loopback" type; `ip ospf network point-to-point` advertises the configured
mask), or if a summary hides the /32, the LSP terminates at the summarizing router
and VPN traffic is dropped there because that router has no VPN label context.

### BGP-free core

With MPLS, PE routers run BGP and impose a label for the BGP next hop (the remote
PE loopback). P routers only switch labels for IGP prefixes, so they need neither
the BGP table nor external routes — the basis of MPLS L3VPN and of many enterprise
"MPLS core" designs.

## Configuration Reference

```text
mpls label range 2000 2999                ! optional: readable labels per router (lab)
mpls label protocol ldp                   ! default on modern IOS
mpls ldp router-id Loopback0 force
!
interface Loopback0
 ip address 10.0.0.2 255.255.255.255
!
interface GigabitEthernet0/0
 mpls ip                                  ! per-interface enable
 mpls mtu 1508                            ! only if the L2 path supports it
!
router ospf 1
 mpls ldp autoconfig area 0               ! alternative to per-interface mpls ip
 mpls ldp sync
!
mpls ldp neighbor 10.0.0.3 password CHANGE_ME_LAB_ONLY
mpls ldp session protection
no mpls ip propagate-ttl forwarded        ! hide core hops from customer traceroute
```

## Verification Commands

| Command | Look for |
|---|---|
| `show mpls interfaces` | Interfaces with `IP: Yes`, `Operational: Yes` |
| `show mpls ldp discovery [detail]` | Hellos sent/received per interface, LDP ID and transport address of peers |
| `show mpls ldp neighbor` | `State: Oper`, TCP connection `10.0.0.2.646 - 10.0.0.3.xxxxx`, addresses bound to peer |
| `show mpls ldp bindings 10.0.0.4 32` | Local binding and remote bindings from each neighbor |
| `show mpls forwarding-table [prefix]` | Local label, outgoing label (`Pop Label`, `No Label`, number), outgoing interface, next hop |
| `show ip cef 10.0.0.4/32 detail` | `nexthop ... label 3001` — label imposed at ingress |
| `traceroute 10.0.0.4 source Lo0` | `[MPLS: Label 2004 Exp 0]` per hop |
| `show mpls ldp igp sync` | Sync state per interface |

## Troubleshooting

| Symptom | Command | Representative output | Root cause | Fix |
|---|---|---|---|---|
| No LDP neighbor, discovery OK | `show mpls ldp discovery detail` | `10.0.0.3:0 ... Transport IP addr: 10.0.0.3` but no session | Transport address (loopback) not reachable | Advertise loopback in IGP |
| No discovery at all on a link | `show mpls interfaces` | Interface missing | `mpls ip` not enabled (or autoconfig area mismatch) | Enable LDP on interface |
| LDP router ID is a physical address | `show mpls ldp neighbor` | `Peer LDP Ident: 10.255.23.2:0` | Loopback created after LDP started, no `force` | `mpls ldp router-id Loopback0 force` |
| Session flaps, TCP auth errors | `show log` | `%TCP-6-BADAUTH: No MD5 digest from 10.0.0.3(646)` | Password on one side only | Matching `mpls ldp neighbor ... password` |
| BGP traffic black-holed in core | `show mpls forwarding-table 10.0.0.4` on a P router | `Untagged` / `No Label` | Next LSR lacks LDP on that link → label removed, P router has no BGP route | Enable LDP on the link, use LDP-IGP sync |
| Large packets dropped | `ping 10.0.0.4 size 1500 df-bit` | Fails; 1492 works | Label overhead exceeds L2 MTU | Raise L2 MTU / `mpls mtu` |
| LSP ends early | `show mpls forwarding-table` | `Pop Label` on a router that is not the penultimate hop | Summary or non-/32 loopback FEC | Advertise /32 loopbacks, no summary of PE loopbacks |

## Knowledge Check

**Q1.** What does label value 3 mean, and does it appear on the wire?

<details><summary>Answer</summary>

Implicit null: the egress LSR asks the upstream LSR to pop the label (PHP). It never appears on the wire.

</details>

**Q2.** Which LDP neighbor initiates the TCP session?

<details><summary>Answer</summary>

The one with the higher transport address (active role).

</details>

**Q3.** Why does LDP keep labels from neighbors that are not the IGP next hop?

<details><summary>Answer</summary>

Liberal retention allows immediate use of an alternate binding when the IGP next hop changes, speeding convergence.

</details>

**Q4.** Which table is used for forwarding labelled packets?

<details><summary>Answer</summary>

The LFIB (`show mpls forwarding-table`).

</details>

**Q5.** How many bytes does a two-label stack add?

<details><summary>Answer</summary>

8 bytes (4 per label).

</details>

**Q6.** What UDP/TCP port does LDP use?

<details><summary>Answer</summary>

646 for both discovery (UDP, 224.0.0.2) and sessions (TCP).

</details>

**Q7.** What problem does LDP-IGP synchronization solve?

<details><summary>Answer</summary>

It prevents the IGP from routing over a link before LDP labels exist on it, avoiding black holes for labelled (e.g. BGP-free core) traffic.

</details>

**Q8.** Why can P routers forward Internet routes they do not know?

<details><summary>Answer</summary>

Ingress PEs label packets with the label for the egress PE's loopback; P routers switch on that label without consulting a BGP table.

</details>

**Q9.** What does `no mpls ip propagate-ttl` change?

<details><summary>Answer</summary>

The ingress LER sets the label TTL to 255 instead of copying the IP TTL, so customer traceroutes do not reveal core hops.

</details>

## Labs

| Lab | Level | Topic |
|---|---|---|
| [enarsi-lab-06-01-mpls-ldp-core](labs/enarsi-lab-06-01-mpls-ldp-core/README.md) | Fundamentals | OSPF + LDP core, label verification, BGP-free core between PE loopbacks |
| [enarsi-lab-06-02-ldp-troubleshooting](labs/enarsi-lab-06-02-ldp-troubleshooting/README.md) | Intermediate | Four LDP tickets in a diamond core: missing LDP, label allocation filter, ACL dropping UDP 646 hellos, LDP router ID on a physical interface, MPLS MTU, LDP-IGP sync |
| [enarsi-lab-06-03-lsp-path-analysis](labs/enarsi-lab-06-03-lsp-path-analysis/README.md) | Advanced | Multi-area core: summarized PE loopback FEC, link-subnet BGP next hop (premature PHP), failover-only black hole; TTL propagation, explicit null, session protection |

Previous: [05 — Route Redistribution](../05-route-redistribution/README.md) · Next: [07 — VPN Technologies](../07-vpn-technologies/README.md)

### References

- RFC 3031 — MPLS Architecture: https://www.rfc-editor.org/rfc/rfc3031
- RFC 3032 — MPLS Label Stack Encoding: https://www.rfc-editor.org/rfc/rfc3032
- RFC 5036 — LDP Specification: https://www.rfc-editor.org/rfc/rfc5036
- RFC 5443 — LDP IGP Synchronization: https://www.rfc-editor.org/rfc/rfc5443
- Cisco, *MPLS Label Distribution Protocol Configuration Guide* — https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/mp_ldp/configuration/15-mt/mp-ldp-15-mt-book.html

## ملخص بالعربية

يعتمد MPLS على ملصق (Label) بطول 32 بت يوضع بين ترويسة الطبقة الثانية وترويسة IP، ويتكون من قيمة الملصق (20 بت) وبتات TC للجودة وبت S لنهاية المكدس وTTL. الراوتر الطرفي عند الدخول (Ingress LER) يضيف الملصق (Push)، والراوترات الوسطية (LSR) تستبدله (Swap)، والراوتر قبل الأخير يزيله (Pop) عندما يعلن راوتر الخروج القيمة 3 (Implicit Null) — وهذا ما يسمى PHP.

يبني بروتوكول LDP الملصقات لكل بادئة في IGP: يكتشف الجيران برسائل Hello عبر UDP 646 ثم ينشئ جلسة TCP 646 باستخدام عنوان النقل (عادة Loopback)، لذا يجب أن يكون هذا العنوان معلناً في IGP وإلا فلن تقوم الجلسة. الجدول LIB يحفظ كل الملصقات، والجدول LFIB يستخدم ملصق الجار الذي هو Next Hop في IGP فقط.

من أهم الفوائد مفهوم "النواة الخالية من BGP": الراوترات الطرفية فقط تشغّل BGP، والراوترات الوسطية تمرر الحزم بالملصقات دون معرفة مسارات BGP. ومن الأعطال الشائعة: عدم تفعيل `mpls ip` على واجهة، وLoopback غير معلن، واختلاف MTU، وإعلان Loopback بقناع غير /32.
