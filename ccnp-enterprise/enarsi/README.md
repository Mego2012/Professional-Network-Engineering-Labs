# ENARSI 300-410 — Implementing Cisco Enterprise Advanced Routing and Services

**Blueprint:** ENARSI **v1.1** (current as of 2026-11-28). ENARSI is a
troubleshooting-heavy concentration exam. Every module has symptom → command →
output → root-cause tables, and several labs start from deliberately broken
`configs/initial/`. Content beyond the exam (e.g. the MPLS L3VPN configuration in
module 08) is labelled *Supplementary*. Confirm the objectives on the
[official exam page](https://cisco.com/site/us/en/learn/training-certifications/certifications/enterprise/ccnp-enterprise/exams-and-training.html).

## Modules and labs

| # | Module | Scope | Labs |
|---|---|---|---|
| 01 | [Advanced OSPF Troubleshooting](01-advanced-ospf/README.md) | Exam | [Multi-Area OSPF Troubleshooting - Adjacencies, Virtual Link, Summarization and Filtering](01-advanced-ospf/labs/enarsi-lab-01-01-ospf-troubleshooting/README.md) |
| 02 | [Advanced EIGRP Troubleshooting](02-advanced-eigrp/README.md) | Exam | [EIGRP Named Mode - Authentication, Stub, Filtering, Unequal-Cost Load Balancing and Neighbor Faults](02-advanced-eigrp/labs/enarsi-lab-02-01-eigrp-named-mode/README.md) |
| 03 | [BGP Policy and Path Selection](03-bgp-policy-and-path-selection/README.md) | Exam | [BGP Path Selection for a Dual-Homed Enterprise - Weight, Local Preference, MED, Prepend and Communities](03-bgp-policy-and-path-selection/labs/enarsi-lab-03-01-bgp-path-selection/README.md) |
| 04 | [Route Maps, Prefix Lists and Route Filtering](04-route-maps-and-prefix-lists/README.md) | Exam | [Route Maps, Prefix Lists (ge/le), Distribute Lists and AS-Path Access Lists](04-route-maps-and-prefix-lists/labs/enarsi-lab-04-01-route-maps-prefix-lists/README.md) |
| 05 | [Route Redistribution](05-route-redistribution/README.md) | Exam | [Mutual Redistribution OSPF/EIGRP/BGP with Route Tags, AD Tuning and Loop Prevention](05-route-redistribution/labs/enarsi-lab-05-01-mutual-redistribution/README.md) |
| 06 | [MPLS Fundamentals](06-mpls-fundamentals/README.md) | Exam | [MPLS LDP Core over OSPF - Label Verification and a BGP-Free Core](06-mpls-fundamentals/labs/enarsi-lab-06-01-mpls-ldp-core/README.md) |
| 07 | [VPN Technologies: GRE, mGRE, NHRP, DMVPN and IPsec](07-vpn-technologies/README.md) | Exam | [Single-Hub DMVPN Phase 3 with NHRP, IPsec Protection and EIGRP over the Tunnel](07-vpn-technologies/labs/enarsi-lab-07-01-dmvpn-phase3/README.md) |
| 08 | [VRF-Lite, MPLS Layer 3 VPN and MP-BGP](08-vrf-and-mp-bgp/README.md) | Exam | [VRF-Lite with Overlapping Addresses and (Supplementary) MPLS L3VPN with MP-BGP VPNv4](08-vrf-and-mp-bgp/labs/enarsi-lab-08-01-vrf-lite-and-l3vpn/README.md) |
| 09 | [Infrastructure Services and Security](09-infrastructure-services-and-security/README.md) | Exam | [Infrastructure Services and Security - DHCPv4/v6, IPv6 FHS, uRPF, AAA, SNMPv3, Syslog, IP SLA, NetFlow, CoPP](09-infrastructure-services-and-security/labs/enarsi-lab-09-01-infrastructure-services/README.md) |
| 10 | [Advanced Troubleshooting Methodology](10-advanced-troubleshooting/README.md) | Exam | [ENARSI Capstone - Ten Multi-Protocol Troubleshooting Tickets (OSPF, EIGRP, BGP, Redistribution, DMVPN, ACLs)](10-advanced-troubleshooting/labs/enarsi-lab-10-01-capstone-troubleshooting/README.md) |

## Domain coverage

| ENARSI domain | Modules |
|---|---|
| Layer 3 technologies | [01](01-advanced-ospf/README.md), [02](02-advanced-eigrp/README.md), [03](03-bgp-policy-and-path-selection/README.md), [04](04-route-maps-and-prefix-lists/README.md), [05](05-route-redistribution/README.md) |
| VPN technologies | [06 MPLS](06-mpls-fundamentals/README.md), [07 DMVPN](07-vpn-technologies/README.md), [08 VRF](08-vrf-and-mp-bgp/README.md) |
| Infrastructure security and services | [09](09-infrastructure-services-and-security/README.md) |
| Cross-domain troubleshooting | [10 Capstone](10-advanced-troubleshooting/README.md) |

Next: apply everything in [Project 03 (multi-branch)](../../projects/03-multi-branch-corporate-network/README.md) and
[Project 06 (BGP multi-homed)](../../projects/06-bgp-multihomed-enterprise/README.md). Back to [CCNP Enterprise](../README.md)
