# ENCOR 350-401 — Implementing Cisco Enterprise Network Core Technologies

**Blueprint:** ENCOR **v1.2**, live since 2026-03-19 (checked 2026-11-28). v1.2 removed
the wireless content, so [module 13](13-enterprise-wireless/README.md) is labelled
*Supplementary*. Each module starts with a scope badge and separates exam depth
from "beyond the exam" engineering depth. Confirm the objectives on the
[official v1.2 exam topics](https://learningcontent.cisco.com/documents/marketing/exam-topics/350-401-ENCORE-v1.2.pdf).

ENCOR is the core exam for CCNP Enterprise and the qualifying exam for CCIE Enterprise Infrastructure.

## Modules and labs

| # | Module | Scope | Labs |
|---|---|---|---|
| 01 | [Advanced Layer 2 Switching](01-advanced-layer2-switching/README.md) | Exam | [MST, LACP EtherChannel and STP Protection Design](01-advanced-layer2-switching/labs/encor-lab-01-01-mst-etherchannel-stp-guards/README.md) |
| 02 | [Advanced Layer 3 Routing Concepts](02-advanced-layer3-routing/README.md) | Exam | [CEF, Administrative Distance and Policy-Based Routing](02-advanced-layer3-routing/labs/encor-lab-02-01-cef-ad-pbr/README.md) |
| 03 | [OSPF Advanced (Multi-Area OSPFv2 and OSPFv3)](03-ospf-advanced/README.md) | Exam | [Multi-Area OSPF with Totally Stubby and NSSA Areas](03-ospf-advanced/labs/encor-lab-03-01-multi-area-ospf-stub-nssa/README.md) |
| 04 | [EIGRP](04-eigrp/README.md) | Exam | [EIGRP Named Mode: Feasible Successors, Variance, Stub and Summarization](04-eigrp/labs/encor-lab-04-01-eigrp-named-mode-variance-stub/README.md) |
| 05 | [BGP Fundamentals](05-bgp/README.md) | Exam | [eBGP Multihoming, iBGP Loopback Peering and Path Selection](05-bgp/labs/encor-lab-05-01-ebgp-ibgp-path-selection/README.md) |
| 06 | [Route Redistribution](06-route-redistribution/README.md) | Supplementary | [OSPF and EIGRP Mutual Redistribution with Route Tags](06-route-redistribution/labs/encor-lab-06-01-ospf-eigrp-mutual-redistribution/README.md) |
| 07 | [First Hop Redundancy Protocols](07-first-hop-redundancy/README.md) | Exam | [HSRPv2 with Object Tracking, VRRP and GLBP Compared](07-first-hop-redundancy/labs/encor-lab-07-01-hsrp-vrrp-glbp/README.md) |
| 08 | [Virtualization: VRF, GRE, IPsec, LISP and VXLAN](08-vrf-gre-and-ipsec/README.md) | Exam | [VRF-Lite for Two Customers with GRE over IPsec and IPsec VTI](08-vrf-gre-and-ipsec/labs/encor-lab-08-01-vrf-lite-gre-ipsec-vti/README.md) |
| 09 | [IP Multicast](09-multicast/README.md) | Exam | [PIM Sparse Mode with a Static RP, IGMP, RPF and SSM](09-multicast/labs/encor-lab-09-01-pim-sm-static-rp-igmp/README.md) |
| 10 | [Quality of Service (QoS)](10-qos/README.md) | Exam | [MQC Classification and DSCP Marking, Hierarchical LLQ Shaping and Policing](10-qos/labs/encor-lab-10-01-mqc-dscp-llq-policing-shaping/README.md) |
| 11 | [Cisco Catalyst SD-WAN Architecture](11-sd-wan-architecture/README.md) | Exam | [SD-WAN Underlay, Per-Transport Overlay Tunnels and Policy Design](11-sd-wan-architecture/labs/encor-lab-11-01-sdwan-underlay-and-policy-design/README.md) |
| 12 | [Cisco SD-Access (Campus Fabric)](12-sd-access/README.md) | Exam | [LISP Fabric over an IS-IS Routed Underlay (SD-Access Building Blocks)](12-sd-access/labs/encor-lab-12-01-lisp-fabric-isis-underlay/README.md) |
| 13 | [Enterprise Wireless (RF, Roaming, WLC and AP Modes, 802.1X/WPA3)](13-enterprise-wireless/README.md) | Supplementary | [Catalyst 9800 WPA3-Enterprise and Guest WLANs with Switch Integration](13-enterprise-wireless/labs/encor-lab-13-01-c9800-wpa3-enterprise/README.md) |
| 14 | [Network Security: Device Access, Infrastructure Protection and NAC](14-network-security/README.md) | Exam | [Infrastructure Security — AAA, iACL, CoPP, uRPF and 802.1X/MAB](14-network-security/labs/encor-lab-14-01-infrastructure-security/README.md) |
| 15 | [Infrastructure Automation and Configuration Management](15-infrastructure-automation/README.md) | Exam | [Ansible Configuration Management for Cisco IOS Routers](15-infrastructure-automation/labs/encor-lab-15-01-ansible-config-management/README.md) |
| 16 | [Python for Network Engineers](16-python-for-network-engineers/README.md) | Exam | [Python SSH Automation with Netmiko and Paramiko](16-python-for-network-engineers/labs/encor-lab-16-01-netmiko-paramiko-automation/README.md) |
| 17 | [REST APIs for Network Automation](17-rest-apis/README.md) | Exam | [REST APIs with Python requests — RESTCONF CRUD and JSON Parsing](17-rest-apis/labs/encor-lab-17-01-restconf-requests-json/README.md) |
| 18 | [NETCONF and RESTCONF](18-netconf-and-restconf/README.md) | Exam | [NETCONF with ncclient and RESTCONF on IOS-XE](18-netconf-and-restconf/labs/encor-lab-18-01-netconf-ncclient-restconf/README.md) |
| 19 | [YANG Data Models](19-yang-models/README.md) | Exam | [YANG Models — pyang Trees, Native vs IETF vs OpenConfig, XPath Filters](19-yang-models/labs/encor-lab-19-01-yang-pyang-models-xpath/README.md) |
| 20 | [Network Assurance: Monitoring, Telemetry and Troubleshooting Methodology](20-network-assurance/README.md) | Exam | [Network Assurance — IP SLA Failover, Flexible NetFlow, SPAN/ERSPAN, SNMPv3 and Telemetry](20-network-assurance/labs/encor-lab-20-01-assurance-netflow-sla-telemetry/README.md) |

## Domain coverage

| ENCOR domain | Modules |
|---|---|
| Architecture | [11 SD-WAN](11-sd-wan-architecture/README.md), [12 SD-Access](12-sd-access/README.md), [10 QoS](10-qos/README.md), [02 L3 forwarding](02-advanced-layer3-routing/README.md) |
| Virtualization | [08 VRF, GRE and IPsec](08-vrf-gre-and-ipsec/README.md) |
| Infrastructure | [01](01-advanced-layer2-switching/README.md), [03](03-ospf-advanced/README.md), [04](04-eigrp/README.md), [05](05-bgp/README.md), [07](07-first-hop-redundancy/README.md), [09](09-multicast/README.md) |
| Network Assurance | [20 Network Assurance](20-network-assurance/README.md) |
| Security | [14 Network Security](14-network-security/README.md) |
| Automation | [15](15-infrastructure-automation/README.md), [16](16-python-for-network-engineers/README.md), [17](17-rest-apis/README.md), [18](18-netconf-and-restconf/README.md), [19](19-yang-models/README.md) |
| Supplementary | [06 Redistribution](06-route-redistribution/README.md) (ENARSI topic), [13 Wireless](13-enterprise-wireless/README.md) (removed in v1.2) |

All labs are `static-review`. Labs that need licensed controllers (SD-WAN Manager,
Catalyst Center) or physical access points say exactly which steps require Cisco
dCloud, the DevNet Sandbox or licensed images.

Next: [ENARSI](../enarsi/README.md) · Back to [CCNP Enterprise](../README.md)
