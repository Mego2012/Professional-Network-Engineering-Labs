# Glossary

Alphabetical reference of terms used across the academy. Arabic equivalents are
given where a standard translation is commonly used.

| Term | Meaning | العربية |
|---|---|---|
| AAA | Authentication, Authorization and Accounting; centralized access control for devices and users (RADIUS, TACACS+) | المصادقة والتفويض والمحاسبة |
| ABR | Area Border Router: OSPF router with interfaces in area 0 and another area | موجّه حدود المنطقة |
| ACL | Access Control List: ordered permit/deny rules evaluated top-down with an implicit deny at the end | قائمة التحكم بالوصول |
| AD (routing) | Administrative Distance: trustworthiness of a route source (connected 0, static 1, eBGP 20, EIGRP 90, OSPF 110, iBGP 200) | المسافة الإدارية |
| AD DS | Active Directory Domain Services: Microsoft's directory service | خدمات مجال الدليل النشط |
| AGDLP | Accounts → Global groups → Domain Local groups → Permissions; the recommended AD group nesting | |
| ARP | Address Resolution Protocol: resolves IPv4 addresses to MAC addresses | بروتوكول تحليل العناوين |
| AS / ASN | Autonomous System (Number): a routing domain under one administration (BGP) | النظام المستقل |
| ASBR | Autonomous System Boundary Router: injects external routes into OSPF | |
| BDR / DR | Backup / Designated Router: OSPF routers that reduce adjacencies on multi-access segments | الموجّه المعيّن |
| BFD | Bidirectional Forwarding Detection: sub-second link-failure detection for routing protocols | |
| BGP | Border Gateway Protocol: the path-vector routing protocol of the Internet | |
| BPDU | Bridge Protocol Data Unit: STP control frame | |
| CEF | Cisco Express Forwarding: FIB + adjacency table used for hardware/software switching | |
| CDP / LLDP | Cisco Discovery Protocol / Link Layer Discovery Protocol (IEEE 802.1AB) | |
| CoPP | Control Plane Policing: rate-limits traffic destined to the router CPU | |
| CSV | Cluster Shared Volume: volume simultaneously accessible by all failover-cluster nodes | |
| DAI | Dynamic ARP Inspection: validates ARP against the DHCP snooping binding table | فحص ARP الديناميكي |
| DC | Domain Controller | وحدة تحكم المجال |
| DFS-N / DFSR | Distributed File System Namespaces / Replication | |
| DHCP snooping | Switch feature that blocks rogue DHCP servers and builds an IP-MAC binding table | |
| DMVPN | Dynamic Multipoint VPN: mGRE + NHRP + IPsec for scalable hub-and-spoke/spoke-to-spoke tunnels | |
| DSCP | Differentiated Services Code Point: 6-bit QoS marking in the IP header | |
| DTP | Dynamic Trunking Protocol: Cisco trunk negotiation (disable it on production ports) | |
| ECMP | Equal-Cost Multi-Path routing | |
| EIGRP | Enhanced Interior Gateway Routing Protocol: advanced distance-vector protocol using DUAL | |
| EtherChannel | Bundling of parallel links into one logical link (LACP, PAgP, static) | تجميع الروابط |
| FHRP | First Hop Redundancy Protocol (HSRP, VRRP, GLBP): virtual default gateway | بروتوكول تكرار البوابة |
| FSMO | Flexible Single Master Operations: five special AD DC roles | أدوار العمليات الرئيسية |
| GC | Global Catalog: partial, forest-wide replica of all AD objects | الكتالوج العام |
| gMSA | Group Managed Service Account: AD account with automatic password rotation for services | |
| GPO | Group Policy Object | كائن نهج المجموعة |
| GRE | Generic Routing Encapsulation: tunnelling protocol (IP protocol 47) | |
| HSRP | Hot Standby Router Protocol: Cisco FHRP | |
| IPAM | IP Address Management (Windows Server feature) | إدارة عناوين IP |
| IPsec | Suite for authenticated/encrypted IP (IKE, ESP, AH) | |
| iSCSI | SCSI over TCP/IP block storage | |
| JEA | Just Enough Administration: constrained PowerShell remoting endpoints | |
| KCC | Knowledge Consistency Checker: builds AD replication topology | |
| Kerberos | Ticket-based authentication protocol used by AD (TGT, service tickets, KDC) | |
| LACP | Link Aggregation Control Protocol (IEEE 802.3ad/802.1AX) | |
| LAPS | Local Administrator Password Solution | |
| LDP | Label Distribution Protocol (MPLS) | |
| LSA | Link-State Advertisement (OSPF) | |
| MED | Multi-Exit Discriminator: BGP attribute that suggests the preferred entry point to a neighbour AS | |
| MPLS | Multiprotocol Label Switching | |
| MST | Multiple Spanning Tree (IEEE 802.1s) | |
| NAT / PAT | Network / Port Address Translation | ترجمة العناوين |
| NETCONF / RESTCONF | Model-driven programmatic interfaces using YANG (SSH/XML and HTTPS/JSON-XML) | |
| NHRP | Next Hop Resolution Protocol (DMVPN) | |
| NPS | Network Policy Server: Microsoft's RADIUS server | |
| NSSA | Not-So-Stubby Area: OSPF stub area that may contain an ASBR (type-7 LSAs) | |
| NTP | Network Time Protocol | بروتوكول توقيت الشبكة |
| OSPF | Open Shortest Path First: link-state IGP | |
| OU | Organizational Unit: AD container for delegation and GPO linking | الوحدة التنظيمية |
| PBR | Policy-Based Routing: forwarding based on criteria other than destination | |
| PDC Emulator | FSMO role: time source, password changes, GPO editing focus | |
| PIM | Protocol Independent Multicast | |
| PKI / AD CS | Public Key Infrastructure / Active Directory Certificate Services | البنية التحتية للمفاتيح العامة |
| PortFast | STP feature: edge ports go straight to forwarding | |
| QoS | Quality of Service: classification, marking, queuing, policing, shaping | جودة الخدمة |
| RADIUS / TACACS+ | AAA protocols (UDP 1812/1813 / TCP 49) | |
| RD / RT | Route Distinguisher / Route Target (MPLS L3VPN, MP-BGP) | |
| RODC | Read-Only Domain Controller | وحدة تحكم مجال للقراءة فقط |
| RSTP | Rapid Spanning Tree Protocol (IEEE 802.1w) | |
| SD-Access | Cisco intent-based campus fabric (LISP control plane, VXLAN data plane, TrustSec policy) | |
| SD-WAN | Software-defined WAN with a centralized controller and overlay tunnels | |
| SLAAC | Stateless Address Autoconfiguration (IPv6) | |
| SNMPv3 | Simple Network Management Protocol v3 with authentication and encryption | |
| SPN | Service Principal Name: identifies a service instance for Kerberos | |
| STP | Spanning Tree Protocol (IEEE 802.1D): Layer 2 loop prevention | بروتوكول الشجرة الممتدة |
| SVI | Switched Virtual Interface: Layer 3 VLAN interface on a switch | |
| Syslog | Standard for message logging (severity 0 emergencies … 7 debugging) | |
| Trunk | Link carrying multiple VLANs with 802.1Q tags | |
| uRPF | Unicast Reverse Path Forwarding: anti-spoofing check | |
| VLAN | Virtual LAN: Layer 2 broadcast domain | الشبكة المحلية الافتراضية |
| VLSM | Variable Length Subnet Masking | |
| VRF | Virtual Routing and Forwarding: separate routing tables on one device | |
| VRRP | Virtual Router Redundancy Protocol (standard FHRP) | |
| VTP | VLAN Trunking Protocol (Cisco); transparent mode is recommended in labs | |
| WLC | Wireless LAN Controller | |
| WSUS | Windows Server Update Services | |
| YANG | Data-modelling language for network configuration and state | |
| ZBF | Zone-Based Firewall (Cisco IOS) | |
