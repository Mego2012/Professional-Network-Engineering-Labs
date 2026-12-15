# Module 02 — OSI and TCP/IP Models

**Scope:** Exam — CCNA 200-301 v1.1 (supports 1.5 Compare TCP to UDP and the troubleshooting method used throughout the exam)

Layered models give network engineers a shared language: "it is a Layer 1
problem" or "the Layer 4 port is blocked" instantly narrows a fault. This module
explains the OSI and TCP/IP models, encapsulation and the protocol data units
(PDUs) at each layer, the Ethernet, IPv4, TCP and UDP headers, ARP, and exactly
what changes — and what does not — as a packet crosses switches and routers.
The architecture overview in [docs/architecture/osi-model.md](../../docs/architecture/osi-model.md)
complements this module.

## Learning Objectives

- Name the seven OSI layers and the four (or five) TCP/IP layers, their functions, PDUs and example protocols.
- Describe encapsulation and de-encapsulation and identify which device type makes decisions at which layer.
- Read the important fields of the Ethernet II frame, the IPv4 header, the TCP segment and the UDP datagram.
- Compare TCP and UDP (connection setup, reliability, sequencing, flow control, overhead) and choose the right one for an application.
- Explain the TCP three-way handshake, windowing and four-way close.
- Explain ARP and trace how MAC addresses are rewritten and TTL decremented hop by hop while IP addresses stay the same.
- Apply a layered troubleshooting method (bottom-up, top-down, divide-and-conquer).

## Exam Mapping

| Blueprint item (CCNA 200-301 v1.1) | Covered in |
|---|---|
| 1.5 Compare TCP to UDP | Key Concepts — Transport layer |
| 1.1 / 1.13 Role of components, frame switching (layer of operation) | Key Concepts — Devices and layers, Packet walk |
| 1.6 IPv4 addressing (header context) | Key Concepts — IPv4 header |
| 4.x / 5.x services (port numbers used later for NAT, ACLs, DNS, DHCP, SSH) | Key Concepts — Well-known ports |
| Troubleshooting method (applied in every domain) | Troubleshooting |

> The OSI model itself is not a numbered objective in v1.1, but almost every
> question assumes you can place a protocol or symptom at the right layer.
> Confirm current objectives (v1.1, and v2.0 from 2027-02-03) on the Cisco exam page.

## Key Concepts

### The two models side by side

| OSI layer | Function | PDU | TCP/IP layer | Examples |
|---|---|---|---|---|
| 7 Application | Network services to applications | Data | Application | HTTP, HTTPS, DNS, DHCP, SSH, SNMP, SMTP, NTP |
| 6 Presentation | Data format, encryption, compression | Data | Application | TLS (conceptually), JPEG, ASCII/UTF-8 |
| 5 Session | Establish, manage and end sessions | Data | Application | RPC, NetBIOS session, SIP dialogs |
| 4 Transport | End-to-end delivery, ports, reliability | Segment (TCP) / Datagram (UDP) | Transport | TCP, UDP |
| 3 Network | Logical addressing and path selection | Packet | Internet | IPv4, IPv6, ICMP, OSPF |
| 2 Data Link | Framing, MAC addressing, error detection on one link | Frame | Network Access / Link | Ethernet, 802.11, PPP, ARP (between L2 and L3) |
| 1 Physical | Bits on the medium: voltage, light, radio | Bits | Network Access / Physical | UTP, fibre, 802.11 radio, connectors |

The original TCP/IP model has four layers (Application, Transport, Internet,
Link). Cisco material often uses an updated five-layer version that splits Link
into Data Link and Physical.

### Encapsulation

```mermaid
flowchart TB
    A["Application data (HTTP GET)"] --> B["TCP header (src port 49152, dst port 80) + data = Segment"]
    B --> C["IPv4 header (src 192.168.10.11, dst 192.168.20.10, TTL 64) + segment = Packet"]
    C --> D["Ethernet header (dst MAC, src MAC, Type 0x0800) + packet + FCS = Frame"]
    D --> E["Bits on the wire"]
```

Each layer adds its header (and Ethernet also adds a trailer, the FCS) to the
PDU from the layer above. The receiver strips them in reverse order. Peer
layers communicate logically: TCP on the client talks to TCP on the server even
though every byte physically travels through the lower layers.

