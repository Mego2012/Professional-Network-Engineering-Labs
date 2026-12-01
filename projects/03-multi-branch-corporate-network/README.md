# Project 03 — Multi-Branch Corporate Network (DMVPN)

| Item | Value |
|---|---|
| Project ID | `03-multi-branch-corporate-network` |
| Track | [Enterprise projects](../README.md) |
| Difficulty | Advanced |
| Estimated time | 9 hours (build 5 h, failure drills 2 h, documentation 2 h) |
| Platforms | GNS3, EVE-NG, CML |
| Images | IOSv 15.9(3)M with crypto (ISP1, HQ-R1, BR1-R1, BR2-R1); IOSvL2 15.2 (HQ-CSW1, HQ-ASW1, BR1-SW1, BR2-SW1); Windows Server 2022 (DC01); VPCS |
| Host RAM | About 8 GB: 4 x 512 MB IOSv, 4 x 768 MB IOSvL2, 4 GB DC01, VPCS |
| Validation status | Static review — not executed on an emulator |

A company with a head office (HQ) and two branch offices replaces expensive
leased lines with ordinary Internet circuits. Corporate traffic rides an
encrypted **DMVPN Phase 3** overlay (multipoint GRE + NHRP + IPsec) with dynamic
spoke-to-spoke tunnels, **EIGRP** carries the corporate routes, AD/DNS stay
centralised at HQ, and every branch keeps working — local DHCP and Internet —
when HQ or the VPN is down.

Prerequisites: [ENCOR 08 VRF, GRE and IPsec](../../ccnp-enterprise/encor/08-vrf-gre-and-ipsec/README.md),
[ENCOR 04 EIGRP](../../ccnp-enterprise/encor/04-eigrp/README.md),
[ENARSI 07 VPN technologies](../../ccnp-enterprise/enarsi/07-vpn-technologies/README.md),
[ENARSI 02 Advanced EIGRP](../../ccnp-enterprise/enarsi/02-advanced-eigrp/README.md).

## 1. Business Requirements

| ID | Requirement | Design answer |
|---|---|---|
| BR-01 | Connect HQ and 2 branches (more to come) over commodity Internet | DMVPN: one hub tunnel, zero hub changes per new spoke |
| BR-02 | All inter-site traffic encrypted | IPsec transport mode, AES-256 / SHA-256, DH group 14, PFS |
| BR-03 | Branch-to-branch voice must not hairpin through HQ | DMVPN **Phase 3** (`ip nhrp redirect` / `ip nhrp shortcut`) |
| BR-04 | Routing must scale to 50 branches | EIGRP: hub sends one summary 10.0.0.0/8; spokes are `eigrp stub` |
| BR-05 | AD, DNS and HQ DHCP centralised at HQ | DC01 10.0.100.10 with AD sites HQ/BR1/BR2 |
| BR-06 | A WAN or HQ outage must not stop branch staff working locally or browsing | Branch-local DHCP, DNS fallback to ISP resolver, local Internet breakout (split tunnelling) |
| BR-07 | Corporate traffic must never leave unencrypted | NAT ACLs exclude 10.0.0.0/8 destinations; floating `10.0.0.0/8 Null0 250` on spokes |
| BR-08 | Hub exposed to the Internet must be hardened | `WAN-IN` ACL permits only IKE/NAT-T/ESP, NTP and return traffic |

## 2. Architecture

```mermaid
flowchart TB
    subgraph HQ["HQ — site 0"]
      HQR1["HQ-R1<br/>DMVPN hub · PAT"]
      CSW["HQ-CSW1"]
      ASW["HQ-ASW1"]
      DC["DC01<br/>AD · DNS · DHCP(HQ)"]
    end
    subgraph NET["ISP1 — Internet (RFC 5737)"]
      ISP(("ISP1"))
    end
    subgraph B1["Branch 1 — site 1"]
      B1R["BR1-R1<br/>spoke · DHCP · NAT"]
      B1S["BR1-SW1"]
    end
    subgraph B2["Branch 2 — site 2"]
      B2R["BR2-R1<br/>spoke · DHCP · NAT"]
      B2S["BR2-SW1"]
    end
    HQR1 --- ISP
    B1R --- ISP
    B2R --- ISP
    HQR1 --- CSW --- ASW
    CSW --- DC
    B1R --- B1S
    B2R --- B2S
    HQR1 -. "mGRE/IPsec hub-spoke" .- B1R
    HQR1 -. "mGRE/IPsec hub-spoke" .- B2R
    B1R -. "on-demand spoke-spoke (Phase 3)" .- B2R
```

