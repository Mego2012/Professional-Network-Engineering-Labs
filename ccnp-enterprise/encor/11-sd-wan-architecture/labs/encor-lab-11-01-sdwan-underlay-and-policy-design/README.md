# Lab 11-01 — SD-WAN Underlay, Per-Transport Overlay Tunnels and Policy Design

| Item | Value |
|---|---|
| Lab ID | `encor-lab-11-01-sdwan-underlay-and-policy-design` |
| Track / Module | CCNP ENCOR — [11 SD-WAN Architecture](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level`) |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | CML, EVE-NG, GNS3 (Cat8000v + IOSv) |
| Requirements | See lab.yaml `requirements`: Cisco Catalyst 8000V 17.9+ in autonomous mode for the WAN edges (CML reference platform or a legally obtained image); Cisco IOSv 15.9 for the simulated MPLS and Internet providers (CML reference platform) |
| Exam mapping | ENCOR 350-401 v1.2 — Architecture: SD-WAN control/data plane, benefits and limitations |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

> **What this lab is and is not.** A genuine Catalyst SD-WAN fabric needs the
> SD-WAN Manager, Controller and Validator images, signed certificates and an
> authorized device list — all licensed. This lab therefore does **not** pretend to
> run OMP or SD-WAN IPsec. You build, in IOS-XE *autonomous* mode, the parts you can
> build honestly: a dual-transport underlay, one overlay tunnel per transport
> ("colour"), BFD liveness, SLA-driven path steering and DIA. Part B is a written
> SD-WAN policy design you annotate. Part C lists the exact steps that need a Cisco
> dCloud or DevNet SD-WAN sandbox.

## 1. Objective

- Build an underlay with two independent transports (MPLS and Internet) and keep each "colour" on its own transport.
- Create one GRE tunnel per transport between two WAN edges (the autonomous-mode analogue of TLOC-to-TLOC IPsec tunnels) with BFD.
- Run OSPF across the tunnels with costs that prefer MPLS, as OMP + TLOC preference would.
- Steer one traffic class (DSCP CS1 bulk) to the Internet tunnel only while an IP SLA probe meets a 150 ms latency SLA — a simplified application-aware routing policy.
- Provide direct Internet access (DIA) with NAT overload at each site.
- Map every element to its Catalyst SD-WAN equivalent and write a centralized policy design.

## 2. Scenario

An enterprise has an HQ (site 0) and one branch (site 1). Each site has a 100 Mbit/s
MPLS circuit and a 500 Mbit/s business Internet circuit. Today the Internet circuit is
idle backup and all SaaS traffic is back-hauled to HQ. The network team is preparing a
Catalyst SD-WAN migration and wants a proof of concept that demonstrates active-active
transports, per-application path choice and local Internet breakout, plus a documented
target policy to review with the security team before controllers are purchased.

## 3. Required Devices

| Device | Role | CML / EVE-NG / GNS3 image | Qty |
|---|---|---|---|
| HQ-EDGE1, BR1-EDGE1 | WAN edges (future SD-WAN cEdges) | Cat8000v 17.9 or later, autonomous mode, 3 NICs | 2 |
| MPLS-PE | Simulated MPLS provider | IOSv 15.9 | 1 |
| ISP-INET | Simulated Internet, SaaS loopback 192.0.2.10 | IOSv 15.9 | 1 |
| PC-HQ, PC-BR1 | Test hosts able to set DSCP (`ping -Q`) | Alpine/Ubuntu container or VM | 2 |

RAM guide: Cat8000v needs about 4 GB each; IOSv 512 MB.

## 4. Topology

```mermaid
flowchart LR
    PCHQ["PC-HQ<br/>10.0.10.10"] -- "Gi3 10.0.10.1/24" --- HQ["HQ-EDGE1<br/>Lo0 10.0.0.1"]
    HQ -- "Gi1 100.64.0.1/30<br/>colour mpls" --- PE["MPLS-PE"]
    PE -- "Gi0/1 100.64.0.6 — Gi1 100.64.0.5/30" --- BR["BR1-EDGE1<br/>Lo0 10.1.0.1"]
    HQ -- "Gi2 203.0.113.1/30<br/>colour biz-internet" --- ISP["ISP-INET<br/>Lo0 192.0.2.10 (SaaS)"]
    ISP -- "Gi0/1 198.51.100.2 — Gi2 198.51.100.1/30" --- BR
    BR -- "Gi3 10.1.10.1/24" --- PCBR["PC-BR1<br/>10.1.10.10"]
    HQ -. "Tunnel100 10.255.100.0/30 (over MPLS, cost 10)" .- BR
    HQ -. "Tunnel200 10.255.200.0/30 (over INET, cost 20)" .- BR
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| HQ-EDGE1 | Loopback0 | 10.0.0.1/32 | Router ID (system-ip analogue) |
| HQ-EDGE1 | Gi1 | 100.64.0.1/30 | MPLS transport |
| HQ-EDGE1 | Gi2 | 203.0.113.1/30 | Internet transport, NAT outside |
| HQ-EDGE1 | Gi3 | 10.0.10.1/24 | HQ LAN, NAT inside, PBR |
| HQ-EDGE1 | Tunnel100 | 10.255.100.1/30 | Overlay over MPLS |
| HQ-EDGE1 | Tunnel200 | 10.255.200.1/30 | Overlay over INET |
| BR1-EDGE1 | Loopback0 | 10.1.0.1/32 | Router ID |
| BR1-EDGE1 | Gi1 | 100.64.0.5/30 | MPLS transport |
| BR1-EDGE1 | Gi2 | 198.51.100.1/30 | Internet transport, NAT outside |
| BR1-EDGE1 | Gi3 | 10.1.10.1/24 | Branch LAN |
| BR1-EDGE1 | Tunnel100 | 10.255.100.2/30 | Overlay over MPLS |
| BR1-EDGE1 | Tunnel200 | 10.255.200.2/30 | Overlay over INET |
| MPLS-PE | Gi0/0 / Gi0/1 | 100.64.0.2/30 / 100.64.0.6/30 | Provider edge |
| ISP-INET | Gi0/0 / Gi0/1 | 203.0.113.2/30 / 198.51.100.2/30 | Internet |
| ISP-INET | Loopback0 | 192.0.2.10/32 | SaaS stand-in |
| PC-HQ | eth0 | 10.0.10.10/24, gw 10.0.10.1 | Test host |
| PC-BR1 | eth0 | 10.1.10.10/24, gw 10.1.10.1 | Test host |

## 6. VLAN Table

Not applicable — all links are routed; each LAN is a single untagged segment. (In
SD-WAN terms both LANs sit in service VPN 1; segmentation with multiple VRFs is
discussed in Part B.)

## 7. Configuration Files

| Device | Final solution |
|---|---|
| HQ-EDGE1 | [configs/final/HQ-EDGE1.cfg](configs/final/HQ-EDGE1.cfg) |
| BR1-EDGE1 | [configs/final/BR1-EDGE1.cfg](configs/final/BR1-EDGE1.cfg) |
| MPLS-PE | [configs/final/MPLS-PE.cfg](configs/final/MPLS-PE.cfg) |
| ISP-INET | [configs/final/ISP-INET.cfg](configs/final/ISP-INET.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml). Start from factory-default routers.

## 8. Implementation Steps

### Part A — hands-on build (autonomous mode)

**Task 1 — Transports.** Configure the provider routers and the edge WAN interfaces
from the addressing table. Verify each edge can ping its own provider next hop.

**Task 2 — Keep each colour on its own transport.**

```text
! HQ-EDGE1
ip route 100.64.0.4 255.255.255.252 100.64.0.2 name MPLS-TO-BR1
ip route 100.64.0.0 255.255.255.0 Null0 254 name MPLS-NEVER-VIA-INET
ip route 0.0.0.0 0.0.0.0 203.0.113.2 name INET-DEFAULT-DIA
```

The default route points to the Internet for DIA. Without the floating Null0 route, a
failed MPLS circuit would make the MPLS tunnel's destination resolve through the
default route, so "MPLS" overlay traffic would silently ride the Internet. SD-WAN avoids
this by binding each tunnel to its WAN interface; here the Null0 route enforces it.

**Task 3 — One tunnel per transport with BFD.**

```text
interface Tunnel100
 ip address 10.255.100.1 255.255.255.252
 ip mtu 1400
 ip tcp adjust-mss 1360
 ip ospf network point-to-point
 ip ospf cost 10
 ip ospf bfd
 bfd interval 300 min_rx 300 multiplier 3
 tunnel source GigabitEthernet1
 tunnel destination 100.64.0.5
```

Repeat with Tunnel200 (source Gi2, destination 198.51.100.1, cost 20). `ip mtu 1400`
leaves room for encapsulation, as SD-WAN's default tunnel MTU (1500 minus IPsec/UDP
overhead) does. BFD at 300 ms × 3 detects a dead path in under a second.

