# Lab 01-08 — Enterprise Architecture Troubleshooting: Twelve Tickets across Campus, Edge, Fabric, Virtual Hosts, SOHO and Cloud

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-01-08-architecture-ticket-set` |
| Track / Module | CCNA — [01 Network Fundamentals](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 300 minutes |
| Platforms | GNS3, EVE-NG, CML (18 nodes: above CML-Free) |
| Requirements | 6 x Cisco IOSv 15.9 + 6 x IOSvL2 15.2 (CML licence or own images); three Linux nodes; VPCS; about 12 GB RAM — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.1.c, 1.1.f, 1.1.g, 1.1.h, 1.2.a–1.2.f, 1.3.a, 1.3.b, 1.12 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, scripts by ShellCheck; not executed on an emulator |

## 1. Objective

- Work a queue of **twelve tickets** on a network that combines every architecture of this module: a three-tier campus, a firewall edge, a spine-leaf data center with a virtualization host, a hub-and-spoke VPN WAN, a SOHO teleworker and a cloud VPC.
- For each ticket: reproduce the symptom, isolate the faulty **component or architecture rule** with show commands, captures or calculations, fix it, and prove the fix — then write a one-paragraph closure (root cause, fix, prevention).
- Diagnose physical-layer problems that emulators cannot show (duplex, optics, copper length, PoE) from **representative evidence** and calculations.
- Make two **design decisions** with numbers: when a collapsed core (two-tier) must become three-tier, and how many spines a fabric needs for its oversubscription target.

## 2. Scenario

You join the firm's network team on a Monday after a weekend of changes: a contractor moved floor 2,
the data-center team "tidied" the fabric, the cloud team created routes by hand, the managing
partner's home router was replaced and a new web server was published. The service desk has
opened the tickets below. The design documents from Labs 01-04 to 01-07 describe how the network
*should* look: two/three-tier rules, firewall and IPS placement, spine-leaf wiring, split-tunnel
VPNs, PoE and media standards. Every ticket is a deviation from those rules.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| ISP | Internet, test server 192.0.2.1 | Cisco IOSv 15.9 | 1 |
| EDGE-FW1 | Edge router: zone-based firewall, PAT, published web (static NAT), VPN hub | Cisco IOSv 15.9 | 1 |
| CORE1 | Campus core | Cisco IOSvL2 15.2 | 1 |
| DSW1 | Campus distribution | Cisco IOSvL2 15.2 | 1 |
| ASW1, ASW2 | Campus access, floors 1 and 2 | Cisco IOSvL2 15.2 | 2 |
| SPINE1, SPINE2 | Data-center spines | Cisco IOSv 15.9 | 2 |
| LEAF1, LEAF2 | Leaves (LEAF2 is also the border leaf to CORE1) | Cisco IOSvL2 15.2 | 2 |
| HV1 | Virtualization host (VLAN-aware Linux bridge, two VMs as namespaces) | Ubuntu 22.04/24.04 | 1 |
| SRV2 | Published web server | Linux + python3 | 1 |
| CLOUD-GW / CLOUD-VM | Cloud VPC router (VPN spoke) / IaaS instance | Cisco IOSv 15.9 / Linux + python3 + curl | 1 / 1 |
| SOHO-R1 / SOHO-PC | Teleworker router (VPN spoke) / laptop | Cisco IOSv 15.9 / VPCS | 1 / 1 |
| PC1, PC2 | Campus users | VPCS | 2 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSv 15.9 (6) and IOSvL2 15.2 (6): licensed images, included with CML; CML-Free substitutes IOL/IOL-L2 but cannot run 18 nodes. About 12 GB RAM.
- Linux nodes: free (Ubuntu cloud image or Debian). HV1 needs only `iproute2`; SRV2 and CLOUD-VM need `python3` (and `curl` on CLOUD-VM).
- Tickets T11, T12, D1 and D2 are evidence-and-calculation tickets based on representative output from physical Catalyst switches; nothing extra is needed.
- Packet Tracer cannot run the Linux nodes.

## 4. Topology

```mermaid
flowchart TB
    ISP["ISP<br/>Lo0 192.0.2.1"]
    subgraph EDGE["Edge / VPN hub"]
        FW["EDGE-FW1<br/>Lo0 10.0.0.1<br/>INSIDE | OUTSIDE"]
    end
    ISP -- "Gi0/0 .1 — Gi0/1 .2<br/>203.0.113.0/30" --- FW
    subgraph CAMPUS["Three-tier campus"]
        CORE1["CORE1"] -- "Gi0/1 — Gi0/0<br/>10.255.1.0/30" --- DSW1["DSW1<br/>VLAN 10, 20, 99"]
        DSW1 -- "Gi0/1 — Gi0/0<br/>trunk 10,99" --- ASW1 -- "Gi0/1 — eth0" --- PC1["PC1 10.0.10.11"]
        DSW1 -- "Gi0/2 — Gi0/0<br/>trunk 20,99" --- ASW2 -- "Gi0/2 — eth0" --- PC2["PC2 10.0.20.11"]
        CORE1 -. "Gi0/3 — Gi0/1<br/>spare cable (shut)" .- ASW2
    end
    FW -- "Gi0/0 .1 — Gi0/0 .2<br/>10.255.0.0/30" --- CORE1
    subgraph DC["Spine-leaf data center"]
        S1["SPINE1"] --- L1["LEAF1<br/>VLAN 110, 120"]
        S1 --- L2["LEAF2 border leaf<br/>VLAN 130"]
        S2["SPINE2"] --- L1
        S2 --- L2
        L1 -. "Gi1/0 — Gi1/0<br/>spare cable (shut)" .- L2
        L1 -- "Gi0/2 — eth1<br/>trunk 110,120" --- HV1["HV1 vSwitch br0<br/>vm1 10.30.110.11<br/>vm2 10.30.120.11"]
        L2 -- "Gi0/2 — eth0<br/>VLAN 130" --- SRV2["SRV2 10.30.130.10:80<br/>published as 203.0.113.2:80"]
    end
    CORE1 -- "Gi0/2 .1 — Gi0/3 .2<br/>10.255.2.0/30" --- L2
    ISP -- "Gi0/1 .9 — Gi0/0 .10" --- CGW["CLOUD-GW"] -- "Gi0/1 — eth0<br/>172.16.10.0/24" --- CVM["CLOUD-VM 172.16.10.10"]
    ISP -- "Gi0/2 .5 — Gi0/1 .6" --- SOHO["SOHO-R1"] -- "Gi0/0 — eth0<br/>192.168.1.0/24" --- SPC["SOHO-PC"]
    FW -. "Tunnel1 10.255.250.0/30" .- CGW
    FW -. "Tunnel2 10.255.251.0/30" .- SOHO
