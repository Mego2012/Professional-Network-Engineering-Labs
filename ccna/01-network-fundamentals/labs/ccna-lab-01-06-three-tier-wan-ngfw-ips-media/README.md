# Lab 01-06 — Three-Tier HQ and Two-Tier Branch over a WAN: Firewall and IPS Placement, Media and PoE Plan

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-01-06-three-tier-wan-ngfw-ips-media` |
| Track / Module | CCNA — [01 Network Fundamentals](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 240 minutes |
| Platforms | GNS3, EVE-NG, CML (16 nodes: above CML-Free), Packet Tracer (without the IPS task) |
| Requirements | 4 x Cisco IOSv 15.9 + 7 x IOSvL2 15.2 (CML licence or own images) or Packet Tracer; two Ubuntu nodes (IPS1 with Suricata, SRV1 with python3); VPCS hosts; about 10 GB RAM — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.1.a, 1.1.c, 1.1.f, 1.1.g, 1.1.h, 1.2.a, 1.2.b, 1.2.d, 1.3.a, 1.3.b |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, scripts by ShellCheck; not executed on an emulator |

## 1. Objective

- Build and verify a **three-tier** campus (access, two distribution blocks, core) and a **two-tier** branch, and state with evidence what each tier does and where each would stop scaling.
- Connect the sites with a **WAN**: a Metro Ethernet E-Line as primary path and a GRE tunnel over the Internet as backup, with centralised Internet access through HQ. Prove failover with the routing table.
- Decide where a **firewall** and an **IPS** belong, then configure a zone-based firewall at the trust boundary and an inline Suricata IPS in front of the server; prove the difference between allowing, alerting and dropping, and between IPS and IDS mode.
- Locate an **endpoint** from its IP address across all three tiers, and document a **server** by its service, its clients and the controls in its path.
- Select **copper, multimode or single-mode** media and optics for every link from distance and speed, calculate an optical loss budget, and check that each link is **point-to-point**.
- Calculate a **PoE budget** for an access switch, interpret `show power inline` output and fix an over-budget design.

## 2. Scenario

The accountancy firm from Labs 01-04 and 01-05 moved into a two-building head office and opened a
branch 32 km away. HQ follows a three-tier design: each floor's access switch hangs off a
distribution switch, and the distribution switches meet at a core switch in the data center room,
where the intranet application server lives. The branch is small enough for a collapsed core.
The provider sold a 1 Gb/s E-Line between the sites; the branch also has cheap broadband, which the
firm wants as an encrypted backup path (encryption is added in a later module; here the tunnel is
plain GRE). The auditors require that branch users reach only the intranet application, that
nobody can open the application's admin console from the network, and that the cabling and PoE plan
for the new floors is documented with calculations.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| ISP | Internet, test server 192.0.2.1 | Cisco IOSv 15.9 | ISR 4331 | 1 |
| EDGE-R1 | HQ WAN/Internet edge, PAT, GRE head-end | Cisco IOSv 15.9 | ISR 4331 | 1 |
| FW1 | Zone-based firewall | Cisco IOSv 15.9 | ISR 4331 + securityk9 | 1 |
| CSW1 | Core | Cisco IOSvL2 15.2 | Catalyst 3650 | 1 |
| DSW1, DSW2 | Distribution blocks 1 and 2 | Cisco IOSvL2 15.2 | Catalyst 3650 | 2 |
| ASW1, ASW2 | Access | Cisco IOSvL2 15.2 | Catalyst 2960 | 2 |
| IPS1 | Inline IPS sensor | Ubuntu 22.04/24.04 + Suricata 6/7 | — (not available) | 1 |
| SRV1 | Intranet application server | Ubuntu 22.04 or Debian + python3 | Server-PT | 1 |
| BR1-R1 | Branch WAN router | Cisco IOSv 15.9 | ISR 4331 | 1 |
| BR1-CSW1 | Branch collapsed core | Cisco IOSvL2 15.2 | Catalyst 3650 | 1 |
| BR1-ASW1 | Branch access | Cisco IOSvL2 15.2 | Catalyst 2960 | 1 |
| PC1, PC2, BR1-PC | Users | VPCS | PC-PT | 3 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSv 15.9 (4) and IOSvL2 15.2 (7): licensed images, included with CML; CML-Free substitutes IOL/IOL-L2 but cannot run 16 nodes. Packet Tracer is a free alternative for everything except IPS1.
- IPS1: Ubuntu Server (free) with `suricata` and `ethtool` installed **before** the lab (the lab network has no route to package mirrors). Give it 2 vCPU and 2 GB RAM. In Packet Tracer, connect SRV1 directly to CSW1 and skip Task 5 steps 6–9.
- SRV1: any Linux with `python3`.
- **PoE and optics** cannot be emulated. Tasks 7 and 8 are worksheets built on representative `show` output from Catalyst IOS XE switches; if you have a physical PoE switch and SFP/SFP+ optics, run the same commands on it.
- About 10 GB RAM for the Cisco nodes (IOSv ≈ 512 MB, IOSvL2 ≈ 768 MB each).

> **Packet Tracer mapping:** ISR 4331 `Gi0/0/0`–`Gi0/0/2` replace `Gi0/0`–`Gi0/2`; the 3650 uses `Gi1/0/1`–`Gi1/0/4`
> for `Gi0/0`–`Gi0/3` (make Gi1/0/x routed with `no switchport`); the 2960 uses `Gi0/1` as the uplink and `Fa0/1` for the PC.
> Packet Tracer accepts GRE tunnels and the zone-based firewall on ISR 4331 (with `securityk9`).

## 4. Topology

```mermaid
flowchart TB
    ISP["ISP<br/>Lo0 192.0.2.1"]
    subgraph HQ["HQ — three-tier campus"]
        ER["EDGE-R1<br/>PAT, GRE head-end"] -- "Gi0/0 .5 — Gi0/1 .6<br/>10.255.0.4/30" --- FW1["FW1<br/>OUTSIDE | INSIDE"]
        FW1 -- "Gi0/0 .2 — Gi0/0 .1<br/>10.255.0.0/30" --- CSW1["CSW1 core"]
        CSW1 -- "Gi0/1 .1 — Gi0/0 .2<br/>10.255.1.0/30" --- DSW1["DSW1 dist block 1<br/>VLAN 10, 91"]
        CSW1 -- "Gi0/2 .5 — Gi0/0 .6<br/>10.255.1.4/30" --- DSW2["DSW2 dist block 2<br/>VLAN 20, 92"]
        CSW1 -- "Gi0/3 10.0.100.1 — eth1" --- IPS1["IPS1 inline<br/>(no IP)"]
        IPS1 -- "eth2 — eth0" --- SRV1["SRV1<br/>10.0.100.10:8080"]
        DSW1 -- "Gi0/1 — Gi0/0 trunk" --- ASW1 -- "Gi0/1 — eth0" --- PC1["PC1 10.0.10.11"]
        DSW2 -- "Gi0/1 — Gi0/0 trunk" --- ASW2 -- "Gi0/1 — eth0" --- PC2["PC2 10.0.20.11"]
    end
    ER -- "Gi0/1 .2 — Gi0/0 .1<br/>203.0.113.0/30" --- ISP
    subgraph BR1["Branch 1 — two-tier"]
        BR["BR1-R1"] -- "Gi0/2 .1 — Gi0/0 .2<br/>10.255.101.0/30" --- BC["BR1-CSW1 collapsed core<br/>VLAN 10, 99"]
        BC -- "Gi0/1 — Gi0/0 trunk" --- BA["BR1-ASW1"] -- "Gi0/1 — eth0" --- BPC["BR1-PC 10.1.10.11"]
    end
    ER -- "Gi0/2 .1 — Gi0/0 .2<br/>E-Line 10.255.100.0/30 (primary)" --- BR
    BR -- "Gi0/1 .6 — Gi0/1 .5<br/>203.0.113.4/30" --- ISP
    ER -. "Tunnel0 10.255.200.1 — .2<br/>GRE over the Internet (backup)" .- BR
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Description |
|---|---|---|---|
| ISP | Gi0/0 / Gi0/1 / Lo0 | 203.0.113.1/30 / 203.0.113.5/30 / 192.0.2.1/32 | To EDGE-R1 / to BR1-R1 / test server |
| EDGE-R1 | Gi0/0 | 10.255.0.5/30 | To FW1 OUTSIDE |
| EDGE-R1 | Gi0/1 | 203.0.113.2/30 | Internet, PAT outside |
| EDGE-R1 | Gi0/2 | 10.255.100.1/30 | E-Line to BR1-R1 |
| EDGE-R1 | Tunnel0 | 10.255.200.1/30 | GRE to 203.0.113.6 |
| FW1 | Gi0/1 (OUTSIDE) / Gi0/0 (INSIDE) | 10.255.0.6/30 / 10.255.0.2/30 | Firewall |
| CSW1 | Gi0/0 / Gi0/1 / Gi0/2 | 10.255.0.1/30 / 10.255.1.1/30 / 10.255.1.5/30 | Routed core links |
| CSW1 | Gi0/3 | 10.0.100.1/24 | Server segment gateway (through IPS1) |
| DSW1 | Gi0/0 / Vlan10 / Vlan91 | 10.255.1.2/30 / 10.0.10.1/24 / 10.0.91.1/24 | Block 1 |
| DSW2 | Gi0/0 / Vlan20 / Vlan92 | 10.255.1.6/30 / 10.0.20.1/24 / 10.0.92.1/24 | Block 2 |
| ASW1 / ASW2 | Vlan91 / Vlan92 | 10.0.91.11/24 / 10.0.92.11/24 | Management, gateway .1 |
| IPS1 | eth1, eth2 | none | Transparent bridge |
| SRV1 | eth0 | 10.0.100.10/24, gw 10.0.100.1 | TCP 8080 |
| PC1 / PC2 | eth0 | 10.0.10.11/24 gw .1 / 10.0.20.11/24 gw .1 | HQ users |
| BR1-R1 | Gi0/0 / Gi0/1 / Gi0/2 / Tunnel0 | 10.255.100.2/30 / 203.0.113.6/30 / 10.255.101.1/30 / 10.255.200.2/30 | Branch edge |
| BR1-CSW1 | Gi0/0 / Vlan10 / Vlan99 | 10.255.101.2/30 / 10.1.10.1/24 / 10.1.99.1/24 | Branch collapsed core |
| BR1-ASW1 | Vlan99 | 10.1.99.11/24, gw 10.1.99.1 | Management |
| BR1-PC | eth0 | 10.1.10.11/24, gw 10.1.10.1 | Branch user |

