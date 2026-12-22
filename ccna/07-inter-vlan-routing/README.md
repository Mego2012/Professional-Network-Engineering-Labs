# Module 07 — Inter-VLAN Routing

**Scope:** Exam — CCNA 200-301 v1.1 (2.1c InterVLAN connectivity; 3.x routing foundation)

Hosts in different VLANs are in different subnets and need a Layer 3 device to
talk. This module compares the three ways to route between VLANs — a router
interface per VLAN, router-on-a-stick (ROAS) with 802.1Q subinterfaces, and
switched virtual interfaces (SVIs) on a multilayer switch — and shows how to
configure, verify and troubleshoot each, including routed ports and the
SVI "autostate" rules.

## Learning Objectives

- Explain why inter-VLAN traffic must be routed and how a host decides to use its default gateway.
- Configure router-on-a-stick with 802.1Q subinterfaces, including the native VLAN subinterface.
- Configure inter-VLAN routing on a multilayer switch with `ip routing`, SVIs and a routed (`no switchport`) uplink.
- Explain the conditions under which an SVI is up/up (autostate).
- Compare ROAS and SVI designs for performance, scalability and failure domains.
- Add IPv6 to subinterfaces and SVIs.
- Troubleshoot encapsulation mismatches, missing VLANs, trunk allowed lists, shut SVIs and missing `ip routing`.

## Exam Mapping

| Blueprint item (CCNA 200-301 v1.1) | Covered in |
|---|---|
| 2.1.c Configure and verify VLANs — InterVLAN connectivity | Whole module; Labs 07-01, 07-02 and 07-03 |
| 2.2 Trunk ports, 802.1Q, native VLAN (router side) | Key Concepts — ROAS |
| 1.1.b Layer 2 and Layer 3 switches | Key Concepts — Multilayer switching |
| 3.1 / 3.2 Routing table components and forwarding decision | Verification Commands |
| 3.3 IPv4/IPv6 static default route on a multilayer switch | Lab 07-02 |

## Key Concepts

### Why routing is needed between VLANs

A host compares the destination IP with its own address and mask. If the
destination is in another subnet — which, by design, means another VLAN — the
host sends the frame to its **default gateway's MAC address**. That gateway must
have an interface (physical, sub- or virtual) in the host's VLAN.

### Option 1 — One router interface per VLAN (legacy)

Each VLAN gets an access port connected to a separate router interface. Simple,
but it consumes one router and one switch port per VLAN and does not scale.

### Option 2 — Router-on-a-stick (ROAS)

One physical router interface is connected to a switch **trunk**. The router
creates one logical **subinterface** per VLAN, each with `encapsulation dot1Q
<vlan>` and the gateway address for that VLAN.

```mermaid
flowchart TB
    R1["R1 Gi0/0 (no IP)<br/>Gi0/0.10 192.168.10.254<br/>Gi0/0.20 192.168.20.254<br/>Gi0/0.99 192.168.99.254<br/>Gi0/0.999 native, no IP"]
    R1 == "802.1Q trunk<br/>VLANs 10,20,99, native 999" === SW1["SW1 Gi0/3"]
    SW1 --- PC1["PC1 VLAN 10"]
    SW1 --- PC2["PC2 VLAN 20"]
```

Packet flow PC1 (VLAN 10) → PC2 (VLAN 20): PC1 → SW1 (untagged) → trunk tagged
10 → R1 Gi0/0.10 → routing lookup → out Gi0/0.20 tagged 20 → SW1 → PC2. The
traffic crosses the same physical link twice ("hairpin"), so the link's
bandwidth is shared by all inter-VLAN traffic.

Key rules:

- The subinterface number is only a label; `encapsulation dot1Q <vlan>` decides the VLAN. Match them for sanity (`Gi0/0.10` ↔ VLAN 10).
- The physical interface must be `no shutdown`; subinterfaces inherit its state.
- The native VLAN on the router must match the switch trunk: `encapsulation dot1Q 999 native` (or put the native VLAN IP on the physical interface).
- The switch side is an ordinary trunk; a router does not run DTP, so use `switchport mode trunk`.

### Option 3 — Multilayer switch with SVIs

A multilayer (Layer 3) switch routes in hardware (CEF in ASICs). Each VLAN gets a
**switched virtual interface** — `interface Vlan10` — that acts as the gateway.
`ip routing` must be enabled globally (it is off by default on Catalyst access
switches). Uplinks to a router or the core are best built as **routed ports**
(`no switchport`) — a point-to-point Layer 3 link with no STP involvement.

