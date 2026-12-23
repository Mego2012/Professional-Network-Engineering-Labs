# Module 08 — Virtualization: VRF, GRE, IPsec, LISP and VXLAN

**Scope:** Exam — ENCOR 350-401 v1.2 (Virtualization: configure and verify data-path virtualization technologies — VRF, GRE and IPsec tunnelling; describe network virtualization concepts — LISP and VXLAN; describe device virtualization — hypervisors, VMs, virtual switching)

This module covers the Virtualization domain of ENCOR. You will separate routing
tables with VRF-Lite, build GRE tunnels, protect them with IPsec using both the
legacy crypto-map model and the modern tunnel-protection / VTI model, and learn
the concepts behind LISP and VXLAN that underpin SD-Access
([Module 12](../12-sd-access/README.md)). MPLS L3VPN with MP-BGP is ENARSI
material ([ENARSI 08](../../enarsi/08-vrf-and-mp-bgp/README.md)), and DMVPN is
covered in [ENARSI 07](../../enarsi/07-vpn-technologies/README.md).

## Learning Objectives

- Describe hypervisor types, virtual machines and virtual switching.
- Configure VRF-Lite with overlapping address space and verify per-VRF routing.
- Configure a GRE tunnel, explain its encapsulation overhead and avoid recursive routing.
- Explain IKEv1/IKEv2 phases, IPsec ESP vs AH, tunnel vs transport mode.
- Configure IPsec with a crypto map and with tunnel protection (GRE over IPsec and native IPsec VTI) and explain why VTI is preferred.
- Describe LISP roles (xTR, MS/MR, EID, RLOC) and the map-request process.
- Describe VXLAN encapsulation, VNIs, VTEPs and the flood-and-learn vs BGP EVPN control planes.

## Exam Mapping

| ENCOR v1.2 topic (Virtualization) | Depth | Covered in |
|---|---|---|
| Describe device virtualization technologies (hypervisor type 1 and 2, VM, virtual switching) | Describe | Key Concepts → Device virtualization; Labs 08-04, 08-05, 08-06 |
| Configure and verify data path virtualization technologies — VRF | Configure | Key Concepts → VRF; Labs 08-01, 08-02, 08-03 |
| Configure and verify data path virtualization — GRE and IPsec tunnelling | Configure | Key Concepts → GRE, IPsec; Labs 08-01, 08-02, 08-03 |
| Describe network virtualization concepts — LISP | Describe | Key Concepts → LISP; Labs 08-07, 08-08, 08-09 |
| Describe network virtualization concepts — VXLAN | Describe | Key Concepts → VXLAN; Labs 08-10, 08-11, 08-06 |

> Objective wording follows the published ENCOR blueprint; v1.2 (live since
> 2026-03-19) removed wireless items, so numbering may differ — confirm on the
> official Cisco exam page.

## Key Concepts

### Device virtualization

| Concept | Description |
|---|---|
| Type 1 hypervisor (bare metal) | Runs directly on hardware: VMware ESXi, Microsoft Hyper-V, KVM |
| Type 2 hypervisor (hosted) | Runs on a host OS: VMware Workstation, VirtualBox |
| Virtual machine | Guest OS with virtual CPU, memory, NICs and disks |
| Virtual switch | Software switch connecting VM vNICs to each other and to physical NICs (vSwitch, Open vSwitch, Hyper-V switch); supports VLAN tagging |
| Containers | Share the host kernel; lighter than VMs |
| Cisco NFV examples | Catalyst 8000V (virtual router), ENCS / NFVIS hosting virtual network functions |

### VRF and VRF-Lite

A **VRF** (virtual routing and forwarding instance) is a separate routing table
and FIB on one router. Interfaces are assigned to exactly one VRF; packets
arriving on an interface are routed only with that VRF's table. **VRF-Lite**
means VRFs without MPLS: each VRF needs its own interfaces or subinterfaces
(or tunnels) between routers.

