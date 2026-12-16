# Gap Analysis — Fortinet NSE 7 - Secure Networking 7.6 Architect

Registry: [`certifications/fortinet-nse7-secure-networking-7.6.yaml`](../../certifications/fortinet-nse7-secure-networking-7.6.yaml) · Track: `firewalls/` (**does not exist yet**)
Generated from `python3 tools/coverage.py --gaps fortinet-nse7-secure-networking-7.6` on 2026-12-16.

**No curriculum exists yet.** The certification was registered on 2026-12-16 as part of the new security track ([security learning path](../learning-path/SECURITY-PATH.md)); no module, lab, question or book exists for it.

The registry holds the public exam description of *Fortinet NSE 7 - Secure Networking 7.6 Architect* (status 'Available'): 5 domains and 15 tasks. Fortinet does not number the topics; ids are assigned by this project in published order. Weights are published as ranges (see the registry `notes`). Each task's official 'Details' are part of the objective text. Module numbers continue after the 11 modules proposed for NSE 4 in the [NSE 4 gap analysis](fortinet-nse4-fortios-7.6.md), because NSE 7 builds on them.

## Summary

| Metric | Value |
|---|---|
| Domains | 5 |
| Objectives | 15 |
| Topics (leaf objectives) | 15 |
| Topics with theory | 0 |
| Topics with ≥ 1 lab | 0 |
| Topics complete | 0 |
| Topics missing (no theory, no lab) | 15 |
| Labs mapped | 0 |
| **Completion** | **0.0 %** |

Domains: 1.0 System configuration and SD-WAN setup; 2.0 Central management; 3.0 Security profiles; 4.0 Rules and routing; 5.0 Advanced IPsec.

## Lab platform

- **FortiGate VM** with the permanent evaluation licence is limited (1 vCPU, 2 GB RAM, 3 data interfaces, low-encryption ciphers, no FortiGuard updates); several NSE 7 tasks need more interfaces and devices, so most labs need **30-day trial licences** from a Fortinet partner or Fortinet's hosted labs. Confirm current limits in the FortiOS 7.6 documentation before writing `requirements`.
- **FortiManager VM and FortiAnalyzer VM** (7.6) trials for central management, ZTP, SD-WAN overlay templates, IPsec templates and the VPN manager (2.x, 5.x).
- **GNS3/EVE-NG** with three to five FortiGate VMs (hub, spokes, two ISPs) for SD-WAN, ADVPN, OSPF and BGP (1.4, 4.x, 5.x); not CML-Free compatible.
- **FortiNAC/FortiNDR** integrations (1.1) need trials or are taught as configuration-only labs; state this in `requirements`.

## Missing topics (no theory and no labs)

