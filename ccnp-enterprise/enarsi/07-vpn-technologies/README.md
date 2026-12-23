# Module 07 — VPN Technologies: GRE, mGRE, NHRP, DMVPN and IPsec

**Scope:** Exam — ENARSI 300-410 v1.1 (2.3 Configure and verify DMVPN single hub: GRE/mGRE, NHRP, IPsec, dynamic neighbor, spoke-to-spoke)

DMVPN gives a hub-and-spoke configuration effort with any-to-any connectivity:
spokes keep one static tunnel to the hub and build spoke-to-spoke tunnels on demand.
ENARSI tests the components — mGRE, NHRP, IPsec protection and the routing
protocol on top — and how phase 1, 2 and 3 differ. Point-to-point GRE and site-to-site
IPsec basics are in [ENCOR 08 — VRF, GRE and IPsec](../../encor/08-vrf-gre-and-ipsec/README.md).

## Learning Objectives

- Explain GRE and multipoint GRE encapsulation, overhead, and recursive routing.
- Describe NHRP registration, resolution, redirect and shortcut, and the NHRP cache.
- Compare DMVPN phase 1, 2 and 3 in control-plane and data-plane terms.
- Configure a single-hub DMVPN phase 3 with EIGRP or OSPF over the tunnel.
- Protect DMVPN with IPsec (IKEv1/IKEv2 profiles, transport mode) and verify SAs.
- Troubleshoot underlay, tunnel, NHRP, IPsec and overlay-routing failures in a layered order.

## Exam Mapping

| ENARSI v1.1 objective | Section |
|---|---|
| 2.3.a GRE/mGRE | GRE and mGRE |
| 2.3.b NHRP | NHRP |
| 2.3.c IPsec | IPsec protection |
| 2.3.d Dynamic neighbor | Hub `ip nhrp map multicast dynamic`, routing over DMVPN |
| 2.3.e Spoke-to-spoke | Phases 2 and 3 |

## Key Concepts

### GRE and mGRE

GRE (RFC 2784) wraps any protocol in a new IP header (protocol 47): 20-byte outer IP
+ 4-byte GRE header (+4 with a tunnel key). Point-to-point GRE needs a
`tunnel destination`; **mGRE** (`tunnel mode gre multipoint`) has none — the
destination for each overlay next hop is looked up in NHRP.

- **Recursive routing:** if the route to the tunnel destination points into the tunnel itself, IOS logs `%TUN-5-RECURDOWN` and shuts the tunnel. Never advertise the underlay (NBMA) addresses over the overlay.
- **Tunnel key:** identifies a tunnel when several share the same source; must match on all routers of one DMVPN cloud.
- **MTU:** GRE + IPsec transport (AES/SHA) costs roughly 60–80 bytes; common values are `ip mtu 1400` and `ip tcp adjust-mss 1360`.

### NHRP

NHRP (RFC 2332) maps **overlay (tunnel) addresses** to **underlay (NBMA) addresses**.

| Message | Sent by | Purpose |
|---|---|---|
| Registration request/reply | Spoke → hub (NHS) | "Tunnel IP 172.16.0.11 is at NBMA 198.51.100.2" |
| Resolution request/reply | Spoke ↔ spoke via hub | Learn the other spoke's NBMA address |
| Redirect (traffic indication) | Hub → spoke (phase 3) | "You sent me traffic for another spoke; resolve it directly" |
| Purge | Any | Remove stale mappings |

The hub is the **Next Hop Server (NHS)**; it learns spokes dynamically, so its
configuration does not change when spokes are added. `ip nhrp map multicast dynamic`
replicates multicast (routing hellos) to every registered spoke. The NHRP
`network-id` is locally significant (it only groups interfaces on one router) — a
mismatch between routers does **not** break DMVPN; the GRE `tunnel key` does.

### DMVPN phases

| | Phase 1 | Phase 2 | Phase 3 |
|---|---|---|---|
| Spoke tunnel mode | Point-to-point GRE | mGRE | mGRE |
| Spoke-to-spoke | Via hub only | Direct, triggered by routing next hop | Direct, triggered by hub redirect |
| Routing requirement | Hub may summarize | Spokes need specific routes with the **original spoke next hop** (EIGRP: `no next-hop-self`, no summary; OSPF: broadcast network type with hub as DR) | Hub can summarize; spokes install NHRP shortcut routes |
| Hub commands | — | `no ip split-horizon eigrp`, `no ip next-hop-self eigrp` | `ip nhrp redirect` |
| Spoke commands | — | — | `ip nhrp shortcut` |
| Scale | Good | Limited (full routes everywhere) | Best (summaries + on-demand) |