Design decisions:

| Topic | Choice | Alternatives considered | Why |
|---|---|---|---|
| Overlay | DMVPN Phase 3, single hub | Static GRE-over-IPsec per site pair; FlexVPN | Hub config is independent of the number of spokes; spoke-to-spoke on demand |
| IGP | EIGRP AS 100 (classic mode) | OSPF multi-area | OSPF over DMVPN needs network type care (broadcast + DR on hub, or point-to-multipoint) and cannot summarise inside an area; EIGRP summarises per interface and has stub routing |
| Summarisation | Hub advertises only 10.0.0.0/8 into the tunnel | Full table to spokes | Small spoke tables, no spoke churn when another branch flaps; Phase 3 shortcuts install specific NHRP routes anyway |
| IPsec mode | Transport | Tunnel | GRE already adds an outer header; transport saves 20 bytes |
| Branch DHCP | Local pool on branch router | Central DHCP via `ip helper-address` | Central DHCP fails exactly when the WAN fails (BR-06). IOS also prefers a local pool over relaying, so mixing both on one router is not an option |
| Internet access | Local breakout at each branch | Backhaul via HQ | Saves hub bandwidth; HQ outage does not stop browsing |

Why the hub filters the default route: HQ-R1 redistributes its static default into
EIGRP so HQ-CSW1 can reach the Internet, but `distribute-list prefix NO-DEFAULT out
Tunnel0` stops it at the overlay. If spokes learnt a default through the tunnel,
the tunnel's own NBMA destination could resolve via the tunnel (recursive routing
→ tunnel flaps).

## 3. Physical Topology

```mermaid
flowchart TB
    ISP1["ISP1 (IOSv)<br/>Lo0 192.0.2.100 · Lo1 192.0.2.53"]
    HQR1["HQ-R1 (IOSv)<br/>Lo0 10.0.0.1"]
    CSW["HQ-CSW1 (IOSvL2)<br/>Lo0 10.0.0.2"]
    ASW["HQ-ASW1 (IOSvL2)<br/>10.0.99.11"]
    DC01["DC01<br/>10.0.100.10"]
    HPC["HQ-PC1"]
    B1R["BR1-R1 (IOSv)<br/>Lo0 10.1.0.1"]
    B1S["BR1-SW1 (IOSvL2)<br/>10.1.99.11"]
    B1PC["BR1-PC1"]
    B2R["BR2-R1 (IOSv)<br/>Lo0 10.2.0.1"]
    B2S["BR2-SW1 (IOSvL2)<br/>10.2.99.11"]
    B2PC["BR2-PC1"]

    ISP1 -- "Gi0/0 — 203.0.113.0/30 — Gi0/0" --- HQR1
    ISP1 -- "Gi0/1 — 198.51.100.0/30 — Gi0/0" --- B1R
    ISP1 -- "Gi0/2 — 192.0.2.0/30 — Gi0/0" --- B2R
    HQR1 -- "Gi0/1 — 10.255.0.0/30 — Gi0/0" --- CSW
    CSW -- "Gi0/1 — trunk 10,20,99 — Gi0/0" --- ASW
    CSW -- "Gi0/2 — VLAN 100" --- DC01
    ASW -- "Gi1/0 — VLAN 10" --- HPC
    B1R -- "Gi0/1 — trunk 10,20,99 — Gi0/0" --- B1S
    B1S -- "Gi1/0 — VLAN 10" --- B1PC
    B2R -- "Gi0/1 — trunk 10,20,99 — Gi0/0" --- B2S
    B2S -- "Gi1/0 — VLAN 10" --- B2PC
```

