# Module 02 — Basic Network Security Concepts

**Scope:** Exam — Cisco CCST Cybersecurity 100-160, domain 2.0 Basic Network Security Concepts (objectives 2.1–2.5).

Module 01 gave you the vocabulary of security. This module applies it to the network: how the everyday protocols of
the TCP/IP suite can be abused, why addresses and segmentation decide what an attacker can reach, which building
blocks a secure network is made of (DMZ, proxy, IDS/IPS, honeypot, virtualisation and cloud), how to set up a
small-office/home-office (SoHo) wireless network safely, and how ACLs, firewalls, VPNs and NAC control who may connect
to what. It assumes no networking background beyond "a computer has an IP address" — every term is explained the
first time it appears.

> **Lab safety and ethics.** Spoofing, flooding, sniffing and wireless attacks in the labs are run **only** on
> virtual machines and access points you own, on an isolated lab network. Doing the same on a network you do not own
> or have written permission to test is illegal in most countries and breaks the code of ethics from Module 01.

## Learning Objectives

After this module you can:

- Describe how **TCP, UDP, HTTP, ARP, ICMP, DHCP and DNS** work, the weakness each one was born with, a typical
  attack against it, and the control that mitigates it (2.1).
- Read and write **IPv4 and IPv6 addresses**, **MAC addresses** and **CIDR notation**; tell **public from private**
  networks; explain **NAT** and **network segmentation** and why each matters for security (2.2).
- Describe a **network security architecture** with zones, a **DMZ**, a **proxy server**, **IDS** and **IPS**,
  a **honeypot**, and the security impact of **virtualisation** and **cloud** (2.3).
- Set up a **secure SoHo wireless network**: SSID choices, **encryption standards and protocols** (WEP, WPA, WPA2,
  WPA3; TKIP, CCMP, SAE), admin hardening, and the real value of **MAC address filtering** (2.4).
- Implement and verify **ACLs**, **firewalls**, **VPNs** and **NAC** at a beginner level (2.5).

## Exam Mapping

| Objective (CCST Cybersecurity 100-160) | Keywords | Covered in | Labs |
|---|---|---|---|
| 2.1 Describe TCP/IP protocol vulnerabilities | TCP, UDP, HTTP, ARP, ICMP, DHCP, DNS | Key Concepts §1 | 02-01, 02-06, 02-10 |
| 2.2 Explain how network addresses impact network security | IPv4 and IPv6 addresses, MAC addresses, network segmentation, CIDR notation, NAT, public vs. private networks | Key Concepts §2 | 02-02, 02-07, 02-11 |
| 2.3 Describe network infrastructure and technologies | Network security architecture, DMZ, virtualization, cloud, honeypot, proxy server, IDS, IPS | Key Concepts §3 | 02-03, 02-07, 02-10 |
| 2.4 Set up a secure wireless SoHo network | MAC address filtering, encryption standards and protocols, SSID | Key Concepts §4 | [02-04](labs/ccst-lab-02-04-secure-soho-wireless/README.md), [02-08](labs/ccst-lab-02-08-wireless-8021x-guest-segmentation/README.md), [02-13](labs/ccst-lab-02-13-wireless-security-assessment/README.md) |
| 2.5 Implement secure access technologies | ACL, firewall, VPN, NAC | Key Concepts §5 | 02-05, 02-07, 02-09, 02-11, 02-12 |

## Key Concepts

### 1. TCP/IP protocol vulnerabilities (2.1)

The TCP/IP protocols were designed in the 1970s–80s for a small network of trusted research institutions. Most of
them **trust what they receive**: they do not check who sent a packet or whether its content was changed. Almost every
attack in this section is a variation of "send a packet that lies".

```mermaid
flowchart TB
    A["Application layer<br/>HTTP, DNS, DHCP"] --> T["Transport layer<br/>TCP, UDP"]
    T --> I["Internet layer<br/>IP, ICMP"]
    I --> L["Link layer<br/>Ethernet, ARP, Wi-Fi"]
    A -.- a1["cleartext data, spoofed answers,<br/>rogue servers, tunnelling"]
    T -.- t1["SYN flood, session hijack,<br/>RST injection, UDP spoofing"]
    I -.- i1["IP spoofing, ICMP flood,<br/>redirects, reconnaissance"]
    L -.- l1["ARP poisoning, MAC flooding,<br/>MAC spoofing"]
```

#### TCP

**TCP** (Transmission Control Protocol) gives reliable, ordered delivery. A connection starts with the **three-way
handshake**: the client sends **SYN**, the server answers **SYN-ACK** and reserves memory for the half-open
connection, the client confirms with **ACK**. Sequence numbers keep track of the bytes.

| Weakness | Attack | What happens | Mitigation |
|---|---|---|---|
| Server reserves state on the first SYN | **SYN flood** (DoS) | Thousands of SYNs from spoofed addresses fill the half-open table; real users cannot connect | SYN cookies (`net.ipv4.tcp_syncookies=1`), firewall rate limits, DDoS protection upstream |
| Sequence numbers identify a session | **Session hijacking**, **RST injection** | An on-path attacker who sees or guesses the numbers injects data or tears down the session | Encryption + integrity (TLS, SSH, IPsec); random initial sequence numbers (modern OSes) |
| Flags can be combined freely | **Port scanning** (SYN, FIN, NULL, Xmas scans) | Reveals open ports and the OS | Stateful firewall, IDS detection, close unused services |

#### UDP

**UDP** (User Datagram Protocol) has no handshake: one packet, one answer. It is fast and simple, which is why DNS,
DHCP, NTP, SNMP, VoIP and gaming use it — and why it is easy to abuse.