Routing is static (dynamic routing is Module 10): every distribution switch points a default route
at the core, the core knows each block's subnets and points its default at FW1, FW1 points inside to
CSW1 and outside to EDGE-R1, and EDGE-R1 holds the WAN routes (primary AD 1, backup AD 250).

## 6. VLAN Table

| Site / switch | VLAN | Name | Subnet | Gateway | Ports |
|---|---|---|---|---|---|
| HQ block 1 (DSW1, ASW1) | 10 | USERS-BLOCK1 | 10.0.10.0/24 | DSW1 Vlan10 | ASW1 Gi0/1 |
| HQ block 1 | 91 | MGMT-BLOCK1 | 10.0.91.0/24 | DSW1 Vlan91 | ASW1 SVI |
| HQ block 2 (DSW2, ASW2) | 20 | USERS-BLOCK2 | 10.0.20.0/24 | DSW2 Vlan20 | ASW2 Gi0/1 |
| HQ block 2 | 92 | MGMT-BLOCK2 | 10.0.92.0/24 | DSW2 Vlan92 | ASW2 SVI |
| Branch (BR1-CSW1, BR1-ASW1) | 10 / 99 | USERS / MGMT | 10.1.10.0/24 / 10.1.99.0/24 | BR1-CSW1 | BR1-ASW1 Gi0/1 / SVI |
| All trunks | 999 | NATIVE-UNUSED | — | — | Native VLAN |