### Phase 3 packet walk

```mermaid
sequenceDiagram
    participant S1 as SPOKE1 (10.1.10.0/24)
    participant H as HUB (NHS)
    participant S2 as SPOKE2 (10.2.10.0/24)
    S1->>H: Data to 10.2.10.10 (route 10.0.0.0/8 via hub)
    H->>S2: Forwards data
    H-->>S1: NHRP Redirect (traffic indication)
    S1->>H: NHRP Resolution request for 10.2.10.10
    H->>S2: Forwards resolution request
    S2-->>S1: Resolution reply (172.16.0.12 is at 192.0.2.2, prefix 10.2.10.0/24)
    S1->>S2: IPsec SA built, data now direct
    Note over S1: Installs NHRP route 10.2.10.0/24 via 172.16.0.12 (code H)
```

### IPsec protection

`tunnel protection ipsec profile NAME` encrypts every GRE packet. Because GRE
already provides the outer header, IPsec runs in **transport mode** (saves 20
bytes). With IKEv1 the PSK is usually a wildcard (`address 0.0.0.0 0.0.0.0`) because
spoke addresses are dynamic; production designs prefer IKEv2 with certificates.
Spoke-to-spoke tunnels build their own SAs on demand.

| Layer | Must match on both ends |
|---|---|
| IKE phase 1 | Encryption, hash/integrity, authentication method, DH group, PSK (or certificates) |
| IPsec phase 2 | Transform set (ESP cipher and integrity), mode, PFS group if configured |
| Firewall/ACL | UDP 500, UDP 4500 (NAT-T), ESP (IP 50) |

### Routing over DMVPN

| Protocol | Hub settings | Spoke settings | Notes |
|---|---|---|---|
| EIGRP | Summary on Tunnel0 (phase 3) or `no ip split-horizon eigrp` + `no ip next-hop-self eigrp` (phase 2) | `eigrp stub connected` | Preferred: summary from hub, stubs at spokes |
| OSPF | `ip ospf network point-to-multipoint` (phase 3) or broadcast with hub priority high (phase 2) | Same network type, spokes priority 0 for broadcast | One area; summaries only at ABR, so phase 3 with OSPF still carries all prefixes inside the area |
| BGP | Hub as route reflector with `bgp listen range` (dynamic neighbors) | iBGP to hub | Large scale |

## Configuration Reference

```text
! ---------- HUB ----------
crypto isakmp policy 10
 encryption aes 256
 hash sha256
 authentication pre-share
 group 14
crypto isakmp key CHANGE_ME_LAB_ONLY address 0.0.0.0 0.0.0.0
crypto ipsec transform-set TS-DMVPN esp-aes 256 esp-sha256-hmac
 mode transport
crypto ipsec profile DMVPN-PROF
 set transform-set TS-DMVPN
!
interface Tunnel0
 ip address 172.16.0.1 255.255.255.0
 no ip redirects
 ip mtu 1400
 ip tcp adjust-mss 1360
 ip nhrp network-id 100
 ip nhrp map multicast dynamic
 ip nhrp redirect
 ip summary-address eigrp 100 10.0.0.0 255.0.0.0
 tunnel source GigabitEthernet0/0
 tunnel mode gre multipoint
 tunnel key 100
 tunnel protection ipsec profile DMVPN-PROF
!
! ---------- SPOKE ----------
interface Tunnel0
 ip address 172.16.0.11 255.255.255.0
 ip mtu 1400
 ip tcp adjust-mss 1360
 ip nhrp network-id 100
 ip nhrp nhs 172.16.0.1 nbma 203.0.113.2 multicast
 ip nhrp shortcut
 tunnel source GigabitEthernet0/0
 tunnel mode gre multipoint
 tunnel key 100
 tunnel protection ipsec profile DMVPN-PROF
router eigrp 100
 network 172.16.0.0 0.0.0.255
 network 10.1.0.0 0.0.255.255
 eigrp stub connected
```

Older syntax for the spoke NHS mapping (pre-15.4): `ip nhrp map 172.16.0.1 203.0.113.2`,
`ip nhrp map multicast 203.0.113.2`, `ip nhrp nhs 172.16.0.1`.

## Verification Commands

