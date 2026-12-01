# Project 10 — Complete Enterprise Infrastructure (Capstone)

| Item | Value |
|---|---|
| Project ID | `10-complete-enterprise-infrastructure` |
| Difficulty | Expert |
| Estimated time | 40 hours (design review 4 h, network build 14 h, Windows/Linux services 10 h, security + monitoring 6 h, testing and documentation 6 h) |
| Platforms | EVE-NG or CML recommended (24 nodes); GNS3 with a server-class host; Windows VMs on Hyper-V or VMware Workstation bridged in |
| Exam mapping | ENCOR 350-401 v1.2 — 1.1, 2.2.c, 3.2, 3.3, 4.x, 5.x; ENARSI 300-410 v1.1 — 2.x, 3.x; Windows Server AZ-802 objectives (confirm on the official exam page) |
| Validation status | Static review — not executed on an emulator |

The capstone joins everything in the academy into one coherent enterprise:
a three-tier HQ campus and a routed data-center block, a dual-homed Internet
edge that is also the stateful firewall and the DMVPN hub, two branches with
encrypted overlays, Windows identity and network services, a PKI for 802.1X,
centralised AAA, monitoring, security hardening, backup/DR and automation.
Every address, interface and name in this README matches [`lab.yaml`](lab.yaml),
the 13 device configurations in [`configs/`](configs/) and the scripts in
[`servers/`](servers/).

Prerequisite projects: [05 redundant core](../05-redundant-core-network/README.md),
[06 BGP multihomed](../06-bgp-multihomed-enterprise/README.md),
[07 Cisco + Microsoft](../07-cisco-microsoft-integrated-infrastructure/README.md),
[08 AD deployment](../08-active-directory-enterprise-deployment/README.md),
[09 Windows HA](../09-windows-server-high-availability/README.md).
Architecture background: [three-tier](../../docs/architecture/three-tier.md),
[enterprise campus](../../docs/architecture/enterprise-campus.md).

## 1. Business Requirements

CORP has 400 staff at HQ and 40 at each of two branches. A new CIO has asked for
a single, documented, secure and observable infrastructure.

| ID | Category | Requirement | Design response (section) |
|---|---|---|---|
| BR-01 | Availability | No single device or link failure inside HQ may stop users working | Dual core, dual distribution with HSRP, LACP, dual routed uplinks everywhere (2, 4) |
| BR-02 | Availability | Internet survives loss of one provider | eBGP to ISP1 (primary) and ISP2 (backup), PI `198.51.100.0/24` (2, 6) |
| BR-03 | Connectivity | Branches connect securely over cheap broadband, with direct branch-to-branch paths for voice | DMVPN phase 3, IKEv2/IPsec, NHRP shortcuts (4, 6) |
| BR-04 | Security | Branch user traffic must never leave the branch unencrypted; Internet access is centrally inspected | Front-door VRF on spokes, central breakout via HQ ZBF (4) |
| BR-05 | Security | Stateful firewalling between Internet, DMZ and inside; DMZ can never initiate into inside | IOS zone-based firewall with four zones incl. self (6) |
| BR-06 | Security | Only authenticated corporate devices on wired ports; guests isolated | 802.1X EAP-TLS with AD CS certificates, MAB, guest VLAN 30 + ACL (6, 7) |
| BR-07 | Security | Layer 2 attacks (rogue DHCP, ARP spoofing, IP spoofing) blocked at the access layer | DHCP snooping, DAI, IP Source Guard, BPDU guard, storm control (6) |
| BR-08 | Security | Network devices protected from control-plane floods | CoPP on all routers (6) |
| BR-09 | Management | Named, per-command authorised and accounted administrator access | TACACS+ (SRV-AAA01) with local fallback (6, 7) |
| BR-10 | Observability | Health, performance, traffic and log visibility for every device | SNMPv3 authPriv, syslog, NetFlow v9, IP SLA → MON01 (LibreNMS) (7) |
| BR-11 | Identity | One AD forest, highly available DNS/DHCP | DC01/DC02, DHCP failover 50/50 (7) |
| BR-12 | Recoverability | Device configs and Windows services recoverable; RPO 24 h | Config archive + automated Git backups, WSB system state, CA key backup (12) |
| BR-13 | Public service | Public web site reachable via either ISP | DMZ, static NAT `198.51.100.10`, ZBF OUTSIDE→DMZ inspect (6) |

**Constraints.** Lab images only (IOSv 15.9, IOSvL2 15.2); documentation address
space only; budget for one edge router (its single-point-of-failure risk is accepted
and documented in section 9, FS-07).

## 2. Architecture

```mermaid
flowchart TB
    subgraph Internet
        ISP1["ISP1 AS 64500"]
        ISP2["ISP2 AS 64501"]
    end
    subgraph HQ["HQ — site 0"]
        EDGE["HQ-R1<br/>eBGP · ZBF · NAT · DMVPN hub"]
        DMZ["DMZ SRV-WEB01"]
        subgraph CORE["Core"]
            C1["HQ-CSW1"]
            C2["HQ-CSW2"]
        end
        subgraph DIST["Campus distribution"]
            D1["HQ-DSW1"]
            D2["HQ-DSW2"]
        end
        ACC["HQ-ASW1 (access, 802.1X)"]
        DCB["HQ-SSW1 data-center block<br/>DC01 DC02 NPS PKI · MON01 AAA01"]
    end
    subgraph BR1["Branch 1 — site 1"]
        B1["BR1-R1 spoke"] --- B1S["BR1-SW1"]
    end
    subgraph BR2["Branch 2 — site 2"]
        B2["BR2-R1 spoke"] --- B2S["BR2-SW1"]
    end
    ISP1 --- EDGE
    ISP2 --- EDGE
    EDGE --- DMZ
    EDGE --- C1
    EDGE --- C2
    C1 --- D1
    C1 --- D2
    C2 --- D1
    C2 --- D2
    C1 --- DCB
    C2 --- DCB
    D1 --- ACC
    D2 --- ACC
    ISP1 --- B1
    ISP2 --- B2
    B1 -. "DMVPN Tunnel0 (IPsec)" .- EDGE
    B2 -. "DMVPN Tunnel0 (IPsec)" .- EDGE
    B1 -. "dynamic spoke-to-spoke" .- B2
```