**Task 4 — Overlay routing (OMP stand-in).** Enable OSPF area 0 on Loopback0, the LAN
and both tunnels; make every other interface passive. MPLS cost 10 vs INET cost 20 is the
equivalent of a higher TLOC preference for `mpls`.

**Task 5 — Application-aware steering for bulk traffic.**

```text
ip sla 20
 icmp-echo 10.255.200.2 source-interface Tunnel200
  threshold 150
  timeout 1000
  frequency 5
ip sla schedule 20 life forever start-time now
track 20 ip sla 20 state
 delay down 10 up 30
ip access-list extended BULK-TO-BR1
 permit ip 10.0.10.0 0.0.0.255 10.1.0.0 0.0.255.255 dscp cs1
route-map AAR-STEER permit 10
 match ip address BULK-TO-BR1
 set ip next-hop verify-availability 10.255.200.2 1 track 20
interface GigabitEthernet3
 ip policy route-map AAR-STEER
```

`track ... state` goes **down** when the probe result is *OverThreshold* (RTT > 150 ms)
or *Timeout*, not only on loss — that is the SLA-class idea of AAR. When the track is
down, `verify-availability` skips the next hop and the packet follows the routing table
(MPLS). Configure the mirror policy on BR1-EDGE1 so the return path is symmetric.

