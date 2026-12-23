# Module 11 — Cisco Catalyst SD-WAN Architecture

**Scope:** Exam — ENCOR 350-401 v1.2 (Architecture domain: SD-WAN control and data planes, benefits and limitations)

> Cisco renamed the product family in 2023: vManage → **Catalyst SD-WAN Manager**,
> vSmart → **Catalyst SD-WAN Controller**, vBond → **Catalyst SD-WAN Validator**,
> vEdge/cEdge → **WAN Edge** (IOS-XE routers in *controller mode*). The exam and much
> field documentation still use both sets of names, so this module gives both.

## Learning Objectives

- Explain why enterprises move from hub-and-spoke MPLS WANs to transport-independent SD-WAN.
- Describe the four planes of Catalyst SD-WAN (orchestration, management, control, data) and the component that implements each.
- Explain how a WAN Edge joins the fabric: Validator authentication, DTLS/TLS control connections, OMP peering and BFD-monitored IPsec tunnels.
- Interpret TLOCs, colors, system IPs, site IDs and OMP routes.
- Compare centralized (control/data/app-aware) and localized policies and predict their effect on traffic.
- Explain direct Internet access (DIA), cloud on-ramp and the benefits and limitations of SD-WAN.
- Build an SD-WAN-style dual-transport underlay with Cat8000v routers and reason about how the overlay would be built on top of it.

## Exam Mapping