VLANs end at the distribution switch of their block: no VLAN crosses the core. That is the
defining property of a routed three-tier design.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| ISP | [configs/final/ISP.cfg](configs/final/ISP.cfg) |
| EDGE-R1 | [configs/final/EDGE-R1.cfg](configs/final/EDGE-R1.cfg) |
| FW1 | [configs/final/FW1.cfg](configs/final/FW1.cfg) |
| CSW1 | [configs/final/CSW1.cfg](configs/final/CSW1.cfg) |
| DSW1 / DSW2 | [DSW1.cfg](configs/final/DSW1.cfg) / [DSW2.cfg](configs/final/DSW2.cfg) |
| ASW1 / ASW2 | [ASW1.cfg](configs/final/ASW1.cfg) / [ASW2.cfg](configs/final/ASW2.cfg) |
| BR1-R1 | [configs/final/BR1-R1.cfg](configs/final/BR1-R1.cfg) |
| BR1-CSW1 / BR1-ASW1 | [BR1-CSW1.cfg](configs/final/BR1-CSW1.cfg) / [BR1-ASW1.cfg](configs/final/BR1-ASW1.cfg) |
| IPS1 | [scripts/IPS1.sh](scripts/IPS1.sh), [scripts/ips1/suricata-ips.yaml](scripts/ips1/suricata-ips.yaml), [scripts/ips1/lab.rules](scripts/ips1/lab.rules) |
| SRV1 | [scripts/SRV1.sh](scripts/SRV1.sh) |

Machine-readable topology: [lab.yaml](lab.yaml). Copy `scripts/` to IPS1 and `scripts/SRV1.sh` to SRV1.

## 8. Implementation Steps

**Task 1 — Build and address.** Load every Cisco node from its final config **except FW1** (you build
FW1 in Task 5; until then give it only its two interface addresses and two static routes, without
zones). Configure the hosts:

```text
PC1> ip 10.0.10.11/24 10.0.10.1
PC2> ip 10.0.20.11/24 10.0.20.1
BR1-PC> ip 10.1.10.11/24 10.1.10.1
root@SRV1:~# bash SRV1.sh
root@IPS1:~# ./IPS1.sh            # needed now: without it no frame crosses IPS1 to SRV1
```

**Task 2 — Three-tier HQ (verify the tiers).**

```text
CSW1# show cdp neighbors                # only FW1, DSW1, DSW2: the core never connects to access switches or users
CSW1# show ip route static              # one route per block subnet, default to FW1
DSW1# show vlan brief                   # VLAN 10 and 91 exist, VLAN 20 does not: VLANs stay in their block
DSW1# show ip route                     # connected block subnets + default to the core
PC1> trace 10.0.20.11 -P 1              # access -> distribution -> core -> distribution -> access
```