| Weakness | Attack | Mitigation |
|---|---|---|
| No handshake: the source address is never verified | **Spoofing** — packets that claim to come from someone else | Anti-spoofing filters (BCP 38 / uRPF) at network edges |
| A small question can produce a large answer | **Reflection/amplification DDoS**: the attacker spoofs the victim's address in small requests to open DNS, NTP or memcached servers, which send large replies to the victim | Close open resolvers, rate-limit responses, filter spoofed sources |
| No built-in state | **UDP flood** | Rate limiting, upstream scrubbing |

#### HTTP

**HTTP** carries web traffic in **cleartext**: URLs, cookies, form fields and `Authorization` headers can be read and
changed by anyone on the path. Basic authentication is only **Base64-encoded** — that is encoding, not encryption.

| Attack | Description | Mitigation |
|---|---|---|
| Sniffing | Reading logins and session cookies on the wire | **HTTPS** (HTTP over TLS) everywhere; HSTS |
| Session hijacking | Reusing a stolen session cookie | `Secure` and `HttpOnly` cookie flags, short sessions, TLS |
| Man-in-the-middle / SSL stripping | Downgrading a user to HTTP | HSTS, redirect 80→443, certificate validation |
| Application attacks (injection, XSS) | Malicious input processed by the web application | Input validation, WAF, patching |

#### ARP

**ARP** (Address Resolution Protocol) maps an IPv4 address to a MAC address inside one LAN: "Who has 10.10.10.1? Tell
10.10.10.21." Any host may answer, and hosts also accept unsolicited answers (**gratuitous ARP**). There is no
authentication.

- **ARP spoofing / poisoning:** the attacker tells the victim "10.10.10.1 is at *my* MAC", and tells the gateway the
  same about the victim. Traffic now flows through the attacker — a classic **man-in-the-middle**.
- **Mitigations:** **Dynamic ARP Inspection (DAI)** on switches (drops ARP replies that do not match the DHCP snooping
  binding table), static ARP entries for critical hosts, segmentation, encryption (TLS/SSH make the intercepted traffic
  useless).

#### ICMP

**ICMP** (Internet Control Message Protocol) carries error and diagnostic messages: echo request/reply (`ping`),
destination unreachable, time exceeded (`traceroute`), redirect.

| Attack | Description | Mitigation |
|---|---|---|
| Reconnaissance | Ping sweeps find live hosts; error messages reveal filtering rules | Filter echo from outside; allow only needed ICMP types |
| Ping flood / Smurf | Flood of echo requests; Smurf sends pings to a broadcast address with the victim's spoofed source | Rate limiting; `no ip directed-broadcast` (default on modern IOS) |
| ICMP redirect | A fake "use this other gateway" message reroutes traffic | Ignore redirects on hosts (`net.ipv4.conf.all.accept_redirects=0`), `no ip redirects` on router interfaces |
| ICMP tunnelling | Data hidden in echo payloads to bypass firewalls | IDS rules on unusual payload sizes, egress filtering |

Do **not** block all ICMP: Path MTU Discovery needs "fragmentation needed" (IPv4) and IPv6 needs ICMPv6 for neighbour
discovery.

#### DHCP

**DHCP** hands out IP address, mask, default gateway and DNS server in four messages: **Discover, Offer, Request,
Acknowledge (DORA)**. Clients accept the first offer they get — from anyone.

- **Rogue DHCP server:** the attacker's server answers first and hands out *its own* address as gateway or DNS →
  man-in-the-middle or redirection to fake sites.
- **DHCP starvation:** thousands of Discovers with random MAC addresses exhaust the pool → DoS, often followed by a
  rogue server.
- **Mitigations:** **DHCP snooping** (only *trusted* ports — towards the real server — may send Offers/Acks; it also
  builds the binding table used by DAI and IP Source Guard), **port security** (limits MAC addresses per port), DHCP
  rate limits.

#### DNS

**DNS** turns names into addresses. Classic DNS runs over UDP 53 in cleartext with a 16-bit transaction ID.

| Attack | Description | Mitigation |
|---|---|---|
| Spoofing / cache poisoning | Forged answers are cached by a resolver and sent to all its users | Source-port randomisation, **DNSSEC** validation |
| Hijacking | Changing a client's resolver (rogue DHCP, malware) or a domain's registration | DHCP snooping, endpoint protection, registrar lock + MFA |
| Amplification DDoS | Small queries with spoofed source to open resolvers | No open resolvers, response rate limiting |
| Tunnelling / exfiltration | Data encoded in long query names to an attacker's domain | Monitor query length/volume, use only internal resolvers, DNS filtering |
| Eavesdropping | Anyone on the path sees which names you look up | DNS over TLS (DoT) / HTTPS (DoH) to a trusted resolver |

### 2. How network addresses impact network security (2.2)

#### IPv4 addresses, public vs private networks

An IPv4 address is 32 bits, written as four decimal octets (`10.10.20.15`). Some ranges are reserved:

| Range | CIDR | Purpose | Security note |
|---|---|---|---|
| 10.0.0.0 – 10.255.255.255 | `10.0.0.0/8` | Private (RFC 1918) | Not routed on the Internet — needs NAT to get out |
| 172.16.0.0 – 172.31.255.255 | `172.16.0.0/12` | Private (RFC 1918) | Same |
| 192.168.0.0 – 192.168.255.255 | `192.168.0.0/16` | Private (RFC 1918) | Typical SoHo |
| 127.0.0.0/8 | | Loopback | Services bound here are reachable only locally |
| 169.254.0.0/16 | | Link-local (APIPA) | A host with this address did not get DHCP — a symptom worth checking |
| 100.64.0.0/10 | | Carrier-grade NAT (RFC 6598) | Provider-side shared space |
| 192.0.2.0/24, 198.51.100.0/24, 203.0.113.0/24 | | Documentation (RFC 5737) | Used in these labs as "Internet" |