| # | Side A | Side B | Purpose |
|---|---|---|---|
| 1 | ISP1 Gi0/0 | HQ-R1 Gi0/0 | HQ Internet 203.0.113.0/30 |
| 2 | ISP1 Gi0/1 | BR1-R1 Gi0/0 | BR1 Internet 198.51.100.0/30 |
| 3 | ISP1 Gi0/2 | BR2-R1 Gi0/0 | BR2 Internet 192.0.2.0/30 |
| 4 | HQ-R1 Gi0/1 | HQ-CSW1 Gi0/0 | Routed 10.255.0.0/30 |
| 5 | HQ-CSW1 Gi0/1 | HQ-ASW1 Gi0/0 | Trunk |
| 6 | HQ-CSW1 Gi0/2 | DC01 | VLAN 100 |
| 7 | HQ-ASW1 Gi1/0 | HQ-PC1 | VLAN 10 |
| 8 | BR1-R1 Gi0/1 | BR1-SW1 Gi0/0 | Trunk (router-on-a-stick) |
| 9 | BR1-SW1 Gi1/0 | BR1-PC1 | VLAN 10 |
| 10 | BR2-R1 Gi0/1 | BR2-SW1 Gi0/0 | Trunk (router-on-a-stick) |
| 11 | BR2-SW1 Gi1/0 | BR2-PC1 | VLAN 10 |

All three ISP links are in different RFC 5737 blocks on purpose: the ISP routes
between them, so this is a realistic "three customers of one provider" setup.

## 4. Logical Topology

```mermaid
flowchart LR
    subgraph OVL["DMVPN Tunnel0 10.255.100.0/24 · network-id 100 · tunnel key 100"]
      H["HQ-R1 .1<br/>NBMA 203.0.113.2<br/>NHS, redirect"]
      S1["BR1-R1 .11<br/>NBMA 198.51.100.2<br/>shortcut"]
      S2["BR2-R1 .12<br/>NBMA 192.0.2.2<br/>shortcut"]
      H -- "EIGRP: 10.0.0.0/8 summary" --> S1
      H -- "EIGRP: 10.0.0.0/8 summary" --> S2
      S1 -- "EIGRP stub: 10.1.x" --> H
      S2 -- "EIGRP stub: 10.2.x" --> H
      S1 <-. "NHRP shortcut 10.2.10.0/24" .-> S2
    end
    subgraph HQL["HQ LAN 10.0.0.0/16"]
      V10["VLAN 10 10.0.10.0/24"]
      V20["VLAN 20 10.0.20.0/24"]
      V99["VLAN 99 10.0.99.0/24"]
      V100["VLAN 100 10.0.100.0/24"]
    end
    H -- "EIGRP 10.255.0.0/30 + default" --- HQL
```

Packet walk, BR1-PC1 → BR2-PC1 (Phase 3):

1. BR1-R1 has only `10.0.0.0/8 via 10.255.100.1` (EIGRP from the hub), so the first packets go to HQ-R1.
2. HQ-R1 forwards them out the same Tunnel0 to BR2 and, because of `ip nhrp redirect`, sends an NHRP *Traffic Indication* to BR1-R1.
3. BR1-R1 (`ip nhrp shortcut`) sends an NHRP Resolution Request for 10.2.10.x; BR2-R1 answers directly with its NBMA 192.0.2.2 and the prefix 10.2.10.0/24.
4. BR1-R1 installs an NHRP route (`H` flag in `show ip route nhrp`) 10.2.10.0/24 via 10.255.100.12, IKE builds a spoke-to-spoke SA, and traffic flows directly.

## 5. Addressing Plan

Per [ADDRESSING-STANDARD.md](../../docs/conventions/ADDRESSING-STANDARD.md): site 0 HQ, site 1 BR1, site 2 BR2.

### 5.1 VLANs and subnets