### Devices and the layer at which they decide

| Device | Looks at | Changes |
|---|---|---|
| Hub / repeater | Bits (L1) | Nothing — regenerates signal |
| Switch | Destination MAC (L2) | Nothing in the frame (adds/removes 802.1Q tag on trunks) |
| Router / L3 switch | Destination IP (L3) | New L2 header (src/dst MAC), TTL −1, IPv4 header checksum recalculated |
| Stateful firewall | L3–L4 (session table) | May NAT addresses/ports |
| NGFW / proxy / load balancer | Up to L7 | May terminate and re-originate sessions |

### Ethernet II frame

| Field | Size | Purpose |
|---|---|---|
| Preamble + SFD | 7 + 1 bytes | Clock synchronisation; not counted in frame size |
| Destination MAC | 6 bytes | Unicast, multicast (`01:00:5E…`, `33:33…`) or broadcast `FF:FF:FF:FF:FF:FF` |
| Source MAC | 6 bytes | Sender's burned-in or configured address |
| 802.1Q tag (optional) | 4 bytes | TPID 0x8100, PCP (CoS), DEI, 12-bit VLAN ID |
| EtherType | 2 bytes | 0x0800 IPv4, 0x86DD IPv6, 0x0806 ARP |
| Payload | 46–1500 bytes | Padded to 46 bytes minimum |
| FCS | 4 bytes | CRC-32; frames failing it are dropped and counted as CRC errors |

A MAC address is 48 bits: the first 24 bits are the OUI (vendor), the last 24
are vendor assigned. Minimum frame size is 64 bytes, maximum 1518 (1522 tagged).

### IPv4 header (20 bytes without options)

| Field | Notes |
|---|---|
| Version / IHL | 4 / header length in 32-bit words (5 = 20 bytes) |
| DSCP / ECN | QoS marking (6 bits) and congestion notification (2 bits) |
| Total Length | Header + data, maximum 65,535 |
| Identification, Flags (DF, MF), Fragment Offset | Fragmentation control |
| TTL | Decremented by every router; at 0 the packet is dropped and ICMP Time Exceeded is sent — the basis of `traceroute` |
| Protocol | 1 ICMP, 6 TCP, 17 UDP, 89 OSPF, 50 ESP |
| Header checksum | Recomputed at each hop because TTL changes |
| Source / Destination address | Unchanged end to end (unless NAT) |

### Transport layer: TCP vs UDP

| Characteristic | TCP | UDP |
|---|---|---|
| Connection | Connection-oriented (three-way handshake) | Connectionless |
| Reliability | Acknowledgements and retransmission | None — application handles loss if needed |
| Ordering | Sequence numbers reorder segments | No sequencing |
| Flow control | Sliding window (receiver advertises window size) | None |
| Header size | 20 bytes minimum | 8 bytes |
| Typical use | HTTP/HTTPS, SSH, FTP, SMTP, BGP | DNS queries, DHCP, TFTP, SNMP, syslog, NTP, VoIP/video (RTP) |

TCP header fields worth knowing: source/destination port, sequence number,
acknowledgement number, flags (SYN, ACK, FIN, RST, PSH, URG), window size and
checksum. UDP has only source port, destination port, length and checksum.

```mermaid
sequenceDiagram
    participant C as Client 192.168.10.11:49152
    participant S as Server 192.168.20.10:80
    C->>S: SYN, seq=100
    S->>C: SYN-ACK, seq=300, ack=101
    C->>S: ACK, seq=101, ack=301
    Note over C,S: Data flows; window size limits unacknowledged bytes
    C->>S: FIN
    S->>C: ACK
    S->>C: FIN
    C->>S: ACK
```

**Windowing.** The receiver advertises how many bytes it can accept before the
sender must wait for an acknowledgement. When the network is healthy the window
grows; when segments are lost the sender slows down. A reset (`RST`) aborts a
connection immediately — for example when nothing listens on the destination port.

### Well-known ports

