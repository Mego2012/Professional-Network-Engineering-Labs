# Lab 01-04 — SOHO Router and Two-Tier Campus: Build, Identify and Verify Every Component

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-01-04-soho-two-tier-campus-roles` |
| Track / Module | CCNA — [01 Network Fundamentals](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 150 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML (13 nodes: above CML-Free) |
| Requirements | 3 x Cisco IOSv 15.9 + 3 x IOSvL2 15.2 (CML licence or own images) or free Packet Tracer; free VPCS hosts; one Linux node with python3; a hub (GNS3 built-in or Packet Tracer Hub-PT); Wireshark — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.1.a, 1.1.c, 1.1.f, 1.1.g, 1.2.a, 1.2.e, 1.3.b |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Build a **SOHO** site whose single router is also a DHCP server, DNS proxy, NAT device and stateful firewall, and prove each of those functions with a show command.
- Build a **two-tier (collapsed-core)** campus: access switches for endpoints, one multilayer switch that combines distribution and core, and an edge router towards the Internet. Prove with traceroute which tier does what.
- Configure a **stateful zone-based firewall** and show that return traffic is allowed while connections started from the Internet are dropped; list what a next-generation firewall and an IPS would add.
- Produce an **endpoint inventory** (desktops, printer, server, SOHO PC) from MAC, ARP and DHCP tables instead of guessing.
- Start a **server** service on Linux and prove what makes it a server (a listening socket on a known port, reached by many clients).
- Compare **shared media** (a hub) with **point-to-point** switched links using duplex fields and Wireshark captures.

## 2. Scenario

A small accountancy firm has two kinds of sites. The owner works from a **home office** with one
broadband router and a laptop. The **main office** is a single building with two floors: floor 1
has desktops and a network printer, floor 2 still has an old **hub** that two desktops share,
and an intranet web server sits in a small server corner. The firm's IT contractor has asked you
to rebuild both sites in the lab and hand over a *component and role sheet*: for every box, which
job it does and which command proves it. The sheet will be reused in Labs 01-06 and 01-08, when
the firm grows into a three-tier campus and a data center.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| ISP | Simulated provider; Lo0 192.0.2.1 is the "Internet" test server | Cisco IOSv 15.9 | ISR 4331 | 1 |
| SOHO-R1 | All-in-one home office router | Cisco IOSv 15.9 | ISR 4331 (or Home Router-PT for the GUI view) | 1 |
| EDGE-R1 | Campus Internet edge router | Cisco IOSv 15.9 | ISR 4331 | 1 |
| CSW1 | Collapsed core / distribution (multilayer switch) | Cisco IOSvL2 15.2 | Catalyst 3650-24PS | 1 |
| ASW1, ASW2 | Access switches | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 2 |
| HUB1 | Legacy hub (shared medium) | GNS3 built-in **Ethernet hub** | Hub-PT | 1 |
| PC1, PC2, PC3, SOHO-PC | Desktops / laptop | VPCS | PC-PT | 4 |
| PRN1 | Network printer | VPCS | Printer-PT | 1 |
| SRV1 | Intranet web server | Linux (Ubuntu 22.04 cloud image or Debian) with python3 | Server-PT (HTTP service) | 1 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSv 15.9 (3) and IOSvL2 15.2 (3): licensed Cisco images, included with CML; CML-Free substitutes IOL / IOL-L2. Free alternative: Packet Tracer 8.x.
- VPCS: free. Linux node: free (any distribution with `iproute2`, `ss` and `python3`).
- **Hub:** GNS3 has a built-in *Ethernet hub*, Packet Tracer has *Hub-PT*. CML and EVE-NG have no hub node: do Task 7 in GNS3 or Packet Tracer. `tools/gns3_lab.py build` creates HUB1 as an Ethernet *switch*; delete it and drop an *Ethernet hub* in its place (same three cables) before Task 7.
- Wireshark (free) for captures; GNS3 starts it from *right-click link → Start capture*.
- **13 nodes:** above the CML-Free limit of 5. Run it in GNS3, EVE-NG, CML with a licence or Packet Tracer.

> **Packet Tracer mapping:** ISR 4331 ports are `Gi0/0/0` (LAN) and `Gi0/0/1` (WAN). The 3650's ports are
> `Gi1/0/1`–`Gi1/0/4`; use them in place of CSW1 `Gi0/0`–`Gi0/3` (Gi1/0/1 is the routed uplink). On the 2960
> the uplink is `Gi0/1` and hosts are on `Fa0/1`, `Fa0/2`. Packet Tracer accepts the zone-based firewall
> commands only on ISR models with the *securityk9* licence enabled (`license boot module c4300 technology-package securityk9`, then reload).

## 4. Topology

```mermaid
flowchart TB
    subgraph SOHO["SOHO site (one box does everything)"]
        SPC["SOHO-PC<br/>DHCP 192.168.1.10+"] -- "eth0 — Gi0/0<br/>192.168.1.0/24" --- SR["SOHO-R1<br/>router + DHCP + DNS proxy<br/>PAT + zone firewall"]
    end
    SR -- "Gi0/1 .2 — Gi0/0 .1<br/>203.0.113.0/30" --- ISP["ISP<br/>Lo0 192.0.2.1"]
    ISP -- "Gi0/1 .5 — Gi0/1 .6<br/>203.0.113.4/30" --- ER["EDGE-R1<br/>PAT"]
    subgraph CAMPUS["Two-tier campus"]
        ER -- "Gi0/0 .1 — Gi0/0 .2<br/>10.255.0.0/30 routed" --- CSW1["CSW1 collapsed core<br/>SVIs 10/40/99/100"]
        CSW1 -- "Gi0/1 — Gi0/0<br/>trunk 10,40,99" --- ASW1
        CSW1 -- "Gi0/2 — Gi0/0<br/>trunk 10,99" --- ASW2
        CSW1 -- "Gi0/3 — eth0<br/>VLAN 100" --- SRV1["SRV1<br/>10.0.100.10:8080"]
        ASW1 -- "Gi0/1 — eth0<br/>VLAN 10" --- PC1["PC1 10.0.10.11"]
        ASW1 -- "Gi0/2 — eth0<br/>VLAN 40" --- PRN1["PRN1 10.0.40.21"]
        ASW2 -- "Gi0/1 — e0<br/>VLAN 10" --- HUB1(["HUB1<br/>shared medium"])
        HUB1 -- "e1 — eth0" --- PC2["PC2 10.0.10.12"]
        HUB1 -- "e2 — eth0" --- PC3["PC3 10.0.10.13"]
    end
