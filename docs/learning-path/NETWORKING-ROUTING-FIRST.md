# Networking Path: Routing Before Switching

This is the **learning order** for the networking tracks. It puts routers and routing before switching.
It does not change the **official mapping**: every module still maps to its official blueprint objectives in
[certifications/](../../certifications/) and [COVERAGE.md](../../COVERAGE.md). The order here is a teaching choice;
the blueprint is the exam's own structure.

Every topic carries one label:

| Label | Meaning |
|---|---|
| **Official** | An official certification objective (the blueprint reference is given) |
| **Additional** | Additional professional networking knowledge, not on the named exam |
| **Advanced** | Advanced CCNP or specialist-level knowledge beyond CCNA |

"New module" means the module does not exist yet and is listed in the [implementation tracker](../IMPLEMENTATION-TRACKER.md).

## Phase 1 — Networking fundamentals

| Topic | Label | Module |
|---|---|---|
| Network components, topologies, cabling | Official (CCNA 1.1–1.4) | [CCNA 01](../../ccna/01-network-fundamentals/README.md) |
| OSI and TCP/IP models, TCP vs UDP | Official (CCNA 1.5) | [CCNA 02](../../ccna/02-osi-and-tcpip-models/README.md) |

## Phase 2 — Router fundamentals and addressing

| Topic | Label | Module |
|---|---|---|
| Router hardware, boot process, IOS modes, configuration files | Official (CCNA 1.1.a) plus Additional depth | [CCNA 20](../../ccna/20-router-fundamentals/README.md) |
| Device access and management (SSH, syslog, SNMP, TFTP/FTP) | Official (CCNA 2.8, 4.4, 4.5, 4.8, 4.9) | [CCNA 15](../../ccna/15-device-management/README.md) |
| IPv4 and IPv6 addressing | Official (CCNA 1.6–1.9) | [CCNA 04](../../ccna/04-ipv4-and-ipv6-addressing/README.md) |
| Subnetting and VLSM | Official (CCNA 1.6) | [CCNA 05](../../ccna/05-subnetting-and-vlsm/README.md) |

## Phase 3 — Static and dynamic routing

| Topic | Label | Module |
|---|---|---|
| Routing table, administrative distance, longest match | Official (CCNA 3.1–3.2) | [CCNA 09](../../ccna/09-static-routing/README.md) |
| IPv4/IPv6 static, default, floating static routes | Official (CCNA 3.3) | [CCNA 09](../../ccna/09-static-routing/README.md) |
| RIP and RIPv2 | Additional | [CCNA 21](../../ccna/21-rip-ripv2-ripng/README.md) |
| RIPng | Additional | [CCNA 21](../../ccna/21-rip-ripv2-ripng/README.md) |
| EIGRP | Advanced (ENCOR 3.2.a, ENARSI 1.9) | [ENCOR 04](../../ccnp-enterprise/encor/04-eigrp/README.md), [ENARSI 02](../../ccnp-enterprise/enarsi/02-advanced-eigrp/README.md) |
| OSPFv2 single area | Official (CCNA 3.4) | [CCNA 10](../../ccna/10-ospf/README.md) |
| OSPFv2/v3 multi-area | Advanced (ENCOR 3.2.b, ENARSI 1.10) | [ENCOR 03](../../ccnp-enterprise/encor/03-ospf-advanced/README.md), [ENARSI 01](../../ccnp-enterprise/enarsi/01-advanced-ospf/README.md) |
| IS-IS | Additional (used as the SD-Access underlay) | [CCNA 22](../../ccna/22-is-is/README.md) |
| BGP | Advanced (ENCOR 3.2.c, ENARSI 1.11) | [ENCOR 05](../../ccnp-enterprise/encor/05-bgp/README.md), [ENARSI 03](../../ccnp-enterprise/enarsi/03-bgp-policy-and-path-selection/README.md) |
| Route maps and prefix lists | Advanced (ENARSI 1.2) | [ENARSI 04](../../ccnp-enterprise/enarsi/04-route-maps-and-prefix-lists/README.md) |
| Redistribution | Advanced (ENARSI 1.4) | [ENCOR 06](../../ccnp-enterprise/encor/06-route-redistribution/README.md), [ENARSI 05](../../ccnp-enterprise/enarsi/05-route-redistribution/README.md) |
| Policy-based routing | Advanced (ENCOR 3.2.d, ENARSI 1.6) | [ENCOR 02](../../ccnp-enterprise/encor/02-advanced-layer3-routing/README.md) |

## Phase 4 — Advanced routing and high availability