A **public network** is reachable from the Internet (public addresses, or published services); a **private network**
uses RFC 1918 space behind a router/firewall. A packet arriving from the Internet with a *private* source address is
almost certainly spoofed — edge ACLs drop it (**bogon filtering**).

#### CIDR notation and subnet size

**CIDR** writes the network mask as a prefix length: `/24` = 24 network bits = `255.255.255.0`. The number of usable
host addresses is 2^(32 − prefix) − 2.

| Prefix | Mask | Addresses | Usable hosts | Typical use |
|---|---|---|---|---|
| /30 | 255.255.255.252 | 4 | 2 | Router-to-router link |
| /29 | 255.255.255.248 | 8 | 6 | Small DMZ |
| /27 | 255.255.255.224 | 32 | 30 | Server segment |
| /24 | 255.255.255.0 | 256 | 254 | User VLAN |
| /16 | 255.255.0.0 | 65 536 | 65 534 | Site summary |

Security relevance: subnets are the boundaries where ACLs and firewalls apply. An over-large subnet (one /16 for a
whole company) means every host can reach every other host directly, ARP and broadcast attacks reach everyone, and
there is no place to filter. A **wildcard mask** in Cisco ACLs is the inverse of the subnet mask (`/24` → `0.0.0.255`).

#### IPv6 addresses

IPv6 uses 128-bit addresses written in hexadecimal (`2001:db8:10:20::15/64`). Every interface has several addresses.

| Type | Prefix | Scope | Security note |
|---|---|---|---|
| Global unicast (GUA) | `2000::/3` | Internet-routable | No NAT by default — the firewall policy is the only barrier |
| Unique local (ULA) | `fc00::/7` | Private, like RFC 1918 | Not routed on the Internet |
| Link-local | `fe80::/10` | One link only | Always present, even when "IPv6 is not used" |
| Multicast | `ff00::/8` | Group | Replaces broadcast |

IPv6 security points: hosts configure themselves from **Router Advertisements** (SLAAC), so a rogue RA makes an
attacker the default gateway (mitigation: **RA Guard**, DHCPv6 guard); **privacy extensions** rotate the interface ID
so a device is harder to track; and an ACL or firewall written only for IPv4 leaves an **IPv6 bypass** open on
dual-stack networks.

#### MAC addresses

A MAC address is 48 bits (`00:1a:2b:3c:4d:5e`); the first 24 bits are the **OUI** (vendor). MAC addresses are used only
inside one Layer-2 segment and are **trivially changed in software** — so they identify, but never authenticate.

| Use | Weakness | Better |
|---|---|---|
| MAC filtering on Wi-Fi / switch ports | Spoof an allowed MAC seen on the air or wire | 802.1X with credentials or certificates |
| Switch CAM table | **MAC flooding** fills the table; the switch floods frames to all ports (sniffable) | **Port security** (maximum MACs per port) |
| Device tracking | Phones randomise their Wi-Fi MAC per network for privacy | Identify devices by authentication, not MAC |

#### Network segmentation

**Segmentation** divides a network into zones (VLANs/subnets) and controls traffic between them with ACLs or
firewalls. It limits **lateral movement**: a compromised printer in VLAN 40 cannot reach the finance servers in VLAN
120 if the policy says no. **Micro-segmentation** applies the same idea per workload (common in virtualised and cloud
data centres).

#### NAT

**Network Address Translation** rewrites addresses at the boundary between private and public networks.

| Type | Mapping | Use |
|---|---|---|
| Static NAT | One private ↔ one public, permanent | Publish a DMZ server |
| Dynamic NAT | Private ↔ one of a pool of public addresses | Rare today |
| PAT / NAT overload | Many private → one public, distinguished by port | Every home and office router |

NAT **hides** internal addressing and drops unsolicited inbound packets that match no translation, but **NAT is not a
firewall**: it does not inspect content, static NAT exposes the server completely, and IPv6 usually has no NAT at all.
Always pair it with a stateful firewall policy.

### 3. Network infrastructure and technologies (2.3)

#### Network security architecture

A **network security architecture** is the plan of zones, trust levels and control points. Classic **perimeter**
design trusts the inside and protects the edge; **defense-in-depth** adds controls inside; **zero trust** trusts no
location — every request is authenticated, authorised and encrypted, wherever it comes from.

```mermaid
flowchart LR
    INET(("Internet<br/>untrusted")) --- FW["Edge firewall<br/>+ IPS"]
    FW --- DMZ["DMZ (semi-trusted)<br/>web, mail relay, reverse proxy"]
    FW --- CORE["Internal firewall / L3 switch ACLs"]
    CORE --- USERS["Users VLAN 10"]
    CORE --- SRV["Servers VLAN 120"]
    CORE --- MGMT["Management VLAN 99"]
    CORE --- GUEST["Guest VLAN 30<br/>Internet only"]
    IDS["IDS sensor<br/>(SPAN copy)"] -. monitors .- CORE
```

| Zone | Trust | Typical rule |
|---|---|---|
| Internet | None | Only published services inbound to the DMZ |
| DMZ | Low | DMZ may answer the Internet; DMZ → internal only to specific ports (e.g. web → database 5432) |
| Internal users | Medium | Outbound web via proxy; to servers on business ports |
| Servers | High | Only from users/DMZ on defined ports |
| Management | Highest | Only from jump hosts / admin VLAN |

#### DMZ

A **DMZ** (demilitarised zone, "perimeter network") holds servers that must be reachable from the Internet. If one
is compromised, the attacker is still outside the internal network. Designs: **three-legged firewall** (one firewall,
three interfaces: outside, DMZ, inside) or **back-to-back** (two firewalls, ideally from different vendors).

