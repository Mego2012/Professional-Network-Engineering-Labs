# Module 01 — Network Fundamentals

**Scope:** Exam — CCNA 200-301 v1.1 (Network Fundamentals domain, 20 % of the exam; Layer 2 discovery from Network Access)

This module builds the vocabulary that every later module relies on: what each
network component does, how campus, data-center and WAN topologies are put
together, which cables and optics to use where, how to read IP settings on a
client operating system, the basics of virtualization, and how Cisco devices
discover their neighbours with CDP and LLDP. It finishes with the first hands-on
lab: building and verifying a small office network.

## Learning Objectives

After completing this module you will be able to:

- Explain the role of routers, Layer 2 and Layer 3 switches, next-generation firewalls and IPS, access points, wireless LAN controllers, endpoints and servers, and describe how Power over Ethernet (PoE) feeds them.
- Compare two-tier (collapsed core), three-tier, spine-leaf, WAN, SOHO, on-premises and cloud architectures and pick one for a given requirement.
- Select copper or fibre cabling (UTP category, multimode or single-mode) and the right transceiver for a distance and speed.
- Recognise shared-media versus point-to-point Ethernet and the symptoms of cable and interface problems.
- Verify IP parameters on Windows, macOS and Linux clients.
- Describe server virtualization, containers and VRFs at the level required by the blueprint.
- Configure, verify and secure CDP and LLDP on Cisco IOS devices.
- Navigate the IOS CLI modes and save, display and verify a basic device configuration.

## Exam Mapping

| Blueprint item (CCNA 200-301 v1.1) | Covered in |
|---|---|
| 1.1 Explain the role and function of network components (routers, L2/L3 switches, NGFW and IPS, APs, controllers, endpoints, servers, PoE) | Key Concepts — Network components |
| 1.2 Describe characteristics of network topology architectures (two-tier, three-tier, spine-leaf, WAN, SOHO, on-premises and cloud) | Key Concepts — Topology architectures |
| 1.3 Compare physical interface and cabling types (single-mode fibre, multimode fibre, copper; shared media and point-to-point) | Key Concepts — Cabling |
| 1.4 Identify interface and cable issues (collisions, errors, duplex/speed mismatch) | Introduced here, detailed in [Module 03](../03-ethernet-and-switching/README.md) |
| 1.10 Verify IP parameters for client OS (Windows, macOS, Linux) | Key Concepts — Client OS verification |
| 1.12 Explain virtualization fundamentals (server virtualization, containers, VRFs) | Key Concepts — Virtualization |
| 2.3 Configure and verify Layer 2 discovery protocols (CDP and LLDP) | Configuration Reference + Lab 01-01 |

> **Blueprint note:** CCNA 200-301 v2.0 becomes live on 2027-02-03 and places more
> weight on hands-on automation. The fundamentals in this module remain core
> knowledge; always confirm the current objective list on the official Cisco
> exam page before booking.

## Key Concepts

### Network components

| Component | OSI layer of decision | What it does | Typical CCNA example |
|---|---|---|---|
| Router | Layer 3 | Connects different IP networks, keeps a routing table, forwards packets by longest prefix match, separates broadcast domains, often provides NAT, DHCP, VPN | ISR 1000/4000, Catalyst 8000, IOSv in labs |
| Layer 2 switch | Layer 2 | Learns source MAC addresses, forwards frames by destination MAC, floods unknown unicast/broadcast within a VLAN; each port is its own collision domain | Catalyst 2960/9200, IOSvL2 |
| Layer 3 (multilayer) switch | Layers 2 and 3 | Switches inside a VLAN **and** routes between VLANs in hardware using SVIs or routed ports | Catalyst 3650/9300/9500 |
| Next-generation firewall (NGFW) | Layers 3–7 | Stateful filtering plus application visibility (AVC), user identity, URL filtering, malware and intrusion prevention | Cisco Secure Firewall (Firepower) |
| IPS | Layers 3–7 | Inspects traffic inline and drops packets that match attack signatures or anomalies; an IDS only alerts from a copy of traffic | Snort engine inside Secure Firewall |
| Access point (AP) | Layers 1–2 | Bridges 802.11 wireless clients to the wired LAN | Catalyst 9100 APs |
| Wireless LAN controller (WLC) | Management/control | Centrally configures APs, handles RF management, roaming and client authentication (split-MAC with lightweight APs) | Catalyst 9800 |
| Endpoint | Host | Generates or consumes traffic: PCs, phones, printers, IoT sensors, cameras | |
| Server | Host | Provides services (DNS, DHCP, web, file, directory) to many clients; often virtualized | Windows Server, Linux |