| Site | VLAN | Name | Subnet | Gateway (device) | DHCP |
|---|---|---|---|---|---|
| HQ | 10 | USERS | 10.0.10.0/24 | 10.0.10.1 (HQ-CSW1 SVI) | DC01 .50–.254 via helper |
| HQ | 20 | VOICE | 10.0.20.0/24 | 10.0.20.1 (HQ-CSW1 SVI) | DC01 .50–.254 via helper |
| HQ | 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 (HQ-CSW1 SVI) | static |
| HQ | 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 (HQ-CSW1 SVI) | static |
| BR1 | 10 | USERS | 10.1.10.0/24 | 10.1.10.1 (BR1-R1 Gi0/1.10) | BR1-R1 pool .50–.254 |
| BR1 | 20 | VOICE | 10.1.20.0/24 | 10.1.20.1 (BR1-R1 Gi0/1.20) | BR1-R1 pool .50–.254 |
| BR1 | 99 | MGMT | 10.1.99.0/24 | 10.1.99.1 (BR1-R1 Gi0/1.99) | static |
| BR2 | 10 | USERS | 10.2.10.0/24 | 10.2.10.1 (BR2-R1 Gi0/1.10) | BR2-R1 pool .50–.254 |
| BR2 | 20 | VOICE | 10.2.20.0/24 | 10.2.20.1 (BR2-R1 Gi0/1.20) | BR2-R1 pool .50–.254 |
| BR2 | 99 | MGMT | 10.2.99.0/24 | 10.2.99.1 (BR2-R1 Gi0/1.99) | static |
| all | 666 / 999 | BLACKHOLE / NATIVE-UNUSED | — | — | — |

Branch DHCP options: DNS 10.0.100.10 then 192.0.2.53, domain `corp.example.com`, 8 h lease.

### 5.2 Loopbacks, management and hosts

| Device | Interface | Address |
|---|---|---|
| HQ-R1 | Lo0 | 10.0.0.1/32 |
| HQ-CSW1 | Lo0 | 10.0.0.2/32 |
| HQ-ASW1 | Vlan99 | 10.0.99.11/24 (gw 10.0.99.1) |
| DC01 | Ethernet | 10.0.100.10/24 (gw 10.0.100.1) |
| BR1-R1 | Lo0 | 10.1.0.1/32 |
| BR1-SW1 | Vlan99 | 10.1.99.11/24 (gw 10.1.99.1) |
| BR2-R1 | Lo0 | 10.2.0.1/32 |
| BR2-SW1 | Vlan99 | 10.2.99.11/24 (gw 10.2.99.1) |
| HQ-PC1 / BR1-PC1 / BR2-PC1 | eth0 | DHCP in 10.0.10.0/24 / 10.1.10.0/24 / 10.2.10.0/24 |

### 5.3 Point-to-point, overlay and public addressing

| Link | Subnet | Addresses |
|---|---|---|
| HQ-R1 Gi0/1 ↔ HQ-CSW1 Gi0/0 | 10.255.0.0/30 | .1 / .2 |
| DMVPN Tunnel0 | 10.255.100.0/24 | HQ-R1 .1, BR1-R1 .11, BR2-R1 .12 |
| ISP1 ↔ HQ-R1 | 203.0.113.0/30 | ISP .1 / HQ .2 (hub NBMA) |
| ISP1 ↔ BR1-R1 | 198.51.100.0/30 | ISP .1 / BR1 .2 |
| ISP1 ↔ BR2-R1 | 192.0.2.0/30 | ISP .1 / BR2 .2 |
| ISP1 Lo0 / Lo1 | 192.0.2.100/32, 192.0.2.53/32 | web+NTP / DNS |

## 6. Device Configurations

| Device | File | Highlights |
|---|---|---|
| ISP1 | [ISP1.cfg](configs/ISP1.cfg) | Three hand-offs, DNS, NTP master — no corporate routes |
| HQ-R1 | [HQ-R1.cfg](configs/HQ-R1.cfg) | Hub Tunnel0, IKEv1/IPsec profile, EIGRP summary + default filtering, PAT, WAN-IN |
| HQ-CSW1 | [HQ-CSW1.cfg](configs/HQ-CSW1.cfg) | SVIs, helper to DC01, EIGRP with MD5 to HQ-R1 |
| HQ-ASW1 | [HQ-ASW1.cfg](configs/HQ-ASW1.cfg) | Access ports, port security |
| BR1-R1 / BR2-R1 | [BR1-R1.cfg](configs/BR1-R1.cfg), [BR2-R1.cfg](configs/BR2-R1.cfg) | Spoke Tunnel0, EIGRP stub, local DHCP, NAT with corporate exclusion, Null0 floating route |
| BR1-SW1 / BR2-SW1 | [BR1-SW1.cfg](configs/BR1-SW1.cfg), [BR2-SW1.cfg](configs/BR2-SW1.cfg) | Branch access switch |