Record in the tier sheet, for each tier: the devices, the Layer 2/Layer 3 boundary, which device
is the users' gateway, and the single points of failure you can see (one core, one distribution
switch per block). Then add a design note: what you would duplicate first and why (distribution and
core pairs with dual uplinks from every access switch).

**Task 3 — Two-tier branch.**

```text
BR1-CSW1# show ip route                 # gateways for VLAN 10/99 + default to BR1-R1
BR1-ASW1# show ip route                 # "Default gateway is 10.1.99.1" - access is Layer 2
BR1-PC> trace 10.0.100.10 -P 1
```

Answer with numbers in the design sheet: the branch has 1 access switch today. A collapsed core
with 24 SFP ports and two ports per access switch (dual uplinks) supports how many access switches
(12)? At what point would you add a separate core (a second building, or more access switches than
the collapsed core has ports, or a need to add distribution blocks without touching the existing ones)?

**Task 4 — WAN: primary E-Line, Internet backup, centralised Internet (routers' role).**

```text
EDGE-R1# show ip route static
EDGE-R1# show ip route 10.1.0.0          # via 10.255.100.2, distance 1
EDGE-R1# show interfaces Tunnel0 | include line protocol|Tunnel source|Tunnel protocol
BR1-R1# show ip route 0.0.0.0            # via 10.255.100.1
BR1-PC> trace 192.0.2.1 -P 1             # branch Internet traffic is backhauled through HQ (EDGE-R1 PAT)
EDGE-R1# show ip nat translations        # 10.1.10.11 translated to 203.0.113.2
```

Fail the E-Line on **both** ends (a real circuit failure takes both down; in an emulator shutting
one side leaves the other up/up):

```text
EDGE-R1(config)# interface GigabitEthernet0/2
EDGE-R1(config-if)#  shutdown
BR1-R1(config)# interface GigabitEthernet0/0
BR1-R1(config-if)#  shutdown
EDGE-R1# show ip route 10.1.0.0          # now via 10.255.200.2, distance 250 (floating static)
BR1-PC> trace 10.0.100.10 -P 1           # second hop is now 10.255.200.1 (tunnel)
```

Restore both interfaces with `no shutdown` and check that the AD 1 routes return. Fill in the WAN
options table (E-Line, MPLS L3VPN, Internet VPN, 4G/5G): topology (point-to-point, any-to-any,
hub-and-spoke), who provides the SLA, whether encryption is needed, and typical cost. Mark which
two this lab uses and why the Internet path needs IPsec in production.

**Task 5 — Firewall and IPS: decide, then build.**

1. **Placement sheet.** For each flow decide which control must inspect it, using the rule "firewall at every trust boundary, IPS inline in front of what you must protect, IDS out-of-band where you may only watch":

   | Flow | Crosses a trust boundary? | Firewall? | IPS? |
   |---|---|---|---|
   | Internet → HQ users | | | |
   | Branch user → SRV1 TCP 8080 | | | |
   | HQ user (PC1) → SRV1 | | | |
   | PC1 → PC2 (both HQ users) | | | |

2. **Build FW1** from [FW1.cfg](configs/final/FW1.cfg): zones INSIDE (Gi0/0) and OUTSIDE (Gi0/1), INSIDE→OUTSIDE inspects TCP/UDP/ICMP, OUTSIDE→INSIDE allows only branch TCP 8080 to SRV1 and branch ICMP echo to HQ. The class maps combine an ACL **and** a protocol so the inspection engine knows what it tracks:

   ```text
   FW1(config)# class-map type inspect match-all CM-BRANCH-WEB
   FW1(config-cmap)#  match access-group name ACL-BRANCH-WEB
   FW1(config-cmap)#  match protocol tcp
   ```

3. Allowed flows: `BR1-PC> ping 10.0.100.10`; `BR1-CSW1# telnet 10.0.100.10 8080 /source-interface Vlan10` then `GET / HTTP/1.0` and Enter twice → page returned. `PC1> ping 192.0.2.1` (inside-initiated).
4. Denied flow: `BR1-CSW1# ssh -l netadmin 10.0.91.11` (branch to HQ switch management) times out; FW1 logs `%FW-6-DROP_PKT ... ZP-OUT-IN:class-default`. `show policy-map type inspect zone-pair ZP-OUT-IN` shows the class-default packet counter rising.
5. UDP traceroute from the branch (`BR1-PC> trace 10.0.100.10`, VPCS default UDP) stops at FW1: the policy permits only ICMP echo and TCP 8080. Note this in the sheet — firewalls change what troubleshooting tools can see.
6. **IPS inline**: on IPS1 run `tail -f /var/log/suricata/fast.log`. From BR1-CSW1 open `telnet 10.0.100.10 8080 /source-interface Vlan10` and send `GET /admin/ HTTP/1.0`: the session hangs and fast.log shows a `[Drop]` entry for sid 9000002. `GET / HTTP/1.0` in a new session still works.
7. From **inside** HQ (FW1 not in the path): `DSW1# telnet 10.0.100.10 8080 /source-interface Vlan10` and `GET /admin/ HTTP/1.0` — also dropped. The IPS protects the server from internal users, which the edge firewall cannot.
8. `BR1-PC> ping 10.0.100.10` produces sid 9000001 entries (alert only, traffic passes).
9. **IDS mode**: `./IPS1.sh ids` and repeat step 6. The admin page is now returned and the event is only logged (Suricata marks it as "would drop", `[wDrop]`). Write down when you would accept IDS (out-of-band SPAN, no risk of breaking traffic) and when you need IPS.

**Task 6 — Endpoints and servers.** Locate PC2 starting only from its IP address, writing each command and answer:

```text
CSW1# show ip route 10.0.20.11                     # -> via 10.255.1.6 (DSW2)
DSW2# show ip arp 10.0.20.11                       # -> MAC 0050.7966.68xx, interface Vlan20
DSW2# show mac address-table address <MAC>         # -> Gi0/1
DSW2# show cdp neighbors GigabitEthernet0/1        # -> ASW2 Gi0/0
ASW2# show mac address-table address <MAC>         # -> Gi0/1 = the endpoint's port
```

Repeat for BR1-PC from EDGE-R1. Then complete the server sheet for SRV1: service and port
(`ss -tlnp` on SRV1), who may reach it (HQ users, branch users only on 8080), every control in each
path (branch: FW1 + IPS1; HQ: IPS1 only), its gateway and its single points of failure.

**Task 7 — Media and point-to-point worksheet.**

1. **Media selection.** For each planned physical link choose the medium, the standard and the connector. Copper UTP reaches 100 m (90 m permanent link + patch cords); multimode is for building-scale distances; single-mode for campus and metro distances.

   | Link | Distance | Speed | Your choice (medium, standard, connector) |
   |---|---|---|---|
   | Desk → ASW1 (via floor patch panel) | 85 m | 1 Gb/s | |
   | Wi-Fi 6 AP → ASW1 | 70 m | 2.5 Gb/s | |
   | ASW1 → DSW1 (riser, same building) | 160 m | 10 Gb/s | |
   | DSW2 → CSW1 (other building) | 1.6 km | 10 Gb/s | |
   | CSW1 → FW1, CSW1 → IPS1 (same rack) | 3 m | 10 Gb/s | |
   | EDGE-R1 → BR1-R1 (provider E-Line, dark fibre) | 32 km | 1 Gb/s | |

2. **Optical loss budget.** Use these planning values (TIA-568 maxima; use the data sheet of your optics in real projects): connector pair 0.75 dB, fusion splice 0.3 dB, OM4 at 850 nm 3.5 dB/km, OS2 at 1310 nm 0.5 dB/km. Allowed channel insertion loss: 10GBASE-SR on OM4 2.9 dB; 10GBASE-LR 6.2 dB.
   - ASW1–DSW1: 0.16 km OM4, 2 connector pairs. Loss = ? Margin = ?
   - The same link if a cross-connect adds 2 more connector pairs. Does it still work?
   - DSW2–CSW1: 1.6 km OS2, 2 connector pairs, 2 splices. Loss = ? Margin = ?
3. **Read an optic.** A physical DSW2 shows the output in section 10 for its 10GBASE-LR uplink. Compute the receive margin to the low-alarm threshold and decide whether the link is healthy.
4. **Point-to-point check in the emulator.** On every switch run `show interfaces status` and on routers `show interfaces GigabitEthernet0/0 | include duplex|media`. Every link has exactly two devices, full duplex, no collisions. Capture on the CSW1–DSW1 link while PC1 pings PC2: only two MAC addresses (CSW1 Gi0/1 and DSW1 Gi0/0) appear, and user broadcasts from VLAN 10 never do (routed link). Classify each WAN path: the E-Line is a point-to-point service; the GRE tunnel is a logical point-to-point link over a shared network.

**Task 8 — PoE budget worksheet.** ASW1 will be a 48-port PoE+ switch whose power supply gives a
PoE budget of **370 W**. Cisco switches reserve power per port by the device's IEEE class (at the
PSE) unless the device negotiates less with CDP/LLDP.