**Collision vs broadcast domains.** A hub repeats bits to every port, so all
ports share one collision domain. A switch makes every port a separate collision
domain but, by default, keeps all ports of a VLAN in one broadcast domain. A router
interface (or a VLAN) terminates a broadcast domain.

#### Power over Ethernet

PoE lets a switch (Power Sourcing Equipment, **PSE**) power a device (Powered
Device, **PD**) over the same twisted pair that carries data. The switch first
*detects* a valid PD signature, optionally *classifies* it to learn the power
class, then supplies about 48 V DC.

| Standard | Common name | Power at PSE port | Power available at PD |
|---|---|---|---|
| IEEE 802.3af (Type 1) | PoE | 15.4 W | 12.95 W |
| IEEE 802.3at (Type 2) | PoE+ | 30 W | 25.5 W |
| IEEE 802.3bt Type 3 | PoE++ / 4PPoE | 60 W | 51 W |
| IEEE 802.3bt Type 4 | PoE++ | 90 W | 71.3 W |
| Cisco UPOE / UPOE+ | Cisco | 60 W / 90 W | similar to 802.3bt |

The switch has a total **PoE budget**; when it is exhausted new PDs are not
powered. Use `show power inline` to see per-port draw and remaining budget.

### Topology architectures

```mermaid
flowchart TB
    subgraph ThreeTier["Three-tier campus"]
        C1["Core 1"] --- C2["Core 2"]
        C1 --- D1["Dist 1"]
        C1 --- D2["Dist 2"]
        C2 --- D1
        C2 --- D2
        D1 --- A1["Access 1"]
        D1 --- A2["Access 2"]
        D2 --- A1
        D2 --- A2
    end
    subgraph SpineLeaf["Spine-leaf data center"]
        S1["Spine 1"] --- L1["Leaf 1"]
        S1 --- L2["Leaf 2"]
        S1 --- L3["Leaf 3"]
        S2["Spine 2"] --- L1
        S2 --- L2
        S2 --- L3
    end
```

| Architecture | Structure | When to use it |
|---|---|---|
| **Two-tier (collapsed core)** | Access layer + combined distribution/core | Single building or small campus; saves a layer of switches. See [collapsed core](../../docs/architecture/collapsed-core.md). |
| **Three-tier** | Access (end devices, PoE, port security) → Distribution (policy, inter-VLAN routing, aggregation, FHRP) → Core (fast, simple, highly available transport) | Large multi-building campus; core isolates distribution blocks from each other. See [three-tier](../../docs/architecture/three-tier.md). |
| **Spine-leaf** | Every leaf connects to every spine; leaves never connect to leaves, spines never to spines | Data centers with heavy east-west traffic; any leaf-to-leaf path is exactly two hops, so latency is predictable and capacity scales by adding spines |
| **WAN** | Connects sites over provider services: MPLS, Metro Ethernet, broadband Internet with VPN, 4G/5G; topologies hub-and-spoke, full/partial mesh, point-to-point | Branch connectivity |
| **SOHO** | One integrated device: router + switch + AP + firewall + DHCP/NAT | Small/home office with a handful of users |
| **On-premises vs cloud** | On-prem: the organisation owns and runs the hardware. Cloud (IaaS, PaaS, SaaS) — public, private, hybrid: capacity consumed as a service, reached over Internet/VPN/private interconnect | Trade-off of CapEx vs OpEx, control vs agility, data location and latency |

### Physical interfaces and cabling

#### Copper (UTP)