```

Spine-leaf links: SPINE*n* Gi0/0 → LEAF1 Gi0/*(n-1)* on 10.255.*n*1.0/30, SPINE*n* Gi0/1 → LEAF2 Gi0/*(n-1)* on 10.255.*n*2.0/30 (spine .1, leaf .2).

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| EDGE-FW1 | Lo0 / Gi0/0 / Gi0/1 | 10.0.0.1/32 / 10.255.0.1/30 / 203.0.113.2/30 | INSIDE / OUTSIDE |
| EDGE-FW1 | Tunnel1 / Tunnel2 | 10.255.250.1/30 / 10.255.251.1/30 | Hub to cloud / teleworker (zone INSIDE) |
| CORE1 | Lo0 / Gi0/0 / Gi0/1 / Gi0/2 | 10.0.0.2/32 / 10.255.0.2/30 / 10.255.1.1/30 / 10.255.2.1/30 | Routed core |
| DSW1 | Lo0 / Gi0/0 | 10.0.0.3/32 / 10.255.1.2/30 | Distribution |
| DSW1 | Vlan10 / Vlan20 / Vlan99 | 10.0.10.1 / 10.0.20.1 / 10.0.99.1 (/24) | Gateways |
| ASW1 / ASW2 | Vlan99 | 10.0.99.11/24 / 10.0.99.12/24 | Management |
| PC1 / PC2 | eth0 | 10.0.10.11/24 gw .1 / 10.0.20.11/24 gw .1 | Users |
| SPINE1 / SPINE2 | Lo0 | 10.30.0.1/32 / 10.30.0.2/32 | Spines |
| LEAF1 | Lo0 / Vlan110 / Vlan120 | 10.30.0.11/32 / 10.30.110.1/24 / 10.30.120.1/24 | Leaf |
| LEAF2 | Lo0 / Gi0/3 / Vlan130 | 10.30.0.12/32 / 10.255.2.2/30 / 10.30.130.1/24 | Border leaf |
| vm1 / vm2 (on HV1) | eth0 | 10.30.110.11/24 / 10.30.120.11/24 | VMs on VLAN 110 / 120 |
| SRV2 | eth0 | 10.30.130.10/24 | Web, published as 203.0.113.2 TCP 80 |
| ISP | Gi0/0 / Gi0/1 / Gi0/2 / Lo0 | 203.0.113.1 / .9 / .5 (/30) / 192.0.2.1/32 | Provider |
| CLOUD-GW | Gi0/0 / Gi0/1 / Tunnel1 | 203.0.113.10/30 / 172.16.10.1/24 / 10.255.250.2/30 | VPC |
| CLOUD-VM | eth0 | 172.16.10.10/24 gw .1 | IaaS VM |
| SOHO-R1 | Gi0/0 / Gi0/1 / Tunnel2 | 192.168.1.1/24 / 203.0.113.6/30 / 10.255.251.2/30 | Teleworker |
| SOHO-PC | eth0 | DHCP 192.168.1.10+ | Laptop |

OSPF area 0 runs on every routed link of the campus and the fabric (it is used, not taught, here);
EDGE-FW1 originates the default route and redistributes its static routes to the cloud and the teleworker.

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports |
|---|---|---|---|---|
| 10 | USERS-F1 | 10.0.10.0/24 | DSW1 | ASW1 Gi0/1 |
| 20 | USERS-F2 | 10.0.20.0/24 | DSW1 | ASW2 Gi0/2 |
| 99 | MGMT | 10.0.99.0/24 | DSW1 | Access switch SVIs |
| 110 | WEB | 10.30.110.0/24 | LEAF1 | HV1 trunk → vm1 |
| 120 | APP | 10.30.120.0/24 | LEAF1 | HV1 trunk → vm2 |
| 130 | WEB-PUBLIC | 10.30.130.0/24 | LEAF2 | SRV2 |
| 999 | NATIVE-UNUSED | — | — | Native VLAN of all trunks |

Design rules (the "documentation"): campus VLANs live only on DSW1 and the access switches; the core
and the fabric are routed; HV1's vSwitch tags vm1 into VLAN 110 and vm2 into VLAN 120.

## 7. Configuration Files

| Device | Starting state (with faults) | Final solution |
|---|---|---|
| ISP, EDGE-FW1, CORE1, DSW1, ASW1, ASW2 | [configs/initial/](configs/initial/EDGE-FW1.cfg) | [EDGE-FW1](configs/final/EDGE-FW1.cfg) · [CORE1](configs/final/CORE1.cfg) · [DSW1](configs/final/DSW1.cfg) · [ASW1](configs/final/ASW1.cfg) · [ASW2](configs/final/ASW2.cfg) · [ISP](configs/final/ISP.cfg) |
| SPINE1, SPINE2, LEAF1, LEAF2 | [configs/initial/](configs/initial/LEAF1.cfg) | [SPINE1](configs/final/SPINE1.cfg) · [SPINE2](configs/final/SPINE2.cfg) · [LEAF1](configs/final/LEAF1.cfg) · [LEAF2](configs/final/LEAF2.cfg) |
| CLOUD-GW, SOHO-R1 | [configs/initial/](configs/initial/CLOUD-GW.cfg) | [CLOUD-GW](configs/final/CLOUD-GW.cfg) · [SOHO-R1](configs/final/SOHO-R1.cfg) |
| HV1, SRV2 | [scripts/initial/](scripts/initial/HV1.sh) | [HV1](scripts/final/HV1.sh) · [SRV2](scripts/final/SRV2.sh) |
| CLOUD-VM | [scripts/CLOUD-VM.sh](scripts/CLOUD-VM.sh) (same in both states) | |

Build the lab **from the starting state** and do not read `configs/initial` or `scripts/initial` while
solving — the faults are the point. With GNS3: `python3 tools/gns3_lab.py build <lab-dir> --configs initial`
(see `--help`), then run the initial scripts on HV1 and SRV2 and `CLOUD-VM.sh` on CLOUD-VM.
Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Baseline and ticket log.** Configure the hosts (`PC1> ip 10.0.10.11/24 10.0.10.1`,
`PC2> ip 10.0.20.11/24 10.0.20.1`, `SOHO-PC> ip dhcp`) and run the Linux scripts. Wait two minutes for
OSPF. Create a ticket log with one row per ticket: *symptom reproduced (command + output)*,
*isolation steps*, *root cause*, *architecture rule broken*, *fix*, *verification*. Work the tickets in
the order below: some symptoms hide others (T5 before T3, T9 before T8).

**Task 2 — Campus tickets.**

- **T1 (1.3.b) "Floor 1 is slow, file copies stall."** Start with `DSW1# show logging | include DUPLEX|CDP`, then `show interfaces GigabitEthernet0/1 | include duplex|collisions|errors` on DSW1 and `show interfaces GigabitEthernet0/0 | include duplex` on ASW1. Compare what each end negotiated. Use the evidence block in section 10 (a physical pair) to decide which side would count **late collisions** and which **CRC/runts**, and explain why a point-to-point link must never run half duplex. (If your IOSvL2 image rejects a speed or duplex command, work this ticket from the evidence block alone.)
- **T4 (1.1.f) "PC1 lost the network after the move, its cable was tested OK."** From PC1: `ping 10.0.10.1`. Then `ASW1# show interfaces status`, `show vlan brief`, `show mac address-table interface GigabitEthernet0/1`, and `show interfaces trunk` — which VLAN is the endpoint in, and is that VLAN carried to its gateway? Record the endpoint's MAC, VLAN, port and expected subnet in the endpoint register.
- **T2 (1.2.b) "Floor 2 users drop off for seconds at a time; the core logs duplicate addresses."** `CORE1# show logging | include DUPADDR`, `show cdp neighbors`, `show ip interface brief | include Vlan`, `show interfaces trunk`; `ASW2# show cdp neighbors`, `show interfaces trunk`. Which three-tier rule is broken? Draw the actual Layer 2 domain of VLAN 20 (which switches it spans) and compare it with the design.