```

## 5. IP Addressing Table

| Device | Interface | IPv4 address | Default gateway | Description |
|---|---|---|---|---|
| ISP | Gi0/0 | 203.0.113.1/30 | — | To SOHO-R1 |
| ISP | Gi0/1 | 203.0.113.5/30 | — | To EDGE-R1 |
| ISP | Lo0 | 192.0.2.1/32 | — | `www.test.example.net` |
| SOHO-R1 | Gi0/0 | 192.168.1.1/24 | — | SOHO LAN, DHCP pool .10–.254 |
| SOHO-R1 | Gi0/1 | 203.0.113.2/30 | 203.0.113.1 | Internet |
| SOHO-PC | eth0 | DHCP (192.168.1.10 expected) | 192.168.1.1 | DNS 192.168.1.1 |
| EDGE-R1 | Gi0/0 | 10.255.0.1/30 | — | To CSW1 |
| EDGE-R1 | Gi0/1 | 203.0.113.6/30 | 203.0.113.5 | Internet |
| CSW1 | Gi0/0 | 10.255.0.2/30 | 10.255.0.1 (default route) | Routed port |
| CSW1 | Vlan10 / 40 / 99 / 100 | 10.0.10.1 / 10.0.40.1 / 10.0.99.1 / 10.0.100.1 (/24) | — | Gateways |
| ASW1 | Vlan99 | 10.0.99.11/24 | 10.0.99.1 | Management |
| ASW2 | Vlan99 | 10.0.99.12/24 | 10.0.99.1 | Management |
| PC1 | eth0 | 10.0.10.11/24 | 10.0.10.1 | Floor 1 desktop |
| PC2 | eth0 | 10.0.10.12/24 | 10.0.10.1 | Floor 2 desktop (hub) |
| PC3 | eth0 | 10.0.10.13/24 | 10.0.10.1 | Floor 2 desktop (hub) |
| PRN1 | eth0 | 10.0.40.21/24 | 10.0.40.1 | Network printer |
| SRV1 | eth0 | 10.0.100.10/24 | 10.0.100.1 | Intranet web server, TCP 8080 |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway (CSW1) | Ports |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | ASW1 Gi0/1, ASW2 Gi0/1 (hub) |
| 40 | PRINTERS | 10.0.40.0/24 | 10.0.40.1 | ASW1 Gi0/2 |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 | Switch SVIs |
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 | CSW1 Gi0/3 |
| 999 | NATIVE-UNUSED | — | — | Native VLAN of the trunks |

The SOHO site has no VLANs: its single LAN is the router's Gi0/0 (in a real SOHO router, the built-in switch ports).

## 7. Configuration Files

| Device | Final solution |
|---|---|
| ISP | [configs/final/ISP.cfg](configs/final/ISP.cfg) |
| SOHO-R1 | [configs/final/SOHO-R1.cfg](configs/final/SOHO-R1.cfg) |
| EDGE-R1 | [configs/final/EDGE-R1.cfg](configs/final/EDGE-R1.cfg) |
| CSW1 | [configs/final/CSW1.cfg](configs/final/CSW1.cfg) |
| ASW1 | [configs/final/ASW1.cfg](configs/final/ASW1.cfg) |
| ASW2 | [configs/final/ASW2.cfg](configs/final/ASW2.cfg) |
| SRV1 | [scripts/SRV1.sh](scripts/SRV1.sh) (Linux, run as root) |

Start from blank devices. Every config begins with the same baseline (hostname, scrypt secrets, local
user, banner, SSH-only VTY); generate SSH keys once per device with `crypto key generate rsa modulus 2048`.
Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Provider and SOHO routing (router role).** Configure ISP from its final config. On SOHO-R1
apply the baseline, the two interfaces and the default route:

```text
SOHO-R1(config)# interface GigabitEthernet0/0
SOHO-R1(config-if)#  ip address 192.168.1.1 255.255.255.0
SOHO-R1(config-if)#  no shutdown
SOHO-R1(config)# interface GigabitEthernet0/1
SOHO-R1(config-if)#  ip address 203.0.113.2 255.255.255.252
SOHO-R1(config-if)#  no cdp enable
SOHO-R1(config-if)#  no shutdown
SOHO-R1(config)# ip route 0.0.0.0 0.0.0.0 203.0.113.1 name ISP-DEFAULT
```

Two interfaces in two different subnets plus a routing table: that is the router function. Each
router interface is also a separate broadcast domain.

**Task 2 — DHCP and DNS proxy (SOHO "home router" functions).**

```text
SOHO-R1(config)# ip dhcp excluded-address 192.168.1.1 192.168.1.9
SOHO-R1(config)# ip dhcp pool SOHO-LAN
SOHO-R1(dhcp-config)#  network 192.168.1.0 255.255.255.0
SOHO-R1(dhcp-config)#  default-router 192.168.1.1
SOHO-R1(dhcp-config)#  dns-server 192.168.1.1
SOHO-R1(dhcp-config)#  domain-name soho.example.com
SOHO-R1(config)# ip domain-lookup
SOHO-R1(config)# ip dns server
SOHO-R1(config)# ip host www.test.example.net 192.0.2.1
SOHO-PC> ip dhcp
SOHO-PC> show ip
```

The baseline disables `ip domain-lookup` on every device; SOHO-R1 turns it back on because it now
answers DNS for the LAN (a consumer router forwards to the provider's DNS; here the host table plays
that part).

**Task 3 — PAT (the address-sharing function).**

```text
SOHO-R1(config)# ip access-list standard ACL-NAT-SOHO
SOHO-R1(config-std-nacl)#  permit 192.168.1.0 0.0.0.255
SOHO-R1(config)# ip nat inside source list ACL-NAT-SOHO interface GigabitEthernet0/1 overload
SOHO-R1(config)# interface GigabitEthernet0/0
SOHO-R1(config-if)#  ip nat inside
SOHO-R1(config)# interface GigabitEthernet0/1
SOHO-R1(config-if)#  ip nat outside
SOHO-PC> ping www.test.example.net
SOHO-R1# show ip nat translations
```

The ISP has no route to 192.168.1.0/24; replies come back only because PAT rewrote the source to
203.0.113.2.

**Task 4 — Stateful zone-based firewall (firewall role).** Put each interface in a zone and allow
only connections that start inside:

```text
SOHO-R1(config)# zone security INSIDE
SOHO-R1(config)# zone security OUTSIDE
SOHO-R1(config)# class-map type inspect match-any CM-INSIDE-TO-OUT
SOHO-R1(config-cmap)#  match protocol tcp
SOHO-R1(config-cmap)#  match protocol udp
SOHO-R1(config-cmap)#  match protocol icmp
SOHO-R1(config)# policy-map type inspect PM-INSIDE-TO-OUT
SOHO-R1(config-pmap)#  class type inspect CM-INSIDE-TO-OUT
SOHO-R1(config-pmap-c)#   inspect
SOHO-R1(config-pmap)#  class class-default
SOHO-R1(config-pmap-c)#   drop log
SOHO-R1(config)# policy-map type inspect PM-OUT-TO-IN
SOHO-R1(config-pmap)#  class class-default
SOHO-R1(config-pmap-c)#   drop log
SOHO-R1(config)# zone-pair security ZP-IN-OUT source INSIDE destination OUTSIDE
SOHO-R1(config-sec-zone-pair)#  service-policy type inspect PM-INSIDE-TO-OUT
SOHO-R1(config)# zone-pair security ZP-OUT-IN source OUTSIDE destination INSIDE
SOHO-R1(config-sec-zone-pair)#  service-policy type inspect PM-OUT-TO-IN
SOHO-R1(config)# interface GigabitEthernet0/0
SOHO-R1(config-if)#  zone-member security INSIDE
SOHO-R1(config)# interface GigabitEthernet0/1
SOHO-R1(config-if)#  zone-member security OUTSIDE
```

Then test both directions:

1. `SOHO-PC> ping 192.0.2.1` succeeds, and `show policy-map type inspect zone-pair ZP-IN-OUT sessions` lists the ICMP session. The reply is allowed although the OUTSIDE→INSIDE policy drops everything: the firewall remembers the session (it is **stateful**).
2. Simulate an attacker who knows the inside addressing: on ISP add `ip route 192.168.1.0 255.255.255.0 203.0.113.2`, then `ISP# ping 192.168.1.10`. It fails, and SOHO-R1 logs a `%FW-6-DROP_PKT` message for zone-pair ZP-OUT-IN. Remove the ISP route afterwards (`no ip route 192.168.1.0 255.255.255.0 203.0.113.2`).