| Port | Protocol | Transport |
|---|---|---|
| 20/21 | FTP data/control | TCP |
| 22 | SSH / SCP / SFTP | TCP |
| 23 | Telnet | TCP |
| 25 | SMTP | TCP |
| 53 | DNS | UDP (queries) and TCP (zone transfers, large replies) |
| 67/68 | DHCP server/client | UDP |
| 69 | TFTP | UDP |
| 80 / 443 | HTTP / HTTPS | TCP (HTTP/3 uses UDP 443) |
| 123 | NTP | UDP |
| 161/162 | SNMP / SNMP traps | UDP |
| 514 | Syslog | UDP |
| 830 | NETCONF over SSH | TCP |

Client ports are ephemeral (dynamic) — 49152–65535 by IANA recommendation.
A socket is the combination IP address + transport protocol + port.

### ARP and the hop-by-hop packet walk

ARP (RFC 826) maps a known IPv4 address to an unknown MAC address on the local
segment: the requester broadcasts "who has 192.168.10.1?", the owner replies by
unicast, and both cache the mapping (IOS ARP timeout 4 hours, Windows minutes).
A host decides whether to ARP for the destination itself or for its **default
gateway** by ANDing its own address and mask with the destination.

```mermaid
sequenceDiagram
    participant PC1 as PC1 192.168.10.11
    participant R1 as R1 Gi0/0 .1 / Gi0/1 10.255.0.1
    participant R2 as R2 Gi0/1 10.255.0.2 / Gi0/0 192.168.20.1
    participant SRV as SRV1 192.168.20.10
    PC1->>R1: ARP request: who has 192.168.10.1? (broadcast)
    R1->>PC1: ARP reply: R1 Gi0/0 MAC
    PC1->>R1: Frame src PC1-MAC dst R1-Gi0/0-MAC | IP 192.168.10.11 to 192.168.20.10 TTL 64
    R1->>R2: Frame src R1-Gi0/1-MAC dst R2-Gi0/1-MAC | same IPs, TTL 63
    R2->>SRV: Frame src R2-Gi0/0-MAC dst SRV1-MAC | same IPs, TTL 62
```

Rules to remember: **IP addresses stay the same end to end, MAC addresses change
on every routed hop, TTL drops by one per router, and switches change nothing.**

## Configuration Reference

The models themselves are not configured, but these IOS tools let you observe each layer.

```text
! Layer 3: extended ping with DF bit to probe MTU
ping 192.168.20.10 source GigabitEthernet0/0 size 1500 df-bit repeat 5
!
! Layer 3: traceroute (IOS uses UDP probes to high ports; Windows tracert uses ICMP)
traceroute 192.168.20.10 source GigabitEthernet0/0 numeric
!
! Layer 2/3: clear and watch ARP
clear arp-cache
show ip arp
!
! Layer 4/7: test a TCP port from IOS (opens a TCP session to port 80)
telnet 192.168.20.10 80
!
! Packet-level debugging (lab only; disables CEF switching benefits for matched packets)
access-list 100 permit icmp host 192.168.10.11 host 192.168.20.10
debug ip packet 100 detail
undebug all
!
! Change the ARP timeout on an interface (seconds)
interface GigabitEthernet0/0
 arp timeout 1200
```

Host-side equivalents: `arp -a`, `ip neigh`, `tracert` (Windows, ICMP), `traceroute`
(Linux/macOS, UDP by default; `-I` for ICMP, `-T` for TCP), `Test-NetConnection 192.168.20.10 -Port 80`
(PowerShell), `nc -vz 192.168.20.10 80` (Linux).

## Verification Commands

| Command | Layer | What to look for |
|---|---|---|
| `show interfaces Gi0/0` | 1–2 | "line protocol is up", MAC (`address is …`), MTU, errors |
| `show controllers Gi0/0` | 1 | Media/PHY state (platform dependent) |
| `show mac address-table` | 2 | Which port a MAC was learned on |
| `show ip arp` | 2/3 | IP-to-MAC mappings; `Incomplete` means no ARP reply |
| `show ip route` / `show ip cef 192.168.20.10` | 3 | Chosen route, next hop and outgoing interface |
| `show adjacency Gi0/1 detail` | 2/3 | The pre-built rewrite (new MAC header) CEF will use |
| `traceroute` | 3 | Each router hop; `* * *` shows where packets stop |
| `show tcp brief` / `show sockets` | 4 | TCP sessions to/from the router (SSH, BGP) |
| `show ip sockets` / `show udp` | 4 | Listening UDP services |