| Device | Qty | IEEE class | Power reserved per port at the switch (W) | Subtotal (W) |
|---|---|---|---|---|
| IP phone | 20 | 2 | 7.0 | |
| Wi-Fi 6 AP (802.3at) | 6 | 4 | 30.0 | |
| Fixed camera | 4 | 3 | 15.4 | |
| PTZ camera (802.3bt Type 3) | 1 | 6 | 60.0 | |
| **Total** | | | | |

1. Compute the total and the deficit against 370 W.
2. Read the `show power inline` output in section 10 (ports power up in order): which ports were denied power and why, and how much power remains?
3. Propose a fix that fits with at least 10 % headroom (for example move the PTZ camera and two APs to ASW2, or add a second power supply / a higher-budget switch). Show the new total.
4. List the IOS XE commands you would use on the real switch: `show power inline`, `show power inline GigabitEthernet1/0/40 detail`, `power inline never` on ports that must not supply power, `power inline auto max 15400` to cap a port.

## 9. Verification

| Check | What it proves | Acceptance criterion |
|---|---|---|
| `CSW1# show cdp neighbors` | Core connects only to distribution/services | Neighbours FW1, DSW1, DSW2 (IPS1/SRV1 do not run CDP) |
| `DSW1# show vlan brief` / `DSW2# show vlan brief` | VLANs local to their block | VLAN 20 absent on DSW1, VLAN 10 absent on DSW2 |
| `PC1> trace 10.0.20.11 -P 1` | Three-tier path | 10.0.10.1 → 10.255.1.1 → 10.255.1.6 → 10.0.20.11 |
| `BR1-ASW1# show ip route` | Two-tier: access is Layer 2 | "Default gateway is 10.1.99.1" |
| Tier and design sheets | Two- vs three-tier reasoning | SPOFs listed; 12 access switches computed; criteria for adding a core stated |
| `EDGE-R1# show ip route 10.1.0.0` before/after failure | WAN failover by floating static | distance 1 via 10.255.100.2 → distance 250 via 10.255.200.2 → back to distance 1 |
| `BR1-PC> trace 192.0.2.1 -P 1` | Centralised Internet | Path crosses 10.255.100.1 (EDGE-R1); NAT entry for 10.1.10.11 on EDGE-R1 |
| `FW1# show zone-pair security` | Firewall at the trust boundary | ZP-IN-OUT and ZP-OUT-IN bound to their policies |
| Branch `telnet 10.0.100.10 8080`, branch SSH to 10.0.91.11 | Least-privilege policy | First returns `200 OK`; second fails with `%FW-6-DROP_PKT` |
| fast.log after `GET /admin/` | IPS prevention inline | `[Drop]` for sid 9000002 and no page; `GET /` still works |
| Same test from DSW1 | IPS protects against internal users | Also dropped |
| IDS mode repeat | IDS vs IPS | Page returned, event logged only |
| Placement sheet | Firewall/IPS roles | Firewall on the two boundary flows, IPS on every flow towards SRV1, none on PC1→PC2 (or a documented exception) |
| Endpoint trace for PC2 and BR1-PC | Endpoint location | Each step's command and result recorded down to the access port |
| Server sheet | Server role | Service/port, clients, controls per path, SPOFs |
| Media sheet | Copper vs MMF vs SMF | Cat 6 / 1000BASE-T; Cat 6 or 6A / 2.5GBASE-T (802.3bz reaches 100 m on Cat 5e/6) with PoE+; OM4 / 10GBASE-SR LC; OS2 / 10GBASE-LR LC; DAC or Cat 6A / 10GBASE-T; OS2 / 1000BASE-ZX or EX (provider) |
| Loss budget | Calculation | 0.56 + 1.5 = 2.06 dB (margin 0.84 dB); with cross-connect 3.56 dB > 2.9 dB fails; 0.8 + 1.5 + 0.6 = 2.9 dB (margin 3.3 dB) |
| Optic reading | DOM interpretation | Rx -4.8 dBm vs low alarm -14.4 dBm → 9.6 dB margin, healthy |
| `show interfaces status` everywhere | Point-to-point links | All `a-full`, two devices per link, capture shows two MACs |
| PoE sheet | PoE budget | Total 441.6 W, deficit 71.6 W; Gi1/0/40 (PTZ, 60 W) and Gi1/0/41 (4th camera) denied, 3.8 W left; fix ≤ 333 W (90 % of 370 W), e.g. 441.6 − 60 − 2 × 30 = 321.6 W |