| Id | Official text | Proposed module |
|---|---|---|
| 1.1 | Implement the Fortinet Security Fabric: Fabric Connectors versus external connectors; Automation Stitches; Use cases—SAML single sign-on (SSO) in the Security Fabric, automated quarantine with Security Fabric and indicator of compromise (IoC) detection; Use cases—integrating FortiNAC with dynamic firewall addressing, adding FortiNDR (formerly FortiAI) to the Security Fabric; Use cases—FortiGate automation for configuration backups, running CLI scripts for high CPU scenarios | **NEW** `firewalls/fortigate/12-security-fabric-and-automation` |
| 1.2 | Configure different operation modes for a high availability (HA) cluster: FortiGate Clustering Protocol (FGCP); Active-active load balancing; Extension of FGCP—virtual clustering; Virtual MAC addresses; Ethernet types and sync optimization; Use cases—VDOM partitioning (high traffic volume); FortiGate Session Life Support Protocol (FGSP); Sample FGSP standalone sync; Standalone sync—coverage and limits; Use cases—session synchronization encryption using IPsec tunnels, inspection with asymmetric traffic―layer 2, inspection with asymmetric traffic for cloud environments; Effective HA: FGCP, FGSP, VRRP insights | **NEW** `firewalls/fortigate/13-advanced-ha-fgcp-fgsp` |
| 1.3 | Implement enterprise networks using VLANs and VDOMs: VLANs on FortiGate; Virtual LAN switch; VDOM types; Use cases—segmentation through VLANs, internet access through inter-VDOM routing | **NEW** `firewalls/fortigate/14-vlans-and-vdoms` |
| 1.4 | Deploy an enterprise SD-WAN setup: SD-WAN fundamentals; SD-WAN basic components; Architecture components; Use case identification; SD-WAN direct internet access (DIA): DIA topologies, DIA best practices and recommended settings; Use cases—basic SD-WAN DIA setup; SD-WAN basic monitoring; SD-WAN traffic distribution and member health; SD-WAN widgets; SD-WAN traffic logs and events | **NEW** `firewalls/fortigate/15-sd-wan-setup-and-monitoring` |
| 2.1 | Implement branch configuration deployments: Zero-touch provisioning (ZTP) of SD-WAN branches; ZTP basics; Device deployment with ZTP; Device blueprints and using CSV files to import devices | **NEW** `firewalls/fortigate/16-fortimanager-ztp-and-sd-wan-orchestration` |
| 2.2 | Use SD-WAN Manager and overlay orchestration: FortiManager features for SD-WAN; SD-WAN management on FortiManager; Metadata variable configuration and use; SD-WAN core settings on FortiManager; Planning SD-WAN deployment with FortiManager; Key deployment elements; New SD-WAN deployments with a dedicated FortiManager; Converting a topology for SD-WAN with FortiManager; Templates and template groups; IPsec configuration with FortiManager; Describing IPsec templates available on FortiManager; Using IPsec templates to configure hub-and-spoke IPsec VPNs; Configuring IPsec interfaces as SD-WAN members; SD-WAN overlay template—FortiManager SD-WAN overlay template; Use cases | **NEW** `firewalls/fortigate/16-fortimanager-ztp-and-sd-wan-orchestration` |
| 3.1 | Manage SSL/SSH inspection profiles: Multiple clients connecting to multiple servers versus protecting SSL servers; SSL strategies—certificate inspection versus full inspection; Server certificate server name indication (SNI) check feature; Dealing with false positive events; HTTP and HTTPS code injection; Use cases—certificate errors on FortiGate | **NEW** `firewalls/fortigate/17-ssl-inspection-and-profile-tuning` |
| 3.2 | Use a combination of web filtering, application control, intrusion prevention system (IPS), and Internet Service Database (ISDB) to secure the network: Impact on firewall performance; Security profiles—device performance; Use cases: protecting server and client targets, false positive events, HTTP and HTTPS code injection, IPS sensors using CVE patterns | **NEW** `firewalls/fortigate/17-ssl-inspection-and-profile-tuning` |
| 4.1 | Implement OSPF to route enterprise traffic: OSPF overview, access lists, prefix lists, route maps, protocol redistribution; OSPF over IPsec, OSPF equal-cost multi-path (ECMP); Use cases | **NEW** `firewalls/fortigate/18-ospf-and-bgp-on-fortigate` |
| 4.2 | Implement BGP to route enterprise traffic: BGP overview; Access lists, prefix lists, route maps, protocol redistribution; ECMP with BGP routes; Loopback interfaces as BGP sources; The neighbor-group command; Optimizing BGP for rapid convergence: BGP convergence, route reflectors, BFD parameter, the graceful-restart command; Use cases | **NEW** `firewalls/fortigate/18-ospf-and-bgp-on-fortigate` |
| 4.3 | Design SD-WAN rules: User-defined SD-WAN rules; SD-WAN rule lookup process; SD-WAN for local-out traffic; Implicit SD-WAN rule; Monitoring SD-WAN rule status; SD-WAN rule strategies; SD-WAN rule traffic matching criteria; Application steering and application learning phases; Internet services as destination criteria; Preferred member election based on strategy; Advantage given to higher priority members | **NEW** `firewalls/fortigate/19-sd-wan-rules-and-routing` |
| 4.4 | Configure SD-WAN routing: Key routing principles in SD-WAN; Policy routes; Route lookup process; Member static routes; Static routes for zones; Member probe routes; Session tables; Different protocol states; Common session flags; Session reevaluation and triggers; Routing changes in SNAT sessions; Routing designing for SD-WAN; Routing considerations; Determining which type of routing and routing protocols to use | **NEW** `firewalls/fortigate/19-sd-wan-rules-and-routing` |
| 5.1 | Implement IPsec VPN IKE version 2: Mastering IPsec topology design; Best practices—Dead Peer Detection (DPD) modes; Impact of outbound network address translation (NAT) for IPsec interfaces with no IP addresses; OpenSSL for IPsec VPNs; IPsec aggregate for redundancy and traffic load balancing; Overlapping routes in remote VPNs; Maximum transmission unit (MTU) issues in IPsec tunnels; Network performance optimization: MTU, TCP maximum segment size (MSS), and IPsec fragmentation; IPsec networks with FortiManager IPsec templates; IPsec templates; IPsec templates autorouting; Metadata variables in IPsec templates; IPsec template single and dual hub-and-spoke topology; The VPN manager and IPsec templates; Hardware offload with IPsec encryption and decryption, forward error correction (FEC), the session NPU-Flag field; Dual-hub topologies; SD-WAN with dual-hub topologies; Dual-hub options in the SD-WAN overlay template; Configuration specifics for large topologies; BGP routing and self-healing; BGP advanced options for SD-WAN; Routing options for dual-hub topologies; SD-WAN self-healing; Multiregion topologies and large deployments; Use cases for SD-WAN multiregion topologies; Routing specifics for multiregion topologies; MSSP deployments with SD-WAN; VRF-aware overlays; Use cases | **NEW** `firewalls/fortigate/20-ipsec-ikev2-and-large-topologies` |
| 5.2 | Configure IPsec multihub, multiregion, and large deployments: Dual-hub topologies and use cases; Dual-hub options in the SD-WAN overlay template; Configuration specifics for large topologies; BGP routing and self-healing; BGP advanced options for SD-WAN; Routing options for dual-hub topologies; SD-WAN self-healing; Multiregion topologies and large deployments; Use cases—SD-WAN multiregion topologies; Routing specifics for multiregion topologies; Common MSSP deployments with SD-WAN; VRF-aware overlays | **NEW** `firewalls/fortigate/20-ipsec-ikev2-and-large-topologies` |
| 5.3 | Implement ADVPN to enable on-demand VPN tunnels between sites: ADVPN operation and requirements; ADVPN in a hub-and-spoke network; ADVPN shortcut negotiation; ADVPN on FortiManager; Fortinet auto-discovery VPN (ADVPN) using FortiGate or FortiManager; Hub-and-spoke topologies using ADVPN with IBGP dual hub-and-spoke topologies using ADVPN with IBGP and EBGP; ADVPN using the FortiManager VPN manager; ADVPN using FortiManager IPsec templates; SD-WAN support for ADVPN; ADVPN 2.0 overlay placeholders; Designing a network with SD-WAN and ADVPN; Shortcut timeout, delay for shortcut failback, dependent shortcuts; Alternative overlay and routing designs for ADVPN; BGP on loopback design; ADVPN without BGP route reflection; Dynamic BGP; Use cases—ADVPN 1.0 challenges, ADVPN 2.0 | **NEW** `firewalls/fortigate/21-advpn` |