| Command | Look for |
|---|---|
| `show dmvpn [detail]` | Peer NBMA/tunnel addresses, state `UP`, attribute `D` (dynamic) or `S` (static), `T1` = route installed |
| `show ip nhrp [brief]` | Mappings, `registered`, `dynamic`, expiry; spoke shows `(router)` entries |
| `show ip nhrp nhs detail` | NHS reachability from the spoke (`E` expecting replies / `R` responding) |
| `show ip nhrp traffic` | Redirect and resolution counters |
| `show ip route nhrp` / `show ip route next-hop-override` | Phase 3 shortcut routes (code `H`) and overrides (`%`) |
| `show crypto isakmp sa` | `QM_IDLE` = phase 1 up |
| `show crypto ipsec sa peer x` | `#pkts encaps/decaps` increasing on both sides |
| `show crypto session` | `UP-ACTIVE` per peer |
| `show interfaces tunnel0` | `Tunnel protocol/transport multi-GRE/IP`, key, protection profile |
| `show ip eigrp neighbors` / `show ip ospf neighbor` | Overlay routing adjacencies |

## Troubleshooting

Troubleshoot in layers: **underlay → GRE/tunnel → NHRP → IPsec → overlay routing → shortcuts**.

```mermaid
flowchart TD
    A[Spoke cannot reach hub LAN] --> B{ping hub NBMA from spoke NBMA?}
    B -- No --> U[Fix underlay routing / ACL]
    B -- Yes --> C{show crypto isakmp sa QM_IDLE?}
    C -- No --> I1[PSK, policy, UDP 500/4500 filtered]
    C -- Yes --> D{encaps and decaps increment?}
    D -- No --> I2[Transform set mismatch, ESP filtered]
    D -- Yes --> E{show dmvpn UP / NHRP registered?}
    E -- No --> N[tunnel key, NHS address, tunnel source]
    E -- Yes --> F{Routing neighbor up?}
    F -- No --> R[multicast mapping, AS, passive, split horizon]
    F -- Yes --> G[Check routes, shortcuts, MTU]
```

| Symptom | Command | Representative output | Root cause | Fix |
|---|---|---|---|---|
| Spoke never registers | `show ip nhrp nhs detail` | `172.16.0.1  RE NBMA Address: 203.0.113.2 priority = 0 cluster = 0 req-sent 12 req-failed 0 repl-recv 0` | Tunnel key mismatch (packets dropped by hub GRE) or wrong NBMA address | Match `tunnel key`, correct `nbma` |
| Phase 1 not up | `show crypto isakmp sa` | `MM_NO_STATE` / `MM_KEY_EXCH` | PSK mismatch or UDP 500 blocked | Same PSK, permit UDP 500/4500 |
| Phase 1 up, no traffic | `show crypto ipsec sa` | `#pkts encaps: 120, #pkts decaps: 0` | ESP filtered or transform-set mismatch | Permit ESP, match transform set |
| Tunnel flaps `RECURDOWN` | `show log` | `%TUN-5-RECURDOWN: Tunnel0 temporarily disabled due to recursive routing` | NBMA prefix learned over the tunnel | Filter underlay prefixes from overlay routing |
| EIGRP neighbor hub ↔ spoke missing | `show ip eigrp neighbors` | Hub sees spoke, spoke does not see hub | Spoke lacks multicast mapping (`nhs ... multicast`) | Add `multicast` keyword / `ip nhrp map multicast` |
| Spokes do not learn each other (phase 2) | `show ip route` on spoke | Only hub routes | Split horizon on hub | `no ip split-horizon eigrp 100` (or phase 3 summary) |
| Spoke-to-spoke always via hub (phase 3) | `traceroute` + `show ip nhrp traffic` | Redirects sent: 0 | `ip nhrp redirect` missing on hub or `shortcut` missing on spoke | Add both |
| Large transfers hang | `ping x size 1400 df-bit` | Fails above 1372 | MTU/MSS not adjusted | `ip mtu 1400`, `ip tcp adjust-mss 1360` |

## Knowledge Check

**Q1.** What does NHRP map?

<details><summary>Answer</summary>

Overlay (tunnel) IP addresses to underlay (NBMA) IP addresses.

</details>

**Q2.** Which two commands turn a phase 2 DMVPN into phase 3?

<details><summary>Answer</summary>

`ip nhrp redirect` on the hub tunnel and `ip nhrp shortcut` on the spoke tunnels (with summarization at the hub now possible).

</details>

**Q3.** Must the NHRP network-id match between hub and spokes?

<details><summary>Answer</summary>

No, it is locally significant. The tunnel key, if used, must match.

</details>

**Q4.** Why is IPsec transport mode used with DMVPN?

<details><summary>Answer</summary>

