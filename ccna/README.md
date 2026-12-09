# CCNA 200-301 Track

**Blueprint:** Cisco CCNA 200-301 **v1.1** is the current exam (checked 2026-11-28).
Cisco published the **v2.0** exam topics in May 2026, and the v2.0 exam replaces
v1.1 on **2027-02-03**, with more hands-on automation (including Ansible).
Module 17 summarises the v2.0 changes. Always confirm on the
[official exam page](https://www.cisco.com/site/us/en/learn/training-certifications/exams/ccna.html).

## Blueprint domains → modules

| Domain (v1.1 weight) | Modules |
|---|---|
| 1.0 Network Fundamentals (20%) | [01](01-network-fundamentals/README.md), [02](02-osi-and-tcpip-models/README.md), [03](03-ethernet-and-switching/README.md), [04](04-ipv4-and-ipv6-addressing/README.md), [05](05-subnetting-and-vlsm/README.md) |
| 2.0 Network Access (20%) | [06](06-vlans-and-trunking/README.md), [07](07-inter-vlan-routing/README.md), [08](08-stp-and-etherchannel/README.md), [11](11-wireless-networking/README.md) |
| 3.0 IP Connectivity (25%) | [09](09-static-routing/README.md), [10](10-ospf/README.md) |
| 4.0 IP Services (10%) | [12](12-ip-services-dhcp-dns-nat-ntp/README.md), [15](15-device-management/README.md) |
| 5.0 Security Fundamentals (15%) | [13](13-access-control-lists/README.md), [14](14-network-security-fundamentals/README.md) |
| 6.0 Automation and Programmability (10%) | [17](17-automation-and-programmability/README.md) |
| Cross-domain skill | [16 — Network Troubleshooting](16-network-troubleshooting/README.md) |

## Modules and labs

<!-- labs-table:start -->
| Topic | 1 Fundamentals | 2 Intermediate | 3 Advanced |
|---|---|---|---|
| [Module 01 — Network Fundamentals](01-network-fundamentals/README.md) | [Small Office Network with CDP and LLDP Verification](01-network-fundamentals/labs/ccna-lab-01-01-small-office-network/README.md) | [Branch Office with Two Subnets, Local DNS and Network Documentation](01-network-fundamentals/labs/ccna-lab-01-02-branch-two-subnets-dns/README.md) | [Diagnosing a Mis-Cabled and Mis-Addressed Office Network](01-network-fundamentals/labs/ccna-lab-01-03-office-fault-diagnosis/README.md) |
| [Module 02 — OSI and TCP/IP Models](02-osi-and-tcpip-models/README.md) | [Encapsulation and Packet Walk Analysis across a Routed Path](02-osi-and-tcpip-models/labs/ccna-lab-02-01-encapsulation-analysis/README.md) | [TCP and UDP Behaviour, Ports, ARP and ICMP with Packet Captures](02-osi-and-tcpip-models/labs/ccna-lab-02-02-transport-ports-mtu/README.md) | [End-to-End Path Failure Isolation, Layer by Layer](02-osi-and-tcpip-models/labs/ccna-lab-02-03-layered-path-isolation/README.md) |
| [Module 03 — Ethernet and Switching](03-ethernet-and-switching/README.md) | [MAC Learning, Interface Counters and Port Security](03-ethernet-and-switching/labs/ccna-lab-03-01-mac-learning-port-security/README.md) | [Access-Port Standards, Storm Control and MAC Address Table Management](03-ethernet-and-switching/labs/ccna-lab-03-02-interface-tuning-storm-control/README.md) | [Err-Disabled Ports, Violation Handling and MAC Flapping Investigation](03-ethernet-and-switching/labs/ccna-lab-03-03-errdisable-mac-flapping/README.md) |
| [Module 04 — IPv4 and IPv6 Addressing](04-ipv4-and-ipv6-addressing/README.md) | [Dual-Stack IPv4 and IPv6 Addressing with SLAAC and EUI-64](04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-01-dual-stack-addressing/README.md) | [IPv6 Addressing Plan with Stateless and Stateful DHCPv6 and Static Routes](04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-02-ipv6-dhcpv6-static-routing/README.md) | [Dual-Stack Troubleshooting — Prefix, Gateway and Router Advertisement Faults](04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-03-dual-stack-troubleshooting/README.md) |
| [Module 05 — Subnetting and VLSM](05-subnetting-and-vlsm/README.md) | [VLSM Addressing Plan Design and Implementation](05-subnetting-and-vlsm/labs/ccna-lab-05-01-vlsm-design/README.md) | [Route Summarization and Supernetting on a Multi-Router WAN](05-subnetting-and-vlsm/labs/ccna-lab-05-02-route-summarization/README.md) | [Re-addressing a Merged Company with Overlapping and Exhausted Subnets](05-subnetting-and-vlsm/labs/ccna-lab-05-03-readdressing-overlap/README.md) |
| [Module 06 — VLANs and Trunking](06-vlans-and-trunking/README.md) | [VLANs, Access Ports and 802.1Q Trunking](06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md) | [VTP Domains, Voice VLAN and a Dedicated Management VLAN](06-vlans-and-trunking/labs/ccna-lab-06-02-vtp-voice-management-vlan/README.md) | [Multi-Switch VLAN and Trunk Fault Hunt](06-vlans-and-trunking/labs/ccna-lab-06-03-multi-switch-vlan-fault-hunt/README.md) |
| [Module 07 — Inter-VLAN Routing](07-inter-vlan-routing/README.md) | [Router-on-a-Stick Inter-VLAN Routing](07-inter-vlan-routing/labs/ccna-lab-07-01-router-on-a-stick/README.md) | [Inter-VLAN Routing on a Multilayer Switch with SVIs and a Routed Uplink](07-inter-vlan-routing/labs/ccna-lab-07-02-multilayer-switch-svi/README.md) | [Inter-VLAN Routing Fault Hunt - ROAS, SVIs and DHCP Relay](07-inter-vlan-routing/labs/ccna-lab-07-03-inter-vlan-fault-hunt/README.md) |
| [Module 08 — STP and EtherChannel](08-stp-and-etherchannel/README.md) | [Rapid PVST+ Root Tuning, PortFast, BPDU Guard and Root Guard](08-stp-and-etherchannel/labs/ccna-lab-08-01-rapid-pvst-tuning/README.md) | [LACP, PAgP and Static EtherChannel (Layer 2 and Layer 3)](08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md) | [Redundant Layer 2 Design - Failure Drills and Latent-Fault Analysis](08-stp-and-etherchannel/labs/ccna-lab-08-03-l2-failure-analysis/README.md) |
| [Module 09 — Static Routing](09-static-routing/README.md) | [IPv4 and IPv6 Static, Default, Host and Floating Static Routes](09-static-routing/labs/ccna-lab-09-01-static-floating-routes/README.md) | [Multi-Site Static Routing with Summary, Default and Discard Routes (IPv4/IPv6)](09-static-routing/labs/ccna-lab-09-02-multisite-summary-routes/README.md) | [Static Routing Troubleshooting - Next-Hop Faults and Floating-Static Failover Failure](09-static-routing/labs/ccna-lab-09-03-static-failover-troubleshooting/README.md) |
| [Module 10 — OSPF (Open Shortest Path First)](10-ospf/README.md) | [Single-area OSPFv2: DR/BDR election, cost tuning and default route](10-ospf/labs/ccna-lab-10-01-single-area-ospfv2/README.md) | [OSPF point-to-point network type with interface-level OSPFv2 and OSPFv3](10-ospf/labs/ccna-lab-10-02-ospf-p2p-and-ospfv3/README.md) | [OSPFv2 Area 0 Troubleshooting - Neighbours, DR/BDR, Cost and Default Route](10-ospf/labs/ccna-lab-10-03-ospf-troubleshooting/README.md) |
| [Module 11 — Wireless Networking](11-wireless-networking/README.md) | [WLC-based WLAN with WPA2/WPA3-PSK and an 802.1X enterprise SSID](11-wireless-networking/labs/ccna-lab-11-01-wlc-wlan-wpa2-wpa3/README.md) | [Campus WLC Integration - LAG, DHCP Relay, AP Groups, Guest Isolation and a FlexConnect Branch](11-wireless-networking/labs/ccna-lab-11-02-campus-wlc-integration/README.md) | [Wireless Troubleshooting - AP Join, VLAN Mapping, RADIUS/802.1X and Guest Isolation Faults](11-wireless-networking/labs/ccna-lab-11-03-wireless-troubleshooting/README.md) |
| [Module 12 — IP Services: DHCP, DNS, NAT and NTP](12-ip-services-dhcp-dns-nat-ntp/README.md) | [DHCP server and relay, DNS client, static NAT with PAT, and authenticated NTP](12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-01-dhcp-dns-nat-ntp/README.md) | [Multi-Subnet NAT/PAT with Port Forwarding, NTP Hierarchy and Syslog Timestamps](12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-02-multi-subnet-nat-ntp-syslog/README.md) | [IP Services Fault Hunt - DHCP Relay, NAT ACL, DNS Option and NTP Authentication](12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-03-ip-services-troubleshooting/README.md) |
| [Module 13 — Access Control Lists (ACLs)](13-access-control-lists/README.md) | [Standard, extended, named and IPv6 ACLs with correct placement](13-access-control-lists/labs/ccna-lab-13-01-standard-extended-ipv6-acls/README.md) | [Edge, DMZ and management-plane protection with extended and time-based ACLs](13-access-control-lists/labs/ccna-lab-13-02-mgmt-plane-dmz-acls/README.md) | [ACL fault hunt: ordering, direction, wildcards, ports and hit counters](13-access-control-lists/labs/ccna-lab-13-03-acl-fault-hunt/README.md) |
| [Module 14 — Network Security Fundamentals](14-network-security-fundamentals/README.md) | [Layer 2 security (port security, DHCP snooping, DAI) and device hardening](14-network-security-fundamentals/labs/ccna-lab-14-01-l2-security-device-hardening/README.md) | [Centralised AAA with RADIUS, local fallback, SSH hardening and 802.1X port authentication](14-network-security-fundamentals/labs/ccna-lab-14-02-aaa-radius-8021x/README.md) | [Layer 2 security incident: detect, collect evidence and contain a rogue DHCP server and ARP spoofing](14-network-security-fundamentals/labs/ccna-lab-14-03-l2-attack-incident-response/README.md) |
| [Module 15 — Device Management](15-device-management/README.md) | [Management plane baseline: syslog, SNMPv3, NTP, CDP/LLDP and configuration backup](15-device-management/labs/ccna-lab-15-01-syslog-snmpv3-backup/README.md) | [Configuration archive, change logging, safe rollback and IOS image, boot and licence verification](15-device-management/labs/ccna-lab-15-02-config-archive-image-lifecycle/README.md) | [Management-plane outage recovery: lost SSH, broken NTP, syslog and SNMP, config-register and password recovery](15-device-management/labs/ccna-lab-15-03-mgmt-plane-outage-recovery/README.md) |
| [Module 16 — Network Troubleshooting](16-network-troubleshooting/README.md) | [Structured troubleshooting basics: one fault per layer on a small routed network](16-network-troubleshooting/labs/ccna-lab-16-02-layered-fault-isolation/README.md) | [Troubleshooting toolkit: extended ping, traceroute, conditional debug, IP SLA and ticket documentation](16-network-troubleshooting/labs/ccna-lab-16-03-tools-sla-ticketing/README.md) | [Structured multi-fault troubleshooting across Layers 1 to 4](16-network-troubleshooting/labs/ccna-lab-16-01-multi-fault-troubleshooting/README.md) |
| [Module 17 — Automation and Programmability](17-automation-and-programmability/README.md) | [Data formats for automation: JSON, YAML and YANG-modelled interface data with Python (offline)](17-automation-and-programmability/labs/ccna-lab-17-02-json-yaml-data-models/README.md) | [RESTCONF with Python requests and Ansible on IOS-XE](17-automation-and-programmability/labs/ccna-lab-17-01-restconf-python-ansible/README.md) | [Intent-based configuration pipeline: validate, plan, deploy, verify, idempotency and automatic rollback over RESTCONF](17-automation-and-programmability/labs/ccna-lab-17-03-config-pipeline-rollback/README.md) |

**17 topics · 51 labs.** All labs are `static-review`: statically validated in CI, not executed on an emulator. Each topic has three levels under the [3-lab rule](../docs/conventions/STYLE-GUIDE.md#lab-rule).
<!-- labs-table:end -->

## Suggested schedule (12 weeks, ~8 h/week)

| Week | Modules | Milestone |
|---|---|---|
| 1 | 01–02 | Build and describe a small office network |
| 2 | 03–04 | Explain switching and dual-stack addressing |
| 3 | 05 | Subnet any /8–/30 block in under 60 seconds |
| 4 | 06–07 | Multi-VLAN network with inter-VLAN routing |
| 5 | 08 | Redundant switched network without loops |
| 6 | 09–10 | Routed network with static routes and OSPF |
| 7 | 11–12 | Wireless and IP services |
| 8 | 13–14 | Secure the network |
| 9 | 15, 17 | Management and automation |
| 10 | 16 + [troubleshooting tickets](../troubleshooting/README.md) | Fix faults without the solution |
| 11 | [Project 01](../projects/01-small-business-network/README.md) | Integrate everything |
| 12 | Review knowledge checks; official practice exam | Exam ready |

## Next step

Continue to [CCNP Enterprise](../ccnp-enterprise/README.md) or apply your skills in the
[Small Business](../projects/01-small-business-network/README.md) and
[Medium Enterprise](../projects/02-medium-enterprise-network/README.md) projects.
