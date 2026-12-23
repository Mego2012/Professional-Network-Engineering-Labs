# Module 12 — Cisco SD-Access (Campus Fabric)

**Scope:** Exam — ENCOR 350-401 v1.2 (Architecture domain: SD-Access control plane, data plane and policy plane; traditional campus vs SD-Access)

> Product names: **Cisco DNA Center** was renamed **Catalyst Center** in 2023. Both names
> appear in exam material and documentation.

## Learning Objectives

- Describe the three planes of SD-Access: **LISP** control plane, **VXLAN** data plane and **Cisco TrustSec/SGT** policy plane.
- Identify the fabric roles: control-plane node, border node (internal/external/anywhere), edge node, intermediate node, extended/policy-extended node, fabric WLC and fabric-mode APs.
- Explain the underlay (routed access, IS-IS, jumbo MTU, LAN Automation) and the overlay (virtual networks = VRFs, anycast gateway, host mobility).
- Trace a host registration and a first packet through map-register, map-request, map-reply and VXLAN encapsulation.
- Compare traditional three-tier/Layer 2 campus designs with SD-Access.
- Build a small LISP fabric over an IS-IS underlay and relate each device to its SD-Access role.

## Exam Mapping

| ENCOR v1.2 area | Topic | Where |
|---|---|---|
| Architecture — SD-Access | Control plane and data plane elements | [Planes](#the-three-planes) |
| Architecture — SD-Access | Traditional campus interoperating with SD-Access | [Traditional vs fabric](#traditional-campus-vs-sd-access) |
| Virtualization | LISP and VXLAN | [LISP](#lisp-control-plane), [VXLAN](#vxlan-data-plane) |
| Security | TrustSec / SGT concepts | [Policy plane](#policy-plane-scalable-group-tags) |

Objective numbers moved in v1.2 (SD-Access was 1.5, LISP/VXLAN 2.3 in v1.1); check the
official [ENCOR exam topics](https://learningnetwork.cisco.com/s/encor-exam-topics).

## Key Concepts

### Traditional campus vs SD-Access

| Problem in a classic campus | SD-Access answer |
|---|---|
| VLANs spanned across closets → large STP domains, loops | **Routed access** underlay; L2 stretched only inside the overlay |
| Subnet tied to a closet; moving users re-IPs or stretches VLANs | Same subnet available on every edge (anycast gateway); LISP tracks host location |
| Segmentation via ACLs keyed on IP addresses | Macro-segmentation with **VNs (VRFs)** and micro-segmentation with **SGTs** independent of IP |
| Box-by-box configuration | Catalyst Center automates underlay (LAN Automation), fabric provisioning and policy |
| Separate wired and wireless policy | Fabric WLC + fabric APs: wireless traffic enters the fabric at the edge like wired |

### Fabric roles

```mermaid
flowchart TB
    CC["Catalyst Center<br/>(automation + assurance)"] -.-> CP
    ISE["Cisco ISE<br/>(identity, SGT policy)"] -.-> CP
    EXT["External networks<br/>(WAN, DC, Internet, fusion router)"] --- BN
    subgraph Fabric site
        CP["Control-plane node<br/>LISP Map-Server / Map-Resolver"]
        BN["Border node<br/>fabric ↔ outside, VRF hand-off"]
        INT1["Intermediate node<br/>underlay only (IS-IS)"]
        INT2["Intermediate node"]
        E1["Edge node<br/>anycast GW, LISP xTR, VXLAN VTEP"]
        E2["Edge node"]
        EN["Extended node<br/>(L2 switch, IoT)"]
        BN --- INT1
        BN --- INT2
        CP --- INT1
        INT1 --- E1
        INT2 --- E2
        INT1 --- E2
        INT2 --- E1
        E2 --- EN
    end
    WLC["Fabric WLC<br/>(control only; data stays on fabric)"] -.-> CP
    AP["Fabric-mode AP<br/>VXLAN to its edge"] --- E1
    H1["Wired host"] --- E1
```

| Role | Function |
|---|---|
| **Control-plane (CP) node** | LISP Map-Server/Map-Resolver: host-tracking database mapping EIDs (endpoint IP/MAC) to RLOCs (edge loopbacks). Often co-located with the border. |
| **Edge node** | Access switch; first-hop anycast gateway (same IP and MAC on every edge), registers endpoints with the CP (ETR), encapsulates/decapsulates VXLAN (ITR/ETR = xTR), enforces SGT policy on egress. |
| **Border node** | Connects the fabric to everything else. *External* border = default exit (Internet/unknown); *internal* border = known internal prefixes (DC, WAN); *anywhere* = both. Hands VNs off per-VRF (VRF-lite with BGP) to a **fusion** router, where inter-VN leaking typically happens. |
| **Intermediate node** | Pure underlay router; forwards IP/VXLAN packets, no fabric awareness. |
| **Extended node** | Non-fabric L2 switch (Catalyst IE, compact switches) attached to an edge, extending VNs to IoT/OT. Policy-extended nodes can also enforce SGTs. |
| **Fabric WLC** | Handles AP and client control (CAPWAP control), registers wireless clients to the CP on behalf of the AP. Client data is VXLAN-encapsulated by the AP straight to its edge, not tunnelled to the WLC. |
| **Transit / SD-Access transit** | Connects multiple fabric sites (IP-based transit or SD-Access transit with a transit control-plane node). |

### The three planes

#### Underlay

- Routed access (no STP between switches), point-to-point /31 links, loopback0 per node as the **RLOC**.
- **IS-IS** is the default in LAN Automation (no IP needed to form adjacencies, fast convergence, TLV extensibility); OSPF works for manual underlays.
- MTU **9100** recommended on underlay links: VXLAN adds 50 bytes (outer Ethernet 14 + IP 20 + UDP 8 + VXLAN 8) and wireless adds more.
- BFD for fast failure detection; ECMP across uplinks.

#### LISP control plane

LISP (RFC 9300/9301) separates **who** an endpoint is (EID) from **where** it is (RLOC).

| Term | Meaning |
|---|---|
| EID | Endpoint Identifier — host IPv4/IPv6 /32 or /128, or MAC in L2 VNs |
| RLOC | Routing Locator — the edge node's Loopback0 in the underlay |
| ETR | Egress Tunnel Router — registers its EIDs (map-register) and decapsulates |
| ITR | Ingress Tunnel Router — asks for a mapping (map-request) and encapsulates |
| xTR | Device doing both (every edge node) |
| MS / MR | Map-Server stores registrations; Map-Resolver answers/forwards requests |
| PxTR | Proxy xTR — interworking with non-LISP sites (border role) |

```mermaid
sequenceDiagram
    participant H1 as Host H1 10.0.10.10
    participant E1 as Edge E1 (RLOC 10.0.0.11)
    participant CP as CP node (MS/MR 10.0.0.1)
    participant E2 as Edge E2 (RLOC 10.0.0.12)
    participant H2 as Host H2 10.0.20.10
    E2->>CP: Map-Register 10.0.20.10/32 → RLOC 10.0.0.12
    H1->>E1: Packet to 10.0.20.10 (anycast gateway)
    E1->>E1: No map-cache entry
    E1->>CP: Map-Request 10.0.20.10
    CP-->>E1: Map-Reply EID 10.0.20.10 → RLOC 10.0.0.12 (or proxy reply)
    E1->>E2: VXLAN (SD-Access) / LISP (this lab) encapsulated packet, outer dst 10.0.0.12
    E2->>H2: Decapsulated original packet
```

Host mobility: when a host moves to another edge, the new edge registers it; the CP
notifies the old edge (Map-Notify), which installs an "away" entry and triggers
SMR (Solicit-Map-Request) so stale ITRs refresh their caches.

#### VXLAN data plane

- SD-Access uses **VXLAN-GPO** (Group Policy Option): the VXLAN header carries the **VNI** (VN/VRF or L2 segment) **and** the 16-bit **SGT** of the source, so policy follows the packet.
- Outer UDP destination port 4789. Pure LISP data plane (used in this lab) uses UDP 4341 and has no SGT field — the main reason SD-Access chose VXLAN.
- L3 VNI = VRF; L2 VNI = VLAN/subnet (for L2 flooding needs and Layer 2 VN).

#### Policy plane: Scalable Group Tags

- **Macro-segmentation**: Virtual Networks (VNs) = VRFs. No communication between VNs without a fusion device/firewall.
- **Micro-segmentation**: SGTs inside a VN. ISE assigns an SGT at authentication (802.1X/MAB/WebAuth); the **group-based access control matrix** (SGACLs) is downloaded to edges and enforced at egress.
- SGT propagation: inline in VXLAN-GPO inside the fabric; SXP or inline CMD tagging (802.1AE/Ethernet) outside.

### Catalyst Center workflow (Design → Policy → Provision → Assurance)

1. **Design**: sites, IP pools, network settings (AAA, DNS, NTP), software images.
2. **Policy**: create VNs, define scalable groups (from ISE) and group-based policy.
3. **Provision**: assign devices to sites, LAN Automation for the underlay, add fabric roles, assign host pools to VNs, onboard ports (authentication template).
4. **Assurance**: health scores, path trace, client 360, issues with suggested actions.

## Configuration Reference

SD-Access fabric configuration is generated by Catalyst Center and is not meant to be
hand-built. The snippets below show the building blocks at the CLI level so you can read
what Catalyst Center pushes.

### IS-IS underlay (edge node)

```text
router isis UNDERLAY
 net 49.0001.0100.0000.0011.00        ! system-ID derived from Loopback0 10.0.0.11
 is-type level-2-only
 metric-style wide
 log-adjacency-changes
 passive-interface Loopback0
!
interface GigabitEthernet1
 ip address 10.255.12.0 255.255.255.254
 ip router isis UNDERLAY
 isis network point-to-point
```

### LISP (IOS-XE 17.x hierarchical syntax) — edge (xTR)

```text
router lisp
 locator-set RLOC
  IPv4-interface Loopback0 priority 10 weight 10
  exit-locator-set
 !
 service ipv4
  itr map-resolver 10.0.0.1
  etr map-server 10.0.0.1 key CHANGE_ME_LAB_ONLY
  etr
  itr
  exit-service-ipv4
 !
 instance-id 4099
  service ipv4
   eid-table default
   database-mapping 10.0.10.0/24 locator-set RLOC
   exit-service-ipv4
  !
  exit-instance-id
 !
 exit-router-lisp
```

### LISP — control-plane node (MS/MR)

```text
router lisp
 site FABRIC-SITE
  authentication-key CHANGE_ME_LAB_ONLY
  eid-record instance-id 4099 10.0.10.0/24 accept-more-specifics
  eid-record instance-id 4099 10.0.20.0/24 accept-more-specifics
  exit-site
 !
 service ipv4
  map-server
  map-resolver
  exit-service-ipv4
 !
 exit-router-lisp
```

On SD-Access edge nodes Catalyst Center also adds `encapsulation vxlan` under
`service ipv4`, dynamic-EID definitions for each host pool, the anycast gateway SVI
(`ip address` identical on every edge, `mac-address` fixed), and `cts role-based enforcement`.

### Anycast gateway (as pushed to every edge, illustrative)

```text
interface Vlan1021
 description CAMPUS-USERS host pool
 mac-address 0000.0c9f.f45c
 vrf forwarding CAMPUS
 ip address 10.10.0.1 255.255.255.0
 ip helper-address 10.0.100.10
 no ip redirects
 lisp mobility CAMPUS-USERS-IPV4
```

## Verification Commands

| Command | Purpose |
|---|---|
| `show isis neighbors` | Underlay adjacencies (UP on every uplink) |
| `show ip route isis` | All RLOC loopbacks reachable as /32 |
| `show lisp site` (CP) | Registered EID prefixes, who registered them, last register time |
| `show lisp instance-id 4099 ipv4 database` (edge) | Local EIDs this ETR registers |
| `show lisp instance-id 4099 ipv4 map-cache` (edge) | Remote EIDs learned on demand and their RLOCs |
| `show lisp session` | TCP/UDP sessions to the MS |
| `show ip cef <eid>` | Whether forwarding uses the LISP encapsulation path |
| `show cts role-based permissions` | SGACL matrix downloaded to an edge (SD-Access) |
| `show device-tracking database` | Endpoints learned on the edge (feeds LISP registration in SD-Access) |

## Troubleshooting

```mermaid
flowchart TD
    A["Host on E1 cannot reach host on E2"] --> B{"RLOC loopbacks reachable? ping 10.0.0.12 source Lo0"}
    B -- No --> B1["Fix underlay: IS-IS adjacency, MTU, passive loopback"]
    B -- Yes --> C{"show lisp site on CP: both EIDs registered?"}
    C -- No --> C1["Check ETR map-server address/key, site eid-record, database-mapping prefix"]
    C -- Yes --> D{"show map-cache on E1 has EID → 10.0.0.12?"}
    D -- No --> D1["Check ITR map-resolver, UDP 4342 control traffic, an existing RIB route hiding the EID"]
    D -- Yes --> E["Check MTU for encapsulated packets, return path, SGT policy"]
```

| Symptom | Likely cause |
|---|---|
| `show lisp site` shows prefix "no" registered | Wrong authentication key, or eid-record does not cover the ETR's prefix |
| Map-cache entry with action *Natively-forward* or negative entry | CP has no registration; the ITR forwards natively or drops |
| Small pings work, large transfers hang | Underlay MTU too small for encapsulation overhead |
| EIDs leaked into the underlay IGP | Host subnets redistributed into IS-IS; the ITR then routes natively instead of using LISP |
| Users in the same VN cannot talk though routing works | SGACL deny between their scalable groups |

## Knowledge Check

**Q1.** Which protocol provides the SD-Access control plane and which provides the data plane?

<details><summary>Answer</summary>

LISP is the control plane (host-tracking database on the control-plane node); VXLAN (VXLAN-GPO) is the data plane.

</details>

**Q2.** Why did SD-Access choose VXLAN instead of the native LISP data plane?

<details><summary>Answer</summary>

VXLAN-GPO can carry both the VNI and the source SGT, so group policy travels with the packet, and VXLAN can carry Layer 2 frames. The native LISP data plane has no SGT field.

</details>

**Q3.** What is an RLOC in SD-Access?

<details><summary>Answer</summary>

The routing locator — the fabric node's Loopback0 address in the underlay, used as the outer IP of encapsulated traffic.

</details>

**Q4.** What is the anycast gateway and what problem does it solve?

<details><summary>Answer</summary>

Every edge node hosts the same gateway IP and MAC for a host pool, so a host keeps its IP and default gateway wherever it connects, without stretching VLANs across the campus.

</details>

**Q5.** Which fabric node connects the fabric to a WAN and where do VNs usually get leaked to shared services?

<details><summary>Answer</summary>

The border node; VNs are handed off per VRF (usually BGP over VRF-lite) to a fusion router or firewall, which performs controlled inter-VN leaking.

</details>

**Q6.** Why is IS-IS the default underlay protocol in LAN Automation?

<details><summary>Answer</summary>

It forms adjacencies without IP addressing on links (CLNS), converges quickly, is extensible via TLVs and is simple to automate in a single level-2 domain.

</details>

**Q7.** What is the difference between macro- and micro-segmentation in SD-Access?

<details><summary>Answer</summary>

Macro-segmentation separates traffic into virtual networks (VRFs) with no default reachability between them. Micro-segmentation uses SGTs and SGACLs to control traffic between groups inside one VN.

</details>

**Q8.** Where does client data traffic go for a fabric-enabled wireless client?

<details><summary>Answer</summary>

The fabric AP VXLAN-encapsulates it to its directly connected edge node; it does not go through the WLC. The WLC handles only control plane and registers clients with the CP node.

</details>

**Q9.** What happens in LISP when a host moves from edge E1 to edge E2?

<details><summary>Answer</summary>

E2 registers the EID with the MS; the MS sends a Map-Notify to E1, which marks the host as away and sends Solicit-Map-Requests to ITRs with stale cache entries so they request the new RLOC.

</details>

## Labs

| Lab | Description |
|---|---|
| [encor-lab-12-01-lisp-fabric-isis-underlay](labs/encor-lab-12-01-lisp-fabric-isis-underlay/README.md) | IS-IS routed underlay plus a LISP map-server/map-resolver and two xTR "edge nodes" on Cat8000v, with each device mapped to its SD-Access role. Catalyst Center steps documented separately. |
| [encor-lab-12-02-fabric-planes-packet-anatomy](labs/encor-lab-12-02-fabric-planes-packet-anatomy/README.md) | Capture LISP Map-Register/Notify/Request/Reply and the encapsulated data plane, prove the intermediate node holds no EID state, craft and decode VXLAN-GPO (VNI + SGT) with scapy, verify the 50-byte overhead against a 9100-byte underlay. |
| [encor-lab-12-03-traditional-campus-to-fabric-mapping](labs/encor-lab-12-03-traditional-campus-to-fabric-mapping/README.md) | Inventory a running traditional campus and map VLANs/SVIs/ACLs to VNs, pools with the same anycast gateway, SGTs, contracts, border and Layer 2 hand-offs; checked by a Python design checker. |
| [encor-lab-12-04-border-vrf-handoff-fusion-legacy](labs/encor-lab-12-04-border-vrf-handoff-fusion-legacy/README.md) | Border VRF-lite hand-off per VN with eBGP, fusion router leaking shared services with route targets, VN isolation, and OSPF connection to a traditional campus. |
| [encor-lab-12-05-lisp-border-pxtr-legacy-interworking](labs/encor-lab-12-05-lisp-border-pxtr-legacy-interworking/README.md) | Border as LISP proxy ITR/ETR towards a non-LISP OSPF campus (use-petr, EID aggregate, on-demand resolution), packet walk in both directions and four-fault troubleshooting. |

## References

- Cisco SD-Access Solution Design Guide (CVD) — <https://www.cisco.com/c/en/us/td/docs/solutions/CVD/Campus/cisco-sda-design-guide.html>
- RFC 9300 — The Locator/ID Separation Protocol (LISP) — <https://www.rfc-editor.org/rfc/rfc9300>
- RFC 9301 — LISP Control Plane — <https://www.rfc-editor.org/rfc/rfc9301>
- RFC 7348 — VXLAN — <https://www.rfc-editor.org/rfc/rfc7348>
- Catalyst Center (DNA Center) DevNet sandbox — <https://developer.cisco.com/site/catalyst-center/>

## ملخص بالعربية

الـ **SD-Access** هو حل Cisco لبناء شبكة الحرم (Campus) كـ Fabric. يعتمد على ثلاث طبقات:
طبقة التحكم بـ **LISP** حيث يحتفظ الـ Control-plane node بقاعدة بيانات تربط هوية الجهاز (EID) بموقعه (RLOC وهو Loopback0 لسويتش الحافة)،
وطبقة البيانات بـ **VXLAN-GPO** التي تحمل رقم الـ VN والـ SGT داخل الترويسة،
وطبقة السياسة بـ **TrustSec/SGT** التي يوزعها Cisco ISE.

الأدوار الأساسية: **Edge node** (بوابة anycast للمستخدمين وتسجيل الأجهزة)، **Border node** (الربط مع الشبكات الخارجية وتسليم الـ VRFs لموجّه الـ fusion)،
**Control-plane node** (Map-Server/Map-Resolver)، **Intermediate node** (توجيه في الـ underlay فقط)، و **Extended node** لسويتشات IoT.
الـ underlay يكون routed access بـ **IS-IS** مع MTU كبير لأن VXLAN يضيف 50 بايت.
الـ **Catalyst Center** (DNA Center سابقاً) يؤتمت كل ذلك عبر مراحل Design و Policy و Provision و Assurance.

المختبر يبني underlay بـ IS-IS ثم Fabric بسيطاً بـ LISP (بدون VXLAN و SGT لأنهما يحتاجان Catalyst Center وسويتشات Catalyst 9000)،
ويشرح بوضوح ما لا يمكن تنفيذه دون الصور المرخّصة.