### Architecture decisions

| # | Decision | Alternatives | Rationale |
|---|---|---|---|
| AD-01 | Three-tier campus (core / distribution / access) with a separate data-center block | Collapsed core | 400+ users and a server block justify a dedicated core; adding buildings later only adds distribution pairs. |
| AD-02 | Routed links core↔distribution and core↔DC block; Layer 2 only below distribution | Layer 2 to the core | No spanning tree across the core; ECMP and sub-second OSPF convergence. |
| AD-03 | OSPF area 0 for HQ, **totally stubby area 10** for DMVPN + branches, HQ-R1 as ABR | Single area; EIGRP/BGP over DMVPN | Branches only need a default; their LSDB stays tiny; phase 3 shortcuts make specific routes unnecessary. Keeps the "OSPF internal" requirement. |
| AD-04 | DMVPN phase 3 (NHRP redirect/shortcut), OSPF point-to-multipoint on the tunnel | Phase 2 with broadcast network type | Phase 3 works with summarised/default routing, no DR election over NBMA. |
| AD-05 | Front-door VRF `INET` on spokes | Global table + more specific statics | Separates the Internet underlay from corporate routing: the only default in the global table comes from the hub, so traffic cannot bypass the firewall (BR-04). |
| AD-06 | Hub tunnel source = Loopback100 `198.51.100.1` in the PI block | Physical interface address | Hub stays reachable through either ISP; DMVPN survives an ISP1 failure. |
| AD-07 | IOS zone-based firewall on HQ-R1 | Dedicated ASA/FTD | Requirement allows describing an ASA/FTD but asks for real configs; ZBF provides stateful inspection on IOSv. A Firepower pair in routed mode between HQ-R1 and the core is the production upgrade (section 12). |
| AD-08 | TACACS+ for device admin, RADIUS (NPS) for 802.1X | RADIUS for both | TACACS+ separates authorisation per command and encrypts the whole payload; NPS is the natural RADIUS server for AD-joined endpoints. |
| AD-09 | EAP-TLS with AD CS autoenrolled machine certificates | PEAP-MSCHAPv2 | No passwords in the 802.1X exchange; immune to credential phishing via rogue APs/switch ports. PEAP stays as a migration fallback. |
| AD-10 | DHCP on DC01/DC02 with failover, relayed from every SVI/subinterface | Branch-local DHCP | Single IPAM view; branch leases are 8 days to ride out WAN outages. |
| AD-11 | Monitoring/AAA servers in a dedicated VLAN 110 | Inside the server VLAN | Management tools have their own ACL scope (`ACL-VTY-MGMT`, `ACL-SNMP-NMS`). |

## 3. Physical Topology

```mermaid
flowchart TB
    ISP1["ISP1"] -- "Gi0/0 — Gi0/0" --- R1["HQ-R1"]
    ISP2["ISP2"] -- "Gi0/0 — Gi0/1" --- R1
    ISP1 -- "Gi0/2 — Gi0/2" --- ISP2
    R1 -- "Gi0/4" --- WEB["SRV-WEB01"]
    R1 -- "Gi0/2 — Gi0/0" --- C1["HQ-CSW1"]
    R1 -- "Gi0/3 — Gi0/0" --- C2["HQ-CSW2"]
    C1 -- "Gi0/1 — Gi0/1" --- C2
    C1 -- "Gi0/2 — Gi0/0" --- D1["HQ-DSW1"]
    C1 -- "Gi0/3 — Gi0/0" --- D2["HQ-DSW2"]
    C2 -- "Gi0/2 — Gi0/1" --- D1
    C2 -- "Gi0/3 — Gi0/1" --- D2
    D1 == "Gi0/2-3 Po1" === D2
    D1 -- "Gi1/0 — Gi0/0" --- A1["HQ-ASW1"]
    D2 -- "Gi1/0 — Gi0/1" --- A1
    A1 -- "Gi1/0" --- CL01["CL01"]
    C1 -- "Gi1/0 — Gi0/0" --- S1["HQ-SSW1"]
    C2 -- "Gi1/0 — Gi0/1" --- S1
    S1 -- "Gi1/0-1/3" --- SRV["DC01 DC02 SRV-NPS01 SRV-PKI01"]
    S1 -- "Gi2/0-2/1" --- TOOLS["MON01 SRV-AAA01"]
    ISP1 -- "Gi0/1 — Gi0/0" --- B1["BR1-R1"]
    ISP2 -- "Gi0/1 — Gi0/0" --- B2["BR2-R1"]
    B1 -- "Gi0/1 — Gi0/0" --- B1S["BR1-SW1"]
    B2 -- "Gi0/1 — Gi0/0" --- B2S["BR2-SW1"]
    B1S -- "Gi0/1" --- C3["CL-BR1-01"]
    B2S -- "Gi0/1" --- C4["CL-BR2-01"]
```

