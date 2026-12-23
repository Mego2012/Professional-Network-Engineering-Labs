# Module 08 — VRF-Lite, MPLS Layer 3 VPN and MP-BGP

**Scope:** Exam — ENARSI 300-410 v1.1 (1.7 Configure and verify VRF-Lite; 2.2 Describe MPLS Layer 3 VPN). Sections marked **Supplementary** (MP-BGP VPNv4 configuration and PE-CE redistribution) go beyond ENARSI depth.

A VRF is a separate routing and forwarding table on one router. VRF-Lite uses VRFs
hop by hop without MPLS; MPLS L3VPN uses MP-BGP to carry VRF routes between PEs
and labels to keep them apart across a shared core. ENARSI requires hands-on
VRF-Lite and a conceptual understanding of L3VPN.

## Learning Objectives

- Configure VRF-Lite with `vrf definition`, interface membership and per-VRF routing (static, OSPF, EIGRP, BGP).
- Extend VRFs between routers over 802.1Q subinterfaces and verify isolation with overlapping address space.
- Use VRF-aware commands (`ping vrf`, `show ip route vrf`, `traceroute vrf`, `show ip protocols vrf`).
- Describe the MPLS L3VPN architecture: CE, PE, P, VRF, RD, RT, VPNv4 routes, two-label stack.
- (Supplementary) Configure MP-BGP VPNv4 between PEs, PE-CE routing in a VRF and redistribution.
- Troubleshoot route leaks, missing routes and wrong VRF assignments.

## Exam Mapping

| Topic | Blueprint | Scope |
|---|---|---|
| VRF-Lite configuration and verification | 1.7 | Exam |
| MPLS L3VPN concepts (RD, RT, VPNv4, label stack) | 2.2 | Exam (describe) |
| MP-BGP VPNv4 configuration, PE-CE routing, `capability vrf-lite` | — | **Supplementary** |

## Key Concepts

### VRF building blocks

| Element | Purpose |
|---|---|
| `vrf definition NAME` | Creates the VRF; IOS 15 multiprotocol syntax with `address-family ipv4`/`ipv6` |
| `vrf forwarding NAME` (interface) | Places an interface in the VRF — **removes its IP address**, re-apply it afterwards |
| Per-VRF routing | `router ospf 10 vrf RED`, `router eigrp NAME` → `address-family ipv4 vrf RED autonomous-system 100`, `router bgp` → `address-family ipv4 vrf RED` |
| Global table | Interfaces with no VRF; management often stays here or in a dedicated MGMT VRF |