| Category | Typical use | Maximum length |
|---|---|---|
| Cat 5e | 1000BASE-T | 100 m |
| Cat 6 | 1000BASE-T; 10GBASE-T up to ~55 m | 100 m (1 Gb/s) |
| Cat 6a | 10GBASE-T | 100 m |
| Cat 8 | 25/40GBASE-T in data-center racks | 30 m |

- 10BASE-T and 100BASE-TX use two pairs (pins 1,2 transmit and 3,6 receive on a PC).
  1000BASE-T and faster use all four pairs bidirectionally.
- A **straight-through** cable connects unlike devices (PC↔switch, router↔switch);
  a **crossover** cable connects like devices (switch↔switch, PC↔PC, router↔router).
  Modern ports support **Auto-MDIX**, which detects and corrects the pinout so either
  cable works — but only when speed/duplex are left to auto-negotiate.

#### Fibre

| Property | Multimode (MMF) | Single-mode (SMF) |
|---|---|---|
| Core diameter | 50 µm (OM3/OM4/OM5) or 62.5 µm (OM1) | ~9 µm |
| Light source | LED or VCSEL, 850 nm | Laser, 1310/1550 nm |
| Distance (1/10 Gb/s) | 1000BASE-SX ≈ 550 m; 10GBASE-SR 300 m (OM3) / 400 m (OM4) | 1000BASE-LX/LH 10 km; 10GBASE-LR 10 km; ER 40 km |
| Cost | Cheaper optics | More expensive optics, cheaper per metre over distance |
| Typical use | Inside a building, data-center rows | Between buildings, campus backbone, WAN |

Fibre needs a transceiver (SFP for 1 Gb/s, SFP+ for 10 Gb/s, SFP28 for 25 Gb/s,
QSFP+/QSFP28 for 40/100 Gb/s). Common connectors are LC (small, most common) and SC.
Fibre is immune to electromagnetic interference and does not carry ground
potential between buildings, which is why inter-building links use it.

#### Shared media vs point-to-point

- **Shared media**: legacy coaxial Ethernet or hubs — all stations contend for the
  medium, use CSMA/CD and run half duplex. Collisions are normal.
- **Point-to-point**: one device on each end of a cable (switch port to host or to
  another switch). Full duplex is used, CSMA/CD is disabled and collisions should
  never happen. Any collision counter that increments on a full-duplex link signals
  a problem — usually a duplex mismatch (see [Module 03](../03-ethernet-and-switching/README.md)).

### Interface and cable issues (overview)

| Counter / symptom in `show interfaces` | Usual cause |
|---|---|
| `runts`, `giants` | Frames shorter than 64 bytes / longer than the MTU; faulty NIC, MTU mismatch |
| `CRC`, `input errors` | Bad cable, EMI, bad connector, damaged transceiver, duplex mismatch |
| `collisions` on a full-duplex link, `late collision` | Duplex mismatch (late collisions on the half-duplex side) |
| `output drops` | Congestion; egress buffer exhaustion |
| Interface `down/down`, `notconnect` | No cable, wrong cable type, remote end shut, failed SFP |
| `err-disabled` | A protection feature shut the port (port security, BPDU Guard, UDLD) |

### Verifying IP parameters on client operating systems

| Task | Windows | macOS | Linux |
|---|---|---|---|
| Show addresses, mask, gateway | `ipconfig` / `ipconfig /all` | `ifconfig en0`, `networksetup -getinfo "Wi-Fi"` | `ip address show`, `ip route show` |
| Show DNS servers | `ipconfig /all`, `Get-DnsClientServerAddress` | `scutil --dns` | `resolvectl status` or `cat /etc/resolv.conf` |
| Show MAC address | `getmac`, `ipconfig /all` | `ifconfig en0 \| grep ether` | `ip link show` |
| Renew DHCP lease | `ipconfig /release` then `ipconfig /renew` | `sudo ipconfig set en0 DHCP` | `sudo dhclient -r && sudo dhclient` (or NetworkManager `nmcli`) |
| ARP / neighbour cache | `arp -a` | `arp -a` | `ip neigh show` |
| Path test | `tracert`, `ping` | `traceroute`, `ping` | `traceroute`/`tracepath`, `ping` |