## Proposed modules — 3 lab ideas per module

One module can cover several objectives, but the 3-lab rule is counted per topic: each lab's `objectives` must list every topic it practises, and every topic needs labs at the fundamentals, intermediate and advanced levels.

| Module | Objectives | Fundamentals | Intermediate | Advanced |
|---|---|---|---|---|
| `12-security-fabric-and-automation` | 1.1 | Build a Security Fabric (root FortiGate, downstream FortiGate, FortiAnalyzer) and compare Fabric and external connectors | Automation stitches: configuration backup, CLI script on high CPU, IoC-triggered quarantine | SAML SSO across the Fabric and dynamic addressing from FortiNAC (or configuration-only if no trial) |
| `13-advanced-ha-fgcp-fgsp` | 1.2 | FGCP active-active cluster, virtual MAC and sync optimisation | Virtual clustering with VDOM partitioning; FGSP standalone session sync | Asymmetric traffic inspection with FGSP and encrypted session sync over IPsec; choose FGCP/FGSP/VRRP for given designs |
| `14-vlans-and-vdoms` | 1.3 | VLANs and virtual LAN switch on FortiGate | Multi-VDOM segmentation with inter-VDOM routing for internet access | Troubleshoot VDOM and VLAN faults (wrong VDOM, missing inter-VDOM link, policy gaps) |
| `15-sd-wan-setup-and-monitoring` | 1.4 | SD-WAN members, zones and DIA with two ISPs | Performance SLAs, member health and the SD-WAN widgets | Diagnose DIA problems from SD-WAN traffic logs and events |
| `16-fortimanager-ztp-and-sd-wan-orchestration` | 2.1, 2.2 | Register devices and deploy a branch with ZTP and a device blueprint (CSV import) | SD-WAN Manager: metadata variables, templates and template groups, SD-WAN core settings | Overlay orchestration with the SD-WAN overlay template; convert an existing topology to SD-WAN with FortiManager |
| `17-ssl-inspection-and-profile-tuning` | 3.1, 3.2 | Certificate versus full SSL inspection, SNI check, protecting SSL servers | Combine web filtering, application control, IPS (CVE-based sensors) and ISDB for client and server targets | False positives, HTTP/HTTPS code injection, certificate errors and the performance impact of security profiles |
| `18-ospf-and-bgp-on-fortigate` | 4.1, 4.2 | OSPF with prefix lists, route maps and redistribution; OSPF over IPsec with ECMP | BGP with loopback sources, neighbor groups, route maps and ECMP | Fast convergence: route reflectors, BFD and graceful restart under failure |
| `19-sd-wan-rules-and-routing` | 4.3, 4.4 | SD-WAN rules: lookup order, implicit rule, matching criteria and strategies | Application steering, internet services as destinations and local-out traffic | Routing for SD-WAN: policy routes, member/zone static routes, session table flags and session reevaluation after route changes |
| `20-ipsec-ikev2-and-large-topologies` | 5.1, 5.2 | IKEv2 hub-and-spoke with DPD, IPsec aggregate and MTU/MSS tuning | IPsec templates and the VPN manager on FortiManager; dual-hub topologies with BGP and self-healing | Multiregion and MSSP designs, VRF-aware overlays and hardware offload (NPU flags) troubleshooting |
| `21-advpn` | 5.3 | ADVPN in a hub-and-spoke network: shortcut negotiation | ADVPN with iBGP/eBGP dual hub, BGP on loopback and dynamic BGP, via FortiManager templates | ADVPN 2.0 and SD-WAN integration: shortcut timeouts, failback and alternative overlay designs |

## Retired or changed objectives

- Nothing in the repository teaches this certification yet, so no retired content needs to be removed.
- Re-check the official source before each module is written; the registry `source` records the URL and retrieval date.