### Bill of materials (lab → production equivalent)

| Role | Qty | Lab image | Production suggestion |
|---|---|---|---|
| Edge / hub | 1 | IOSv 15.9(3)M with 5 NICs (set the node's interface count before first boot) | Catalyst 8300 / ISR 4451 with security licence |
| Core | 2 | IOSvL2 15.2 | Catalyst 9500 |
| Distribution | 2 | IOSvL2 15.2 | Catalyst 9300 |
| Access | 1 (template for 20) | IOSvL2 15.2 | Catalyst 9200 with PoE |
| DC block | 1 | IOSvL2 15.2 | Catalyst 9300 pair (or Nexus) |
| Branch router / switch | 2 / 2 | IOSv / IOSvL2 | Catalyst 8200 / 9200 |
| Windows servers | 4 | Windows Server 2022, 2 vCPU, 4 GB | same |
| Linux servers | 3 | Ubuntu 24.04, 2 vCPU, 4 GB (MON01 8 GB) | same |

Resource estimate for the whole lab: ~ 26 vCPU and 48 GB RAM. On smaller hosts
build HQ first, then add the branches and servers.

## 4. Logical Topology

### Routing domains

```mermaid
flowchart LR
    subgraph BGP["eBGP AS 65001"]
        R1B["HQ-R1"] --- I1["ISP1 64500<br/>LP 200 in"]
        R1B --- I2["ISP2 64501<br/>LP 100 in, prepend x3 out"]
    end
    subgraph A0["OSPF area 0 (MD5)"]
        R1["HQ-R1 ABR<br/>default E1"] --- CSW["CSW1/CSW2"] --- DSW["DSW1/DSW2"]
        CSW --- SSW["SSW1"]
    end
    subgraph A10["OSPF area 10 — totally stubby"]
        T["Tunnel0 10.255.100.0/24<br/>point-to-multipoint"]
        S1["BR1-R1 10.1.0.0/16"]
        S2["BR2-R1 10.2.0.0/16"]
    end
    R1 --- T
    T --- S1
    T --- S2
```

| Router | Learns | Advertises |
|---|---|---|
| HQ-R1 | default (eBGP, LP 200 via ISP1); all OSPF | `198.51.100.0/24` to ISPs (anti-transit); OSPF E1 default into area 0; type-3 default only into area 10 |
| Cores / DSWs / SSW1 | default E1 from HQ-R1; branch prefixes as inter-area | their loopbacks, SVIs, links |
| BR1-R1 / BR2-R1 | OSPF default from ABR (global table); `0.0.0.0/0` static in VRF INET | branch subnets into area 10 |

### Traffic flows

| Flow | Path | Policy applied |
|---|---|---|
| HQ user → Internet | ASW1 → DSW (HSRP VIP) → CSW (ECMP) → HQ-R1 → ISP1 | ZBF INSIDE→OUTSIDE inspect, PAT to `198.51.100.2` |
| BR1 user → Internet | BR1-R1 → Tunnel0 (IPsec over VRF INET) → HQ-R1 → ISP1 | Central breakout: same inspection and PAT as HQ |
| BR1 → BR2 (voice) | First packets via hub; hub sends NHRP redirect; spokes build a direct tunnel | IPsec spoke-to-spoke |
| Internet → web | ISP → HQ-R1 static NAT `198.51.100.10 → 10.0.150.10` | ZBF OUTSIDE→DMZ inspect HTTP/HTTPS |
| DMZ → inside | — | No zone-pair: always dropped |
| Admin → device | MGMT VLAN 99 / tools VLAN 110 → SSH | `ACL-VTY-MGMT`, TACACS+ per-command authorisation |
| Devices → MON01 | SNMPv3, syslog, NetFlow v9, traps | `ACL-SNMP-NMS` |

### ZBF zone model (HQ-R1)

```mermaid
flowchart LR
    IN["INSIDE<br/>Gi0/2, Gi0/3, Tunnel0"] -- "inspect tcp/udp/icmp" --> OUT["OUTSIDE<br/>Gi0/0, Gi0/1"]
    IN -- "inspect web + admin from VLAN 110" --> DMZ["DMZ<br/>Gi0/4"]
    OUT -- "inspect HTTP/HTTPS to 10.0.150.10" --> DMZ
    DMZ -- "inspect http/https/dns/ntp" --> OUT
    OUT -- "pass IKE/ESP/GRE, BGP, NTP replies, ICMP" --> SELF["self"]
```

Not defined on purpose: DMZ→INSIDE (deny), OUTSIDE→INSIDE (deny; only replies of
inspected sessions return), SELF→OUTSIDE (router-originated traffic is permitted
by default when no zone-pair exists). Traffic between interfaces of the same zone
(for example Tunnel0 ↔ Gi0/2) is permitted without inspection.

## 5. Addressing Plan

Follows [ADDRESSING-STANDARD.md](../../docs/conventions/ADDRESSING-STANDARD.md).

### Summary blocks

| Block | Use |
|---|---|
| `10.0.0.0/16` | HQ (site 0) |
| `10.1.0.0/16`, `10.2.0.0/16` | BR1, BR2 |
| `10.255.0.0/24` | HQ routed /30 links |
| `10.255.100.0/24` | DMVPN overlay (hub .1, BR1 .11, BR2 .12) |
| `198.51.100.0/24` | CORP PI: `.1` hub tunnel source, `.2` PAT, `.10` web |
| `203.0.113.0/25`, `203.0.113.128/25` | ISP1, ISP2 |
| `192.0.2.1` | Internet test host (ISP1 Loopback1) |

### VLANs

| Site | VLAN | Name | Subnet | Gateway | DHCP |
|---|---|---|---|---|---|
| HQ | 10 | USERS | 10.0.10.0/24 | VIP .1 (DSW1 .2 active, DSW2 .3) | DC01/DC02 failover |
| HQ | 20 | VOICE | 10.0.20.0/24 | VIP .1 (DSW2 active) | failover |
| HQ | 30 | GUEST | 10.0.30.0/24 | VIP .1 (DSW2 active), `ACL-GUEST-IN` | failover, 4 h |
| HQ | 99 | MGMT | 10.0.99.0/24 | VIP .1 (DSW1 active) | static |
| HQ | 100 | SERVERS | 10.0.100.0/24 | .1 on HQ-SSW1 | static |
| HQ | 110 | MGMT-TOOLS | 10.0.110.0/24 | .1 on HQ-SSW1 | static |
| HQ | 150 (routed port) | DMZ | 10.0.150.0/24 | .1 on HQ-R1 Gi0/4 | static |
| BR1/BR2 | 10 / 20 / 99 | USERS / VOICE / MGMT | 10.x.10.0/24, 10.x.20.0/24, 10.x.99.0/24 | .1 on BRx-R1 Gi0/1.y | failover over DMVPN |
| all | 666 / 999 | BLACKHOLE / NATIVE-UNUSED | — | — | — |

### Device interfaces

| Device | Interface | IPv4 | Peer |
|---|---|---|---|
| HQ-R1 | Lo0 / Lo100 / Lo101 | 10.0.0.1/32, 198.51.100.1/32, 198.51.100.2/32 | RID / hub NBMA / PAT |
| HQ-R1 | Gi0/0 / Gi0/1 | 203.0.113.2/30, 203.0.113.130/30 | ISP1 .1 / ISP2 .129 |
| HQ-R1 | Gi0/2 / Gi0/3 / Gi0/4 | 10.255.0.1/30, 10.255.0.5/30, 10.0.150.1/24 | CSW1 / CSW2 / DMZ |
| HQ-R1 | Tunnel0 | 10.255.100.1/24 | DMVPN hub |
| HQ-CSW1 | Lo0, Gi0/0, Gi0/1, Gi0/2, Gi0/3, Gi1/0 | 10.0.0.2, .255.0.2, .255.0.9, .255.0.13, .255.0.17, .255.0.29 | R1, CSW2, DSW1, DSW2, SSW1 |
| HQ-CSW2 | Lo0, Gi0/0, Gi0/1, Gi0/2, Gi0/3, Gi1/0 | 10.0.0.3, .255.0.6, .255.0.10, .255.0.21, .255.0.25, .255.0.33 | R1, CSW1, DSW1, DSW2, SSW1 |
| HQ-DSW1 | Lo0, Gi0/0, Gi0/1 | 10.0.0.4, 10.255.0.14, 10.255.0.22 | CSW1, CSW2 |
| HQ-DSW2 | Lo0, Gi0/0, Gi0/1 | 10.0.0.5, 10.255.0.18, 10.255.0.26 | CSW1, CSW2 |
| HQ-SSW1 | Lo0, Gi0/0, Gi0/1 | 10.0.0.6, 10.255.0.30, 10.255.0.34 | CSW1, CSW2 |
| HQ-ASW1 | Vlan99 | 10.0.99.11/24 | gw 10.0.99.1 |
| BR1-R1 | Lo0, Tunnel0, Gi0/0 (VRF INET) | 10.1.0.1, 10.255.100.11, 203.0.113.6/30 | ISP1 .5 |
| BR2-R1 | Lo0, Tunnel0, Gi0/0 (VRF INET) | 10.2.0.1, 10.255.100.12, 203.0.113.134/30 | ISP2 .133 |
| BR1-SW1 / BR2-SW1 | Vlan99 | 10.1.99.11, 10.2.99.11 | |
| Servers | — | DC01 .11, DC02 .12, SRV-NPS01 .13, SRV-PKI01 .14 (10.0.100.0/24); MON01 .10, SRV-AAA01 .11 (10.0.110.0/24); SRV-WEB01 10.0.150.10 | |

## 6. Device Configurations

All 13 configurations are complete and share one management-plane baseline
(TACACS+, SNMPv3, syslog, NTP with MD5, archive, SSH-only VTY with ACL, banner).

| Device | File | Key features |
|---|---|---|
| HQ-R1 | [configs/HQ-R1.cfg](configs/HQ-R1.cfg) | eBGP ×2 with LP/prepend/anti-transit, ZBF (4 zones + self), NAT, DMVPN hub IKEv2, OSPF ABR, CoPP, NetFlow, IP SLA udp-jitter |
| HQ-CSW1 / HQ-CSW2 | [CSW1](configs/HQ-CSW1.cfg) / [CSW2](configs/HQ-CSW2.cfg) | routed core, OSPF p2p with MD5, unused ports in VLAN 666 |
| HQ-DSW1 / HQ-DSW2 | [DSW1](configs/HQ-DSW1.cfg) / [DSW2](configs/HQ-DSW2.cfg) | HSRPv2 split active, uplink tracking (`track list boolean or`), STP root alignment, root guard, DHCP relay, guest ACL |
| HQ-ASW1 | [configs/HQ-ASW1.cfg](configs/HQ-ASW1.cfg) | 802.1X/MAB to NPS, guest/critical VLAN, DHCP snooping, DAI with validation, IP Source Guard, storm control |
| HQ-SSW1 | [configs/HQ-SSW1.cfg](configs/HQ-SSW1.cfg) | DC block gateways VLAN 100/110, dual routed uplinks |
| BR1-R1 / BR2-R1 | [BR1](configs/BR1-R1.cfg) / [BR2](configs/BR2-R1.cfg) | FVRF INET, IKEv2 spoke, NHRP shortcut, area 10 stub, strict Internet ACL, CoPP, IP SLA to hub + EEM alert, `ip sla responder` |
| BR1-SW1 / BR2-SW1 | [BR1](configs/BR1-SW1.cfg) / [BR2](configs/BR2-SW1.cfg) | access, snooping, DAI |
| ISP1 / ISP2 | [ISP1](configs/ISP1.cfg) / [ISP2](configs/ISP2.cfg) | default-originate to CORP, customer prefix filter, NTP master with key 1 |

### Key excerpt — DMVPN spoke with front-door VRF (BR1-R1)

```text
vrf definition INET
 address-family ipv4
crypto ikev2 profile IKEV2-DMVPN
 match fvrf INET
 match identity remote address 0.0.0.0
interface GigabitEthernet0/0
 vrf forwarding INET
 ip address 203.0.113.6 255.255.255.252
interface Tunnel0
 ip nhrp nhs 10.255.100.1 nbma 198.51.100.1 multicast
 ip nhrp shortcut
 ip ospf network point-to-multipoint
 tunnel source GigabitEthernet0/0
 tunnel vrf INET
 tunnel protection ipsec profile IPSEC-DMVPN
ip route vrf INET 0.0.0.0 0.0.0.0 203.0.113.5
```

The global routing table has no static default at all; `show ip route` shows
`O*IA 0.0.0.0/0 via 10.255.100.1, Tunnel0` — the only way out is through the hub.

### Key excerpt — ZBF self zone (HQ-R1)

```text
zone-pair security ZP-OUT-SELF source OUTSIDE destination self
 service-policy type inspect PM-OUT-TO-SELF
policy-map type inspect PM-OUT-TO-SELF
 class type inspect CM-OUT-TO-SELF      ! IKE, ESP, GRE, BGP both directions, NTP, ICMP
  pass
 class class-default
  drop log
```

`pass` is stateless, so return traffic of router-initiated sessions (BGP from
source port 179, NTP replies, ICMP echo-reply) must be listed explicitly in
`ACL-ZBF-OUT-TO-SELF`. Forgetting this is failure scenario FS-05.

## 7. Server Configurations

| Order | Server | Script / document | Result |
|---|---|---|---|
| 1 | DC01, DC02 | [servers/Install-DomainController.ps1](servers/Install-DomainController.ps1) | Forest `corp.example.com`, additional DC; create sites HQ/BR1/BR2 and subnets |
| 2 | DC01 | [servers/Set-DhcpFailover.ps1](servers/Set-DhcpFailover.ps1) | 7 scopes (HQ 10/20/30, BR1 10/20, BR2 10/20), failover `DHCP-FO-HQ` 50/50 |
| 3 | SRV-PKI01 | [servers/Install-EnterpriseCa.ps1](servers/Install-EnterpriseCa.ps1) `-Phase Install`, `Templates`, `BackupKey` | Issuing CA `CORP-Issuing-CA01`, HTTP CDP/AIA, templates, autoenrollment GPO, key backup |
| 4 | SRV-NPS01 | [servers/Install-NpsRadius.ps1](servers/Install-NpsRadius.ps1) | NPS, RADIUS client HQ-ASW1, accounting, cert check |
| 5 | DC01, DC02, SRV-PKI01 | [servers/Backup-WindowsInfrastructure.ps1](servers/Backup-WindowsInfrastructure.ps1) | WSB system state + BMR, GPO export |
| 6 | MON01, SRV-AAA01 | [docs/monitoring-and-aaa.md](docs/monitoring-and-aaa.md) | LibreNMS (Zabbix alternative), rsyslog, nfdump, tac_plus |
| 7 | SRV-AAA01 | [automation/backup_configs.py](automation/backup_configs.py) | nightly Git-versioned config backups (Netmiko, credentials from env/getpass) |
| 8 | SRV-WEB01 | nginx on Ubuntu (`apt install nginx`, `ufw allow 80,443/tcp`, `ufw allow from 10.0.110.0/24 to any port 22`) | DMZ web server |

### Certificate templates (manual, certtmpl.msc on SRV-PKI01)

| New template | Duplicate of | Key settings | Security |
|---|---|---|---|
| CORP-Workstation-8021X | Workstation Authentication | Compatibility 2016, RSA 2048, validity 1 year, subject from AD (DNS name) | Domain Computers: Read, Enroll, Autoenroll |
| CORP-NPS-Server | RAS and IAS Server | RSA 2048, validity 2 years, EKU Server Authentication | RAS and IAS Servers: Read, Enroll, Autoenroll |

### NPS network policies

| Order | Policy | Conditions | Authentication | Returned attributes |
|---|---|---|---|---|
| 1 | Wired-EAP-TLS | NAS-Port-Type Ethernet; Windows Group `Domain Computers` | Microsoft: Smart Card or other certificate (server cert CORP-NPS-Server) | Tunnel-Type VLAN, Medium 802, Pvt-Group-ID `10`; Session-Timeout 28800 |
| 2 | Wired-PEAP-Migration | NAS-Port-Type Ethernet; group `GG-Wired-Users` | PEAP-MSCHAPv2 (remove after migration) | VLAN 10 |
| 3 | Printers-MAB | Service-Type Call Check; group `GG-Printers-MAB` | PAP (MAC as user/password) | VLAN 10 + dACL in production |

### Group Policy objects

| GPO | Linked to | Content |
|---|---|---|
| CORP-PKI-Autoenrollment | domain root | AEPolicy 7 (created by script) |
| CORP-Wired-8021X | Workstations OU | Wired AutoConfig automatic, wired profile EAP-TLS "computer authentication", trusted root `CORP-Issuing-CA01` |
| CORP-Time | domain | NT5DS for members; PDC DC01 syncs from HQ-R1 (`w32tm /config /manualpeerlist:10.0.0.1,0x8 /reliable:yes`) |

Time hierarchy: ISP1/ISP2 (stratum 3) → HQ-R1 → cores → distribution/SSW1 →
access; HQ-R1 → branch routers → branch switches; HQ-R1 → DC01 (PDC) → domain.

## 8. Implementation Procedure

Work in phases; each ends with a gate that must pass before continuing.

| Phase | Tasks | Gate |
|---|---|---|
| 1. Underlay | Load ISP1, ISP2; HQ-R1 interfaces + BGP (without ZBF block); cores, DSWs, SSW1 | `show ip bgp summary` 2 × Established; `show ip ospf neighbor` FULL on all p2p links; HQ-DSW1 has `O*E1` default |
| 2. Campus L2 | DSW Po1, HSRP, ASW1 trunks (802.1X still disabled: `no dot1x system-auth-control`) | `show standby brief` split as designed; `show spanning-tree root` = DSW1 for 10/99, DSW2 for 20/30 |
| 3. Windows core | DC01, DC02, DHCP failover | CL01 receives a lease via relay; `Get-DhcpServerv4Failover` state Normal |
| 4. DMVPN | HQ-R1 crypto + Tunnel0; BR1-R1, BR2-R1 | `show dmvpn` both spokes `UP`; `show crypto ikev2 sa`; branch client leases from DC01 |
| 5. Phase 3 | ping BR1 → BR2 LAN | `show ip nhrp shortcut` / `show dmvpn` dynamic spoke-to-spoke entry; `traceroute` shows one hop over the tunnel |
| 6. Firewall | Paste ZBF block on HQ-R1 | `show policy-map type inspect zone-pair sessions`; BGP and tunnels stay up; Internet works from HQ and branches |
| 7. NAT/DMZ | Static NAT, SRV-WEB01 | HTTP from ISP1 test host (`telnet 198.51.100.10 80 /source-interface Loopback1`) |
| 8. AAA | SRV-AAA01 tac_plus, then device AAA blocks | `test aaa group TACACS-GRP ...`; login as `bob` is denied `configure terminal` |
| 9. PKI + 802.1X | AD CS, templates, NPS, GPOs, enable `dot1x system-auth-control` | `show authentication sessions` method dot1x Authorized; NPS Event 6272 |
| 10. Monitoring | MON01, SNMPv3/syslog/NetFlow | All 11 internal devices polled; flows visible with `nfdump`; IP SLA 101/102 graphs |
| 11. Hardening | CoPP verify, unused ports, DAI/IPSG | `show policy-map control-plane`; `show ip arp inspection statistics` |
| 12. Backup | WSB, CA key backup, `backup_configs.py` cron | Backups present; Git log shows first commit |
| 13. Acceptance | Section 11 tests, section 9 failure drills | All tests recorded |

## 9. Failure Scenarios

| ID | Failure | Injection | Expected behaviour | Target recovery |
|---|---|---|---|---|
| FS-01 | Core switch loss | Power off HQ-CSW1 | OSPF reconverges via CSW2 (dead 40 s on IOSvL2 defaults; tune with BFD in production). HSRP unaffected (DSW uplink track is OR-list). DMVPN/Internet continue via HQ-R1 Gi0/3. | < 40 s |
| FS-02 | Distribution loss | Power off HQ-DSW1 | HSRP VLAN 10/99 moves to DSW2 (≤ 10 s); ASW1 Gi0/1 uplink carries all VLANs after RSTP | ≤ 10 s |
| FS-03 | ISP1 failure | `shutdown` ISP1 Gi0/0 | BGP to ISP1 drops (hold 180 s or immediate on link down); default via ISP2; `198.51.100.0/24` reachable via ISP2; DMVPN: BR1 underlay is ISP1 → reaches hub `198.51.100.1` via ISP1-ISP2 peering and ISP2. Hub tunnel stays up because the source is a loopback in the PI block. | < 1 min |
| FS-04 | DMVPN hub unreachable for a branch | `shutdown` ISP1 Gi0/1 | BR1 IKEv2 DPD declares peer dead, OSPF neighbour lost, IP SLA 1 + track 1 down → EEM critical syslog. BR1 is isolated by design (no local breakout). | Alert < 60 s |
| FS-05 | ZBF self-zone mistake | Remove `permit tcp host 203.0.113.1 eq bgp host 203.0.113.2` | Sessions initiated by HQ-R1 cannot complete; after a reset the BGP session to ISP1 stays Active. `show policy-map type inspect zone-pair ZP-OUT-SELF` drops increase; syslog `%FW-6-DROP_PKT`. | Restore ACL line |
| FS-06 | NPS down | Stop IAS on SRV-NPS01 | RADIUS dead after ~15 s; new 802.1X sessions → critical VLAN 10; existing sessions kept | Auto-recovers |
| FS-07 | Edge router loss (accepted SPOF) | Power off HQ-R1 | Internet, DMZ and all branches lost; campus and DC block keep working internally. Mitigation in section 12 (second edge, dual-hub DMVPN). | RTO 4 h (spare + config from backup) |
| FS-08 | Rogue DHCP + ARP spoof on access | Attacker on HQ-ASW1 Gi1/1 (authenticated via MAB in a test) | Snooping drops OFFERs; DAI drops spoofed ARP (`%SW_DAI-4-DHCP_SNOOPING_DENY`); IPSG drops spoofed source IP | Prevented |
| FS-09 | Control-plane flood | `ping 203.0.113.2 size 1500 repeat 100000 timeout 0` from ISP1 | CoPP `CM-COPP-ICMP` exceeds and drops; BGP/OSPF stable | Prevented |
| FS-10 | DHCP server loss | Stop DHCP on DC01 | DC02 serves all scopes (own share immediately, full scope after MCLT + state switchover) | 0 user impact |
| FS-11 | TACACS+ down | Stop tac_plus | Logins fall back to local `netadmin` (server unreachable); command authorisation uses `if-authenticated` | Immediate |
| FS-12 | Bad change on a switch | Shut all uplinks on HQ-DSW2 by mistake | Restore with `configure replace flash:HQ-DSW2-cfg-<n> list` from the archive | < 5 min |

## 10. Troubleshooting

### Layered method

```mermaid
flowchart TD
    A["Symptom"] --> B{"Which scope?"}
    B -- "One user" --> C["Access: show authentication sessions,<br/>snooping binding, DAI stats"]
    B -- "One VLAN" --> D["Distribution: HSRP, STP root,<br/>DHCP relay, ACL-GUEST-IN"]
    B -- "One branch" --> E["DMVPN: show dmvpn, crypto ikev2 sa,<br/>VRF INET reachability to 198.51.100.1"]
    B -- "Everyone, Internet only" --> F["Edge: BGP, ZBF sessions/drops,<br/>NAT translations"]
    B -- "Logins to devices" --> G["AAA: test aaa, show tacacs,<br/>tac_plus log"]
```

### Command reference

| Area | Commands | Look for |
|---|---|---|
| BGP | `show ip bgp summary`, `show ip bgp 0.0.0.0`, `show ip bgp neighbors 203.0.113.1 advertised-routes` | default LP 200 via ISP1; only `198.51.100.0/24` advertised |
| OSPF | `show ip ospf neighbor`, `show ip ospf border-routers`, `show ip route ospf` on spokes | spokes: only `O*IA 0.0.0.0/0` + connected |
| DMVPN | `show dmvpn detail`, `show ip nhrp`, `show crypto ikev2 sa`, `show crypto ipsec sa peer 198.51.100.1`, `ping vrf INET 198.51.100.1` | NHRP registration, encaps/decaps counters increasing |
| ZBF | `show zone-pair security`, `show policy-map type inspect zone-pair sessions`, `show logging \| include FW` | class-default drop counters |
| NAT | `show ip nat translations`, `show ip nat statistics` | PAT to 198.51.100.2; static 10.0.150.10 |
| HSRP/STP | `show standby brief`, `show spanning-tree vlan 10`, `show etherchannel summary` | active/standby as designed, Po1 `SU` |
| L2 security | `show ip dhcp snooping binding`, `show ip arp inspection statistics`, `show ip verify source` | bindings for every client |
| 802.1X | `show authentication sessions interface Gi1/0 details`, `show aaa servers` | method dot1x, VLAN 10, server UP |
| CoPP | `show policy-map control-plane` | exceeded counters only during attacks |
| Monitoring | `show flow exporter statistics`, `show ip sla statistics 101`, `show snmp user` | packets exported, jitter values |
| AAA | `test aaa group TACACS-GRP <user> <pass> new-code`, `show tacacs` | successful authentication, connection counters |

### Representative output (BR1-R1 after phase 5)

```text
BR1-R1# show dmvpn
Interface: Tunnel0, IPv4 NHRP Details
Type:Spoke, NHRP Peers:2,
 # Ent  Peer NBMA Addr Peer Tunnel Add State  UpDn Tm Attrb
 ----- --------------- --------------- ----- -------- -----
     1 198.51.100.1       10.255.100.1    UP 01:12:40     S
     1 203.0.113.134     10.255.100.12    UP 00:00:41     D
```

(`S` = static NHS entry, `D` = dynamic spoke-to-spoke entry created by the shortcut.)

## 11. Testing and Validation

| Test ID | Procedure | Expected result | Actual result |
|---|---|---|---|
| T10-01 | `show ip ospf neighbor` on all L3 devices | All p2p adjacencies FULL; hub sees 2 spokes on Tunnel0 | to be recorded by learner |
| T10-02 | `show ip route` on BR1-R1 (global) and `show ip route vrf INET` | Global: OSPF default via tunnel only; VRF: static default to ISP1 | to be recorded by learner |
| T10-03 | `show ip bgp neighbors 203.0.113.129 advertised-routes` | Only `198.51.100.0/24` with prepend | to be recorded by learner |
| T10-04 | From CL-BR1-01 `tracert 192.0.2.1` | Path via 10.1.10.1 → 10.255.100.1 → ISP1 (central breakout) | to be recorded by learner |
| T10-05 | Ping CL-BR2-01 from CL-BR1-01 twice; `show dmvpn` | Second ping uses spoke-to-spoke (D entry) | to be recorded by learner |
| T10-06 | From ISP1 `telnet 198.51.100.10 80 /source-interface Loopback1` | Connects; ZBF session on ZP-OUT-DMZ | to be recorded by learner |
| T10-07 | From SRV-WEB01 `ssh 10.0.100.11` | Blocked (no DMZ→INSIDE zone-pair) | to be recorded by learner |
| T10-08 | CL01 boots on HQ-ASW1 Gi1/0 | dot1x Authorized with computer certificate, VLAN 10; NPS Event 6272 policy Wired-EAP-TLS | to be recorded by learner |
| T10-09 | Unknown laptop on Gi1/2 | Guest VLAN 30, Internet only (ping 10.0.100.11 fails, DNS works) | to be recorded by learner |
| T10-10 | SSH as `bob` (netops) and `configure terminal` | Command authorisation failed; accounting record on SRV-AAA01 | to be recorded by learner |
| T10-11 | MON01: LibreNMS device list and `nfdump -R /var/cache/nfdump -s srcip/bytes` | 11 devices up via SNMPv3; flows from 3 exporters | to be recorded by learner |
| T10-12 | `show ip sla statistics 101` on HQ-R1 | RTT/jitter values; return code OK | to be recorded by learner |
| T10-13 | FS-01, FS-02, FS-03 drills | Recovery within targets | to be recorded by learner |
| T10-14 | FS-08 and FS-09 drills | Attacks dropped; counters increase | to be recorded by learner |
| T10-15 | `python3 backup_configs.py --dry-run`, then a real run | 11 configs written and committed | to be recorded by learner |
| T10-16 | Restore test: `configure replace` on HQ-DSW2 from archive | Config restored, no reload | to be recorded by learner |

## 12. Final Documentation

### As-built summary

| Domain | As built |
|---|---|
| Campus | Core CSW1/CSW2 (routed), distribution DSW1/DSW2 (HSRPv2 split, Po1 LACP), access ASW1 (template) |
| Data center | HQ-SSW1: VLAN 100 servers, VLAN 110 management tools |
| Routing | OSPF 1: area 0 HQ, area 10 totally stubby (DMVPN), MD5 on all links; BGP AS 65001 to 64500 (LP 200) and 64501 (prepend ×3) |
| WAN | DMVPN phase 3, Tunnel0 10.255.100.0/24, IKEv2 AES-256/SHA-256/group 19, transport mode, FVRF INET on spokes |
| Edge security | ZBF zones INSIDE/OUTSIDE/DMZ/self; NAT PAT 198.51.100.2, static 198.51.100.10; CoPP |
| Access security | 802.1X EAP-TLS + MAB, guest VLAN 30, critical VLAN 10, DHCP snooping, DAI, IPSG, BPDU guard |
| Identity | corp.example.com, DC01/DC02, DHCP failover, NPS, AD CS `CORP-Issuing-CA01` |
| Management | TACACS+ SRV-AAA01, SNMPv3 `librenms` authPriv, syslog/NetFlow to MON01, archive 14 versions + Git backups |

### Change log

| Version | Date | Change |
|---|---|---|
| 1.0 | 2026-12-01 | Capstone design, 13 configurations, Windows scripts, monitoring/AAA notes (static review) |
| 1.1 | to be recorded by learner | As-built corrections from the lab run |

### Operations runbook

| Task | Procedure |
|---|---|
| Add a branch | Allocate `10.<n>.0.0/16`; copy BR1 configs, change addresses/tunnel IP `10.255.100.<10+n>`; add AD subnet; add DHCP scopes to the failover relationship (`Add-DhcpServerv4FailoverScope`); add device to LibreNMS and `INVENTORY` in `backup_configs.py`. No hub change needed (dynamic NHRP). |
| Add an access switch | Copy HQ-ASW1, new Vlan99 address, RADIUS client in NPS (`Install-NpsRadius.ps1 -RadiusClient @{...}`), trunks on both DSWs. |
| Rotate shared secrets | TACACS+, RADIUS, IKEv2 PSK, SNMPv3, NTP keys: change on the server side first, then device by device in a window; verify with `test aaa`, `show crypto ikev2 sa`, LibreNMS polling. |
| Emergency rollback | `configure replace flash:<host>-cfg-<n> list`, or paste the last Git version from SRV-AAA01. |
| Daily checks | LibreNMS alerts, `show dmvpn`, BGP prefix counts, ZBF drop counters trend, DHCP scope utilisation, backup job status. |
| Disaster recovery | Edge router loss: deploy spare, load `HQ-R1.cfg` from Git, regenerate RSA keys, verify BGP/DMVPN. DC loss: seize roles to DC02 (see project 08 runbook). CA loss: rebuild SRV-PKI01 with the same name, restore with `Restore-CARoleService` from the offline key backup. |

### Roadmap (risks accepted in this phase)

1. **Second edge router + dual-hub DMVPN** to remove FS-07 (single edge SPOF).
2. **Dedicated firewall pair** (Firepower/ASA in routed mode) between edge and core; keep ZBF for the self zone.
3. **BFD** on all routed links and OSPF fast hellos on the tunnel for sub-second convergence.
4. **IPv6** dual stack (`2001:db8:0::/48` HQ, `2001:db8:1::/48`, `2001:db8:2::/48` branches).
5. **Cisco ISE** for posture, profiling and dACLs; NPS kept for VPN only.
6. **Second NPS, second TACACS+ server and a redundant MON01** to remove remaining single points of failure.