What to check every time: the address is in the right subnet, the mask matches
the router's interface mask, the default gateway is the router's address *in that
same subnet*, and DNS servers are reachable. An address in `169.254.0.0/16`
(APIPA / link-local) means the client did not get a DHCP lease.

### Virtualization fundamentals

- **Server virtualization**: a hypervisor shares one physical host among many
  virtual machines (VMs), each with its own OS. Type 1 (bare-metal: ESXi, Hyper-V,
  KVM) runs directly on hardware; Type 2 (VMware Workstation, VirtualBox) runs on a
  host OS. VMs connect to the network through a **virtual switch** inside the
  hypervisor, which is then trunked to the physical switch.
- **Containers**: package an application and its libraries but share the host
  kernel (Docker, Kubernetes). They start in seconds and are far lighter than VMs,
  but all containers on a host must use a compatible kernel.
- **VRF (Virtual Routing and Forwarding)**: splits one router into several
  independent routing tables. Interfaces are placed in a VRF; overlapping IP
  ranges can exist in different VRFs. VRF-Lite (without MPLS) is used to separate
  tenants or guest traffic.

### Cisco IOS CLI essentials

| Mode | Prompt | Enter with |
|---|---|---|
| User EXEC | `R1>` | Log in |
| Privileged EXEC | `R1#` | `enable` |
| Global configuration | `R1(config)#` | `configure terminal` |
| Interface configuration | `R1(config-if)#` | `interface GigabitEthernet0/0` |
| Line configuration | `R1(config-line)#` | `line vty 0 4` |

The **running-config** lives in RAM and takes effect immediately; the
**startup-config** lives in NVRAM and is loaded at boot. `copy running-config
startup-config` (or `write memory`) saves changes. `do <command>` runs an EXEC
command from configuration mode.

### Layer 2 discovery: CDP and LLDP

```mermaid
sequenceDiagram
    participant R1 as R1 Gi0/0
    participant SW1 as SW1 Gi0/0
    R1->>SW1: CDP advertisement (01:00:0C:CC:CC:CC) every 60 s, holdtime 180 s
    R1->>SW1: LLDP advertisement (01:80:C2:00:00:0E) every 30 s, holdtime 120 s
    SW1->>R1: CDP / LLDP advertisement (hostname, port, platform, capabilities, mgmt IP)
    Note over R1,SW1: Neighbours are cached; entries age out when holdtime expires
```

| Feature | CDP | LLDP |
|---|---|---|
| Standard | Cisco proprietary | IEEE 802.1AB (vendor neutral) |
| Default on IOS | Enabled globally and per interface | Disabled on most IOS routers/switches (`lldp run` enables it) |
| Advertisement timer | 60 s (`cdp timer`) | 30 s (`lldp timer`) |
| Holdtime | 180 s (`cdp holdtime`) | 120 s (`lldp holdtime`) |
| Information | Device ID, IP address, platform, capabilities, port ID, IOS version, native VLAN, duplex, VTP domain | Chassis ID, port ID, system name/description, capabilities, management address; LLDP-MED adds voice VLAN/PoE for phones |
| Control per interface | `cdp enable` / `no cdp enable` | `lldp transmit` / `lldp receive` (separately) |

Both protocols are Layer 2 only — they are **not** forwarded by switches or routed.
They are invaluable for documenting and verifying cabling, but they leak
platform and software information, so disable them on interfaces facing the
Internet, providers or untrusted users.

## Configuration Reference

```text
! Basic device hardening and identity (IOS / IOS-XE)
hostname R1
no ip domain-lookup                         ! stop typos being resolved as hostnames
ip domain-name lab.example.com              ! needed for RSA keys / SSH
enable algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
username netadmin privilege 15 algorithm-type scrypt secret CHANGE_ME_LAB_ONLY
service password-encryption
banner motd #Authorized access only - lab device#
!
interface GigabitEthernet0/0
 description LAN to SW1 Gi0/0
 ip address 192.168.1.1 255.255.255.0
 no shutdown
!
line con 0
 logging synchronous                        ! console messages do not break your typing
 exec-timeout 15 0
 login local
line vty 0 4
 login local
 transport input ssh
```

Generate SSH keys once (not stored as text in the config): `crypto key generate rsa modulus 2048` and `ip ssh version 2`.