```mermaid
flowchart LR
    subgraph HQR1["HQ-R1"]
        GT["Global table<br/>underlay 203.0.113.0/30"]
        VA["VRF CUST-A<br/>10.0.10.0/24, 10.1.10.0/24"]
        VB["VRF CUST-B<br/>10.0.10.0/24, 10.1.10.0/24"]
    end
    LA["CUST-A LAN"] --> VA
    LB["CUST-B LAN (same addresses)"] --> VB
    VA -- "Tunnel10 GRE/IPsec" --> GT
    VB -- "Tunnel20 IPsec VTI" --> GT
```

Key commands: `vrf definition NAME` (multi-AF, modern) or `ip vrf NAME`
(legacy IPv4-only); `vrf forwarding NAME` on the interface (**removes the IP
address** — re-apply it); `ip route vrf NAME ...`; `router ospf N vrf NAME`;
`show ip route vrf NAME`; `ping vrf NAME`. The route distinguisher (`rd`) is only
required when MP-BGP is used but is harmless in VRF-Lite.

### GRE

GRE (RFC 2784) wraps any Layer 3 packet (including multicast and routing
protocol traffic) in a new IP header (protocol 47) plus a 4-byte GRE header — 24
bytes of overhead. It provides no encryption or authentication.

- Tunnel comes **up/up** as soon as the source interface is up and a route to the destination exists — GRE keepalives (`keepalive 10 3`) detect a dead far end.
- **Recursive routing**: if the route to the tunnel destination is learned *through the tunnel*, the tunnel flaps with `%TUN-5-RECURDOWN`. Keep underlay and overlay routing separate (static/default for the underlay, IGP only on the tunnel, or a VRF).
- Set `ip mtu 1400` and `ip tcp adjust-mss 1360` on tunnels to avoid fragmentation, especially with IPsec added.

### IPsec

IPsec provides confidentiality, integrity, authentication and anti-replay.

| Component | Options |
|---|---|
| Key exchange | IKEv1 (Main/Aggressive mode phase 1, Quick mode phase 2) or IKEv2 (IKE_SA_INIT + IKE_AUTH, fewer messages, built-in NAT-T and DPD) |
| Protocols | ESP (protocol 50: encryption + integrity) — standard; AH (protocol 51: integrity only, breaks with NAT) |
| Modes | Tunnel mode (new IP header — site-to-site, VTI) or transport mode (original header kept — common for GRE over IPsec because GRE already adds an outer header) |
| Algorithms | AES-GCM or AES-CBC + SHA-256/384, DH groups 14, 19, 20, 21; avoid DES/3DES/MD5/DH 1/2/5 |
| NAT traversal | UDP 4500 encapsulation when NAT is detected |

Two configuration models on IOS / IOS-XE:

| | Crypto map (policy-based) | Tunnel protection / VTI (route-based) |
|---|---|---|
| Traffic selection | Crypto ACL defines "interesting traffic" | Anything routed into the tunnel interface |
| Applied to | Physical egress interface | Tunnel interface |
| Routing protocols / multicast | Not natively (needs GRE) | Yes |
| Per-tunnel features (QoS, ACL, NAT, VRF) | Awkward | Natural — it is an interface |
| Typical use | Legacy, third-party interoperability | Modern site-to-site, DMVPN, FlexVPN |

- **GRE over IPsec:** `tunnel mode gre ip` (default) + `tunnel protection ipsec profile X`; transform set usually `mode transport`.
- **Static VTI:** `tunnel mode ipsec ipv4` + `tunnel protection ipsec profile X`; no GRE header, IPv4 unicast only, IPsec tunnel mode.