**Task 6 — DIA.** NAT overload on Gi2 for LAN traffic that is **not** going to another
10.0.0.0/8 site. Inter-site traffic is never NATed because it leaves through a tunnel.

**Task 7 — Hosts.** Address the PCs and generate test traffic:
`ping -Q 0x20 10.1.10.10` sends DSCP CS1 (ToS byte 0x20); `ping -Q 0xb8` sends EF.

### Part B — SD-WAN policy design (written exercise)

Translate the PoC into a Catalyst SD-WAN design. Fill in, or check, the table:

| Requirement | SD-WAN construct | Proposed setting |
|---|---|---|
| Two transports per site | TLOC colours on VPN 0 interfaces | Gi1 `color mpls` (private colour, `restrict` optional), Gi2 `color biz-internet` |
| Prefer MPLS for most traffic | Control policy: TLOC preference, or AAR default | `set preference` higher for mpls TLOCs |
| Voice must meet loss < 1 %, latency < 150 ms, jitter < 30 ms | AAR SLA class `VOICE-SLA` | Preferred colour mpls, fallback biz-internet if SLA met |
| Bulk/backup (CS1) on Internet | AAR policy, SLA class `BULK-SLA` latency 300 ms | Preferred colour biz-internet |
| SaaS (Microsoft 365) local breakout | Centralized data policy `nat use-vpn 0`, or Cloud OnRamp for SaaS | Applied to site-list BRANCHES, VPN 1 |
| Guest Wi-Fi isolated | Service VPN 30, Internet only | Data policy drop VPN 30 → VPN 1; DIA for VPN 30 |
| Branch-to-branch via HQ during PoC | Control policy hub-and-spoke | Spokes accept only HQ TLOCs |
| Controllers resilient | 2 Controllers, 2 Validators, Manager cluster | Edges keep `max-control-connections` 2 per transport |

Annotated target AAR policy (Manager policy builder produces something equivalent; the
CLI form below is what the Controller holds, shown for reading practice only):

```text
policy
 sla-class VOICE-SLA
  loss    1
  latency 150
  jitter  30
 !
 sla-class BULK-SLA
  loss    5
  latency 300
 !
 app-route-policy AAR-BRANCH
  vpn-list VPN1
   sequence 10
    match
     dscp 46
    action
     sla-class VOICE-SLA preferred-color mpls
   sequence 20
    match
     dscp 8
    action
     sla-class BULK-SLA preferred-color biz-internet
```

Questions to answer in your notes: (1) What happens to voice if **both** colours violate
VOICE-SLA? (By default the edge load-balances across all tunnels unless
`strict`/`fallback-to-best-path` is configured.) (2) Why must the MPLS colour use
`restrict` if the Internet and MPLS clouds can reach each other? (3) Which policy type is
needed to build the hub-and-spoke topology, and on which component does it run?