```text
! CDP
cdp run                                     ! global (default on)
cdp timer 60
cdp holdtime 180
interface GigabitEthernet0/1
 no cdp enable                              ! never advertise towards a provider
!
! LLDP
lldp run                                    ! global (default off on most IOS)
lldp timer 30
lldp holdtime 120
interface GigabitEthernet0/1
 no lldp transmit                           ! receive-only towards an untrusted peer
 lldp receive
```

```text
! Layer 2 switch management (IOSvL2 / Catalyst)
interface Vlan1
 ip address 192.168.1.2 255.255.255.0
 no shutdown
ip default-gateway 192.168.1.1             ! a Layer 2 switch needs this to be managed remotely
```

## Verification Commands

| Command | What to look for |
|---|---|
| `show version` | IOS version, uptime, image file, interface count, configuration register (0x2102) |
| `show running-config` / `show startup-config` | Does the saved config match the running one? |
| `show ip interface brief` | Every used interface `up/up` with the correct address; `administratively down` means `shutdown` |
| `show interfaces GigabitEthernet0/0` | Line/protocol state, speed/duplex, input/CRC errors, collisions |
| `show interfaces status` (switch) | `connected`/`notconnect`/`err-disabled`, VLAN, duplex, speed per port |
| `show cdp neighbors` | Device ID, local interface, holdtime, capability (R, S, I…), platform, remote port |
| `show cdp neighbors detail` / `show cdp entry *` | Neighbour IP address and IOS version — confirm addressing without logging in |
| `show cdp interface` | Which interfaces run CDP and their timers |
| `show lldp neighbors` / `show lldp neighbors detail` | Chassis ID, port ID, system name, management address |
| `show lldp` | Global LLDP status and timers |
| `show power inline` | PoE budget, per-port class and watts |
| `show mac address-table` | Which MAC addresses the switch learned on which port |

## Troubleshooting

```mermaid
flowchart TD
    A["Host cannot reach the network"] --> B{"Link light / show interfaces status"}
    B -- notconnect --> B1["Check cable, port, SFP, remote shutdown"]
    B -- err-disabled --> B2["show interfaces status err-disabled; fix cause; shut/no shut"]
    B -- connected --> C{"Host IP settings correct? ipconfig / ip addr"}
    C -- APIPA 169.254.x.x --> C1["DHCP problem"]
    C -- wrong mask or gateway --> C2["Correct host configuration"]
    C -- correct --> D{"Ping default gateway"}
    D -- fails --> D1["VLAN, ARP, gateway interface down, duplex errors"]
    D -- succeeds --> E{"Ping remote host / traceroute"}
    E -- fails --> E1["Routing table, return route, ACL/firewall"]
    E -- succeeds --> F["Check DNS: nslookup / Resolve-DnsName"]
```

| Fault | Symptom | Diagnose | Fix |
|---|---|---|---|
| Interface `administratively down` | `show ip interface brief` shows it | Look for `shutdown` under the interface | `no shutdown` |
| No CDP neighbours on a link | `show cdp neighbors` empty for that port | `show cdp interface`, `show running-config interface` | `cdp enable` on both ends, or check the physical link |
| No LLDP neighbours | `show lldp` says "LLDP is not enabled" | Global status | `lldp run`; check `lldp transmit/receive` on both sides |
| Host has wrong default gateway | Local pings work, remote fail | `ipconfig`, `ip route` | Point the gateway to the router address in the host's subnet |
| Switch not manageable from another subnet | Ping from same subnet works, remote fails | `show running-config \| include default-gateway` | `ip default-gateway <router IP>` |
| Typo in EXEC freezes the console | "Translating…domain server" | Hostname resolution of typo | `no ip domain-lookup` |
| Increasing CRC/late collisions | Slow transfers | `show interfaces` counters | Fix duplex/speed or replace cable (Module 03) |

## Knowledge Check

**Q1.** Which device separates broadcast domains by default: a hub, a Layer 2 switch or a router?

<details><summary>Answer</summary>

A router. Each router interface is a separate broadcast domain. A Layer 2 switch separates collision domains but floods broadcasts to all ports in the same VLAN; a hub separates neither.