```mermaid
sequenceDiagram
    participant HQ as HQ-R1
    participant BR as BR1-R1
    HQ->>BR: IKE phase 1 proposal (AES-256, SHA-256, DH 14, PSK)
    BR-->>HQ: Accept, DH exchange, authenticate
    Note over HQ,BR: ISAKMP SA established (UDP 500 / 4500)
    HQ->>BR: Phase 2 Quick Mode (ESP AES-256 SHA-256, proxy IDs)
    BR-->>HQ: Accept
    Note over HQ,BR: Two unidirectional IPsec SAs (inbound + outbound SPI)
    HQ->>BR: ESP-protected tunnel traffic
```

### LISP

LISP (Locator/ID Separation Protocol, RFC 9300/9301) splits an address into two
namespaces:

| Term | Meaning |
|---|---|
| EID (endpoint identifier) | The host address — stays the same when the host moves |
| RLOC (routing locator) | The address of the LISP router where the EID is currently attached |
| ITR / ETR / xTR | Ingress / egress tunnel router; xTR does both |
| Map-Server (MS) | Receives EID-to-RLOC registrations from ETRs |
| Map-Resolver (MR) | Receives map-requests from ITRs and forwards them |
| PxTR | Proxy xTR connecting LISP and non-LISP sites |

Process: the ETR registers its EIDs with the MS. An ITR receiving traffic for an
unknown EID sends a **map-request** to the MR, which forwards it via the MS to the
authoritative ETR; the ETR sends a **map-reply** with its RLOC. The ITR caches the
mapping and encapsulates traffic in LISP (UDP 4341) to the RLOC. LISP is the
control plane of SD-Access.

### VXLAN

VXLAN (RFC 7348) carries Layer 2 frames inside UDP (destination port 4789),
adding 50 bytes of overhead.

| Term | Meaning |
|---|---|
| VNI | 24-bit VXLAN network identifier — 16 million segments vs 4094 VLANs |
| VTEP | VXLAN tunnel endpoint that encapsulates/decapsulates (NVE interface on Cisco) |
| Underlay | Routed IP network between VTEPs (often IS-IS/OSPF with ECMP) |
| Overlay | The virtual L2/L3 segments |

Control-plane options: **flood and learn** with multicast or ingress replication
(data-plane learning, like a switch), or **BGP EVPN** (MAC/IP advertised in BGP,
ARP suppression). SD-Access uses VXLAN-GPO for the data plane (with group tags
for segmentation) and LISP for the control plane.

### Beyond the exam

- **IKEv2 FlexVPN** with `crypto ikev2 profile` and smart defaults.
- **DMVPN phases 1–3** (mGRE + NHRP + IPsec) — ENARSI.
- **Front-door VRF (FVRF)**: put the Internet-facing interface in a VRF and use `tunnel vrf` so the default route to the Internet cannot leak into the enterprise table.
- **Certificate-based authentication** instead of pre-shared keys ([Windows Server PKI](../../../windows-server/05-security-and-troubleshooting/03-pki-and-certificates/README.md)).

## Configuration Reference

VRF-Lite with a VRF-aware OSPF process:

```text
vrf definition CUST-A
 rd 65001:10
 address-family ipv4
 exit-address-family
interface GigabitEthernet0/2
 vrf forwarding CUST-A
 ip address 10.0.10.1 255.255.255.0
router ospf 10 vrf CUST-A
 router-id 10.0.0.11
 network 10.0.10.0 0.0.0.255 area 0
```

Legacy crypto map (IKEv1, policy-based):

```text
crypto isakmp policy 10
 encryption aes 256
 hash sha256
 authentication pre-share
 group 14
crypto isakmp key CHANGE_ME_LAB_ONLY address 203.0.113.5
crypto ipsec transform-set TS-TUNNEL esp-aes 256 esp-sha256-hmac
 mode tunnel
ip access-list extended CRYPTO-HQ-BR1
 permit ip 10.0.10.0 0.0.0.255 10.1.10.0 0.0.0.255
crypto map CMAP 10 ipsec-isakmp
 set peer 203.0.113.5
 set transform-set TS-TUNNEL
 match address CRYPTO-HQ-BR1
interface GigabitEthernet0/0
 crypto map CMAP
```