**Task 3 — Edge and server tickets.**

- **T5 (1.1.g) "The new public web site does not answer, the server pings fine."** From CORE1: `ping 10.30.130.10`, `telnet 10.30.130.10 80`. On SRV2: `ss -tlnp`. What is the server listening on? A server is defined by the service it offers on an address clients can reach.
- **T3 (1.1.c) "The web site works internally but not from the Internet."** From ISP: `telnet 203.0.113.2 80`. On EDGE-FW1: `show ip nat translations`, `show zone-pair security`, `show policy-map type inspect zone-pair ZP-OUT-IN`, `show policy-map type inspect zone-pair ZP-IN-OUT`, and the `%FW-6-DROP_PKT` log. Which zone-pair does the connection from the Internet use, and where is the permit? Then answer the placement question in the ticket: the security team proposes an IDS on a SPAN port of CORE1 to "block web attacks" against SRV2. Using the evidence block in section 10 (attack seen, packet delivered), explain why that sensor cannot block, where an IPS must sit, and which component (NGFW with IPS, or a separate inline IPS) you recommend in front of SRV2.

**Task 4 — Data-center and virtualization tickets.**

- **T6 (1.2.c) "Storage replication from vm1 to SRV2 is capped at half the expected rate."** `LEAF1# show ip route 10.30.130.0`, `show ip ospf neighbor`, `show ip ospf interface brief`, `show cdp neighbors`; `traceroute 10.30.130.10 source Vlan110`. How many next hops should a leaf have to another leaf, and how many does it have? Find **both** causes (one physical, one configuration) before you fix anything, then verify two equal next hops via 10.255.11.1 and 10.255.21.1.
- **T10 (1.12) "vm2 never got network after the host rebuild; vm1 is fine."** On HV1: `ip netns exec vm2 ping -c 2 10.30.120.1`, `bridge vlan show`, `bridge fdb show br br0 | grep -v permanent`. On LEAF1: `show mac address-table interface GigabitEthernet0/2`, `show ip arp Vlan120`. Which VLAN does the virtual switch put vm2 in, and which one does its address plan need? Note that the physical trunk is correct: the fault is inside the hypervisor host.