| Topic | Label | Module |
|---|---|---|
| First hop redundancy (HSRP, VRRP, GLBP) | Official (CCNA 3.5); Advanced (ENCOR 3.3.c) | [CCNA 18](../../ccna/18-first-hop-redundancy/README.md), [ENCOR 07](../../ccnp-enterprise/encor/07-first-hop-redundancy/README.md) |
| IP services: NAT, NTP, DHCP, DNS | Official (CCNA 4.1–4.3, 4.6) | [CCNA 12](../../ccna/12-ip-services-dhcp-dns-nat-ntp/README.md) |
| VRF, GRE, IPsec, DMVPN | Advanced (ENCOR 2.2, ENARSI 1.7, 2.3) | [ENCOR 08](../../ccnp-enterprise/encor/08-vrf-gre-and-ipsec/README.md), [ENARSI 07](../../ccnp-enterprise/enarsi/07-vpn-technologies/README.md), [ENARSI 08](../../ccnp-enterprise/enarsi/08-vrf-and-mp-bgp/README.md) |
| MPLS and L3VPN | Advanced (ENARSI 2.1–2.2) | [ENARSI 06](../../ccnp-enterprise/enarsi/06-mpls-fundamentals/README.md) |

**Gate before Phase 5:** all routing topics above are complete in COVERAGE.md terms (theory, 3 levelled labs, 20 questions).

## Phase 5 — Switching

| Topic | Label | Module |
|---|---|---|
| Ethernet and switching concepts | Official (CCNA 1.13) | [CCNA 03](../../ccna/03-ethernet-and-switching/README.md) |
| VLANs, trunking, CDP/LLDP | Official (CCNA 2.1–2.3) | [CCNA 06](../../ccna/06-vlans-and-trunking/README.md) |
| Inter-VLAN routing | Official (CCNA 2.1–2.2 in practice) | [CCNA 07](../../ccna/07-inter-vlan-routing/README.md) |
| STP and EtherChannel | Official (CCNA 2.4–2.5) | [CCNA 08](../../ccna/08-stp-and-etherchannel/README.md) |
| Advanced Layer 2 (MST, EtherChannel troubleshooting) | Advanced (ENCOR 3.1) | [ENCOR 01](../../ccnp-enterprise/encor/01-advanced-layer2-switching/README.md) |
| Wireless | Official (CCNA 1.11, 2.6, 2.7, 2.9, 5.9, 5.10) | [CCNA 11](../../ccna/11-wireless-networking/README.md), [ENCOR 13](../../ccnp-enterprise/encor/13-enterprise-wireless/README.md) |

## Phase 6 — Security, QoS and services

| Topic | Label | Module |
|---|---|---|
| ACLs | Official (CCNA 5.6) | [CCNA 13](../../ccna/13-access-control-lists/README.md) |
| Security fundamentals, L2 security, AAA, VPN concepts | Official (CCNA 5.1–5.5, 5.7, 5.8) | [CCNA 14](../../ccna/14-network-security-fundamentals/README.md) |
| QoS | Official (CCNA 4.7); Advanced (ENCOR 1.4) | [CCNA 19](../../ccna/19-qos-fundamentals/README.md), [ENCOR 10](../../ccnp-enterprise/encor/10-qos/README.md) |
| Multicast | Advanced (ENCOR 3.3.d) | [ENCOR 09](../../ccnp-enterprise/encor/09-multicast/README.md) |
| Network and infrastructure security | Advanced (ENCOR 5.1–5.4, ENARSI 3.1–3.4) | [ENCOR 14](../../ccnp-enterprise/encor/14-network-security/README.md), [ENARSI 09](../../ccnp-enterprise/enarsi/09-infrastructure-services-and-security/README.md) |

## Phase 7 — Automation, assurance and troubleshooting

| Topic | Label | Module |
|---|---|---|
| Automation and programmability | Official (CCNA 6.x) | [CCNA 17](../../ccna/17-automation-and-programmability/README.md) |
| SD-WAN and SD-Access | Advanced (ENCOR 1.2, 1.3) | [ENCOR 11](../../ccnp-enterprise/encor/11-sd-wan-architecture/README.md), [ENCOR 12](../../ccnp-enterprise/encor/12-sd-access/README.md) |
| Python, JSON, REST, NETCONF/RESTCONF, YANG, EEM | Advanced (ENCOR 4.6, 6.1–6.7) | [ENCOR 15–19](../../ccnp-enterprise/encor/README.md) |
| Network assurance (NetFlow, SPAN, IP SLA, Catalyst Center) | Advanced (ENCOR 4.1–4.5) | [ENCOR 20](../../ccnp-enterprise/encor/20-network-assurance/README.md) |
| Structured troubleshooting | Official (CCNA 1.4 and the verify objectives); Advanced (ENARSI 1.x–4.x troubleshoot objectives) | [CCNA 16](../../ccna/16-network-troubleshooting/README.md), [ENARSI 10](../../ccnp-enterprise/enarsi/10-advanced-troubleshooting/README.md), [ticket library](../../troubleshooting/README.md) |

Blueprint references in the Label column are objective or topic numbers from the registries; the exact leaf mapping of every lab is in COVERAGE.md.