## 10. Expected Output

Representative output (timers, MACs and counters will differ):

```text
EDGE-R1# show ip route 10.1.0.0
Routing entry for 10.1.0.0/16
  Known via "static", distance 1, metric 0
  Routing Descriptor Blocks:
  * 10.255.100.2
      Route metric is 0, traffic share count is 1

EDGE-R1# show ip route 10.1.0.0          ! E-Line failed
Routing entry for 10.1.0.0/16
  Known via "static", distance 250, metric 0
  Routing Descriptor Blocks:
  * 10.255.200.2
      Route metric is 0, traffic share count is 1
```

```text
PC1> trace 10.0.20.11 -P 1
trace to 10.0.20.11, 8 hops max (ICMP), press Ctrl+C to stop
 1   10.0.10.1    1.892 ms  1.402 ms  1.377 ms
 2   10.255.1.1   2.950 ms  2.611 ms  2.588 ms
 3   10.255.1.6   4.004 ms  3.712 ms  3.690 ms
 4   10.0.20.11   5.117 ms  4.861 ms  4.802 ms
```

```text
FW1# show policy-map type inspect zone-pair ZP-OUT-IN
  Zone-pair: ZP-OUT-IN
  Service-policy inspect : PM-OUT-TO-IN

    Class-map: CM-BRANCH-WEB (match-all)
      Match: access-group name ACL-BRANCH-WEB
      Match: protocol tcp
      Inspect
        Packet inspection statistics [process switch:fast switch]
        tcp packets: [0:14]
        Session creations since subsystem startup or last reset 2
        ...
    Class-map: class-default (match-any)
      Match: any
      Drop
        6 packets, 360 bytes
```