</details>

**Q2.** A data center has heavy server-to-server (east-west) traffic and needs predictable latency. Which architecture fits best and why?

<details><summary>Answer</summary>

Spine-leaf. Every leaf connects to every spine, so any leaf-to-leaf path is exactly leaf → spine → leaf, giving equal-cost, predictable paths. Capacity grows horizontally by adding spines or leaves.

</details>

**Q3.** You must connect two buildings 2 km apart at 10 Gb/s. Which cable and optic class do you choose?

<details><summary>Answer</summary>

Single-mode fibre with 10GBASE-LR optics (10 km reach). Multimode 10GBASE-SR is limited to roughly 300–400 m and copper to 100 m.

</details>

**Q4.** What is the maximum power an 802.3at (PoE+) port supplies at the switch, and how much is guaranteed at the device?

<details><summary>Answer</summary>

30 W at the PSE port and 25.5 W at the powered device; the difference is lost in the cable.

</details>

**Q5.** A Windows PC shows the address 169.254.37.10. What does this tell you?

<details><summary>Answer</summary>

The PC used APIPA (link-local IPv4) because it did not receive a DHCP lease. Investigate DHCP server reachability, the VLAN of the port and any DHCP relay (`ip helper-address`).

</details>

**Q6.** What are the default CDP and LLDP advertisement and hold timers on Cisco IOS?

<details><summary>Answer</summary>

CDP: 60-second timer, 180-second holdtime. LLDP: 30-second timer, 120-second holdtime.

</details>

**Q7.** Why should CDP be disabled on an interface facing an Internet service provider, and which command does it?

<details><summary>Answer</summary>

CDP reveals hostname, platform, IOS version and addresses, which helps an attacker. Use `no cdp enable` in interface configuration mode (or `no cdp run` globally).

</details>

**Q8.** Which LLDP commands make an interface listen to neighbours but not advertise itself?

<details><summary>Answer</summary>

`no lldp transmit` and `lldp receive` under the interface (with `lldp run` enabled globally).

</details>

**Q9.** What is the main difference between a virtual machine and a container?

<details><summary>Answer</summary>

A VM includes a full guest operating system on a hypervisor; a container shares the host's kernel and packages only the application and its dependencies, so it is lighter and starts faster but must be kernel-compatible with the host.

</details>

**Q10.** What does a VRF provide on a router?

<details><summary>Answer</summary>

Multiple independent routing tables on one device. Interfaces in different VRFs cannot reach each other by default and may use overlapping address space.

</details>

## Labs

| Lab | Level | Purpose | Difficulty |
|---|---|---|---|
| [ccna-lab-01-01-small-office-network](labs/ccna-lab-01-01-small-office-network/README.md) | 1 Fundamentals | Build a router + switch + PC office network, basic hardening, SSH, CDP and LLDP verification | Beginner |
| [ccna-lab-01-02-branch-two-subnets-dns](labs/ccna-lab-01-02-branch-two-subnets-dns/README.md) | 2 Intermediate | Branch with staff and server subnets, cross-subnet switch management, local DNS host table, NTP and a verifiable documentation pack | Intermediate |
| [ccna-lab-01-03-office-fault-diagnosis](labs/ccna-lab-01-03-office-fault-diagnosis/README.md) | 3 Advanced | Diagnose an office that does not match its documentation: wrong uplink port, wrong gateway mask, duplicate IP, unreachable default-route next hop | Advanced |
| [ccna-lab-01-04-soho-two-tier-campus-roles](labs/ccna-lab-01-04-soho-two-tier-campus-roles/README.md) | 1 Fundamentals | SOHO router with DHCP, DNS, zone-based firewall and PAT plus a two-tier campus: component roles, endpoints vs servers, hub vs switch collision domains, PoE budget worksheet | Beginner |
| [ccna-lab-01-05-linux-host-virtualization-architectures](labs/ccna-lab-01-05-linux-host-virtualization-architectures/README.md) | 1 Fundamentals | One Linux host builds a virtual switch, a three-tier campus, a spine-leaf fabric with ECMP and a WAN/cloud model from namespaces; VRF-lite overlapping tenants on a router | Beginner |
| [ccna-lab-01-06-three-tier-wan-ngfw-ips-media](labs/ccna-lab-01-06-three-tier-wan-ngfw-ips-media/README.md) | 2 Intermediate | Three-tier campus with branch over E-Line and GRE backup, firewall placement with ZBF, inline Suricata IPS vs IDS, PoE and cabling/optics calculations | Intermediate |
| [ccna-lab-01-07-spine-leaf-containers-hybrid-cloud](labs/ccna-lab-01-07-spine-leaf-containers-hybrid-cloud/README.md) | 2 Intermediate | Spine-leaf fabric with OSPF ECMP, Docker containers on VLANs via macvlan, border leaf with VPN to a cloud VPC and a SOHO split tunnel | Intermediate |
| [ccna-lab-01-08-architecture-ticket-set](labs/ccna-lab-01-08-architecture-ticket-set/README.md) | 3 Advanced | Twelve tickets plus two design decisions across campus, edge, fabric, virtual host, SOHO and cloud: duplex, VLANs, misplaced firewall rule, ECMP loss, NAT, hub-and-spoke routing, PoE, optics, oversubscription | Advanced |