| ENCOR v1.2 area | Topic | Where in this module |
|---|---|---|
| Architecture — SD-WAN | SD-WAN control plane and data plane elements | [Key Concepts](#key-concepts) |
| Architecture — SD-WAN | Traditional WAN vs SD-WAN solutions, benefits and limitations | [Traditional WAN vs SD-WAN](#traditional-wan-vs-sd-wan) |
| Automation | SD-WAN Manager REST API (overview) | [Management plane APIs](#management-plane-and-apis) |

v1.2 renumbered several objectives after the wireless content was removed (the SD-WAN
item was objective 1.4 in v1.1). Confirm the current numbering on the official
[ENCOR exam topics page](https://learningnetwork.cisco.com/s/encor-exam-topics).

## Key Concepts

### Traditional WAN vs SD-WAN

| Aspect | Traditional MPLS/hub WAN | Catalyst SD-WAN |
|---|---|---|
| Transport | Usually one premium MPLS circuit per site, Internet as backup | Any IP transport (MPLS, broadband, LTE/5G) used **actively** |
| Path selection | Routing metrics only (cost, AS-path) | Routing **plus** measured loss/latency/jitter per tunnel (app-aware routing) |
| Configuration | Box-by-box CLI, per-site templates kept by hand | Central templates/configuration groups pushed by the Manager |
| Security | Trust the private MPLS cloud; IPsec added per site | IPsec on every overlay tunnel, keys distributed by the Controller |
| Internet / SaaS | Backhauled to HQ firewall | Direct Internet access with local security, Cloud OnRamp for SaaS |
| Provisioning | Engineer on site | Zero-touch / Plug-and-Play onboarding |

Limitations worth knowing: controllers are an extra failure and licensing domain;
encapsulation overhead (IPsec + UDP) lowers the effective MTU; troubleshooting needs
both overlay and underlay skills; vendor lock-in; and per-packet brownout detection
depends on BFD timers, so sub-second failover costs probe bandwidth.

### The four planes

```mermaid
flowchart TB
    subgraph Orchestration
        VAL["Validator (vBond)<br/>authenticates devices,<br/>NAT traversal helper"]
    end
    subgraph Management
        MGR["Manager (vManage)<br/>GUI, templates, REST API,<br/>monitoring"]
    end
    subgraph Control
        CTL["Controller (vSmart)<br/>OMP route reflector,<br/>policy, key distribution"]
    end
    subgraph Data
        E1["WAN Edge HQ<br/>system-ip 10.255.255.1"]
        E2["WAN Edge Branch<br/>system-ip 10.255.255.11"]
    end
    VAL -. "DTLS/TLS auth" .- E1
    VAL -. "DTLS/TLS auth" .- E2
    MGR -- "NETCONF over DTLS/TLS" --- E1
    MGR -- "NETCONF over DTLS/TLS" --- E2
    CTL -- "OMP over DTLS/TLS" --- E1
    CTL -- "OMP over DTLS/TLS" --- E2
    E1 == "IPsec tunnels + BFD<br/>(one per TLOC pair)" === E2
```

| Plane | Component (new / old name) | Function |
|---|---|---|
| Orchestration | Catalyst SD-WAN **Validator** / vBond | First point of contact; authenticates edges and controllers against the authorized serial list, tells each edge where the Manager and Controllers are, acts as a STUN-like server for NAT discovery. Needs a public (or reachable) IP. |
| Management | Catalyst SD-WAN **Manager** / vManage | Single pane of glass: device and feature templates or configuration groups, policies, software upgrades, monitoring, alarms, REST API. |
| Control | Catalyst SD-WAN **Controller** / vSmart | Runs **OMP**; acts like a BGP route reflector for overlay routes, TLOCs and service routes; enforces centralized control policy; distributes IPsec keys (no IKE between edges by default). |
| Data | **WAN Edge** (Catalyst 8000, ISR 1000/4000 in controller mode; legacy vEdge) | Forwards user traffic over IPsec tunnels, runs BFD on every tunnel, applies data and app-aware policy, local services (NAT/DIA, firewall, QoS). |

### Bring-up sequence (zero-touch view)

```mermaid
sequenceDiagram
    participant E as WAN Edge
    participant V as Validator
    participant M as Manager
    participant C as Controller
    E->>V: DTLS connection, device cert + serial/chassis ID
    V->>V: Check against authorized device list (from Manager)
    V-->>E: Addresses of Manager and Controllers (+ public IP/port seen, NAT type)
    E->>M: DTLS/TLS control connection (NETCONF)
    M-->>E: Configuration (template / config group)
    E->>C: DTLS/TLS control connection, OMP peering
    C-->>E: OMP routes, TLOCs, IPsec keys, centralized policy
    E->>E: Build IPsec tunnel to every permitted remote TLOC, start BFD
```

The Validator connection is transient for edges: once the edge knows the Manager
and Controllers, it tears down the Validator session (controllers keep permanent ones).

### Overlay identifiers

| Identifier | Meaning |
|---|---|
| **System IP** | Unique 32-bit ID of a device (like a router ID); not necessarily routable; used in OMP and as the device's identity. |
| **Site ID** | Groups devices at the same site; used heavily in policy lists (`site-list`). |
| **Organization name** | Must match the certificate and on every component; a mismatch prevents control connections. |
| **Color** | Label for a transport (`mpls`, `biz-internet`, `public-internet`, `lte`, `private1`…). Private colors (mpls, private1–6, metro-ethernet) use private IPs when building tunnels; public colors use the NAT-translated public IP. |
| **TLOC** | Transport LOCator = {system IP, color, encapsulation}. The tunnel endpoint advertised in OMP. |
| **VPN / VRF** | VPN 0 = transport (underlay), VPN 512 = out-of-band management, VPN 1–511 / 513–65530 = service VPNs (user segments). On IOS-XE edges, service VPNs are VRFs. |

### OMP — Overlay Management Protocol

OMP runs between edges and Controllers only (edges never peer with each other) and
carries three route types:

1. **OMP routes (vRoutes)** — service-side prefixes learned from connected, static,
   OSPF, EIGRP or BGP in a service VPN, tagged with the originating TLOC(s).
2. **TLOC routes** — the transport endpoints, with their public/private IP, color,
   encapsulation and weight/preference.
3. **Service routes** — locations of network services (firewall, IPS) for service insertion.

OMP path selection mirrors BGP thinking: prefer a valid TLOC, then administrative
distance, then OMP route preference, TLOC preference, origin type, and so on. By
default the Controller reflects up to four equal paths, giving ECMP across transports.

### Data plane

- Every edge builds **IPsec (ESP over UDP)** tunnels to every remote TLOC it learns
  and is allowed to reach — full mesh by default; a control policy can restrict that to
  hub-and-spoke or regional meshes.
- **BFD** runs inside each tunnel (default hello 1 s, multiplier 7) and measures loss,
  latency and jitter. These measurements drive **application-aware routing (AAR)**.
- Keys are rotated and distributed by the Controller; pairwise keys are optional.

### Policy framework

| Policy type | Configured in | Applied by | Effect |
|---|---|---|---|
| Centralized **control** policy | Manager → Controller | Controller (on OMP advertisements) | Topology: hub-and-spoke, regional meshes, TLOC preference, service chaining |
| Centralized **data** policy | Manager → Controller → edges | Edges (data plane) | Per-flow actions: drop, NAT/DIA, set TLOC, service insertion |
| **App-aware routing** policy | Manager → Controller → edges | Edges | Choose tunnels whose BFD-measured SLA (loss %, latency ms, jitter ms) meets an SLA class |
| **Localized** policy | Manager → edge | Edge | Interface ACLs, QoS, route policies |

### Direct Internet access and cloud

DIA lets a branch send SaaS and Internet traffic straight out of its local Internet
transport (NAT on the VPN 0 interface) instead of back-hauling to HQ. It is enabled
per service VPN with a NAT route or a centralized data policy (`nat use-vpn 0`).
**Cloud OnRamp for SaaS** probes SaaS applications through every possible exit and
chooses the best; **Cloud OnRamp for multicloud** automates edges inside AWS/Azure/GCP.

### Management plane and APIs

The Manager exposes a REST API (`https://<manager>/dataservice/...`). A client logs in
with a form POST to `/j_security_check`, receives a `JSESSIONID` cookie, then fetches
an `X-XSRF-TOKEN` from `/dataservice/client/token` for any POST/PUT/DELETE. Common
read endpoints: `/dataservice/device` (inventory), `/dataservice/device/control/connections`,
`/dataservice/device/bfd/sessions`. REST API mechanics are covered in
[Module 17](../17-rest-apis/README.md).

## Configuration Reference

### IOS-XE controller mode (reference only)

A Catalyst 8000/ISR is switched between **autonomous** mode (classic IOS-XE CLI) and
**controller** mode (managed by SD-WAN Manager) with an exec command that **erases the
configuration and reloads**:

```text
Router# controller-mode enable      ! autonomous -> controller (wipes config, reloads)
Router# controller-mode disable     ! controller -> autonomous
```

In controller mode, configuration normally arrives from the Manager. The bootstrap
block that a CLI-onboarded edge needs looks like this (representative of IOS-XE 17.x,
entered with `config-transaction` and committed):

```text
system
 system-ip             10.255.255.11
 site-id               100
 organization-name     "ACADEMY-LAB"
 vbond 192.0.2.10
!
interface GigabitEthernet1
 ip address 100.64.0.5 255.255.255.252
 no shutdown
!
interface Tunnel1
 ip unnumbered GigabitEthernet1
 tunnel source GigabitEthernet1
 tunnel mode sdwan
!
sdwan
 interface GigabitEthernet1
  tunnel-interface
   encapsulation ipsec
   color mpls
   allow-service all
!
commit
```

Without a reachable Validator, Manager and Controller and a valid certificate/serial
onboarding, this configuration only produces "connecting" control sessions. That is why
the lab in this module uses autonomous mode for the hands-on part.

### Useful controller-mode show commands

```text
show sdwan control connections        ! DTLS/TLS sessions to Validator, Manager, Controllers
show sdwan control local-properties   ! system-ip, site-id, org name, certificate state
show sdwan omp peers                  ! OMP sessions to Controllers
show sdwan omp routes                 ! service routes with their TLOCs
show sdwan omp tlocs                  ! TLOCs learned
show sdwan bfd sessions               ! tunnels, state, color pairs
show sdwan app-route statistics       ! loss/latency/jitter per tunnel
show sdwan policy from-vsmart         ! centralized policy received
```

### Equivalent concepts in the autonomous-mode lab

| SD-WAN element | Built in the lab with |
|---|---|
| Transport colors `mpls` / `biz-internet` | Two physical WAN interfaces in a transport VRF-less underlay |
| TLOC per color | One GRE tunnel per transport (Tunnel100 = MPLS, Tunnel200 = INET) |
| BFD inside tunnels | `bfd interval` on the tunnels + `ip ospf bfd` |
| OMP routes | OSPF across the tunnels (cost encodes transport preference) |
| App-aware routing | PBR + IP SLA + `set ip next-hop verify-availability` |
| DIA | NAT overload on the Internet interface for non-corporate destinations |

## Verification Commands

| Command | What to look for |
|---|---|
| `show sdwan control connections` | All peers `up`; a stuck `connect`/`challenge` state means certificate, org-name or serial problems |
| `show sdwan control connection-history` | Error codes such as `CRTVERFL` (certificate verify failure), `BIDNTVRFD` (board ID not verified), `DCONFAIL` (DTLS failure) |
| `show sdwan omp peers` | One OMP session per Controller |
| `show sdwan bfd sessions` | Every expected remote system-ip/color pair `up` |
| `show sdwan app-route statistics` | Loss/latency per tunnel and SLA class compliance |
| `show sdwan running-config` | Effective SD-WAN configuration |

## Troubleshooting

```mermaid
flowchart TD
    A["Site not in overlay"] --> B{"Underlay: can VPN 0 reach the Validator IP?"}
    B -- No --> B1["Fix transport routing / NAT / DNS for Validator"]
    B -- Yes --> C{"show sdwan control connections up?"}
    C -- No --> C1["Check org-name, certificate, clock (NTP), serial in authorized list, UDP 12346+ allowed"]
    C -- Yes --> D{"OMP peers up and routes received?"}
    D -- No --> D1["Check control policy filtering routes/TLOCs, site-id lists"]
    D -- Yes --> E{"BFD sessions up?"}
    E -- No --> E1["Firewall blocks IPsec UDP, color restrict, NAT type symmetric on both ends, MTU"]
    E -- Yes --> F["Check data/AAR policy and service-side routing"]
```

| Symptom | Likely cause |
|---|---|
| Edge never connects to Validator | No route/DNS to Validator in VPN 0, wrong `vbond` address, clock skew breaking certificates |
| Control connections flap | Mismatched organization name, expired certificate, duplicate system IP |
| OMP up but no routes | Control policy rejecting, service VPN not advertised into OMP |
| BFD down on one color only | Upstream firewall blocks UDP 12346–12446 (default port hopping), `restrict` on the color, or both sides behind symmetric NAT |
| Voice prefers broadband during brownout | AAR SLA class too loose or BFD multiplier/app-route poll interval too long |

## Knowledge Check

**Q1.** Which component is the first point of contact for a new WAN Edge, and what does it hand back?

<details><summary>Answer</summary>

The Validator (vBond). After authenticating the edge's certificate and serial against the authorized list, it returns the addresses of the Manager and Controllers and tells the edge which public IP/port it saw (NAT discovery).

</details>

**Q2.** Do WAN Edges form OMP sessions with each other?

<details><summary>Answer</summary>

No. OMP runs only between edges and Controllers; the Controller reflects routes and TLOCs, similar to a BGP route reflector. Edges only build data-plane IPsec tunnels with each other.

</details>

**Q3.** What three values identify a TLOC?

<details><summary>Answer</summary>

System IP, color and encapsulation (IPsec or GRE).

</details>

**Q4.** What is the purpose of BFD in the SD-WAN data plane beyond liveness?

<details><summary>Answer</summary>

It measures loss, latency and jitter per tunnel; those statistics feed application-aware routing, which moves applications to tunnels that meet their SLA class.

</details>

**Q5.** Which VPN numbers are reserved and what are they for?

<details><summary>Answer</summary>

VPN 0 is the transport VPN (WAN interfaces, control connections); VPN 512 is out-of-band management. Service VPNs carry user traffic.

</details>

**Q6.** A centralized control policy and a centralized data policy are both configured. Which one changes the topology (for example hub-and-spoke)?

<details><summary>Answer</summary>

The control policy, because it filters or modifies OMP route and TLOC advertisements at the Controller. Data policy acts on packets at the edges.

</details>

**Q7.** Why would two edges both behind symmetric NAT fail to build a tunnel?

<details><summary>Answer</summary>

Symmetric NAT assigns a different public port per destination, so the port learned via the Validator is not the one the remote side must use. Hole-punching fails when both ends are symmetric; one side needs a full-cone/static NAT or a public IP, or traffic must go via a hub.

</details>

**Q8.** What happens to the configuration when you run `controller-mode enable` on a Catalyst 8000?

<details><summary>Answer</summary>

The startup configuration is erased and the router reloads into controller mode, expecting configuration from SD-WAN Manager. Back up the configuration first.

</details>

**Q9.** Name two limitations of SD-WAN compared with a single MPLS VPN.

<details><summary>Answer</summary>

Examples: extra controller infrastructure and licensing; reduced MTU from IPsec/UDP overhead; Internet transports have no end-to-end SLA; troubleshooting spans overlay and underlay; dependency on one vendor's ecosystem.

</details>

## Labs

| Lab | Description |
|---|---|
| [encor-lab-11-01-sdwan-underlay-and-policy-design](labs/encor-lab-11-01-sdwan-underlay-and-policy-design/README.md) | Dual-transport underlay, per-transport tunnels with BFD, app-aware-style path steering with IP SLA, DIA with NAT, and a written SD-WAN policy design. Controller steps documented for dCloud/DevNet sandbox. |
| [encor-lab-11-02-sdwan-control-data-plane-model](labs/encor-lab-11-02-sdwan-control-data-plane-model/README.md) | Classify control/data plane elements, repair overlay identifiers, predict control connections, OMP peers and the BFD/IPsec mesh (restrict, site ID, hub-and-spoke) with a Python model, interpret `show sdwan` output, quantify scale benefits and limits. |
| [encor-lab-11-03-sdwan-data-plane-limits-and-troubleshooting](labs/encor-lab-11-03-sdwan-data-plane-limits-and-troubleshooting/README.md) | Per-colour IPsec + BFD replica: measure overhead/MTU and failover with and without BFD; five fabric tickets (DCONFAIL, SERNTPRES, CTORGNMMIS, unresolved TLOC, symmetric NAT); migration decision record. |

## References

- Cisco Catalyst SD-WAN Design Guide — <https://www.cisco.com/c/en/us/td/docs/solutions/CVD/SDWAN/cisco-sdwan-design-guide.html>
- Cisco Catalyst SD-WAN Getting Started Guide — <https://www.cisco.com/c/en/us/td/docs/routers/sdwan/configuration/sdwan-xe-gs-book.html>
- Cisco DevNet SD-WAN sandboxes — <https://developer.cisco.com/sdwan/>
- RFC 5880 — Bidirectional Forwarding Detection — <https://www.rfc-editor.org/rfc/rfc5880>

## ملخص بالعربية

الـ SD-WAN من Cisco (المعروف الآن باسم Catalyst SD-WAN) يفصل الشبكة الواسعة إلى أربع طبقات:
طبقة التنسيق عبر الـ **Validator (vBond)** الذي يصادق على الأجهزة ويخبرها بعناوين بقية المكوّنات،
وطبقة الإدارة عبر الـ **Manager (vManage)** الذي يدفع الإعدادات والقوالب ويوفّر REST API،
وطبقة التحكم عبر الـ **Controller (vSmart)** الذي يشغّل بروتوكول **OMP** كعاكس مسارات ويوزّع مفاتيح IPsec والسياسات،
وطبقة البيانات عبر أجهزة **WAN Edge** التي تبني أنفاق IPsec فيما بينها وتراقبها بـ **BFD**.

كل وسيط نقل (MPLS أو إنترنت أو LTE) يُعرَّف بـ **color**، ونقطة نهاية النفق تُسمّى **TLOC** وتتكوّن من
system-ip و color و encapsulation. سياسة التحكم المركزية تغيّر شكل الشبكة (hub-and-spoke مثلاً)،
بينما سياسة البيانات وسياسة **App-Aware Routing** تختاران المسار لكل تطبيق حسب قياسات التأخير والفقد والاهتزاز.
ميزة **DIA** تسمح للفرع بالخروج مباشرة إلى الإنترنت بدل المرور عبر المركز.

بناء مختبر حقيقي يحتاج صوراً مرخّصة للـ Manager والـ Controller والـ Validator، لذلك يبني مختبر هذه الوحدة
الشبكة التحتية (underlay) بوسيطَي نقل، وأنفاقاً لكل وسيط مع BFD، وتوجيهاً حسب جودة المسار باستخدام IP SLA،
ويوضّح بدقة الخطوات التي تتطلب Cisco dCloud أو DevNet Sandbox.
