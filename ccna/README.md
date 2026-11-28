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

| # | Module | Labs | Difficulty |
|---|---|---|---|
| 01 | [Network Fundamentals](01-network-fundamentals/README.md) | [Small office network with CDP/LLDP](01-network-fundamentals/labs/ccna-lab-01-01-small-office-network/README.md) | Beginner |
| 02 | [OSI and TCP/IP Models](02-osi-and-tcpip-models/README.md) | [Encapsulation and packet walk](02-osi-and-tcpip-models/labs/ccna-lab-02-01-encapsulation-analysis/README.md) | Beginner |
| 03 | [Ethernet and Switching](03-ethernet-and-switching/README.md) | [MAC learning, counters, port security](03-ethernet-and-switching/labs/ccna-lab-03-01-mac-learning-port-security/README.md) | Beginner |
| 04 | [IPv4 and IPv6 Addressing](04-ipv4-and-ipv6-addressing/README.md) | [Dual-stack with SLAAC and EUI-64](04-ipv4-and-ipv6-addressing/labs/ccna-lab-04-01-dual-stack-addressing/README.md) | Beginner |
| 05 | [Subnetting and VLSM](05-subnetting-and-vlsm/README.md) | [VLSM design and implementation](05-subnetting-and-vlsm/labs/ccna-lab-05-01-vlsm-design/README.md) | Intermediate |
| 06 | [VLANs and Trunking](06-vlans-and-trunking/README.md) | [VLANs, access ports, 802.1Q trunking](06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md) | Beginner |
| 07 | [Inter-VLAN Routing](07-inter-vlan-routing/README.md) | [Router-on-a-stick](07-inter-vlan-routing/labs/ccna-lab-07-01-router-on-a-stick/README.md) · [Multilayer switch SVIs](07-inter-vlan-routing/labs/ccna-lab-07-02-multilayer-switch-svi/README.md) | Beginner–Intermediate |
| 08 | [STP and EtherChannel](08-stp-and-etherchannel/README.md) | [Rapid PVST+ tuning](08-stp-and-etherchannel/labs/ccna-lab-08-01-rapid-pvst-tuning/README.md) · [LACP/PAgP/static EtherChannel](08-stp-and-etherchannel/labs/ccna-lab-08-02-lacp-etherchannel/README.md) | Intermediate |
| 09 | [Static Routing](09-static-routing/README.md) | [Static, default and floating routes](09-static-routing/labs/ccna-lab-09-01-static-floating-routes/README.md) | Intermediate |
| 10 | [OSPF](10-ospf/README.md) | [Single-area OSPFv2](10-ospf/labs/ccna-lab-10-01-single-area-ospfv2/README.md) · [Point-to-point and OSPFv3](10-ospf/labs/ccna-lab-10-02-ospf-p2p-and-ospfv3/README.md) | Intermediate |
| 11 | [Wireless Networking](11-wireless-networking/README.md) | [WLC WLAN with WPA2/WPA3 and 802.1X](11-wireless-networking/labs/ccna-lab-11-01-wlc-wlan-wpa2-wpa3/README.md) | Intermediate |
| 12 | [IP Services: DHCP, DNS, NAT, NTP](12-ip-services-dhcp-dns-nat-ntp/README.md) | [DHCP/relay, DNS, NAT/PAT, NTP](12-ip-services-dhcp-dns-nat-ntp/labs/ccna-lab-12-01-dhcp-dns-nat-ntp/README.md) | Intermediate |
| 13 | [Access Control Lists](13-access-control-lists/README.md) | [Standard, extended, named, IPv6 ACLs](13-access-control-lists/labs/ccna-lab-13-01-standard-extended-ipv6-acls/README.md) | Intermediate |
| 14 | [Network Security Fundamentals](14-network-security-fundamentals/README.md) | [L2 security and device hardening](14-network-security-fundamentals/labs/ccna-lab-14-01-l2-security-device-hardening/README.md) | Intermediate |
| 15 | [Device Management](15-device-management/README.md) | [Syslog, SNMPv3, NTP, backups](15-device-management/labs/ccna-lab-15-01-syslog-snmpv3-backup/README.md) | Intermediate |
| 16 | [Network Troubleshooting](16-network-troubleshooting/README.md) | [Multi-fault troubleshooting, L1–L4](16-network-troubleshooting/labs/ccna-lab-16-01-multi-fault-troubleshooting/README.md) | Advanced |
| 17 | [Automation and Programmability](17-automation-and-programmability/README.md) | [RESTCONF, Python and Ansible](17-automation-and-programmability/labs/ccna-lab-17-01-restconf-python-ansible/README.md) | Intermediate |

**21 labs**, all `static-review`: the configurations are statically validated by
CI but have not been executed on an emulator. See [CONTRIBUTING.md](../CONTRIBUTING.md#reporting-emulator-test-results) to report a tested run.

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