#### Proxy server

A **proxy** makes requests on behalf of clients.

| Type | Sits in front of | Security value |
|---|---|---|
| **Forward proxy** | Clients going out (e.g. Squid) | URL filtering, malware scanning, logging of who visited what, single egress point |
| **Reverse proxy** | Servers coming in (nginx, HAProxy, cloud front ends) | Hides servers, terminates TLS, load balancing, often a **WAF** |
| Transparent proxy | Clients without configuration | Same as forward, intercepts traffic at the gateway |

#### IDS and IPS

| | **IDS** (Intrusion Detection System) | **IPS** (Intrusion Prevention System) |
|---|---|---|
| Placement | Out of band — receives a **copy** (SPAN port, TAP) | **Inline** — traffic passes through it |
| Action | Alerts | Alerts **and drops/blocks** |
| Failure impact | Network unaffected if it fails | Can stop traffic if it fails (fail-open vs fail-closed choice) |
| False positive impact | An analyst wastes time | A legitimate user is blocked |

Detection methods: **signature-based** (known patterns — precise, blind to new attacks), **anomaly/behaviour-based**
(deviation from a baseline — finds new attacks, more false positives), **policy-based**. A **NIDS** watches the network;
a **HIDS** watches one host (files, logs). Suricata and Snort are open-source NIDS/NIPS engines.

#### Honeypot

A **honeypot** is a decoy system with no business purpose: any connection to it is suspicious by definition, so it
gives high-quality alerts and shows attacker techniques. **Low-interaction** honeypots emulate services (OpenCanary,
Cowrie in SSH emulation mode); **high-interaction** ones are real systems (more realistic, more risk). A network of
honeypots is a **honeynet**. Keep them isolated so they cannot be used to attack others, and follow your
organisation's legal guidance.

#### Virtualisation

| Concept | Security meaning |
|---|---|
| Type 1 hypervisor (ESXi, Hyper-V, KVM) runs on hardware; Type 2 (VirtualBox, Workstation) runs on an OS | The hypervisor is the most privileged software: patch and isolate its management interface |
| **VM escape** | A flaw lets code in a VM reach the host or other VMs — rare, critical |
| East-west traffic between VMs on one host | Never crosses a physical firewall — use virtual firewalls/micro-segmentation |
| Snapshots and templates | Fast recovery, but old snapshots contain old vulnerabilities and secrets |
| **VM sprawl** | Forgotten, unpatched VMs |

#### Cloud

| Model | Provider manages | Customer manages |
|---|---|---|
| **IaaS** (virtual machines, networks) | Physical, hypervisor | OS, patching, firewall rules (security groups), data, identities |
| **PaaS** (managed databases, app platforms) | + OS and runtime | Application, data, access configuration |
| **SaaS** (e-mail, CRM) | Almost everything | Data, user accounts, MFA, sharing settings |

This split is the **shared responsibility model**: most cloud breaches come from the customer's side (public storage
buckets, weak identities, open security groups). Deployment models: public, private, hybrid, community.

### 4. Secure wireless SoHo network (2.4)

#### SSID

The **SSID** is the network name. Security points:

- Change the default SSID — default names reveal the router model (and its default weaknesses).
- Do not put personal or company information in it.
- **Hiding the SSID** (disabling broadcast) is **not** security: the name still appears in probe requests and
  association frames, and hidden networks make clients call out for them everywhere they go.
- Use a separate **guest SSID** with client isolation and Internet-only access.

#### Encryption standards and protocols

| Standard | Year | Encryption / integrity | Key / authentication | Status |
|---|---|---|---|---|
| **WEP** | 1999 | RC4, CRC-32 | Static shared key | Broken in minutes — never use |
| **WPA** | 2003 | **TKIP** (RC4-based, per-packet keys) | PSK or 802.1X | Deprecated |
| **WPA2** | 2004 | **AES-CCMP** | **PSK** (Personal) or **802.1X/EAP** (Enterprise) | Acceptable with a long passphrase; offline guessing possible from a captured handshake |
| **WPA3** | 2018 | AES-CCMP (Personal), GCMP-256 option (Enterprise 192-bit) | **SAE** (Personal) resists offline guessing; Enterprise 802.1X; **PMF mandatory** | Recommended |
| **OWE** (Enhanced Open) | 2018 | Encrypts open networks without a password | No authentication | For guest/hotspot |
| **WPS** | 2006 | — | 8-digit PIN / push button | Disable — the PIN design allows brute force |

**Personal** (PSK/SAE) = one passphrase for everyone. **Enterprise** = each user authenticates with their own
credentials or certificate through a **RADIUS** server (802.1X) — revocable per user. **PMF** (802.11w, Protected
Management Frames) stops forged de-authentication frames. Transition mode (WPA2/WPA3 mixed) keeps old clients working
but lets them use the weaker method.

#### MAC address filtering

The access point allows only listed MAC addresses. It stops casual neighbours, but an attacker sees allowed MAC
addresses in the air (they are never encrypted) and copies one. Treat it as an inventory aid, not a control.

#### SoHo hardening checklist

| Area | Setting |
|---|---|
| Admin | Change default admin password; disable remote (WAN) administration; HTTPS for the admin page |
| Firmware | Update now and enable automatic updates; replace devices that no longer receive updates |
| Wireless | WPA3-Personal (or WPA2-AES) with a passphrase of ≥ 15 characters; PMF required/capable; WPS off; TKIP off |
| Network | Guest SSID isolated; IoT on guest or a separate SSID; UPnP off unless needed |
| Placement | Reduce transmit power / place the AP centrally to limit signal leaking outside |