## Troubleshooting

```mermaid
flowchart LR
    L1["L1: link up? cable, optic, errors"] --> L2["L2: MAC learned? VLAN, trunk, STP state"]
    L2 --> L3["L3: IP, mask, gateway, route, ARP"]
    L3 --> L4["L4: port open? ACL, firewall, service listening"]
    L4 --> L7["L7: DNS name, credentials, application"]
```

| Method | How it works | Best when |
|---|---|---|
| Bottom-up | Start at Layer 1 and move up | Physical change happened, or many users affected |
| Top-down | Start at the application | One application fails, others work |
| Divide-and-conquer | Start in the middle (usually `ping` at L3) and go up or down depending on the result | Experienced engineers, unknown faults |
| Follow-the-path | Trace hop by hop with `traceroute`, CDP, `show ip route` | Multi-hop connectivity problems |
| Compare configurations | Diff a working and non-working device | Branches built from a template |

| Symptom | Likely layer | First check |
|---|---|---|
| Interface down/down | 1 | Cable, SFP, remote shutdown |
| Up/up but no MAC learned | 2 | VLAN membership, trunk allowed list |
| `Incomplete` ARP entry | 2/3 | Destination down, wrong subnet, VLAN mismatch |
| Ping works, web page does not | 4–7 | `telnet <ip> 80`, ACL, service running, DNS |
| Ping works by IP, not by name | 7 | DNS server, `ip name-server`, hosts file |
| Large transfers hang, small pings work | 3 | MTU / fragmentation (`ping … size 1500 df-bit`) |
| Traceroute stops at hop N | 3 | Routing table or missing return route on hop N+1 |

## Knowledge Check

**Q1.** At which OSI layer does a router make its forwarding decision, and what PDU does it handle?

<details><summary>Answer</summary>

Layer 3, the Network layer; the PDU is a packet.

</details>

**Q2.** As a packet travels from PC1 through two routers to a server, which header fields change at each router?

<details><summary>Answer</summary>

The source and destination MAC addresses (a new Ethernet header is built for each link), the TTL (decremented by 1) and therefore the IPv4 header checksum. Source and destination IP addresses and ports stay the same unless NAT is used.

</details>

**Q3.** Give three differences between TCP and UDP.

<details><summary>Answer</summary>

TCP is connection-oriented (three-way handshake), provides reliability with acknowledgements and retransmissions, sequences data and has flow control via windowing, with a 20-byte header. UDP is connectionless, has no acknowledgements, sequencing or flow control, and uses an 8-byte header.

</details>

**Q4.** Which transport protocol and port does DNS normally use for a query, and when does it use the other protocol?

<details><summary>Answer</summary>

UDP 53 for normal queries; TCP 53 for zone transfers and for responses too large for a UDP message (truncated replies).

</details>

**Q5.** List the three segments of the TCP handshake in order.

<details><summary>Answer</summary>

SYN (client), SYN-ACK (server), ACK (client).

</details>

**Q6.** A host with address 192.168.10.11/24 sends to 192.168.20.10. For which IP address does it send an ARP request?

<details><summary>Answer</summary>

For its default gateway (for example 192.168.10.1), because the destination is in a different subnet. It never ARPs for a remote host.

</details>

**Q7.** What is the EtherType value for IPv4, IPv6 and ARP?

<details><summary>Answer</summary>

0x0800 for IPv4, 0x86DD for IPv6, 0x0806 for ARP.

</details>

**Q8.** How does traceroute discover each hop?

<details><summary>Answer</summary>

It sends probes with TTL 1, 2, 3 … Each router that decrements the TTL to 0 drops the probe and returns ICMP Time Exceeded, revealing its address. The destination finally answers with ICMP Port Unreachable (UDP probes) or Echo Reply (ICMP probes).

</details>

**Q9.** A user can ping a web server by IP but the browser times out. Which troubleshooting approach and first command would you use?

<details><summary>Answer</summary>

Layer 3 already works, so move up (divide-and-conquer): test Layer 4 with `telnet <server> 80`/`Test-NetConnection -Port 443`, then check ACLs/firewall rules and whether the service is listening.