```text
root@IPS1:~# tail -n 3 /var/log/suricata/fast.log
12/15/2026-10:42:11.508412  [**] [1:9000001:1] LAB IPS - ping from branch 1 to SRV1 [**] [Classification: (null)] [Priority: 3] {ICMP} 10.1.10.11:8 -> 10.0.100.10:0
12/15/2026-10:44:03.117250  [Drop] [**] [1:9000002:1] LAB IPS - request for /admin on SRV1 blocked [**] [Classification: (null)] [Priority: 3] {TCP} 10.1.10.1:48211 -> 10.0.100.10:8080
12/15/2026-10:51:27.904113  [wDrop] [**] [1:9000002:1] LAB IPS - request for /admin on SRV1 blocked [**] [Classification: (null)] [Priority: 3] {TCP} 10.1.10.1:30412 -> 10.0.100.10:8080
```

Physical switch, 10GBASE-LR uplink (for Task 7 step 3):

```text
DSW2-PHYS# show interfaces TenGigabitEthernet1/1/1 transceiver detail
...
                                Optical   High Alarm  High Warn  Low Warn   Low Alarm
           Lane                 Receive   Threshold   Threshold  Threshold  Threshold
Port       Number               Power     (dBm)       (dBm)      (dBm)      (dBm)
---------  ------               -------   ----------  ---------  ---------  ---------
Te1/1/1    N/A                  -4.8      2.5         0.5        -14.1      -14.4
```

Physical switch PoE (for Task 8 step 2):

```text
ASW1-PHYS# show power inline
Module   Available     Used     Remaining
          (Watts)     (Watts)    (Watts)
------   ---------   --------   ---------
1          370.0       366.2        3.8
Interface Admin  Oper       Power   Device              Class Max
                            (Watts)
--------- ------ ---------- ------- ------------------- ----- ----
Gi1/0/1   auto   on         7.0     IP Phone 8845       2     30.0
...
Gi1/0/20  auto   on         7.0     IP Phone 8845       2     30.0
Gi1/0/31  auto   on         30.0    C9120AXI-E          4     30.0
...
Gi1/0/36  auto   on         30.0    C9120AXI-E          4     30.0
Gi1/0/37  auto   on         15.4    Camera-Fixed        3     30.0
Gi1/0/38  auto   on         15.4    Camera-Fixed        3     30.0
Gi1/0/39  auto   on         15.4    Camera-Fixed        3     30.0
Gi1/0/40  auto   off        0.0     n/a                 n/a   60.0
Gi1/0/41  auto   off        0.0     n/a                 n/a   30.0

%ILPOWER-5-ILPOWER_POWER_DENY: Interface Gi1/0/40: inline power denied. Reason: insufficient power
%ILPOWER-5-ILPOWER_POWER_DENY: Interface Gi1/0/41: inline power denied. Reason: insufficient power
```

## 11. Troubleshooting Scenarios

**Fault A — Branch half-works after a "WAN cut" on one side only**

- *Break it:* shut only `BR1-R1 Gi0/0` (leave EDGE-R1 Gi0/2 up).
- *Symptoms:* BR1-R1 fails over to the tunnel, but replies from HQ to 10.1.0.0/16 still leave EDGE-R1 on Gi0/2: BR1-PC cannot reach SRV1 or the Internet.
- *Diagnose:* `EDGE-R1# show ip interface brief` — Gi0/2 still up/up; `show ip route 10.1.0.0` — still distance 1 via 10.255.100.2. A static route stays as long as its exit interface is up; it cannot see a failure on the far side (on a real E-Line, a provider fault behind the NID looks exactly like this).
- *Fix:* now `shutdown` EDGE-R1 Gi0/2 to restore service; the lasting fix is tracking (IP SLA) or a routing protocol across both WAN paths (Modules 09/10).

**Fault B — Branch users lose the application, HQ users do not**

- *Break it:* on FW1 move the web class to the wrong policy: `policy-map type inspect PM-OUT-TO-IN` → `no class type inspect CM-BRANCH-WEB`; `policy-map type inspect PM-INSIDE-TO-OUT` → `class type inspect CM-BRANCH-WEB` → `inspect`.
- *Symptoms:* branch telnet to 10.0.100.10 8080 times out; branch ping still works; HQ users unaffected (they do not cross FW1).
- *Diagnose:* `show policy-map type inspect zone-pair ZP-OUT-IN` — no CM-BRANCH-WEB counters, class-default drops rising; `%FW-6-DROP_PKT` with destination port 8080. The rule exists but on the zone-pair for the other direction.
- *Fix:* restore the class under PM-OUT-TO-IN and remove it from PM-INSIDE-TO-OUT. Lesson: a zone-pair is directional, and the direction is set by who opens the session.