### 5. Secure access technologies (2.5)

#### ACL

An **Access Control List** is an ordered list of permit/deny rules applied to an interface and direction.

| Type | Matches | Placement rule of thumb |
|---|---|---|
| Standard (1–99, named) | Source address only | Close to the **destination** |
| Extended (100–199, named) | Protocol, source, destination, ports | Close to the **source** |

Rules: processed **top-down**, **first match wins**, and an **implicit `deny any`** ends every ACL. One ACL per
interface, per direction, per protocol (IPv4/IPv6). Statements use **wildcard masks**.

```text
ip access-list extended USERS-IN
 permit tcp 10.10.10.0 0.0.0.255 host 10.10.120.10 eq 443
 deny   ip 10.10.10.0 0.0.0.255 10.10.120.0 0.0.0.255 log
 permit ip 10.10.10.0 0.0.0.255 any
interface GigabitEthernet0/0.10
 ip access-group USERS-IN in
```

#### Firewall

| Type | Decides on | Example |
|---|---|---|
| **Packet filter** (stateless) | Each packet's header alone | Router ACL |
| **Stateful firewall** | Header + connection state table; return traffic allowed automatically | nftables `ct state established,related accept`, Cisco ASA, IOS zone-based firewall |
| **Next-generation firewall (NGFW)** | + application identity, user identity, IPS, URL filtering, TLS inspection | Cisco Secure Firewall (FTD), others |
| **WAF** | HTTP requests to one application | ModSecurity, cloud WAFs |
| **Host-based firewall** | Traffic of one endpoint | Windows Defender Firewall, ufw (Module 03) |

Good policy: **default deny**, explicit allows per business need, logging of denies, rule review.

#### VPN

A **Virtual Private Network** builds an encrypted tunnel across an untrusted network.

| Type | Connects | Typical technology |
|---|---|---|
| **Site-to-site** | Two networks (branch ↔ HQ) | **IPsec** (IKEv2 + ESP), routed tunnel interfaces |
| **Remote access** | One user ↔ the company network | TLS/SSL VPN client (e.g. Cisco Secure Client), IPsec IKEv2, **WireGuard** |
| Clientless | Browser ↔ published apps | TLS portal / reverse proxy |

IPsec in brief: **IKE** authenticates the peers (pre-shared key or certificates) and negotiates keys; **ESP** encrypts
and authenticates the data. **Split tunnelling** sends only company traffic through the tunnel (less load, but the
laptop is on two networks at once); **full tunnel** sends everything (central inspection).

#### NAC

**Network Access Control** decides whether a device may join the network, and where it lands.

```mermaid
sequenceDiagram
    participant S as Supplicant (laptop)
    participant A as Authenticator (switch / AP)
    participant R as Authentication server (RADIUS)
    S->>A: EAPOL-Start (802.1X)
    A->>S: EAP-Request Identity
    S->>A: EAP-Response (identity)
    A->>R: RADIUS Access-Request (EAP inside)
    R-->>S: EAP method (PEAP / EAP-TLS) through A
    R->>A: Access-Accept + VLAN 10 (or Reject)
    A->>S: EAP-Success, port opens in VLAN 10
```

Building blocks: **802.1X** (user/device credentials or certificates), **MAB** (MAC Authentication Bypass for printers
and phones that cannot do 802.1X — weaker, because MACs can be spoofed), **posture assessment** (is the antivirus on,
is the OS patched?), **guest/remediation VLANs**, and **dynamic authorisation** (RADIUS CoA to move or block a device
later). Cisco ISE is Cisco's NAC server; FreeRADIUS provides the 802.1X basics in the labs.

## Configuration Reference

### Layer 2 defences on a Cisco switch (IOS / IOSvL2)

```text
ip dhcp snooping
ip dhcp snooping vlan 10
no ip dhcp snooping information option        ! needed when an IOS DHCP server sees option 82 with giaddr 0
ip arp inspection vlan 10
interface GigabitEthernet0/0
 description Uplink to R1 / DHCP server
 ip dhcp snooping trust
 ip arp inspection trust
interface range GigabitEthernet0/1 - 3
 switchport mode access
 switchport access vlan 10
 switchport port-security
 switchport port-security maximum 2
 switchport port-security violation restrict
 ip dhcp snooping limit rate 15
 spanning-tree portfast
 spanning-tree bpduguard enable
```

### NAT overload and a static NAT (IOS)

```text
interface GigabitEthernet0/0
 ip nat inside
interface GigabitEthernet0/1
 ip nat outside
ip access-list standard NAT-INSIDE
 permit 10.10.0.0 0.0.255.255
ip nat inside source list NAT-INSIDE interface GigabitEthernet0/1 overload
ip nat inside source static tcp 172.16.50.10 443 203.0.113.10 443
```

### Stateful firewall with nftables (Linux)

```text
table inet filter {
  chain forward {
    type filter hook forward priority 0; policy drop;
    ct state established,related accept
    ct state invalid drop
    iifname "lan0" oifname "wan0" accept
    iifname "wan0" oifname "dmz0" ip daddr 172.16.50.10 tcp dport 443 accept
    log prefix "FWD-DROP " counter drop
  }
}
```

### Site-to-site IPsec (IKEv2, routed VTI) on IOS

```text
crypto ikev2 keyring KR
 peer HQ
  address 203.0.113.2
  pre-shared-key CHANGE_ME_LAB_ONLY
crypto ikev2 profile IKEV2-PROF
 match identity remote address 203.0.113.2 255.255.255.255
 authentication remote pre-share
 authentication local pre-share
 keyring local KR
crypto ipsec profile IPSEC-PROF
 set ikev2-profile IKEV2-PROF
interface Tunnel0
 ip address 10.255.0.1 255.255.255.252
 tunnel source GigabitEthernet0/1
 tunnel destination 203.0.113.2
 tunnel mode ipsec ipv4
 tunnel protection ipsec profile IPSEC-PROF
```