</details>

**Q10.** What is the minimum and maximum size of an untagged Ethernet frame?

<details><summary>Answer</summary>

64 bytes minimum and 1518 bytes maximum (header 14 + payload 46–1500 + FCS 4); 1522 with an 802.1Q tag.

</details>

## Labs

| Lab | Level | Purpose | Difficulty |
|---|---|---|---|
| [ccna-lab-02-01-encapsulation-analysis](labs/ccna-lab-02-01-encapsulation-analysis/README.md) | 1 Fundamentals | Trace ARP, MAC rewrite, TTL and TCP across a routed path and map every observation to an OSI layer | Beginner |
| [ccna-lab-02-02-transport-ports-mtu](labs/ccna-lab-02-02-transport-ports-mtu/README.md) | 2 Intermediate | TCP vs UDP toward open/closed/filtered ports, well-known and ephemeral ports, proxy ARP, ICMP types, path MTU discovery and MSS clamping with captures | Intermediate |
| [ccna-lab-02-03-layered-path-isolation](labs/ccna-lab-02-03-layered-path-isolation/README.md) | 3 Advanced | Isolate five coexisting faults on Layers 1, 2, 3, 4 and 7 along a client-to-server path with a bottom-up method | Advanced |
| [ccna-lab-02-04-tcp-udp-impairment-analysis](labs/ccna-lab-02-04-tcp-udp-impairment-analysis/README.md) | 3 Advanced | Measure TCP and UDP under netem loss, delay and reordering, compare with a throughput model, fix an `established`-only ACL that drops UDP replies, defend a transport choice | Advanced |

Previous: [01 — Network Fundamentals](../01-network-fundamentals/README.md) · Next: [03 — Ethernet and Switching](../03-ethernet-and-switching/README.md)

### References

- RFC 791 — Internet Protocol: <https://www.rfc-editor.org/rfc/rfc791>
- RFC 9293 — Transmission Control Protocol: <https://www.rfc-editor.org/rfc/rfc9293>
- RFC 768 — User Datagram Protocol: <https://www.rfc-editor.org/rfc/rfc768>
- RFC 826 — Address Resolution Protocol: <https://www.rfc-editor.org/rfc/rfc826>
- IANA Service Name and Transport Protocol Port Number Registry: <https://www.iana.org/assignments/service-names-port-numbers/>

## ملخص بالعربية

نموذج OSI يقسم الاتصال إلى سبع طبقات: Physical (البتات)، وData Link (الإطارات وعناوين MAC)،
وNetwork (الحزم وعناوين IP)، وTransport (المقاطع والمنافذ)، ثم Session وPresentation وApplication.
نموذج TCP/IP العملي يدمجها في أربع طبقات (أو خمس في نسخة Cisco). عند الإرسال تضيف كل طبقة
ترويستها (Encapsulation)، وعند الاستقبال تُزال بالترتيب العكسي.

الـ Switch يقرر حسب عنوان MAC الوجهة ولا يغيّر الإطار، أما الـ Router فيقرر حسب عنوان IP
الوجهة ويبني ترويسة Ethernet جديدة لكل وصلة ويُنقص قيمة TTL بواحد. القاعدة الذهبية: عناوين IP
ثابتة من الطرف إلى الطرف، وعناوين MAC تتغير في كل قفزة توجيه. بروتوكول ARP يحوّل عنوان IP
المعروف إلى عنوان MAC على نفس الشبكة المحلية، والجهاز يرسل ARP لعنوان الـ Default Gateway
عندما تكون الوجهة في شبكة أخرى.

مقارنة TCP وUDP مطلوبة في الامتحان: TCP يعتمد الاتصال (Three-way handshake: SYN، SYN-ACK، ACK)
ويوفر الموثوقية والترتيب والتحكم بالتدفق عبر Windowing، أما UDP فبسيط وسريع بلا ضمانات ويُستخدم
في DNS وDHCP وVoIP. احفظ المنافذ المشهورة مثل 22 لـ SSH و53 لـ DNS و80/443 للويب. وأخيراً
استخدم منهجية تحليل الأعطال بالطبقات: Bottom-up أو Top-down أو Divide-and-conquer.