**Fault C — The server disappears when the IPS stops**

- *Break it:* on IPS1 `pkill -x suricata`.
- *Symptoms:* nobody reaches 10.0.100.10; `CSW1# show ip arp 10.0.100.10` goes incomplete. SRV1 itself is fine.
- *Diagnose:* `pgrep suricata` returns nothing; with af-packet inline mode the sensor *is* the wire: no process, no forwarding (fail-closed).
- *Fix:* `./IPS1.sh`. Record the design choice: inline sensors need a bypass (fail-open) mechanism or redundancy if availability matters more than inspection.

**Fault D — One AP never comes up (worksheet)**

- *Break it (paper or physical switch):* `interface GigabitEthernet1/0/31` → `power inline auto max 15400`.
- *Symptoms:* the class 4 AP on Gi1/0/31 is denied (`%ILPOWER-5-ILPOWER_POWER_DENY` or "Ieee PD requested power exceeds port max") while the budget still has power left.
- *Diagnose:* `show power inline GigabitEthernet1/0/31 detail` — port maximum 15.4 W, the PD needs 30 W.
- *Fix:* `power inline auto` (default maximum) on that port; reserve caps for ports that must stay low.

## 12. Final Solution

HQ is a three-tier campus: ASW1/ASW2 (Layer 2 access) → DSW1/DSW2 (users' gateways, VLANs end
here) → CSW1 (routed core, no VLANs). FW1 sits at the trust boundary between the campus and
everything reached through EDGE-R1, allowing inside-initiated sessions and only branch TCP 8080 and
ICMP inwards. IPS1 is inline in front of SRV1 and drops `/admin` requests from any source. The branch
is two-tier (BR1-CSW1 collapsed core, BR1-ASW1 access) and reaches HQ over the E-Line, failing over to
GRE across the Internet by floating static routes; its Internet traffic is backhauled to HQ. The
worksheets select Cat 6/6A copper at the edge, OM4 10GBASE-SR in the building, OS2 10GBASE-LR between
buildings and provider single-mode for the E-Line, and keep ASW1's PoE load under 90 % of its budget.
Configs: see section 7.

## 13. Lessons Learned

- Three tiers buy scale and fault isolation: VLANs stay in their block, the core only routes, and new blocks attach to the core with two links instead of to every other block.
- Two tiers are right while one pair of collapsed-core switches has enough ports and the site is one building.
- WAN design is about paths and failure detection: a floating static route only reacts to a local interface going down.
- A firewall belongs where trust changes; an IPS belongs inline in front of what must be protected, including from inside users. IDS only watches.
- Media choice is distance first (copper 100 m, OM4 ≈ 400 m at 10G, SMF kilometres), then loss budget: connectors cost more than short fibre runs.
- Switched links are point-to-point and full duplex; even a "shared" Internet underlay is presented to the router as a point-to-point tunnel.
- PoE budgets are reserved by class: count the class power at the switch, not the device's typical draw.

### References

- Cisco — Zone-Based Policy Firewall (IOS 15M&T): <https://www.cisco.com/c/en/us/td/docs/ios-xml/ios/sec_data_zbf/configuration/15-mt/sec-data-zbf-15-mt-book.html>
- Suricata documentation — IPS with af-packet: <https://docs.suricata.io/en/latest/setting-up-ipsinline-for-linux.html>
- Cisco — Interface and Hardware Components Configuration Guide, PoE (Catalyst 9300): <https://www.cisco.com/c/en/us/support/switches/catalyst-9300-series-switches/products-installation-and-configuration-guides-list.html>
- Cisco — 10GBASE SFP+ Modules data sheet: <https://www.cisco.com/c/en/us/products/collateral/interfaces-modules/transceiver-modules/data_sheet_c78-455693.html>

## 14. Cleanup and Reset

1. **Restore anything you broke:** E-Line interfaces `no shutdown`, FW1 policy classes, `power inline` settings on a physical switch.
2. **Stop the Linux services:** IPS1 `pkill -x suricata; rm -rf /etc/suricata/lab /var/log/suricata/*` and `ip link set eth1 promisc off; ip link set eth2 promisc off`; SRV1 `pkill -f "http.server 8080"; rm -rf /srv/www`.
3. **Reset the Cisco devices:** `write erase`, `delete flash:vlan.dat` on switches, `reload` without saving; `crypto key zeroize rsa` if reused.
4. **Hosts:** VPCS `clear ip` or restart the nodes.
5. **Emulator project:** GNS3 — delete the project or rebuild with `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace`. CML: stop, wipe and delete the lab. Packet Tracer: close without saving.
6. **Keep your worksheets** (tier, design, WAN, placement, endpoint, server, media, PoE): Lab 01-08 gives you tickets that use them as the "documented design".