### 802.1X on an access port (IOS)

```text
aaa new-model
aaa authentication dot1x default group radius
aaa authorization network default group radius
dot1x system-auth-control
interface GigabitEthernet0/2
 switchport mode access
 authentication port-control auto
 authentication order dot1x mab
 mab
 dot1x pae authenticator
```

### WPA3-Personal with hostapd (Linux access point)

```text
ssid=LAB-HOME
wpa=2
wpa_key_mgmt=SAE
rsn_pairwise=CCMP
ieee80211w=2
sae_password=CHANGE_ME_LAB_ONLY
wps_state=0
```

## Verification Commands

| Command | Platform | What to look for |
|---|---|---|
| `show ip dhcp snooping binding` | IOS switch | One entry per DHCP client: MAC, IP, VLAN, port |
| `show ip arp inspection statistics vlan 10` | IOS switch | `Dropped` counters rising during an ARP spoof |
| `show port-security interface Gi0/1` | IOS switch | Violation count, last source MAC |
| `show ip nat translations` / `show ip nat statistics` | IOS router | Inside local ↔ inside global pairs; hits |
| `show access-lists` | IOS | Per-line match counters — proves which rule matched |
| `show crypto ikev2 sa` / `show crypto ipsec sa` | IOS | SA `READY`; `#pkts encaps/decaps` increasing |
| `show authentication sessions interface Gi0/2 details` | IOS switch | Method dot1x/mab, status Authorized, assigned VLAN |
| `sudo nft list ruleset` / `nft list counters` | Linux | Rules loaded, counters increase |
| `ip -br addr`, `ip -6 route`, `ip neigh` | Linux | Addresses, IPv6 routes from RAs, ARP/ND cache |
| `tshark -i eth0 -Y "arp or dhcp or dns or icmp"` | Linux | The protocol messages from §1 |
| `sudo suricata -T -c /etc/suricata/suricata.yaml` | Linux | Configuration and rules load without errors |
| `iw dev wlan0 link`, `nmcli -f ALL dev wifi` | Linux client | Security (WPA2/WPA3), PMF, band, signal |

## Troubleshooting

| Symptom | Likely cause | Check |
|---|---|---|
| Clients get no address after enabling DHCP snooping | Uplink to the DHCP server not trusted, or option 82 rejected by an IOS DHCP server | `show ip dhcp snooping`, `debug ip dhcp server packet` (`inconsistent relay information`) |
| A server with a static IP is unreachable after DAI | No DHCP binding for it | `show ip arp inspection statistics`, add an ARP ACL or make the port trusted |
| Port goes err-disabled | Port security or BPDU Guard violation | `show interfaces status err-disabled`, `show port-security` |
| Internal users cannot reach the Internet after NAT | `ip nat inside/outside` swapped or ACL does not match the inside subnet | `show ip nat statistics`, `debug ip nat` |
| ACL blocks more than intended | Rule order, wrong wildcard, implicit deny | `show access-lists` counters |
| IPv6 traffic passes a "blocked" path | Only an IPv4 ACL is applied | `show ipv6 access-list`, test with `ping6` |
| IPsec tunnel does not come up | PSK, proposal or peer address mismatch; UDP 500/4500 or ESP blocked | `show crypto ikev2 sa`, `debug crypto ikev2` |
| Wi-Fi client cannot join after WPA3-only | Client does not support SAE/PMF | Client driver/OS; use transition mode temporarily |
| IPS blocks a business application | False positive | Alert in `eve.json`, suppress or tune the rule for that host |

## Knowledge Check

**Q1.** Why does a SYN flood work against TCP but not in the same way against UDP?

<details><summary>Answer</summary>

TCP reserves state for every half-open connection after the first SYN; filling that table denies service. UDP keeps no
connection state, so UDP floods exhaust bandwidth or the application instead. SYN cookies let a server avoid storing
state until the handshake completes.

</details>

**Q2.** A user's default gateway MAC address in `arp -a` suddenly equals the MAC of another PC on the LAN. What is
happening and which switch feature stops it?

<details><summary>Answer</summary>

ARP spoofing/poisoning — the other PC claims the gateway's IP to become a man-in-the-middle. **Dynamic ARP Inspection**
(with DHCP snooping bindings) drops ARP replies that do not match the binding table.

</details>

**Q3.** Name two attacks against DHCP and the feature that mitigates both.

<details><summary>Answer</summary>

Rogue DHCP server and DHCP starvation. **DHCP snooping** (trusted/untrusted ports plus rate limiting); port security
also limits starvation with random MACs.

</details>

**Q4.** How many usable host addresses does a `/27` provide, and what is its wildcard mask?

<details><summary>Answer</summary>

2^5 − 2 = **30** hosts; wildcard `0.0.0.31`.

</details>

**Q5.** "We use NAT, so we don't need a firewall." What is wrong with this statement?

<details><summary>Answer</summary>

NAT hides addresses and drops unsolicited inbound packets that match no translation, but it does not inspect
traffic, static NAT publishes hosts completely, outbound traffic is not controlled, and IPv6 usually has no NAT. A
stateful firewall policy is still required.

</details>

**Q6.** What is the difference between an IDS and an IPS, and what is the risk of each?

<details><summary>Answer</summary>

An IDS receives a copy of traffic and only alerts (risk: an attack proceeds while nobody reads the alert). An IPS is
inline and can drop traffic (risk: false positives block legitimate users; a failure can stop traffic).

</details>

**Q7.** Why is a honeypot alert usually more reliable than a normal IDS alert?