**Task 5 — WAN, SOHO and cloud tickets.**

- **T9 (1.2.e) "The partner's new home router: company apps work, the Internet does not."** `SOHO-PC> ping 192.0.2.1` and `ping 10.0.10.1`; `SOHO-R1# show ip nat statistics`, `show ip nat translations`, `show running-config | include ip nat|interface`. Which interface must be NAT inside, which outside, and why does tunnel traffic still work?
- **T8 (1.2.d) "The partner cannot reach the cloud VM; HQ can."** `SOHO-PC> trace 172.16.10.10 -P 1`, `SOHO-R1# show ip route 172.16.10.10`, `EDGE-FW1# show ip route 172.16.0.0`. In a hub-and-spoke WAN, how does spoke-to-spoke traffic flow, and what must each spoke's routing table contain? After the fix the trace must show 10.255.251.1 (the hub) before CLOUD-GW.
- **T7 (1.2.f) "Cloud VM reaches the campus but not the data center."** `CLOUD-VM: curl -m 3 http://10.30.130.10/` and `ping -c 2 10.0.10.1`; `CLOUD-GW# show ip route 10.30.130.10`, `show ip nat translations`. Compare the VPC route table with the on-premises prefixes; also confirm from LEAF2 `show ip route 172.16.0.0` that the on-premises side is correct.

**Task 6 — Evidence and design tickets (section 10 holds the evidence).**

- **T11 (1.1.h) "Two of the six new Wi-Fi 7 APs on ASW3 stay dark."** Compute the reserved power per device class, the total against the 370 W budget, which ports are denied and why, and two fixes with their new totals.
- **T12 (1.3.a) "New 10 Gb/s link to the warehouse flaps; a new desk port only links at 100 Mb/s."** From the transceiver output, cable record and interface output, compute the link's loss against the optic's budget, state the distance rule each link breaks, and specify the correct medium and optic (or cable) with a new loss calculation.
- **D1 (1.2.a / 1.2.b) "Can the warehouse campus stay two-tier?"** Using the port inventory, compute how many access switches the collapsed-core pair can still take, how many fibre pairs the new building needs back to the main building with and without a local distribution pair, and recommend two-tier or three-tier with the threshold that decides it.
- **D2 (1.2.c) "Backups saturate the production leaves at night."** From the interface counters compute the oversubscription ratio of the leaf, the number of uplinks (and so spines) needed for 3 : 1, and explain why adding a leaf-to-leaf link is not the answer.