```mermaid
flowchart TB
    R1["R1 Gi0/0<br/>10.255.0.1/30"] -- "routed link 10.255.0.0/30" --- DSW1
    DSW1["DSW1 (ip routing)<br/>Gi0/0 routed 10.255.0.2/30<br/>Vlan10 10.0.10.1<br/>Vlan20 10.0.20.1<br/>Vlan99 10.0.99.1"] == "trunk Gi0/1 — Gi0/0" === ASW1["ASW1 Layer 2"]
    ASW1 --- PCA["PC-A VLAN 10"]
    ASW1 --- PCB["PC-B VLAN 20"]
```

**SVI autostate.** An SVI is up/up only when all of these are true:

1. The VLAN exists in the VLAN database and is active.
2. The SVI is `no shutdown` (SVIs other than Vlan1 are created shut on some platforms).
3. At least one Layer 2 port in that VLAN is up and in STP forwarding — an access port in the VLAN, or a trunk that allows it.

Otherwise the SVI is `up/down` (or `down/down`) and its connected route disappears.

### Comparison

| Criterion | ROAS | Multilayer switch SVIs |
|---|---|---|
| Hardware | Any router + L2 switch | L3 switch |
| Performance | Software/CEF on router; one link shared by all VLANs (hairpin) | Hardware routing at wire speed |
| Scalability | Limited by link bandwidth and router CPU | Hundreds of VLANs |
| Single point of failure | Router and its one link | The switch (fixed with stacking/FHRP) |
| Typical use | Small branch, lab, firewall subinterfaces | Campus distribution/core |
| Extra features | Router services (NAT, VPN) on the same box | Routed uplinks, ECMP, FHRP per SVI |

### Routed ports vs SVIs on a multilayer switch

| Routed port (`no switchport`) | SVI |
|---|---|
| Physical port behaves like a router interface | Virtual interface for a VLAN |
| No VLAN, no STP, no DTP | Depends on VLAN/STP state (autostate) |
| Point-to-point links to routers/core | Gateways for host VLANs |
| Faster failure detection (link down = route down) | — |

### SDM templates (Catalyst)

Older platforms such as the Catalyst 2960 (LAN Base) need `sdm prefer
lanbase-routing` and a reload before they can route with SVIs (static routes
only); the 3560/3650 may need a template that allocates TCAM for IPv6
(`sdm prefer dual-ipv4-and-ipv6 default`). IOSvL2 needs no SDM change.

## Configuration Reference

```text
! ----- Router-on-a-stick (R1) -----
interface GigabitEthernet0/0
 description Trunk to SW1 Gi0/3
 no ip address
 no shutdown
interface GigabitEthernet0/0.10
 description VLAN 10 SALES gateway
 encapsulation dot1Q 10
 ip address 192.168.10.254 255.255.255.0
 ipv6 address 2001:db8:0:10::1/64          ! optional dual stack
interface GigabitEthernet0/0.20
 encapsulation dot1Q 20
 ip address 192.168.20.254 255.255.255.0
interface GigabitEthernet0/0.99
 encapsulation dot1Q 99
 ip address 192.168.99.254 255.255.255.0
interface GigabitEthernet0/0.999
 description Native VLAN - no IP
 encapsulation dot1Q 999 native
!
! ----- Switch side of ROAS -----
interface GigabitEthernet0/3
 switchport trunk encapsulation dot1q
 switchport mode trunk
 switchport trunk native vlan 999
 switchport trunk allowed vlan 10,20,99
 switchport nonegotiate
!
! ----- Multilayer switch (DSW1) -----
ip routing
ipv6 unicast-routing
interface Vlan10
 ip address 10.0.10.1 255.255.255.0
 ipv6 address 2001:db8:0:10::1/64
 no shutdown
interface Vlan20
 ip address 10.0.20.1 255.255.255.0
 no shutdown
interface GigabitEthernet0/0
 description Routed uplink to R1
 no switchport
 ip address 10.255.0.2 255.255.255.252
ip route 0.0.0.0 0.0.0.0 10.255.0.1
!
! DHCP relay on a gateway when the DHCP server is in another subnet (Module 12)
interface Vlan10
 ip helper-address 10.0.100.10
```

## Verification Commands