Traffic to the router itself (zone *self*) is not affected because no zone-pair uses *self*; the DHCP and DNS services keep working.

**Task 5 — NGFW and IPS comparison sheet.** Fill in this table for SOHO-R1 by testing or by reading
`show policy-map type inspect zone-pair` output, then mark what a next-generation firewall (NGFW)
and an IPS would add. Acceptance criteria are in section 9.

| Capability | SOHO-R1 zone firewall | NGFW | IPS |
|---|---|---|---|
| Permit/deny by zone, address, protocol, port | | | |
| Track sessions and allow only the return traffic | | | |
| Identify the application regardless of port (e.g. a web app on TCP 8443) | | | |
| Filter by URL category / user identity | | | |
| Drop a packet because its payload matches an attack signature | | | |
| Where it sits: inline at a trust boundary, or inline/out-of-band in front of assets | | | |

**Task 6 — Two-tier campus (collapsed core).** Configure EDGE-R1, CSW1, ASW1 and ASW2 from the final
configs. The design rules to check in the configs and to explain in your role sheet:

- **Access tier (ASW1, ASW2):** Layer 2 only, endpoints on access ports, `ip default-gateway` for management, no `ip routing`.
- **Collapsed core/distribution tier (CSW1):** `ip routing`, one SVI per VLAN (the endpoints' gateways), trunks to every access switch, a routed point-to-point uplink to the edge, the default route.
- **Edge (EDGE-R1):** connects the campus to the provider and translates addresses (PAT).

Configure the hosts and the server:

```text
PC1> ip 10.0.10.11/24 10.0.10.1
PC2> ip 10.0.10.12/24 10.0.10.1
PC3> ip 10.0.10.13/24 10.0.10.1
PRN1> ip 10.0.40.21/24 10.0.40.1
root@SRV1:~# bash SRV1.sh            # address, default route, web service on TCP 8080
```

Prove the tiers with traceroute:

```text
PC1> trace 10.0.100.10          # 1 hop through CSW1: inter-VLAN routing happens in the collapsed core
PC1> trace 192.0.2.1            # CSW1 -> EDGE-R1 -> ISP
ASW1# show ip route                  # "Default gateway is 10.0.99.1": the access switch does not route
CSW1# show ip route connected        # every user, printer, management and server subnet ends here
```

**Task 7 — Shared media versus point-to-point (Wireshark).** Replace HUB1 by a hub if your build
created a switch (section 3). Then:

1. On ASW1 and CSW1 run `show interfaces status`: every port is its own point-to-point link with one device at each end, running **full** duplex (`a-full`). Record the duplex and the collision counters (`show interfaces GigabitEthernet0/1 | include duplex|collisions`).
2. Start a capture on the **HUB1–PC3** link and on the **ASW1–PC1** link.
3. From PC2 run `ping 10.0.10.11 -c 5` (to PC1). On the HUB1–PC3 capture you see PC2's echo requests **and** PC1's echo replies addressed to PC2's MAC: a hub repeats every frame out of every port, so PC3 shares the medium.
4. From PC2 run `ping 10.0.10.13 -c 5` (to PC3). On the ASW1–PC1 capture you see at most the ARP broadcast, never the unicast echoes: the switch forwards unicast frames only out of the port where the destination MAC was learned.
5. Packet Tracer only: in *Simulation* mode send a ping from PC2 and PC3 at the same moment and watch the hub segment; real hubs run half duplex with CSMA/CD, so simultaneous frames collide. Emulated NICs never report collisions, so in GNS3 rely on the captures.
6. Count the collision domains and broadcast domains of the campus and write the answer in the role sheet.

**Task 8 — Endpoint inventory and server proof.** Build the inventory from the network, not from memory:

```text
SOHO-R1# show ip dhcp binding
CSW1# show ip arp
CSW1# show mac address-table dynamic
ASW1# show mac address-table dynamic
ASW2# show mac address-table dynamic          # two MACs on Gi0/1 = more than one endpoint behind the port (the hub)
PC1> show ip                                  # VPCS prints its own MAC
```

| Endpoint | Type | MAC | IPv4 | VLAN / subnet | Switch and port | How it got its address |
|---|---|---|---|---|---|---|
| PC1 | Desktop | | | | | |
| PC2, PC3 | Desktops | | | | | |
| PRN1 | Printer | | | | | |
| SRV1 | Server | | | | | |
| SOHO-PC | Laptop | | | | | |

Prove that SRV1 is a **server**, i.e. it offers a service to many clients:

```text
root@SRV1:~# ss -tlnp | grep 8080
EDGE-R1# telnet 10.0.100.10 8080
GET / HTTP/1.0
                                              (press Enter twice)
CSW1# telnet 10.0.100.10 8080 /source-interface Vlan10
```

## 9. Verification

| Command | What it proves | Acceptance criterion |
|---|---|---|
| `SOHO-PC> show ip` | DHCP from the SOHO router | Address in 192.168.1.10–.254, gateway and DNS 192.168.1.1 |
| `SOHO-R1# show ip dhcp binding` | SOHO-R1 is the DHCP server | One binding with SOHO-PC's MAC |
| `SOHO-PC> ping www.test.example.net` | DNS proxy + routing + PAT | Name resolves to 192.0.2.1, replies received |
| `SOHO-R1# show ip nat translations` | PAT | Inside local 192.168.1.x mapped to 203.0.113.2 |
| `SOHO-R1# show zone-pair security` | Zone-pairs bound to policies | ZP-IN-OUT → PM-INSIDE-TO-OUT, ZP-OUT-IN → PM-OUT-TO-IN |
| `SOHO-R1# show policy-map type inspect zone-pair ZP-IN-OUT sessions` | Stateful inspection | An established ICMP/TCP session while SOHO-PC pings |
| `ISP# ping 192.168.1.10` (temporary route) | Firewall blocks unsolicited inbound | 0 % success, `%FW-6-DROP_PKT` logged on SOHO-R1 |
| Task 5 sheet | NGFW / IPS role | SOHO-R1 has only the first two rows; NGFW adds application, URL and user awareness (usually IPS too); an IPS is the only row that drops by payload signature |
| `PC1> trace 10.0.100.10` | Collapsed core routes between VLANs | Exactly one hop (10.0.10.1) before the server |
| `PC1> trace 192.0.2.1` | Tier path | 10.0.10.1 → 10.255.0.1 → 192.0.2.1 |
| `ASW1# show ip route` | Access tier is Layer 2 | "Default gateway is 10.0.99.1", no routing table |
| `CSW1# show ip route connected` | Collapsed core owns all gateways | 10.0.10/40/99/100.0/24 and 10.255.0.0/30 connected |
| `show interfaces status` (ASW1, CSW1) | Point-to-point links | All connected ports `a-full`, collision counters 0 |
| Wireshark HUB1–PC3 vs ASW1–PC1 | Shared vs switched medium | PC3 link carries PC2↔PC1 unicast; PC1 link does not carry PC2↔PC3 unicast |
| Role sheet, domains | Collision vs broadcast domains | The hub segment (ASW2 Gi0/1, PC2, PC3) is **one** collision domain; each other switch/router port is its own; broadcast domains = VLANs 10, 40, 99, 100 + each routed link + SOHO LAN |
| `ss -tlnp` on SRV1 | Server role | `LISTEN ... 10.0.100.10:8080` owned by python3 |
| `telnet 10.0.100.10 8080` from EDGE-R1 and CSW1 | Many clients reach the service | `HTTP/1.0 200 OK` and the page text from both |
| Endpoint inventory | Endpoint role | Every row filled from command output; ASW2 Gi0/1 shows two MACs (PC2, PC3) |

## 10. Expected Output

Representative output (MAC addresses, ports and timers will differ):

```text
SOHO-R1# show ip dhcp binding
Bindings from all pools not associated with VRF:
IP address      Client-ID/              Lease expiration        Type       State      Interface
                Hardware address/
                User name
192.168.1.10    0100.5079.6668.00       Dec 16 2026 09:14 AM    Automatic  Active     GigabitEthernet0/0
```

```text
SOHO-R1# show ip nat translations
Pro Inside global        Inside local          Outside local         Outside global
icmp 203.0.113.2:41986   192.168.1.10:41986    192.0.2.1:41986       192.0.2.1:41986
udp 203.0.113.2:1024     192.168.1.10:1024     192.168.1.1:53        192.168.1.1:53
```

```text
SOHO-R1# show policy-map type inspect zone-pair ZP-IN-OUT sessions

policy exists on zp ZP-IN-OUT
  Zone-pair: ZP-IN-OUT

  Service-policy inspect : PM-INSIDE-TO-OUT

    Class-map: CM-INSIDE-TO-OUT (match-any)
      Match: protocol tcp
      Match: protocol udp
      Match: protocol icmp

   Inspect

      Number of Established Sessions = 1
      Established Sessions
        Session ID 0x00000004 (192.168.1.10:8)=>(192.0.2.1:0) icmp SIS_OPEN
          Created 00:00:04, Last heard 00:00:01
          Bytes sent (initiator:responder) [420:420]
```

```text
SOHO-R1#
*Dec 15 10:21:07.412: %FW-6-DROP_PKT: Dropping icmp pkt from GigabitEthernet0/1 203.0.113.1:0 => 192.168.1.10:0(target:class)-(ZP-OUT-IN:class-default) due to Policy drop:classify result with ip ident 33
```

```text
PC1> trace 192.0.2.1
trace to 192.0.2.1, 8 hops max, press Ctrl+C to stop
 1   10.0.10.1     2.114 ms  1.553 ms  1.481 ms
 2   10.255.0.1    3.702 ms  2.877 ms  2.915 ms
 3   192.0.2.1     5.016 ms  4.640 ms  4.388 ms
```

```text
ASW1# show ip route
Default gateway is 10.0.99.1

Host               Gateway           Last Use    Total Uses  Interface
ICMP redirect cache is empty
```

```text
ASW2# show mac address-table dynamic
          Mac Address Table
-------------------------------------------

Vlan    Mac Address       Type        Ports
----    -----------       --------    -----
  10    0050.7966.6802    DYNAMIC     Gi0/1
  10    0050.7966.6803    DYNAMIC     Gi0/1
  10    5254.0012.0a01    DYNAMIC     Gi0/0
Total Mac Addresses for this criterion: 3
```

```text
root@SRV1:~# ss -tlnp | grep 8080
LISTEN 0      5        10.0.100.10:8080       0.0.0.0:*    users:(("python3",pid=812,fd=3))

EDGE-R1# telnet 10.0.100.10 8080
Trying 10.0.100.10, 8080 ... Open
GET / HTTP/1.0

HTTP/1.0 200 OK
Server: SimpleHTTP/0.6 Python/3.10.12
Content-type: text/html
Content-Length: 39

SRV1 intranet - campus server VLAN 100
[Connection to 10.0.100.10 closed by foreign host]
```

Wireshark on the HUB1–PC3 link while PC2 pings PC1 (representative summary):

```text
No.  Source        Destination   Protocol  Info
1    10.0.10.12    10.0.10.11    ICMP      Echo (ping) request  id=0x1a2b, seq=1
2    10.0.10.11    10.0.10.12    ICMP      Echo (ping) reply    id=0x1a2b, seq=1
3    10.0.10.12    10.0.10.11    ICMP      Echo (ping) request  id=0x1a2b, seq=2
...                                         (none of these frames is addressed to PC3)
```

## 11. Troubleshooting Scenarios

**Fault A — SOHO PC gets an address but no Internet**

- *Break it:* on SOHO-R1 `interface GigabitEthernet0/1` → `no zone-member security OUTSIDE`.
- *Symptoms:* SOHO-PC still gets DHCP and resolves names (traffic to *self*), but `ping 192.0.2.1` fails.
- *Diagnose:* `show zone security` — Gi0/1 is no longer listed under OUTSIDE; `show zone-pair security`. On IOS, traffic between an interface in a zone and an interface in **no** zone is dropped.
- *Fix:* `zone-member security OUTSIDE` on Gi0/1. Lesson: a zone firewall is deny-by-default between zones and towards zone-less interfaces.

**Fault B — Floor 1 users cannot reach the printer, the printer can still ping its gateway**

- *Break it:* on CSW1 `interface GigabitEthernet0/1` → `switchport trunk allowed vlan 10,99`.
- *Symptoms:* PRN1 `ping 10.0.40.1` fails, and PC1 cannot reach 10.0.40.21; floor 1 PCs still work.
- *Diagnose:* `show interfaces trunk` on CSW1 and ASW1 — VLAN 40 missing from "allowed and active" on CSW1 Gi0/1.
- *Fix:* `switchport trunk allowed vlan add 40`. Lesson: in a two-tier design every user VLAN must be carried from the access switch to the collapsed core, where its gateway lives.

**Fault C — Web page unreachable while the server answers ping**

- *Break it:* on SRV1 stop the service (`pkill -f "http.server 8080"`) and restart it with `--bind 127.0.0.1`.
- *Symptoms:* `ping 10.0.100.10` works; `telnet 10.0.100.10 8080` from EDGE-R1 returns `% Connection refused by remote host`.
- *Diagnose:* `ss -tlnp` on SRV1 shows `127.0.0.1:8080` — the service listens only on the loopback.
- *Fix:* restart with `--bind 10.0.100.10` (or `0.0.0.0`). Lesson: a server is reachable on the addresses and ports it listens on, not just on the address it pings from.

**Fault D — Slow, erratic transfers on floor 2 (Packet Tracer / real hardware)**

- *Break it (Packet Tracer):* set ASW2 Fa0/1 (towards Hub-PT) to `duplex full` and `speed 100`.
- *Symptoms:* PC2 and PC3 lose pings under load; the switch side may count late collisions or CRC errors while the hub side collides.
- *Diagnose:* `show interfaces FastEthernet0/1 | include duplex|collision|CRC`. A hub is a shared medium and must run half duplex.
- *Fix:* `duplex auto` / `speed auto` (or `duplex half`), and in the long term replace the hub with a switch.

## 12. Final Solution

SOHO-R1 alone routes, hands out addresses (DHCP), answers DNS, translates addresses (PAT) and
filters statefully (zones INSIDE/OUTSIDE, only inside-initiated sessions allowed back). The campus
is two-tier: ASW1 and ASW2 are Layer 2 access switches, CSW1 collapses distribution and core (all
gateways, inter-VLAN routing, routed uplink), and EDGE-R1 is the Internet edge with PAT. SRV1 offers
HTTP on 10.0.100.10:8080. Floor 2's hub forms one shared collision domain; every switch port is a
point-to-point full-duplex link. Configs: [ISP](configs/final/ISP.cfg) · [SOHO-R1](configs/final/SOHO-R1.cfg) ·
[EDGE-R1](configs/final/EDGE-R1.cfg) · [CSW1](configs/final/CSW1.cfg) · [ASW1](configs/final/ASW1.cfg) ·
[ASW2](configs/final/ASW2.cfg) · [SRV1 script](scripts/SRV1.sh).

## 13. Lessons Learned

- A SOHO router is several components in one chassis; troubleshooting starts by naming which function failed (routing, DHCP, DNS, NAT or firewall).
- A stateful firewall allows replies to inside-initiated sessions without any inbound "permit": the session table, not an ACL entry, lets them in.
- A zone firewall filters by zone, address, protocol and port. Application identity, URL/user policy and signature-based dropping are NGFW and IPS functions, not something an ACL or basic ZBF provides.
- Two-tier means the gateways and inter-VLAN routing live in one layer (the collapsed core); access switches only switch. The design stays simple until the number of access switches or buildings outgrows one core pair (Lab 01-06).
- Build inventories from MAC, ARP and DHCP tables; a port with several MACs points to a hub, an unmanaged switch, a phone with a PC behind it or a virtual host.
- Hubs make one collision domain and half duplex; switched point-to-point links are full duplex and should never count collisions.

### References

- Cisco — Zone-Based Policy Firewall configuration guide (IOS 15M&T): <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/sec_data_zbf/configuration/15-mt/sec-data-zbf-15-mt-book.html>
- Cisco — Campus LAN and Wireless LAN Design Guide: <https://www.cisco.com/c/en/us/solutions/design-zone/networking-design-guides/campus-wired-wireless.html>
- Python `http.server` documentation: <https://docs.python.org/3/library/http.server.html>

## 14. Cleanup and Reset

1. **Keep your role sheet and endpoint inventory**: Labs 01-06 and 01-08 extend them.
2. **Remove the temporary ISP route** if it is still there: `no ip route 192.168.1.0 255.255.255.0 203.0.113.2`.
3. **Reset the Cisco devices:** on ISP, SOHO-R1, EDGE-R1, CSW1, ASW1 and ASW2 run `write erase`, `delete flash:vlan.dat` (switches) and `reload` without saving; `crypto key zeroize rsa` if the devices are reused.
4. **Reset the hosts:** VPCS `clear ip` (or restart the nodes); on SRV1 `pkill -f "http.server 8080"`, `ip address flush dev eth0`, `rm -rf /srv/www`.
5. **Emulator project:** GNS3 — delete the project or rebuild with `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace` (then swap HUB1 for a hub again). CML: stop, wipe and delete the lab. Packet Tracer: close without saving.
6. **Captures:** delete the Wireshark `.pcapng` files if you do not need them.