### Part C — steps that need Cisco dCloud, DevNet sandbox or licensed images

These cannot be done with the free images in this lab; do them in the *Cisco Catalyst
SD-WAN* DevNet "always-on"/reservable sandbox or a dCloud SD-WAN demo:

1. Onboard an edge: `controller-mode enable`, bootstrap `system`/`sdwan` blocks, certificate installation.
2. Observe `show sdwan control connections`, `show sdwan omp routes`, `show sdwan bfd sessions`.
3. Build the AAR and data policies from Part B in SD-WAN Manager and activate them.
4. Query `/dataservice/device` and `/dataservice/device/bfd/sessions` with the REST API (see Module 17).

## 9. Verification

| Command | What it proves |
|---|---|
| `show ip interface brief` | All interfaces and Tunnel100/200 up/up |
| `show bfd neighbors` | Two BFD sessions (one per tunnel) Up |
| `show ip ospf neighbor` | Two adjacencies FULL, one per tunnel |
| `show ip route 10.1.10.0` | Best path via Tunnel100 (cost 10 + LAN) |
| `show ip sla statistics 20` | Latest RTT and return code OK |
| `show track 20` | State Up |
| `show route-map AAR-STEER` | Policy-routed packet counters increase when CS1 pings run |
| `debug ip policy` (lab only, briefly) | Which packets are policy-routed |
| `show ip nat translations` | PC → 192.0.2.10 translated to the Gi2 address |
| PC-BR1 `traceroute 10.0.10.10` | Default class traverses 10.255.100.1 (MPLS) |

## 10. Expected Output

Representative output (timers and counters will differ):

```text
HQ-EDGE1# show ip ospf neighbor
Neighbor ID     Pri   State           Dead Time   Address         Interface
10.1.0.1          0   FULL/  -        00:00:35    10.255.200.2    Tunnel200
10.1.0.1          0   FULL/  -        00:00:38    10.255.100.2    Tunnel100

HQ-EDGE1# show bfd neighbors
IPv4 Sessions
NeighAddr                              LD/RD         RH/RS     State     Int
10.255.100.2                         4097/4097       Up        Up        Tu100
10.255.200.2                         4098/4098       Up        Up        Tu200
```

```text
HQ-EDGE1# show ip route 10.1.10.0
Routing entry for 10.1.10.0/24
  Known via "ospf 1", distance 110, metric 11, type intra area
  Last update from 10.255.100.2 on Tunnel100, 00:04:12 ago
  Routing Descriptor Blocks:
  * 10.255.100.2, from 10.1.0.1, 00:04:12 ago, via Tunnel100
```

```text
HQ-EDGE1# show track 20
Track 20
  IP SLA 20 state
  State is Up
    3 changes, last change 00:02:10
  Delay up 30 secs, down 10 secs
  Latest operation return code: OK
  Latest RTT (millisecs) 4

HQ-EDGE1# show route-map AAR-STEER
route-map AAR-STEER, permit, sequence 10
  Match clauses:
    ip address (access-lists): BULK-TO-BR1
  Set clauses:
    ip next-hop verify-availability 10.255.200.2 1 track 20  [up]
  Policy routing matches: 25 packets, 2500 bytes
```

```text
HQ-EDGE1# show ip nat translations
Pro  Inside global      Inside local       Outside local      Outside global
icmp 203.0.113.1:1      10.0.10.10:1       192.0.2.10:1       192.0.2.10:1
```

## 11. Troubleshooting Scenarios

**Fault A — MPLS overlay silently rides the Internet**

- *Break it:* on HQ-EDGE1 remove `ip route 100.64.0.0 255.255.255.0 Null0 254`, then `shutdown` Gi1.
- *Symptoms:* Tunnel100 may stay up/up and OSPF may keep a path that is no longer an MPLS path; `show interfaces Tunnel100` shows the tunnel still transmitting while the MPLS link is down. If the ISP cannot route 100.64.0.0/30 the BFD session drops instead.
- *Diagnose:* `show ip route 100.64.0.5` — resolves via 0.0.0.0/0 → 203.0.113.2 instead of the MPLS next hop; `show ip cef 100.64.0.5`.
- *Root cause:* the tunnel destination is recursively resolved through the DIA default route, breaking transport separation (in SD-WAN a TLOC is bound to its interface, so this cannot happen).
- *Fix:* restore the floating Null0 route (or put each transport in its own front-door VRF with `tunnel vrf`); `no shutdown` Gi1.