**Task 7 — Closure.** For every ticket, run its verification (section 9) and write the closure row.
Then rebuild from `configs/final` and confirm the whole verification table passes in one sweep.

## 9. Verification

| Ticket | Verification after the fix | Acceptance criterion |
|---|---|---|
| T1 | `show interfaces Gi0/1` (DSW1) / `Gi0/0` (ASW1), `show logging` | Both ends full duplex 1000 Mb/s, no new `DUPLEX_MISMATCH`; T1 evidence: half-duplex side has late collisions, full side has CRC/runts |
| T4 | `PC1> ping 10.0.10.1`, `ASW1# show vlan brief` | Ping succeeds; Gi0/1 in VLAN 10; register row complete |
| T2 | `CORE1# show cdp neighbors`, `show ip interface brief`, logs | No ASW2 neighbour on CORE1, no Vlan20 on CORE1, Gi0/3 and ASW2 Gi0/1 shut, no DUPADDR; PC2 pings 10.0.20.1 100/100 |
| T5 | `ss -tlnp` on SRV2; `CORE1# telnet 10.30.130.10 80` | Listener on 10.30.130.10:80; `HTTP/1.0 200 OK` |
| T3 | `ISP# telnet 203.0.113.2 80`; `show policy-map type inspect zone-pair ZP-OUT-IN` | Page returned; CM-WEB-PUBLISH counters rise under PM-OUT-TO-IN; placement answer names an **inline** IPS/NGFW between EDGE-FW1 and SRV2 |
| T6 | `LEAF1# show ip route 10.30.130.0`, `show cdp neighbors` | Two next hops (10.255.11.1, 10.255.21.1), metric 3; LEAF1 Gi1/0 and LEAF2 Gi1/0 shut; no `ip ospf cost` on fabric links |
| T10 | `ip netns exec vm2 ping 10.30.120.1`; `bridge vlan show`; LEAF1 `show ip arp Vlan120` | Ping succeeds; v-vm2 `120 PVID Egress Untagged`; vm2 MAC learned in VLAN 120 |
| T9 | `SOHO-PC> ping 192.0.2.1`; `show ip nat translations` | Success; inside local 192.168.1.x → inside global 203.0.113.6 |
| T8 | `SOHO-PC> trace 172.16.10.10 -P 1` | 192.168.1.1 → 10.255.251.1 → 10.255.250.2 → 172.16.10.10 |
| T7 | `CLOUD-VM: curl http://10.30.130.10/` | Page returned; `CLOUD-GW# show ip route 10.30.130.10` via 10.255.250.1 |
| T11 | Calculation | Total 460.8 W vs 370 W; ports Gi1/0/17 and Gi1/0/18 denied; fixes ≤ 370 W with numbers |
| T12 | Calculation | 600 m > 300 m OM3 reach; loss 3.6 dB > 2.6 dB; fix OS2 + 10GBASE-LR (1.8 dB ≤ 6.2 dB); copper run 112 m > 100 m |
| D1 | Calculation | 20 access switches per core pair; 14 + 10 = 24 > 20; 20 vs 4 fibre pairs; recommendation three-tier with threshold |
| D2 | Calculation | 1200 : 200 = 6 : 1; 4 uplinks/spines for 3 : 1; leaf-to-leaf breaks equal-cost design |

## 10. Expected Output

Representative output and the evidence blocks for the paper tickets.

**T1 — emulator and physical evidence**

```text
DSW1#
*Dec 15 09:02:41.117: %CDP-4-DUPLEX_MISMATCH: duplex mismatch discovered on GigabitEthernet0/1 (not half duplex), with ASW1 GigabitEthernet0/0 (half duplex).
```

```text
! Physical pair, after one hour of file copies
DIST-PHYS# show interfaces GigabitEthernet1/0/1 | include duplex|CRC|runts|collision
  Full-duplex, 100Mb/s, media type is 10/100/1000BaseTX
     412 runts, 0 giants, 0 throttles
     3877 input errors, 3402 CRC, 0 frame, 0 overrun, 0 ignored
     0 output errors, 0 collisions, 0 interface resets
ACC-PHYS# show interfaces GigabitEthernet0/1 | include duplex|CRC|collision
  Half-duplex, 100Mb/s, media type is 10/100/1000BaseTX
     0 input errors, 0 CRC, 0 frame, 0 overrun, 0 ignored
     1960 output errors, 5124 collisions, 0 interface resets
     0 babbles, 1957 late collision, 0 deferred
```

**T2**