GRE over IPsec with tunnel protection:

```text
crypto ipsec transform-set TS-GRE esp-aes 256 esp-sha256-hmac
 mode transport
crypto ipsec profile PROF-GRE
 set transform-set TS-GRE
interface Tunnel10
 vrf forwarding CUST-A
 ip address 172.16.10.1 255.255.255.252
 ip mtu 1400
 ip tcp adjust-mss 1360
 tunnel source GigabitEthernet0/0
 tunnel destination 203.0.113.5
 tunnel protection ipsec profile PROF-GRE
```

Static IPsec VTI:

```text
interface Tunnel20
 vrf forwarding CUST-B
 ip address 172.16.20.1 255.255.255.252
 tunnel source Loopback100
 tunnel mode ipsec ipv4
 tunnel destination 198.51.100.2
 tunnel protection ipsec profile PROF-VTI
```

## Verification Commands

| Command | What to look for |
|---|---|
| `show vrf` / `show vrf detail` | VRFs, RD, assigned interfaces |
| `show ip route vrf CUST-A` | Per-VRF routing table |
| `ping vrf CUST-A 10.1.10.1 source 10.0.10.1` | Per-VRF reachability |
| `show interfaces Tunnel10` | Line protocol, tunnel source/destination, protocol GRE or IPSEC, VRF |
| `show crypto isakmp sa` | `QM_IDLE` / `ACTIVE` state = phase 1 up |
| `show crypto ipsec sa` | `#pkts encaps` / `#pkts decaps` increasing, SPIs, transform, mode |
| `show crypto session detail` | Session UP-ACTIVE per peer and interface |
| `show crypto map` | Peers, ACL and transform set (crypto-map model) |
| `show ip ospf neighbor` (per VRF processes) | Adjacencies over tunnels |

## Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| Interface lost its IP after `vrf forwarding` | Expected IOS behaviour | Re-enter `ip address` |
| Ping works in global table but not in VRF | Forgot `vrf` keyword or route in wrong table | `ping vrf`, `show ip route vrf` |
| Tunnel flaps with `%TUN-5-RECURDOWN` | Tunnel destination learned through the tunnel | Separate underlay routing (static/FVRF) |
| Tunnel up/up but no traffic | No keepalives; far end down or misconfigured | `keepalive 10 3`; `show interfaces tunnel` |
| `show crypto isakmp sa` shows `MM_NO_STATE` | Phase 1 proposal or PSK mismatch, UDP 500 blocked | `debug crypto isakmp`; compare policies and keys |
| Phase 1 up, no phase 2 | Transform set or proxy-ID / crypto ACL mismatch | `debug crypto ipsec`; mirror ACLs exactly |
| Encaps increase, decaps stay 0 | Return traffic not reaching or peer not routing into tunnel | Check far-end routing and SA counters |
| Large transfers stall | MTU/fragmentation | `ip mtu 1400`, `ip tcp adjust-mss 1360` |

## Knowledge Check

**Q1.** What happens to an interface's IP address when you apply `vrf forwarding`?

<details><summary>Answer</summary>

It is removed; IOS prints a message and you must re-enter the address.

</details>

**Q2.** How much overhead does GRE add, and which IP protocol number does it use?

<details><summary>Answer</summary>

24 bytes (20-byte outer IPv4 header + 4-byte GRE header); IP protocol 47.

</details>

**Q3.** What causes `%TUN-5-RECURDOWN`?

<details><summary>Answer</summary>

Recursive routing: the best route to the tunnel destination points through the tunnel itself.

</details>

**Q4.** Why is transport mode usually chosen for GRE over IPsec?

<details><summary>Answer</summary>