**Fault B — Bulk traffic never moves to the Internet tunnel**

- *Break it:* on HQ-EDGE1 change the probe to `threshold 1` under `ip sla 20` (delete and recreate the operation; IP SLA parameters cannot be changed while scheduled).
- *Symptoms:* CS1 pings follow Tunnel100; `show route-map AAR-STEER` shows the set clause `[down]`.
- *Diagnose:* `show ip sla statistics 20` → return code *Over threshold*; `show track 20` → Down.
- *Root cause:* the SLA is unattainable, so the track is down and `verify-availability` skips the INET next hop.
- *Fix:* recreate the operation with `threshold 150` and reschedule it.

**Fault C — Asymmetric path for bulk traffic**

- *Break it:* on BR1-EDGE1 `interface Gi3` → `no ip policy route-map AAR-STEER`.
- *Symptoms:* HQ → BR1 CS1 traffic uses Tunnel200, BR1 → HQ replies use Tunnel100. Works here, but would break a stateful firewall and skews per-path SLA measurements.
- *Diagnose:* `show route-map AAR-STEER` counters on both edges; traceroute from both PCs with `-Q 0x20`.
- *Fix:* re-apply the policy. Lesson: SD-WAN AAR is applied on both edges by the same centralized policy, which keeps flows symmetric.

**Fault D — DIA breaks inter-site traffic**

- *Break it:* replace NAT-DIA with a single `permit ip 10.0.10.0 0.0.0.255 any`, then fail both tunnels (`shutdown` Tunnel100 and Tunnel200).
- *Symptoms:* PC-HQ → 10.1.10.10 now leaves Gi2 NATed to 203.0.113.1 and dies at the ISP.
- *Root cause:* without overlay routes the default route sends corporate prefixes to the Internet, and the NAT ACL does not exclude them.
- *Fix:* restore the `deny` line, and add `ip route 10.0.0.0 255.0.0.0 Null0 250` so corporate prefixes are dropped rather than leaked when the overlay is down.

## 12. Final Solution

Each edge has an MPLS and an Internet transport, a floating Null0 route that keeps the
MPLS tunnel on MPLS, two GRE tunnels with BFD carrying OSPF (MPLS preferred by cost), an
IP SLA/track-driven PBR that sends CS1 bulk traffic to the Internet tunnel only while RTT
stays under 150 ms, and NAT-based DIA for non-corporate destinations. Configs:
[HQ-EDGE1](configs/final/HQ-EDGE1.cfg) · [BR1-EDGE1](configs/final/BR1-EDGE1.cfg) ·
[MPLS-PE](configs/final/MPLS-PE.cfg) · [ISP-INET](configs/final/ISP-INET.cfg).

## 13. Lessons Learned

- SD-WAN's real value is *measurement-driven* path choice and central policy; GRE + PBR + IP SLA reproduces the idea but does not scale past a handful of sites — that is the business case for controllers.
- Transport separation matters: a tunnel must never fall back to another transport through a default route.
- Encapsulation always costs MTU; set `ip mtu`/`adjust-mss` deliberately.
- Path policies must be applied symmetrically.
- DIA needs explicit exclusions so corporate prefixes are never NATed to the Internet.
- Be explicit about which steps require licensed controllers; use the DevNet SD-WAN sandbox for them.

> **ملاحظة:** هذا المختبر لا يشغّل OMP ولا SD-WAN IPsec الحقيقيين؛ هو يحاكي الفكرة (نفق لكل وسيط نقل + قياس جودة المسار) لتفهم ما يؤتمته الـ Controller لاحقاً.

## 14. Cleanup and Reset

1. Delete the GNS3/CML project, or remove the tunnels, BFD, IP SLA, route-maps and NAT configuration from HQ-EDGE1 and BR1-EDGE1 (`no interface Tunnel100`, `no interface Tunnel200`, `no ip sla 20`, `no route-map AAR-STEER`, `no ip nat inside source list NAT-DIA interface GigabitEthernet2 overload`).
2. If you used the DevNet SD-WAN sandbox, release the reservation so the next user gets a clean fabric; do not leave templates or policies attached that you created.
3. Reload the providers from `configs/final` if you changed them during troubleshooting.