```text
CORE1#
*Dec 15 09:05:12.430: %IP-4-DUPADDR: Duplicate address 10.0.20.1 on Vlan20, sourced by 5254.0003.8014
CORE1# show cdp neighbors
Device ID        Local Intrfce     Holdtme    Capability  Platform  Port ID
EDGE-FW1         Gig 0/0           151             R B    IOSv      Gig 0/0
DSW1             Gig 0/1           163             R S I            Gig 0/0
LEAF2            Gig 0/2           170             R S I            Gig 0/3
ASW2             Gig 0/3           128              S I             Gig 0/1
```

**T3 — firewall and the IDS evidence**

```text
EDGE-FW1#
*Dec 15 09:11:30.004: %FW-6-DROP_PKT: Dropping tcp pkt from GigabitEthernet0/1 203.0.113.1:23045 => 10.30.130.10:80(target:class)-(ZP-OUT-IN:class-default) due to Policy drop:classify result with ip ident 0

! Proposed IDS on a SPAN port, during a test attack (alert raised, request still answered by SRV2)
12/14/2026-22:40:03.512  [**] [1:2013504:6] ET WEB_SERVER Possible SQL Injection Attempt [**] {TCP} 198.51.100.77:51544 -> 10.30.130.10:80
SRV2 access log: 10.255.0.1 - - [14/Dec/2026 22:40:03] "GET /item?id=1%27%20OR%201=1-- HTTP/1.1" 200 -
```

**T6**

```text
LEAF1# show ip route 10.30.130.0
Routing entry for 10.30.130.0/24
  Known via "ospf 1", distance 110, metric 2, type intra area
  Routing Descriptor Blocks:
  * 10.255.99.2, from 10.30.0.12, 00:21:14 ago, via GigabitEthernet1/0
      Route metric is 2, traffic share count is 1

LEAF1# show ip ospf interface brief
Interface    PID   Area            IP Address/Mask    Cost  State Nbrs F/C
Lo0          1     0               10.30.0.11/32      1     LOOP  0/0
Gi1/0        1     0               10.255.99.1/30     1     P2P   1/1
Gi0/1        1     0               10.255.21.2/30     50    P2P   1/1
Gi0/0        1     0               10.255.11.2/30     1     P2P   1/1
...
```

**T10**

```text
root@HV1:~# bridge vlan show
port              vlan-id
eth1              110
                  120
br0               1 PVID Egress Untagged
v-vm1             110 PVID Egress Untagged
v-vm2             110 PVID Egress Untagged
```

**T9 / T8**

```text
SOHO-R1# show ip nat statistics | include Outside interfaces|Inside interfaces
Outside interfaces:
  GigabitEthernet0/0
Inside interfaces:
  GigabitEthernet0/1

SOHO-PC> trace 172.16.10.10 -P 1        ! after both fixes
 1   192.168.1.1     1.311 ms
 2   10.255.251.1    4.017 ms
 3   10.255.250.2    6.884 ms
 4   172.16.10.10    8.120 ms
```

**T11 — evidence (physical ASW3, PoE budget 370 W)**

Installed: 10 IP phones (class 2), 2 legacy cameras (class 0), 6 new Wi-Fi 7 APs (802.3bt class 6) on Gi1/0/13–18.

```text
ASW3-PHYS# show power inline
Module   Available     Used     Remaining
          (Watts)     (Watts)    (Watts)
------   ---------   --------   ---------
1          370.0       340.8       29.2
Interface Admin  Oper       Power   Device              Class Max
--------- ------ ---------- ------- ------------------- ----- ----
Gi1/0/1   auto   on         7.0     IP Phone 8851       2     30.0
...
Gi1/0/11  auto   on         15.4    Ieee PD             0     30.0
Gi1/0/12  auto   on         15.4    Ieee PD             0     30.0
Gi1/0/13  auto   on         60.0    CW9172I             6     60.0
...
Gi1/0/16  auto   on         60.0    CW9172I             6     60.0
Gi1/0/17  auto   off        0.0     n/a                 n/a   60.0
Gi1/0/18  auto   off        0.0     n/a                 n/a   60.0
%ILPOWER-5-ILPOWER_POWER_DENY: Interface Gi1/0/17: inline power denied. Reason: insufficient power
```

**T12 — evidence**

Cable record: warehouse link 600 m OM3 multimode, 2 connector pairs; optics SFP-10G-SR (OM3 reach 300 m,
channel insertion loss 2.6 dB). Planning values: OM3 3.5 dB/km at 850 nm, OS2 0.5 dB/km at 1310 nm,
connector pair 0.75 dB; 10GBASE-LR budget 6.2 dB. Desk port: permanent link 104 m + 8 m patch cords.