| Command | Device | What to look for |
|---|---|---|
| `show ip interface brief` | Router / L3 switch | Subinterfaces / SVIs up/up with gateway addresses; physical Gi0/0 up/up with no IP |
| `show interfaces Gi0/0.10` | Router | "Encapsulation 802.1Q Virtual LAN, Vlan ID 10" |
| `show vlans` | Router | Per-subinterface VLAN, native flag and packet counters |
| `show ip route connected` | Both | One `C` route per VLAN subnet — missing route = interface down |
| `show interfaces trunk` | Switch | Trunk to router trunking, VLANs allowed/active/forwarding, native VLAN |
| `show interfaces Vlan10` | L3 switch | "Vlan10 is up, line protocol is up"; if down, check autostate conditions |
| `show running-config \| include ip routing` | L3 switch | Routing enabled |
| `show interfaces Gi0/0 switchport` | L3 switch | "Switchport: Disabled" on a routed port |
| `show ip cef 10.0.20.11` | L3 switch | Hardware/CEF next hop for a host |
| `traceroute` from a host | Host | First hop is the VLAN gateway |

## Troubleshooting

```mermaid
flowchart TD
    A["Host cannot reach another VLAN"] --> B{"Host can ping its own gateway?"}
    B -- No --> C{"Gateway interface up/up?"}
    C -- "ROAS: subinterface down" --> C1["Physical int shut? Trunk on switch? VLAN allowed? encapsulation VLAN ID correct?"]
    C -- "SVI up/down" --> C2["VLAN exists? active port or trunk in VLAN? no shutdown?"]
    C -- up --> C3["Host VLAN/IP/mask/gateway; native VLAN mismatch"]
    B -- Yes --> D{"Gateway can ping destination host?"}
    D -- No --> D1["Destination VLAN side: same checks"]
    D -- Yes --> E["ip routing missing (L3 switch)? ACL? Host firewall on destination?"]
```

| Fault | Symptom | Diagnose | Fix |
|---|---|---|---|
| Wrong `encapsulation dot1Q` VLAN ID | Hosts in that VLAN cannot reach gateway; another VLAN's ARP may be answered on the wrong subinterface | `show vlans`, `show interfaces Gi0/0.20` | Correct VLAN ID |
| Switch port to router is access, not trunk | Only one VLAN (or none) reaches the router | `show interfaces trunk` (port missing) | `switchport mode trunk` |
| VLAN not in trunk allowed list | That VLAN's gateway unreachable | `show interfaces trunk` | `allowed vlan add` |
| `ip routing` missing on L3 switch | Hosts reach their SVI gateway but not other VLANs; `show ip route` says "Default gateway is…" | `show ip route` | `ip routing` |
| SVI up/down | Connected route missing | `show interfaces vlan 20`, `show vlan brief` | Create VLAN, bring a port up in it, `no shutdown` |
| Routed port configured with `switchport` | IP address command rejected | `show interfaces Gi0/0 switchport` | `no switchport` first |
| Native VLAN mismatch router/switch | CDP native mismatch log; management/untagged traffic misplaced | `show interfaces trunk`, `show vlans` | Align `encapsulation dot1Q 999 native` with switch native VLAN |

## Knowledge Check

**Q1.** Which command on a router subinterface associates it with VLAN 30?

<details><summary>Answer</summary>

`encapsulation dot1Q 30` — the subinterface number (for example `Gi0/0.30`) is only a label.

</details>

**Q2.** In ROAS, why does inter-VLAN traffic cross the router–switch link twice?

<details><summary>Answer</summary>

The frame travels up the trunk tagged with the source VLAN to the router, is routed, and comes back down the same trunk tagged with the destination VLAN (hairpinning). All inter-VLAN traffic shares that link's bandwidth.

</details>

**Q3.** How do you configure the native VLAN on a router subinterface?

<details><summary>Answer</summary>