### 6.1 Hub tunnel (HQ-R1)

```text
interface Tunnel0
 ip address 10.255.100.1 255.255.255.0
 ip mtu 1400                         ! 1500 - GRE(24) - ESP transport overhead, rounded down
 ip tcp adjust-mss 1360
 ip nhrp network-id 100
 ip nhrp map multicast dynamic       ! replicate EIGRP hellos to every registered spoke
 ip nhrp redirect                    ! Phase 3: tell spokes a better path exists
 ip summary-address eigrp 100 10.0.0.0 255.0.0.0
 tunnel source GigabitEthernet0/0
 tunnel mode gre multipoint
 tunnel key 100
 tunnel protection ipsec profile DMVPN-PROF
```

### 6.2 Spoke tunnel (BR1-R1)

```text
interface Tunnel0
 ip address 10.255.100.11 255.255.255.0
 ip nhrp network-id 100
 ip nhrp nhs 10.255.100.1 nbma 203.0.113.2 multicast   ! register + send multicast to hub
 ip nhrp shortcut                                       ! Phase 3: accept redirects
 tunnel mode gre multipoint
!
router eigrp 100
 eigrp stub connected summary
!
ip route 10.0.0.0 255.0.0.0 Null0 250                   ! never leak corporate traffic to the ISP
```

### 6.3 Crypto

ISAKMP policy 10: AES-256, SHA-256, pre-shared (wildcard peer `0.0.0.0 0.0.0.0`
because spoke addresses are not known in advance — in production use IKEv2 with
certificates), DH group 14, DPD keepalives `10 3 periodic`. IPsec transform set
`esp-aes 256 esp-sha256-hmac`, transport mode, PFS group 14.

## 7. Server Configurations

| Server | OS | Role | Build |
|---|---|---|---|
| DC01 | Windows Server 2022 | AD DS `corp.example.com`, DNS (forwarder 192.0.2.53), DHCP for HQ VLAN 10/20, AD Sites HQ/BR1/BR2 | [servers/Install-DC01.ps1](servers/Install-DC01.ps1) |

- **AD Sites and Services:** HQ = 10.0.0.0/16, BR1 = 10.1.0.0/16, BR2 = 10.2.0.0/16,
  site link `HQ-BRANCHES` cost 100 / 15 min. Clients find the closest DC through their
  site; when a branch DC is added later (RODC), only the server needs to be built.
- **DNS:** reverse zones 0.10, 1.10, 2.10.in-addr.arpa; A + PTR records for every router and switch.
- **DHCP:** HQ only; branch scopes live on the branch routers (section 2).
- **Time:** PDC emulator follows HQ-R1 (10.0.0.1), which follows ISP1.
- Branches have no servers. Syslog is buffered locally in this project; central
  logging is covered in [Project 02](../02-medium-enterprise-network/README.md).

## 8. Implementation Procedure

1. **Build the topology** in section 3. Confirm the IOSv image includes crypto (`show version` mentions *k9*; IOSv 15.9(3)M does).
2. **ISP1:** paste config; from ISP1 ping 203.0.113.2, 198.51.100.2, 192.0.2.2 once the CPEs are configured.
3. **HQ:** paste HQ-CSW1, HQ-ASW1, HQ-R1. Check `show ip eigrp neighbors` on HQ-CSW1 (10.255.0.1) and `show ip route 0.0.0.0` (D*EX via 10.255.0.1).
4. **Spokes:** paste BR1-R1, BR1-SW1, BR2-R1, BR2-SW1.
5. **Overlay:** on HQ-R1 `show dmvpn` (two spokes, state UP, attribute `D` dynamic), `show crypto isakmp sa` (QM_IDLE), `show crypto ipsec sa | i pkts`.
6. **Routing:** `show ip eigrp neighbors` on HQ-R1 (Tunnel0 × 2 + Gi0/1); `show ip route eigrp` on BR1-R1 shows only `D 10.0.0.0/8`.
7. **Phase 3:** from BR1-PC1 `ping 10.2.10.50` (a BR2 lease) then on BR1-R1 `show ip route nhrp` and `show dmvpn` — new dynamic entry for 192.0.2.2.
8. **Local breakout:** from BR1-PC1 ping 192.0.2.100; BR1-R1 `show ip nat translations` shows 198.51.100.2.
9. **DC01:** run `Install-DC01.ps1 -Phase Promote`, then `-Phase PostConfig`; HQ-PC1 `ip dhcp`.
10. **Failure drills** (section 9) and test plan (section 11).