Overlapping address space is legal: 10.1.1.0/24 may exist in RED and BLUE on the
same router, because lookups are done in separate tables. An `ip address` in two
VRFs on the same router can even be identical (shown differently in this repository's labs to satisfy the config linter).

### VRF-Lite

```mermaid
flowchart LR
    subgraph CE1["CE1 multi-VRF"]
        R1["RED 10.1.1.0/24"]
        B1["BLUE 10.1.1.0/24"]
    end
    subgraph PE1["PE1"]
        R2["VRF RED"]
        B2["VRF BLUE"]
    end
    R1 -- "Gi0/0.10 dot1q 10" --- R2
    B1 -- "Gi0/0.20 dot1q 20" --- B2
```

Each VRF needs its own Layer 3 interface on every hop (subinterface, SVI or
tunnel) and its own routing instance. It scales poorly beyond a few hops and VRFs
— which is what MPLS L3VPN fixes.

### MPLS L3VPN architecture (describe)

| Component | Role |
|---|---|
| CE | Customer edge; runs normal routing with the PE, unaware of MPLS |
| PE | Holds VRFs, runs PE-CE routing per VRF, MP-BGP VPNv4 to other PEs, imposes labels |
| P | Core LSR; switches labels only, no VRF or customer routes |
| **RD** (route distinguisher) | 64-bit value prepended to an IPv4 prefix to make it unique in BGP: `65000:10:10.1.1.0/24` is a VPNv4 route. Has no policy meaning |
| **RT** (route target) | Extended community controlling **import/export** into VRFs; enables extranets and hub-and-spoke VPNs |
| VPN label | Inner label allocated by the egress PE per VRF/prefix, carried in MP-BGP |
| Transport label | Outer LDP label to reach the egress PE loopback |

```mermaid
sequenceDiagram
    participant CE1
    participant PE1
    participant P
    participant PE2
    participant CE2
    CE2->>PE2: 10.2.2.0/24 (eBGP in VRF RED)
    PE2->>PE1: MP-BGP VPNv4 65000:10:10.2.2.0/24, RT 65000:10, VPN label 24
    PE1->>CE1: 10.2.2.0/24 into OSPF VRF RED
    CE1->>PE1: IP packet to 10.2.2.10
    PE1->>P: [LDP label to PE2][VPN label 24][IP]
    P->>PE2: [VPN label 24][IP] (PHP popped outer label)
    PE2->>CE2: IP packet (VPN label selects VRF RED)
```

Key facts: the PE-to-PE LSP must be intact (Module 06); RDs make overlapping
prefixes unique; RTs, not RDs, decide which VRF imports a route; MP-BGP needs
`send-community extended` (enabled automatically for VPNv4 activation on IOS).

### Supplementary — PE-CE routing details

- OSPF as PE-CE: routes crossing MP-BGP keep their OSPF route type through extended communities (domain ID, route type); they appear as inter-area (type 3) when the domain ID matches. A multi-VRF CE running OSPF in a VRF must set `capability vrf-lite` so it does not discard type-3/5 LSAs with the DN bit from the PE.
- eBGP as PE-CE: simplest and most scalable; same-AS sites need `as-override` on the PE or `allowas-in` on the CE.
- Redistribution on the PE: IGP → BGP (`redistribute ospf 10 vrf RED` under `address-family ipv4 vrf RED`) and BGP → IGP (`redistribute bgp 65000 subnets` under `router ospf 10 vrf RED`).

## Configuration Reference

```text
! ---- VRF-Lite (exam) ----
vrf definition RED
 rd 65000:10                         ! optional for pure VRF-Lite, required for L3VPN
 address-family ipv4
 exit-address-family
!
interface GigabitEthernet0/0.10
 encapsulation dot1Q 10
 vrf forwarding RED
 ip address 10.255.101.2 255.255.255.252
!
router ospf 10 vrf RED
 router-id 10.255.101.2
 capability vrf-lite                 ! on a multi-VRF CE peering with an L3VPN PE
 network 10.255.101.0 0.0.0.3 area 0
!
ip route vrf BLUE 0.0.0.0 0.0.0.0 10.255.101.2
!
! ---- MPLS L3VPN PE (supplementary) ----
vrf definition RED
 rd 65000:10
 address-family ipv4
  route-target export 65000:10
  route-target import 65000:10
!
router bgp 65000
 neighbor 10.0.0.3 remote-as 65000
 neighbor 10.0.0.3 update-source Loopback0
 address-family vpnv4
  neighbor 10.0.0.3 activate
  neighbor 10.0.0.3 send-community extended
 address-family ipv4 vrf RED
  redistribute ospf 10
!
router ospf 10 vrf RED
 redistribute bgp 65000 subnets
```

## Verification Commands

| Command | Look for |
|---|---|
| `show vrf` / `show vrf detail RED` | RD, interfaces, import/export RTs |
| `show ip vrf interfaces` | Interface-to-VRF mapping and IPs |
| `show ip route vrf RED` | Per-VRF RIB (B routes on PE are VPNv4 imports) |
| `ping vrf RED 10.2.2.1 source Loopback10` | VRF-aware reachability |
| `show ip ospf 10 neighbor` / `show ip protocols vrf RED` | Per-VRF routing instance |
| `show bgp vpnv4 unicast all summary` | VPNv4 session and prefix counts |
| `show bgp vpnv4 unicast vrf RED 10.2.2.0/24` | RD, RT, next hop (remote PE loopback), VPN label |
| `show bgp vpnv4 unicast all labels` | In/out VPN labels |
| `show ip cef vrf RED 10.2.2.0/24 detail` | Two-label stack `{transport VPN}` |
| `show mpls forwarding-table vrf RED` | Local VPN labels on the egress PE |

## Troubleshooting

| Symptom | Command | Representative output | Root cause | Fix |
|---|---|---|---|---|
| Interface lost its IP after VRF assignment | `show ip interface brief` | `unassigned` | `vrf forwarding` removes the address | Re-apply `ip address` |
| `ping 10.1.1.1` fails, but host is up | `ping vrf RED 10.1.1.1` | Success | Pinged from global table | Always use VRF-aware commands |
| OSPF neighbor in VRF not forming | `show ip ospf 10 interface brief` | Interface missing | Network statement in wrong process, or subinterface VLAN mismatch | Correct process/VRF, matching `encapsulation dot1Q` |
| Routes leak between RED and BLUE | `show vrf detail` | BLUE imports `65000:10` | Wrong import RT | Fix RTs |
| VPNv4 prefix received but not in VRF | `show bgp vpnv4 unicast all` | Present with RD 65000:10; `show ip route vrf RED` empty | Import RT mismatch | `route-target import` matching the export |
| VPN traffic black-holed in core | `show ip cef vrf RED x detail` | Single label or `unresolved` | LSP to remote PE broken (no LDP) | Fix LDP/IGP (Module 06) |
| Multi-VRF CE ignores PE OSPF routes | `show ip ospf 10 database summary` on CE | LSAs present, not in RIB | DN bit loop prevention | `capability vrf-lite` on CE |
| eBGP CE drops routes from same-AS site | `show ip bgp vrf RED` on PE | Advertised; CE debug shows AS loop | AS-path loop detection | `as-override` on PE (or `allowas-in`) |

## Knowledge Check

**Q1.** What is the difference between an RD and an RT?

<details><summary>Answer</summary>

The RD makes a prefix unique inside MP-BGP (VPNv4 address) and has no policy role. The RT is an extended community that controls which VRFs import or export the route.

</details>

**Q2.** What happens to an interface's IP address when you apply `vrf forwarding`?

<details><summary>Answer</summary>

It is removed and must be configured again.

</details>

**Q3.** Can 10.1.1.0/24 exist in two VRFs on the same router?

<details><summary>Answer</summary>

Yes. Each VRF has its own routing table, so overlapping prefixes do not conflict.

</details>

**Q4.** How many labels does a typical L3VPN packet carry across the core, and what does each do?

<details><summary>Answer</summary>

Two: the outer transport (LDP) label to reach the egress PE, and the inner VPN label that identifies the VRF/prefix on the egress PE.

</details>

**Q5.** Why does VRF-Lite scale poorly?

<details><summary>Answer</summary>

Every VRF needs its own interface and routing instance on every hop, so configuration grows with VRFs × hops.

</details>

**Q6.** Which router types hold customer routes in an MPLS L3VPN?

<details><summary>Answer</summary>

CEs and PEs. P routers only switch labels.

</details>

**Q7.** Which command tests reachability inside VRF BLUE?

<details><summary>Answer</summary>

`ping vrf BLUE <address>` (optionally with `source`).

</details>

**Q8.** What does `capability vrf-lite` do?

<details><summary>Answer</summary>

On a multi-VRF CE running OSPF in a VRF, it disables the DN-bit and domain checks so the CE accepts LSAs originated by an MPLS PE.

</details>

**Q9.** Why must `send-community extended` be active on VPNv4 sessions?

<details><summary>Answer</summary>

Route targets are extended communities; without them the receiving PE cannot import routes into any VRF.

</details>

## Labs

| Lab | Level | Topic |
|---|---|---|
| [enarsi-lab-08-01-vrf-lite-and-l3vpn](labs/enarsi-lab-08-01-vrf-lite-and-l3vpn/README.md) | Fundamentals | Part A VRF-Lite with overlapping addresses (exam); Part B MPLS L3VPN with MP-BGP VPNv4 (supplementary) |
| [enarsi-lab-08-02-l3vpn-vrf-lite-troubleshooting](labs/enarsi-lab-08-02-l3vpn-vrf-lite-troubleshooting/README.md) | Intermediate | Prefix tracking through L3VPN tables; five tickets: RT import, BGP→EIGRP seed metric, static redistribution, VRF membership on a multi-VRF CE, OSPF `capability vrf-lite` |
| [enarsi-lab-08-03-extranet-shared-services](labs/enarsi-lab-08-03-extranet-shared-services/README.md) | Advanced | Extranet RT design with a shared-services VRF and import map, `as-override`, and a policy audit that finds an isolation leak |

Previous: [07 — VPN Technologies](../07-vpn-technologies/README.md) · Next: [09 — Infrastructure Services and Security](../09-infrastructure-services-and-security/README.md)

### References

- RFC 4364 — BGP/MPLS IP Virtual Private Networks: https://www.rfc-editor.org/rfc/rfc4364
- RFC 4760 — Multiprotocol Extensions for BGP-4: https://www.rfc-editor.org/rfc/rfc4760
- RFC 4577 — OSPF as the PE/CE Protocol for BGP/MPLS IP VPNs: https://www.rfc-editor.org/rfc/rfc4577
- Cisco, *MPLS Layer 3 VPNs Configuration Guide* — https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/mp_l3_vpns/configuration/15-mt/mp-l3-vpns-15-mt-book.html

## ملخص بالعربية

الـ VRF جدول توجيه وإعادة توجيه مستقل داخل الراوتر نفسه، يسمح بتداخل العناوين بين العملاء أو الأقسام. في VRF-Lite نستخدم VRF على كل قفزة دون MPLS، ولكل VRF واجهة خاصة (مثل Subinterface بوسم dot1Q) وعملية توجيه خاصة، مع ملاحظة أن الأمر `vrf forwarding` يحذف عنوان IP من الواجهة. ويجب دائماً استخدام الأوامر الخاصة بالـ VRF مثل `ping vrf` و`show ip route vrf`.

في MPLS L3VPN تحمل راوترات PE جداول VRF وتتبادل مسارات العملاء عبر MP-BGP بعائلة VPNv4. الـ RD يجعل البادئة فريدة (مثل 65000:10:10.1.1.0/24) ولا دور له في السياسة، بينما الـ RT هو Extended Community يحدد استيراد المسارات وتصديرها بين جداول VRF. تعبر الحزمة النواة بملصقين: خارجي من LDP للوصول إلى PE البعيد، وداخلي لتحديد الـ VRF. تكوين MP-BGP بالتفصيل يتجاوز عمق امتحان ENARSI ولذلك وُسم كمحتوى إضافي.