<details><summary>Answer</summary>

The honeypot has no legitimate users or business function, so any interaction with it is suspicious by definition —
very few false positives.

</details>

**Q8.** In the IaaS shared-responsibility model, who patches the guest operating system?

<details><summary>Answer</summary>

The **customer**. The provider is responsible for the physical infrastructure and the hypervisor.

</details>

**Q9.** Rank WEP, WPA2-PSK (AES) and WPA3-SAE from weakest to strongest and say why SAE is better than PSK.

<details><summary>Answer</summary>

WEP < WPA2-PSK < WPA3-SAE. With WPA2-PSK, a captured four-way handshake can be attacked offline with a wordlist; SAE's
handshake does not allow offline guessing and gives forward secrecy, and WPA3 makes PMF mandatory.

</details>

**Q10.** Is hiding the SSID and enabling MAC filtering enough to secure a home network? Explain.

<details><summary>Answer</summary>

No. The SSID still appears in client frames, and allowed MAC addresses are visible in the air and can be copied.
Strong encryption (WPA3 or WPA2-AES with a long passphrase), WPS off, a changed admin password and updated firmware
are what secure the network.

</details>

**Q11.** Where should a standard ACL be placed, and why?

<details><summary>Answer</summary>

Close to the destination, because it matches only the source address; placed near the source it would block that
source from every destination.

</details>

**Q12.** A remote worker's VPN uses split tunnelling. What is one security advantage and one risk?

<details><summary>Answer</summary>

Advantage: less load and latency because only company traffic crosses the tunnel. Risk: the laptop talks directly to
the Internet while connected to the company, bypassing central inspection and logging.

</details>

**Q13.** A printer cannot do 802.1X. How can NAC still admit it, and what is the weakness?

<details><summary>Answer</summary>

MAC Authentication Bypass (MAB): the switch sends the printer's MAC to RADIUS as its identity. A MAC can be spoofed, so
the printer's port should land in a restricted VLAN/ACL that allows only printing traffic.

</details>

## Labs

| Lab | Level | Objectives | Description |
|---|---|---|---|
| [Lab 02-01 — TCP/IP protocol weaknesses in a packet capture](labs/ccst-lab-02-01-tcpip-vulnerabilities-capture/README.md) | Fundamentals | 2.1 | Capture and read TCP, UDP, HTTP, ARP, ICMP, DHCP and DNS on an isolated LAN; see cleartext credentials, a SYN flood with and without SYN cookies, and what each protocol trusts |
| [Lab 02-02 — Addresses, CIDR, NAT and a first segmentation](labs/ccst-lab-02-02-addresses-cidr-nat-segmentation/README.md) | Fundamentals | 2.2 | Subnet with CIDR, dual-stack IPv4/IPv6, PAT and static NAT to a simulated Internet, a segmentation ACL, MAC/OUI observation and a CIDR practice script |
| [Lab 02-03 — Security architecture: DMZ, proxy and IDS](labs/ccst-lab-02-03-architecture-dmz-proxy-ids/README.md) | Fundamentals | 2.3 | Three-legged nftables firewall with a DMZ web server, Squid forward proxy for users, Suricata IDS with a custom rule; virtualisation and cloud responsibility worksheet |
| [Lab 02-04 — Secure SoHo wireless set-up](labs/ccst-lab-02-04-secure-soho-wireless/README.md) | Fundamentals | 2.4 | Harden a SoHo router (real or Packet Tracer): admin, firmware, SSID, WPA3/WPA2-AES, WPS off, guest network; observe why SSID hiding and MAC filtering are weak |
| [Lab 02-05 — ACL, firewall and VPN basics](labs/ccst-lab-02-05-acl-firewall-vpn-basics/README.md) | Fundamentals | 2.5 | Standard and extended ACLs on IOS, a stateful host firewall with ufw, and an IKEv2 site-to-site IPsec tunnel between two routers |
| [Lab 02-06 — LAN attacks and defences: DHCP snooping, DAI and port security](labs/ccst-lab-02-06-lan-attack-defense-snooping-dai/README.md) | Intermediate | 2.1 | Rogue DHCP, DHCP starvation, ARP poisoning and MAC flooding from a lab attacker, then DHCP snooping, DAI, port security and IP Source Guard; four injected faults |
| [Lab 02-07 — Segmented campus with DMZ, zone ACLs and NAT](labs/ccst-lab-02-07-segmented-campus-dmz-acl-nat/README.md) | Intermediate | 2.2, 2.3, 2.5 | Router-on-a-stick with user, server, guest and management VLANs, a DMZ with static NAT, PAT, a zone policy matrix implemented as extended ACLs including IPv6; four faults |
| [Lab 02-08 — Enterprise Wi-Fi: 802.1X, dynamic VLANs and an isolated guest network](labs/ccst-lab-02-08-wireless-8021x-guest-segmentation/README.md) | Intermediate | 2.4 | hostapd + FreeRADIUS WPA2/WPA3-Enterprise with PEAP and EAP-TLS, RADIUS-assigned VLANs, WPA3-SAE guest SSID with client isolation; four faults |
| [Lab 02-09 — Remote-access VPN and wired NAC](labs/ccst-lab-02-09-remote-access-vpn-nac/README.md) | Intermediate | 2.5 | WireGuard remote-access VPN with split vs full tunnel, 802.1X + MAB on an IOS switch with FreeRADIUS, guest and auth-fail VLANs; four faults |
| [Lab 02-10 — IDS/IPS tuning and a honeypot](labs/ccst-lab-02-10-ids-ips-honeypot-detection/README.md) | Advanced | 2.1, 2.3 | Suricata inline IPS on NFQUEUE, custom rules for SYN flood, DNS tunnelling and HTTP attacks, OpenCanary honeypot in the DMZ, false-positive tuning and an eve.json summary script; four faults |
| [Lab 02-11 — Secure access troubleshooting](labs/ccst-lab-02-11-secure-access-troubleshooting/README.md) | Advanced | 2.2, 2.5 | Six layered faults across ACL order and wildcards, NAT, an IPv6 bypass, a stateless rule that blocks return traffic and an IPsec proposal mismatch |
| [Lab 02-12 — Enterprise secure-access design review](labs/ccst-lab-02-12-enterprise-access-design-review/README.md) | Advanced | 2.5 | Review a fictional company's access design: zone policy matrix, firewall rule-base analysis with a script (shadowed, redundant and any-any rules), VPN and NAC decisions, written recommendations |
| [Lab 02-13 — SoHo wireless security assessment of your own access point](labs/ccst-lab-02-13-wireless-security-assessment/README.md) | Advanced | 2.4 | Defensive audit of your own AP: audit script over hostapd.conf, router export and logs (WPS, WEP/TKIP, PMF, open guest, hidden SSID and MAC filter as non-controls, WAN admin, UPnP), WPA3-SAE hardening with guest/IoT VLANs, five post-hardening faults |