## 9. Failure Scenarios

| # | Failure | Expected behaviour | How to verify |
|---|---|---|---|
| F1 | HQ-R1 WAN (ISP1 Gi0/0 shut) | All tunnels to the hub drop (DPD ~40 s, EIGRP hold 15 s). Spokes lose 10.0.0.0/8 → floating Null0 route activates: corporate traffic dropped, **not** leaked. Branch DHCP and Internet keep working. Existing spoke-to-spoke shortcuts survive until NHRP holdtime (300 s) | BR1-R1 `show ip route 10.0.0.0` → `S 10.0.0.0/8 [250/0] via Null0`; BR1-PC1 ping 192.0.2.100 OK |
| F2 | BR1 WAN down | Only BR1 isolated; BR2 ↔ HQ unaffected; BR1 users keep local LAN and DHCP | `show dmvpn` on HQ-R1 (BR1 entry gone after holdtime/DPD) |
| F3 | DC01 down | HQ clients cannot renew DHCP (lease 8 h buffer); AD/DNS logon from all sites falls back to cached credentials; branches resolve Internet names via 192.0.2.53 | BR1-PC1 `nslookup www.example.net` answered by the secondary resolver |
| F4 | Hub reloaded while BR1 ↔ BR2 call in progress | Spoke-to-spoke SA and NHRP entries stay up — traffic continues until the NHRP entry expires; new spoke-to-spoke flows wait for the hub | `show ip route nhrp` on BR1-R1 during reload |
| F5 | IPsec mismatch on one spoke (transform set changed) | IKE phase 2 fails, GRE never comes up, EIGRP neighbour missing | `show crypto isakmp sa` (MM_NO_STATE/QM fails), `debug crypto ipsec` |
| F6 | MTU black hole (remove `ip tcp adjust-mss`) | Small pings work, large TCP transfers stall | `ping 10.0.100.10 size 1472 df-bit` fails; restore MSS clamping |
| F7 | HQ-CSW1 ↔ HQ-R1 link down | HQ LAN isolated from WAN and Internet; spokes still see 10/8 summary (hub keeps advertising), so HQ-bound traffic black-holes at the hub's Null0 summary | `show ip route 10.0.10.0` on HQ-R1 → summary Null0 only |

## 10. Troubleshooting

| Symptom | Commands | Root cause | Fix |
|---|---|---|---|
| `show dmvpn` empty on hub | `show crypto isakmp sa`, `debug nhrp`, `show ip nhrp nhs detail` on spoke | Wrong NBMA address, tunnel key or network-id mismatch, WAN-IN ACL blocking UDP 500/4500 or ESP | Align `tunnel key`, `nhs ... nbma`, ACL |
| Tunnel up, no EIGRP neighbours | `show ip eigrp interfaces`, `show ip nhrp multicast` | Missing `ip nhrp map multicast dynamic` (hub) or `multicast` keyword on spoke NHS | Add multicast mapping |
| Tunnel flaps every minute (`%TUN-5-RECURDOWN`) | `show ip route 203.0.113.2` on spoke | Spoke learnt a route to the hub NBMA via the tunnel (e.g. default leaked) | Keep NO-DEFAULT distribute-list; never advertise public space into EIGRP |
| Spoke-to-spoke traffic always via hub | `show ip nhrp redirect`, `show ip nhrp shortcut` | Phase 2/3 mix: missing `redirect` on hub or `shortcut` on spoke, or spoke has a more specific EIGRP route via hub (summary missing) | Add commands; check summary |
| Branch users can't browse when VPN up | `show ip nat translations`, `show access-lists NAT-BR1` | NAT ACL denies too much or `ip nat inside` missing on subinterface | Fix ACL / interface roles |
| HQ users can't browse | `show ip route 0.0.0.0` on HQ-CSW1 | Static default not redistributed (route-map/prefix-list typo) | Fix STATIC-TO-EIGRP |