GRE already supplies the outer IP header; transport mode avoids a second 20-byte IP header.

</details>

**Q5.** What causes `%TUN-5-RECURDOWN`?

<details><summary>Answer</summary>

The route to the tunnel destination (NBMA address) resolves via the tunnel itself — recursive routing.

</details>

**Q6.** In phase 2 with EIGRP, which hub settings are required for direct spoke-to-spoke traffic?

<details><summary>Answer</summary>

`no ip split-horizon eigrp` and `no ip next-hop-self eigrp` on the hub tunnel, with no summarization.

</details>

**Q7.** Phase 1 IKE is QM_IDLE but `#pkts decaps` stays 0. Name two causes.

<details><summary>Answer</summary>

ESP (IP protocol 50) filtered in the path, or a transform-set / mode mismatch preventing phase 2 traffic.

</details>

**Q8.** What does `ip nhrp map multicast dynamic` do on the hub?

<details><summary>Answer</summary>

Adds every registering spoke to the multicast replication list so routing protocol hellos reach it.

</details>

**Q9.** What route code does a phase 3 spoke show for a shortcut?

<details><summary>Answer</summary>

`H` (NHRP), visible with `show ip route nhrp`; overrides may appear with `%`.

</details>

## Labs

| Lab | Level | Topic |
|---|---|---|
| [enarsi-lab-07-01-dmvpn-phase3](labs/enarsi-lab-07-01-dmvpn-phase3/README.md) | Fundamentals | Single-hub DMVPN phase 3 with IPsec, EIGRP over the tunnel and an OSPF alternative |
| [enarsi-lab-07-02-dmvpn-phase2-ospf-troubleshooting](labs/enarsi-lab-07-02-dmvpn-phase2-ospf-troubleshooting/README.md) | Intermediate | Phase 2 with OSPF broadcast (hub DR) and IKEv1: six tickets — tunnel source, ISAKMP policy, NHRP multicast map, DR priority, network type, spoke-to-spoke PSK |
| [enarsi-lab-07-03-dmvpn-fvrf-ikev2-bgp](labs/enarsi-lab-07-03-dmvpn-fvrf-ikev2-bgp/README.md) | Advanced | Front-door VRF, IKEv2, phase 3 with an aggregate-only hub, iBGP `bgp listen range` dynamic neighbors; six layered faults incl. MTU/MSS |

Previous: [06 — MPLS Fundamentals](../06-mpls-fundamentals/README.md) · Next: [08 — VRF and MP-BGP](../08-vrf-and-mp-bgp/README.md)

### References

- RFC 2784 — Generic Routing Encapsulation: https://www.rfc-editor.org/rfc/rfc2784
- RFC 2332 — NBMA Next Hop Resolution Protocol: https://www.rfc-editor.org/rfc/rfc2332
- RFC 4303 — IP Encapsulating Security Payload: https://www.rfc-editor.org/rfc/rfc4303
- Cisco, *Dynamic Multipoint VPN Configuration Guide* — https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/sec_conn_dmvpn/configuration/15-mt/sec-conn-dmvpn-15-mt-book.html

## ملخص بالعربية

تجمع تقنية DMVPN بين نفق GRE متعدد النقاط (mGRE) وبروتوكول NHRP وتشفير IPsec. يسجّل كل فرع (Spoke) عنوانه الخارجي (NBMA) لدى المركز (Hub) الذي يعمل كخادم NHS، فلا يتغير إعداد المركز عند إضافة فروع جديدة. يربط NHRP عنوان النفق بالعنوان الخارجي، ومعرّف `network-id` محلي ولا يشترط تطابقه، بينما يجب تطابق `tunnel key`.

في المرحلة الأولى تمر كل الحركة عبر المركز، وفي المرحلة الثانية تُبنى أنفاق مباشرة بين الفروع لكنها تتطلب مسارات تفصيلية بعنوان الفرع الأصلي كـ Next Hop، أما المرحلة الثالثة فيرسل المركز رسالة Redirect (`ip nhrp redirect`) ويثبت الفرع مساراً مختصراً (`ip nhrp shortcut`)، مما يسمح للمركز بتلخيص المسارات ويحقق أفضل قابلية للتوسع.

يُحمى النفق بالأمر `tunnel protection ipsec profile` بوضع Transport. يُستكشف الخلل بالترتيب: الشبكة الأساسية ثم النفق ثم NHRP ثم IPsec ثم بروتوكول التوجيه ثم المسارات المختصرة، مع الانتباه لمشكلة التوجيه التكراري (RECURDOWN) وضبط MTU وMSS.