Next module: [02 — OSI and TCP/IP Models](../02-osi-and-tcpip-models/README.md).

### References

- Cisco CCNA 200-301 exam topics: <https://learningnetwork.cisco.com/s/ccna-exam-topics>
- Cisco IOS CDP configuration guide: <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/cdp/configuration/15-mt/cdp-15-mt-book.html>
- LLDP configuration (Catalyst): <https://www.cisco.com/c/en/us/support/docs/switches/catalyst-9300-series-switches/>
- IEEE 802.1AB (LLDP) and IEEE 802.3bt (PoE): <https://standards.ieee.org/>
- RFC 3927 — Dynamic Configuration of IPv4 Link-Local Addresses: <https://www.rfc-editor.org/rfc/rfc3927>

## ملخص بالعربية

تشرح هذه الوحدة أساسيات الشبكات التي تُبنى عليها بقية وحدات CCNA. يعمل الـ Router
على الطبقة الثالثة ويربط شبكات IP مختلفة ويفصل مجالات البث (Broadcast Domains)، بينما
يعمل الـ Layer 2 Switch على الطبقة الثانية ويتعلم عناوين MAC ويجعل كل منفذ مجال تصادم
مستقلاً. الـ Multilayer Switch يجمع بين التحويل والتوجيه، والـ NGFW والـ IPS يحميان الشبكة
بفحص التطبيقات والهجمات، والـ AP والـ WLC يقدمان الشبكة اللاسلكية. تقنية PoE تغذي الأجهزة
بالكهرباء عبر كابل الشبكة نفسه (802.3af بقدرة 15.4 واط، و802.3at بقدرة 30 واط، و802.3bt حتى 90 واط).

من حيث التصميم: الـ Two-tier (Collapsed Core) مناسب للمباني الصغيرة، والـ Three-tier للحرم
الكبير، والـ Spine-leaf لمراكز البيانات ذات حركة east-west الكثيفة. في الكابلات: النحاس UTP
حتى 100 متر، والألياف Multimode لمسافات المباني، والـ Single-mode للمسافات الطويلة بين المباني.
الروابط الحديثة Point-to-point تعمل Full duplex ولا يجب أن تظهر فيها تصادمات.

تعلّمنا أيضاً التحقق من إعدادات IP على Windows (`ipconfig /all`) وmacOS (`ifconfig`) وLinux
(`ip address show`)، وأن العنوان 169.254.x.x يعني فشل DHCP. تعرفنا على المحاكاة الافتراضية
(VMs، Containers، VRF). وأخيراً بروتوكولا الاكتشاف CDP (خاص بـ Cisco، مفعّل افتراضياً) وLLDP
(معيار IEEE 802.1AB، يُفعّل بالأمر `lldp run`) يساعدان على توثيق التوصيلات، لكن يجب تعطيلهما
على المنافذ المواجهة لمزود الخدمة باستخدام `no cdp enable` لأسباب أمنية.