## 11. Testing and Validation

| Test ID | Procedure | Expected result | Actual result |
|---|---|---|---|
| T01 | `show dmvpn` on HQ-R1 | 2 peers (198.51.100.2, 192.0.2.2) UP, attribute D | To be recorded by learner |
| T02 | `show crypto ipsec sa` on BR1-R1 | `#pkts encaps`/`decaps` increasing; transform esp-256-aes esp-sha256-hmac, transport | To be recorded by learner |
| T03 | `show ip eigrp neighbors` on HQ-R1 | 10.255.0.2 (Gi0/1), 10.255.100.11, 10.255.100.12 (Tu0) | To be recorded by learner |
| T04 | `show ip route eigrp` on BR2-R1 | Only D 10.0.0.0/8 via 10.255.100.1 | To be recorded by learner |
| T05 | `show ip route 0.0.0.0` on HQ-CSW1 | D*EX via 10.255.0.1 | To be recorded by learner |
| T06 | BR1-PC1 `ip dhcp` | Lease 10.1.10.50+, gw 10.1.10.1, DNS 10.0.100.10 + 192.0.2.53 | To be recorded by learner |
| T07 | BR1-PC1 ping HQ-PC1 and DC01 | Success, encrypted (counters on BR1-R1 increase) | To be recorded by learner |
| T08 | BR1-PC1 ping BR2-PC1 twice, then `show ip route nhrp` on BR1-R1 | `H 10.2.10.0/24 via 10.255.100.12`; traceroute shows no hub hop | To be recorded by learner |
| T09 | BR1-PC1 ping 192.0.2.100 | Success via local NAT 198.51.100.2 | To be recorded by learner |
| T10 | F1: shut ISP1 Gi0/0 | Branches keep DHCP + Internet; corporate pings fail; Null0 route visible | To be recorded by learner |
| T11 | `nltest /dsgetsite` on a BR1 domain client | `BR1` | To be recorded by learner |
| T12 | `ping 10.0.100.10 size 1400 df-bit` from BR1-R1 sourced Lo0 | Success; size 1401 fails (Tunnel0 ip mtu 1400 with DF set) | To be recorded by learner |

## 12. Final Documentation

### As-built summary

| Item | Value |
|---|---|
| Sites | HQ (10.0.0.0/16), BR1 (10.1.0.0/16), BR2 (10.2.0.0/16) |
| WAN | Internet circuits from ISP1; DMVPN Phase 3 Tunnel0 10.255.100.0/24, NHRP id 100, key 100 |
| Crypto | IKEv1 PSK, AES-256/SHA-256/DH14, ESP transport, PFS 14, DPD |
| Routing | EIGRP AS 100: hub summary 10.0.0.0/8, spokes stub, default only inside HQ |
| Survivability | Branch DHCP, secondary public DNS, local breakout, Null0 floating route |
| Services | DC01 AD/DNS/HQ DHCP, AD sites; NTP ISP1 → HQ-R1 → everyone |

### Change log

| Version | Change |
|---|---|
| 1.0 | Initial build: hub + 2 spokes |
| 1.1 | (Planned) Second hub at a DR site as a second NHS — dual-hub DMVPN |
| 1.2 | (Planned) Migrate to IKEv2 with PKI (see [Windows PKI](../../windows-server/05-security-and-troubleshooting/03-pki-and-certificates/README.md)) |

### Operational runbook

- **Adding branch N:** copy a BR router config, change site octet to N, tunnel
  IP 10.255.100.(10+N), WAN address; add AD site BRN with 10.N.0.0/16 and A records.
  **No hub change is required.**
- **Health check (daily):** `show dmvpn | i UP`, `show crypto session brief`,
  `show ip eigrp neighbors`, NAT pool usage on each branch.
- **Rotating the pre-shared value:** change on hub and all spokes in one window
  (wildcard PSK); prefer certificates long term.
- **WAN outage at HQ:** branches are self-sufficient for 8 h (DHCP lease) and
  Internet; communicate that file shares/AD are unavailable; open ISP ticket.