### References

- Cisco, *CCST Cybersecurity 100-160 Objective Domains* (see `certifications/ccst-cybersecurity-100-160.yaml`)
- RFC 793 / RFC 9293 (TCP), RFC 768 (UDP), RFC 826 (ARP), RFC 792 (ICMP), RFC 2131 (DHCP), RFC 1035 (DNS): <https://www.rfc-editor.org/>
- RFC 1918 (private IPv4), RFC 4291 (IPv6 addressing), RFC 4632 (CIDR), RFC 5737 (documentation IPv4), RFC 4987 (TCP SYN flooding attacks and mitigations), RFC 2827 / BCP 38 (ingress filtering)
- Cisco IOS Security Configuration Guides (DHCP snooping, DAI, port security, 802.1X, IKEv2): <https://www.cisco.com/c/en/us/support/security/index.html>
- nftables wiki: <https://wiki.nftables.org/>
- Suricata documentation: <https://docs.suricata.io/>
- Wi-Fi Alliance, WPA3 specification overview: <https://www.wi-fi.org/discover-wi-fi/security>
- hostapd configuration reference: <https://w1.fi/cgit/hostap/plain/hostapd/hostapd.conf>
- WireGuard: <https://www.wireguard.com/>

## ملخص بالعربية

صُممت بروتوكولات **TCP/IP** لشبكة صغيرة موثوقة، لذلك يثق معظمها بما يصله دون تحقق. في **TCP** يمكن إغراق الخادم
بطلبات **SYN** نصف مفتوحة (SYN flood) أو اختطاف الجلسة، و**UDP** بلا مصافحة فيسهل تزوير المصدر وهجمات التضخيم،
و**HTTP** ينقل البيانات وكلمات المرور نصاً واضحاً فنستخدم **HTTPS**. بروتوكول **ARP** يقبل أي رد فيسمح بانتحال
عنوان البوابة (ARP spoofing) ونحمي منه بـ **Dynamic ARP Inspection**، و**DHCP** يقبل أول عرض فيظهر خادم DHCP مزيف أو
هجوم الاستنزاف ونحمي منهما بـ **DHCP snooping** و **Port Security**، و**ICMP** يُستخدم للاستطلاع والإغراق، و**DNS**
معرض للتسميم والتزوير والتسريب عبر الأنفاق ونحميه بـ **DNSSEC** ومراقبة الاستعلامات.

العناوين تؤثر في الأمن: عناوين **IPv4** الخاصة (RFC 1918) لا تُوجَّه على الإنترنت وتحتاج إلى **NAT**، لكن NAT ليس جداراً
نارياً. نكتب الأقنعة بصيغة **CIDR** مثل `/24`، ونقسم الشبكة إلى مقاطع (**Segmentation**) بشبكات VLAN وقواعد بينها
للحد من الحركة الجانبية. في **IPv6** يوجد دائماً عنوان link-local، ويجب حماية رسائل Router Advertisement وتطبيق
القواعد على IPv6 أيضاً. عنوان **MAC** يعرّف الجهاز لكنه لا يثبت هويته لأنه سهل التغيير.

البنية الأمنية تقسم الشبكة إلى مناطق ثقة: الإنترنت، و**DMZ** للخوادم المنشورة، والشبكة الداخلية، والإدارة. نستخدم
**Proxy** للتحكم في التصفح، و**IDS** لاكتشاف الهجمات من نسخة من الحركة، و**IPS** لمنعها وهو في مسار الحركة، و**Honeypot**
كفخ لا يستخدمه أحد فأي اتصال به مشبوه. في **Virtualization** و **Cloud** يجب فهم نموذج المسؤولية المشتركة.

لشبكة لاسلكية منزلية أو مكتبية صغيرة آمنة: نغيّر كلمة مرور الإدارة ونحدّث البرنامج الثابت، ونستخدم **WPA3** (أو
WPA2 مع AES وعبارة مرور طويلة)، ونعطل **WPS** و **WEP** و **TKIP**، وننشئ شبكة ضيوف معزولة. إخفاء **SSID** وتصفية
عناوين **MAC** ليسا حماية حقيقية. أخيراً نتحكم في الوصول بـ **ACL** (تُقرأ من الأعلى وأول تطابق يفوز وفي نهايتها رفض
ضمني)، و**Firewall** ذي حالة، و**VPN** بين المواقع أو للمستخدمين عن بُعد، و**NAC** مع 802.1X و RADIUS لتحديد من يدخل
الشبكة وإلى أي VLAN.