```text
CORE-PHYS# show interfaces TenGigabitEthernet1/1/4 transceiver
                                           Optical   Optical
           Temperature  Voltage  Current   Tx Power  Rx Power
Port       (Celsius)    (Volts)  (mA)      (dBm)     (dBm)
---------  -----------  -------  --------  --------  --------
Te1/1/4      33.1       3.28      7.2      -2.4      -12.6
! thresholds: Rx low warning -9.9 dBm, low alarm -11.9 dBm
%LINK-3-UPDOWN: Interface TenGigabitEthernet1/1/4, changed state to down
%LINK-3-UPDOWN: Interface TenGigabitEthernet1/1/4, changed state to up

ACC-PHYS# show interfaces GigabitEthernet1/0/22 | include duplex
  Full-duplex, 100Mb/s, media type is 10/100/1000BaseTX
```

**D1 — evidence:** collapsed-core pair, each core 24 x 10G SFP+; per core 2 ports to the edge and 2 to the
peer core; every access switch has one uplink to each core. Today 14 access switches; the warehouse
(400 m away) adds 10.

**D2 — evidence:** leaf with 48 x 25G server ports, 2 x 100G uplinks (one per spine).

```text
LEAF-PHYS# show interfaces HundredGigE1/0/49 | include rate|drops
  Input queue: 0/2000/0/0 (size/max/drops/flushes); Total output drops: 18733941
  5 minute input rate 31200000000 bits/sec, 2650000 packets/sec
  5 minute output rate 99100000000 bits/sec, 8240000 packets/sec
```

## 11. Troubleshooting Scenarios

The twelve tickets above are the troubleshooting scenarios of this lab. Two further faults for
instructors who want to extend the session:

**Extra fault X1 — Published server reachable, but every reply leaves through the cloud tunnel**

- *Break it:* on EDGE-FW1 `ip route 0.0.0.0 0.0.0.0 10.255.250.2 200` and remove the ISP default route.
- *Symptoms:* Internet users and the partner's SaaS traffic fail; the cloud VM still works; OSPF still advertises a default.
- *Diagnose:* `show ip route 0.0.0.0` on EDGE-FW1 — next hop is the cloud tunnel; `show ip nat translations` stays empty.
- *Fix:* restore `ip route 0.0.0.0 0.0.0.0 203.0.113.1`. Lesson: in a hybrid design the Internet edge and the cloud path are separate exits.

**Extra fault X2 — Teleworker tunnel down after an ISP change**

- *Break it:* on SOHO-R1 `interface Tunnel2` → `tunnel destination 203.0.113.20`.
- *Symptoms:* SOHO-PC reaches the Internet but nothing in 10.0.0.0/8; `show interfaces Tunnel2` is up/up (GRE has no keepalive by default) yet nothing returns.
- *Diagnose:* `show interfaces Tunnel2 | include destination`; `EDGE-FW1# show interfaces Tunnel2` counters stay at zero.
- *Fix:* correct the destination; add `keepalive 10 3` on both tunnel ends so a dead tunnel goes down and its routes are withdrawn.

## 12. Final Solution

Answer key (compare after you closed your own tickets):