GRE already adds a new outer IP header between the tunnel endpoints, so IPsec tunnel mode would add a redundant second header; transport mode saves 20 bytes.

</details>

**Q5.** Give two advantages of a VTI over a crypto map.

<details><summary>Answer</summary>

Routing protocols and dynamic routing work over the tunnel interface (no crypto ACL), and interface features such as QoS, ACLs, NAT and VRF assignment can be applied per tunnel.

</details>

**Q6.** In LISP, what is the difference between an EID and an RLOC?

<details><summary>Answer</summary>

The EID identifies the endpoint (host address); the RLOC is the address of the xTR where the endpoint is located and is used to route the encapsulated packet.

</details>

**Q7.** Which UDP port and header field identify VXLAN traffic and segments?

<details><summary>Answer</summary>

UDP destination port 4789; the 24-bit VNI identifies the segment.

</details>

**Q8.** What does `show crypto ipsec sa` with increasing encaps but zero decaps indicate?

<details><summary>Answer</summary>

Traffic is being encrypted and sent, but nothing is coming back through the SA — the peer is not receiving, not routing return traffic into the tunnel, or has a mismatched SA.

</details>

**Q9.** What is the difference between a type 1 and a type 2 hypervisor?

<details><summary>Answer</summary>

Type 1 runs directly on the hardware (ESXi, Hyper-V, KVM); type 2 runs as an application on a host operating system (VMware Workstation, VirtualBox).

</details>

**Q10.** Which IKE version has built-in NAT traversal and dead-peer detection and uses fewer messages to establish?

<details><summary>Answer</summary>

IKEv2.

</details>

## Labs

| Lab | Level | ENCOR v1.2 topics | Description |
|---|---|---|---|
| [encor-lab-08-01-vrf-lite-gre-ipsec-vti](labs/encor-lab-08-01-vrf-lite-gre-ipsec-vti/README.md) | Advanced | 2.2.a, 2.2.b | Two customers with overlapping addresses in VRF-Lite, GRE over IPsec (tunnel protection) and native IPsec VTI, per-VRF OSPF |
| [encor-lab-08-02-vrf-lite-gre-basics](labs/encor-lab-08-02-vrf-lite-gre-basics/README.md) | Fundamentals | 2.2.a, 2.2.b | First VRF, GRE tunnel in a VRF, GRE overhead measurement, crypto map migrated to tunnel protection |
| [encor-lab-08-03-fvrf-ikev2-svti](labs/encor-lab-08-03-fvrf-ikev2-svti/README.md) | Intermediate | 2.2.a, 2.2.b | Front-door VRF + inside VRF, IKEv2 static VTI, OSPF in the VRF, DPD/rekey operations |
| [encor-lab-08-04-kvm-hypervisor-vms-linux-bridge](labs/encor-lab-08-04-kvm-hypervisor-vms-linux-bridge/README.md) | Fundamentals | 2.1.a, 2.1.b, 2.1.c | KVM host, type 1/type 2 classification, VMs from cloud images, lifecycle/snapshots, Linux bridge virtual switch |
| [encor-lab-08-05-ovs-vlans-virtual-router](labs/encor-lab-08-05-ovs-vlans-virtual-router/README.md) | Intermediate | 2.1.a, 2.1.b, 2.1.c | Open vSwitch VLAN port groups, Catalyst 8000V router-on-a-stick VM, OVS mirror, KVM vs TCG / virtio vs e1000e measurements |
| [encor-lab-08-06-ovs-vxlan-live-migration](labs/encor-lab-08-06-ovs-vxlan-live-migration/README.md) | Advanced | 2.1.a, 2.1.b, 2.1.c, 2.3.b | Two hypervisors as VXLAN VTEPs on OVS, tenant isolation, live migration, hypervisor memo, four-fault troubleshooting |
| [encor-lab-08-07-lisp-basics](labs/encor-lab-08-07-lisp-basics/README.md) | Fundamentals | 2.3.a | MS/MR and two xTRs, registration, map-request flow, lig, LISP capture |
| [encor-lab-08-08-lisp-ipv6-eid-multihoming-pxtr](labs/encor-lab-08-08-lisp-ipv6-eid-multihoming-pxtr/README.md) | Intermediate | 2.3.a | IPv6 EIDs over IPv4 RLOCs, multihomed site with priority/weight, PITR/PETR interworking |
| [encor-lab-08-09-lisp-multi-fault-troubleshooting](labs/encor-lab-08-09-lisp-multi-fault-troubleshooting/README.md) | Advanced | 2.3.a | Five-ticket LISP troubleshooting and third-site onboarding design |
| [encor-lab-08-10-vxlan-linux-static-capture](labs/encor-lab-08-10-vxlan-linux-static-capture/README.md) | Fundamentals | 2.3.b | Static Linux VTEPs over a routed underlay, flood-and-learn, Wireshark dissection, MTU/DF behaviour |
| [encor-lab-08-11-vxlan-bgp-evpn-frr](labs/encor-lab-08-11-vxlan-bgp-evpn-frr/README.md) | Intermediate | 2.3.b | FRR BGP EVPN leaves with RR spine, type-2/type-3 routes, ARP suppression, MAC mobility |