`encapsulation dot1Q <vlan-id> native` on the subinterface (or configure the native VLAN's IP on the physical interface). It must match the switch trunk's native VLAN.

</details>

**Q4.** A multilayer switch has SVIs for VLAN 10 and 20, both up/up, but hosts cannot reach each other across VLANs. They can ping their gateways. What is missing?

<details><summary>Answer</summary>

`ip routing`. Without it the switch treats SVIs as management interfaces and does not route between them.

</details>

**Q5.** List the conditions for an SVI to be up/up.

<details><summary>Answer</summary>

The VLAN exists and is active, the SVI is not administratively shut down, and at least one Layer 2 port (access or trunk) in that VLAN is up and in STP forwarding state.

</details>

**Q6.** What does `no switchport` do on a multilayer switch port?

<details><summary>Answer</summary>

It converts the port into a routed port: it no longer belongs to a VLAN, runs no STP/DTP, and can be given an IP address like a router interface.

</details>

**Q7.** Give two reasons a campus distribution layer uses SVIs on multilayer switches instead of ROAS.

<details><summary>Answer</summary>

Hardware (ASIC) routing at wire speed without a hairpin bottleneck, and better scalability to many VLANs; routed uplinks and FHRP per SVI also improve resilience.

</details>

**Q8.** Which command on a router displays the VLAN-to-subinterface mapping and packet counters?

<details><summary>Answer</summary>

`show vlans`.

</details>

**Q9.** On a Catalyst 2960 the `ip routing` command is not accepted. Why?

<details><summary>Answer</summary>

The default SDM template does not allocate resources for routing. Use `sdm prefer lanbase-routing`, save and reload (supported on LAN Base images for static routing).

</details>

## Labs

| Lab | Level | Purpose | Difficulty |
|---|---|---|---|
| [ccna-lab-07-01-router-on-a-stick](labs/ccna-lab-07-01-router-on-a-stick/README.md) | Fundamentals | Extend Lab 06-01 with a router-on-a-stick: 802.1Q subinterfaces, native VLAN subinterface, dual stack | Beginner |
| [ccna-lab-07-02-multilayer-switch-svi](labs/ccna-lab-07-02-multilayer-switch-svi/README.md) | Intermediate | Multilayer switch with `ip routing`, SVIs, routed uplink and default routes | Intermediate |
| [ccna-lab-07-03-inter-vlan-fault-hunt](labs/ccna-lab-07-03-inter-vlan-fault-hunt/README.md) | Advanced | Five-fault hunt across a ROAS building and an SVI building with DHCP relay (tags, trunks, helper, return route, pool options) | Advanced |
| [ccna-lab-07-04-l2-l3-physical-interfaces](labs/ccna-lab-07-04-l2-l3-physical-interfaces/README.md) | Fundamentals | Layer 2 vs Layer 3 physical interfaces: convert a switchport to a routed port, compare it with access/trunk ports, SVIs and a router interface, prove each type with show commands | Beginner |
| [ccna-lab-07-05-routed-port-fault-hunt](labs/ccna-lab-07-05-routed-port-fault-hunt/README.md) | Advanced | Audit every link against a Layer 2/Layer 3 design sheet; six faults: switchport uplink, dot1Q subinterface facing a routed port, host port made routed, MTU mismatch (extended ping), /31 next hop, SVI workaround | Advanced |

Previous: [06 — VLANs and Trunking](../06-vlans-and-trunking/README.md) · Next: [08 — STP and EtherChannel](../08-stp-and-etherchannel/README.md)

### References

- Cisco — Configuring InterVLAN Routing on Catalyst switches: <https://www.cisco.com/c/en/us/support/docs/lan-switching/inter-vlan-routing/41860-howto-L3-intervlanrouting.html>
- Cisco — Inter-VLAN routing with router-on-a-stick (802.1Q): <https://www.cisco.com/c/en/us/support/docs/lan-switching/inter-vlan-routing/14976-50.html>
- Cisco — SVI autostate: <https://www.cisco.com/c/en/us/support/docs/switches/catalyst-6500-series-switches/41141-188.html>

## ملخص بالعربية

الأجهزة في VLANs مختلفة تقع في شبكات فرعية مختلفة، لذلك تحتاج إلى جهاز من الطبقة الثالثة للتواصل.
عندما تكون الوجهة في شبكة أخرى يرسل الجهاز الإطار إلى عنوان MAC الخاص بالـ Default gateway الذي
يجب أن يكون له واجهة في نفس الـ VLAN.

الطريقة الأولى القديمة هي واجهة Router لكل VLAN، وهي غير قابلة للتوسع. الطريقة الثانية Router-on-a-stick:
واجهة فيزيائية واحدة متصلة بمنفذ Trunk في الـ Switch، مع واجهة فرعية (Subinterface) لكل VLAN تستخدم
الأمر `encapsulation dot1Q <vlan>` وتحمل عنوان البوابة. يجب أن تتطابق الـ Native VLAN بين الراوتر
والـ Switch باستخدام `encapsulation dot1Q 999 native`. عيبها أن كل حركة بين VLANs تمر على نفس الرابط
مرتين.

الطريقة الثالثة هي الـ Multilayer switch مع واجهات SVI مثل `interface Vlan10` بعد تفعيل `ip routing`،
وهي الأسرع لأنها توجه في العتاد (Hardware). تكون الـ SVI في حالة up/up فقط إذا كانت الـ VLAN موجودة
ونشطة، والواجهة غير مغلقة، ويوجد منفذ واحد على الأقل نشط في تلك الـ VLAN. المنافذ الموجهة
(`no switchport`) تُستخدم للروابط نحو الراوتر أو الـ Core. للتحقق استخدم `show ip interface brief`
و`show vlans` على الراوتر و`show interfaces trunk` و`show ip route` على الـ Switch.