| Ticket | Root cause | Fix |
|---|---|---|
| T1 | ASW1 Gi0/0 hard-set to 100/half, DSW1 auto → mismatch; physical evidence: late collisions on the half side, CRC/runts on the full side | `no speed`, `no duplex` (auto) on ASW1 Gi0/0 |
| T4 | ASW1 Gi0/1 in VLAN 20, which the floor-1 trunk does not carry | `switchport access vlan 10` |
| T2 | ASW2 patched to CORE1 Gi0/3 with a second VLAN 20 gateway on the core: VLAN 20 stretched into the core, duplicate 10.0.20.1 | CORE1: `no interface Vlan20`, Gi0/3 back to `shutdown` (remove trunk), `no vlan 20`; ASW2 Gi0/1 `shutdown`; access connects only to distribution |
| T5 | `http.server` bound to 127.0.0.1 | restart bound to 10.30.130.10 ([final script](scripts/final/SRV2.sh)) |
| T3 | CM-WEB-PUBLISH attached to PM-INSIDE-TO-OUT; ZP-OUT-IN had only class-default drop. SPAN-attached IDS sees a copy and cannot stop packets → place an inline IPS (or NGFW with IPS) between EDGE-FW1 and the web server | move the class to PM-OUT-TO-IN (final config) |
| T6 | Leaf-to-leaf cable in service (LEAF1/LEAF2 Gi1/0 in OSPF, path cost 2) **and** `ip ospf cost 50` on LEAF1 Gi0/1 | shut and un-address Gi1/0 on both leaves, remove `no passive-interface Gi1/0`, `no ip ospf cost` on LEAF1 Gi0/1 |
| T10 | vSwitch port v-vm2 with PVID 110 instead of 120 | `bridge vlan del dev v-vm2 vid 110` and `bridge vlan add dev v-vm2 vid 120 pvid untagged` |
| T9 | `ip nat inside` / `ip nat outside` swapped on SOHO-R1; tunnel traffic is not translated so it kept working | Gi0/0 `ip nat inside`, Gi0/1 `ip nat outside` |
| T8 | Spoke SOHO-R1 had no route to the cloud spoke's prefix via the hub; traffic went to the Internet untranslated private space | `ip route 172.16.0.0 255.255.0.0 10.255.251.1` |
| T7 | VPC route table lacked 10.30.0.0/16; replies to the DC went to the Internet gateway and were translated | `ip route 10.30.0.0 255.255.0.0 10.255.250.1` on CLOUD-GW |
| T11 | Reserved: phones 10 × 7.0 = 70, cameras 2 × 15.4 = 30.8, APs 6 × 60 = 360 → 460.8 W > 370 W; after 4 APs 340.8 W used, 29.2 W left < 60 W → Gi1/0/17–18 denied | e.g. move two APs to another switch (340.8 W) or a second PSU / higher budget; or run APs as 802.3at class 4 (100.8 + 180 = 280.8 W) accepting reduced radio features |
| T12 | 600 m exceeds 10GBASE-SR on OM3 (300 m); loss 0.6 × 3.5 + 2 × 0.75 = 3.6 dB > 2.6 dB; Rx −12.6 dBm below the −11.9 dBm alarm. Desk: 104 + 8 = 112 m > 100 m channel | OS2 single-mode with 10GBASE-LR: 0.6 × 0.5 + 1.5 = 1.8 dB ≤ 6.2 dB. Desk: re-terminate to ≤ 90 m permanent link or add a closer access switch |
| D1 | Per core 24 − 2 − 2 = 20 access uplinks → 20 access switches; 14 + 10 = 24 > 20. Without local distribution the warehouse needs 10 × 2 = 20 fibre pairs back; with a distribution pair 4 (2 × 2) | Three-tier: distribution pair in the warehouse, the existing pair becomes core (or a dedicated core). Threshold: access count > core ports available, or a second building |
| D2 | 48 × 25 = 1200 Gb/s down, 2 × 100 = 200 Gb/s up → 6 : 1; the 99.1 Gb/s output rate on a 100G uplink with drops confirms saturation | 4 uplinks → 1200 : 400 = 3 : 1 → 4 spines. A leaf-to-leaf link breaks the equal-cost, two-hop property and helps only one leaf pair |

Final configs and scripts: [configs/final](configs/final/EDGE-FW1.cfg), [scripts/final](scripts/final/HV1.sh).

## 13. Lessons Learned

- Most "network is slow/down" tickets in this lab were **architecture rule violations**, not broken features: access cabled to the core, a leaf-to-leaf shortcut, a gateway in the wrong tier.
- Read both ends of every link: duplex, VLAN, NAT direction and zone-pair direction are all two-sided agreements.
- A firewall permit in the wrong direction is invisible until you read the zone-pair counters; an IDS that only receives a copy can never block.
- In hub-and-spoke WANs and hybrid clouds every routing table on the path (spoke, hub, VPC) needs every remote prefix; one missing route sends private traffic to the Internet.
- Virtual switches inside hypervisors are switches: VLAN tags, PVIDs and MAC tables must be checked there as well as on the physical port.
- Physical tickets are solved with arithmetic: PoE class budgets, optical loss budgets, 100 m copper channels, port counts and oversubscription ratios.

### References

- Cisco — Troubleshooting duplex mismatches and interface errors: <https://www.cisco.com/c/en/us/support/docs/lan-switching/ethernet/10561-3.html>
- Cisco — Zone-Based Policy Firewall (IOS 15M&T): <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/sec_data_zbf/configuration/15-mt/sec-data-zbf-15-mt-book.html>
- Linux `bridge(8)` manual page (VLAN filtering): <https://man7.org/linux/man-pages/man8/bridge.8.html>
- Cisco — 10GBASE SFP+ Modules data sheet: <https://www.cisco.com/c/en/us/products/collateral/interfaces-modules/transceiver-modules/data_sheet_c78-455693.html>

## 14. Cleanup and Reset

1. **Archive the ticket log** — it is the deliverable of this lab.
2. **Linux nodes:** HV1 `ip netns del vm1; ip netns del vm2; ip link del br0`; SRV2 and CLOUD-VM `pkill -f "http.server 80"`, `ip address flush dev eth0`, `rm -rf /srv/www`.
3. **Cisco devices:** `write erase`, `delete flash:vlan.dat` on IOSvL2 nodes, `reload` without saving.
4. **Hosts:** VPCS `clear ip`.
5. **Repeat the lab:** rebuild with `configs/initial` and `scripts/initial` (GNS3: `python3 tools/gns3_lab.py build <lab-dir> --configs initial --replace`), so the faults are back.
6. **Emulator project:** GNS3 — delete the project; CML — stop, wipe and delete the lab.