## References

- RFC 2784, *Generic Routing Encapsulation (GRE)* — <https://www.rfc-editor.org/rfc/rfc2784>
- RFC 4301, *Security Architecture for the Internet Protocol* — <https://www.rfc-editor.org/rfc/rfc4301>
- RFC 7296, *Internet Key Exchange Protocol Version 2 (IKEv2)* — <https://www.rfc-editor.org/rfc/rfc7296>
- RFC 9300 / RFC 9301, *LISP data plane and control plane* — <https://www.rfc-editor.org/rfc/rfc9300>
- RFC 7348, *Virtual eXtensible Local Area Network (VXLAN)* — <https://www.rfc-editor.org/rfc/rfc7348>
- Cisco, *IPsec Virtual Tunnel Interfaces* — <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/sec_conn_vpnips/configuration/xe-16/sec-sec-for-vpns-w-ipsec-xe-16-book/sec-ipsec-virt-tunnl.html>

## ملخص بالعربية

يغطي هذا الموديول مجال الـ Virtualization في امتحان ENCOR. الـ VRF جدول توجيه مستقل داخل
نفس الراوتر، ويسمح بتكرار نفس العناوين لعملاء مختلفين. الـ VRF-Lite يعني استخدام VRF بدون
MPLS، وعند تطبيق `vrf forwarding` على واجهة يُحذف عنوان IP ويجب إعادة إدخاله.

نفق GRE يغلّف أي حزمة IP (بما فيها بروتوكولات التوجيه والـ multicast) بترويسة جديدة ويضيف
24 بايت، لكنه لا يوفّر تشفيراً. يجب تجنب التوجيه التكراري (recursive routing) حيث يُتعلَّم
مسار وجهة النفق من خلال النفق نفسه.

بروتوكول IPsec يوفر السرية والسلامة والمصادقة. يتم تبادل المفاتيح عبر IKEv1 أو IKEv2،
ويُستخدم ESP غالباً. هناك نموذجان: crypto map القديم الذي يحدد الحركة عبر ACL، ونموذج
tunnel protection / VTI الحديث الذي يعامل النفق كواجهة توجيه عادية ويدعم بروتوكولات التوجيه
و QoS و VRF.

بروتوكول LISP يفصل هوية الجهاز (EID) عن موقعه (RLOC) ويستخدم Map-Server و Map-Resolver.
أما VXLAN فيغلف إطارات الطبقة الثانية داخل UDP على المنفذ 4789 ويستخدم VNI بطول 24 بت.
يعتمد SD-Access على LISP كمستوى تحكم و VXLAN كمستوى بيانات.
