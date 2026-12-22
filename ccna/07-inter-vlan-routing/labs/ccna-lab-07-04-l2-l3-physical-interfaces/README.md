# Lab 07-04 — Layer 2 and Layer 3 Physical Interfaces on a Multilayer Switch and a Router

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-07-04-l2-l3-physical-interfaces` |
| Track / Module | CCNA — [07 Inter-VLAN Routing](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 60 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 and IOSvL2 15.2 (CML reference images; CML-Free uses IOL/IOL-L2), VPCS (free); or Packet Tracer 8.x (free). 5 nodes — fits CML-Free |
| Exam mapping | CCNA 200-301 v2.0 — 2.1.a, 2.1.d; CCNA 200-301 v1.1 — 1.1.b |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Identify, on a factory-default multilayer switch, that every physical port starts as a **Layer 2 switchport**, and that a router's Ethernet interfaces start as **Layer 3** interfaces.
- Convert a switch port into a **routed port** with `no switchport`, address it, and prove the change with `show interfaces switchport`, `show interfaces status` and `show ip interface brief`.
- Configure the two Layer 2 port types on the same switch — an **access port** and an **802.1Q trunk** — and the SVIs that route for them.
- Prove the behavioural differences: a routed port has no VLAN, takes no part in spanning tree and learns no MAC addresses; a switchport does all three.
- Observe that changing an interface between Layer 2 and Layer 3 **resets its configuration**.

## 2. Scenario

A branch is replacing a Layer 2 distribution switch with a Catalyst multilayer switch (DSW1). The WAN router (R1)
must connect to DSW1 over a point-to-point **routed** link, so that no VLAN, spanning tree or broadcast domain
stretches to the router. Towards the access layer DSW1 keeps **Layer 2**: a trunk to ASW1 and one access port for a
desk in the comms room. Before cut-over, the network lead wants a junior engineer to show — with command output, not
opinions — which port is which type and why.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | Upstream router, Loopback0 = data centre | Cisco IOSv 15.9 | ISR 4331 | 1 |
| DSW1 | Multilayer distribution switch | Cisco IOSvL2 15.2 | Catalyst 3650-24PS | 1 |
| ASW1 | Layer 2 access switch | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 1 |
| PC1, PC2 | Hosts in VLAN 10 | VPCS (GNS3/EVE-NG) or Alpine Linux (CML) | PC-PT | 2 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSv 15.9 and IOSvL2 15.2 — licensed Cisco images, included with CML; CML-Free substitutes IOL-XE / IOL-L2 (`tools/cml_lab.py --profile free` renames the interfaces). GNS3/EVE-NG need legally obtained images.
- VPCS — free, bundled with GNS3.
- Free alternative: Packet Tracer 8.x. On the 3650 add the power supply in the Physical tab, use `Gi1/0/1`–`Gi1/0/3` instead of `Gi0/0`–`Gi0/2`, and omit `switchport trunk encapsulation dot1q` (the 3650 only supports 802.1Q).
- 5 nodes — fits CML-Free.

## 4. Topology

```mermaid
flowchart TB
    LO["R1 Loopback0<br/>10.0.0.1/32"]
    R1["R1 (router)<br/>all ports Layer 3"]
    DSW1["DSW1 (multilayer switch)<br/>ip routing, SVI Vlan10 .1, Vlan99 .1"]
    ASW1["ASW1 (Layer 2 switch)<br/>Vlan99 10.0.99.11"]
    PC1["PC1 10.0.10.21/24"]
    PC2["PC2 10.0.10.22/24"]
    LO --- R1
    R1 -- "Gi0/0 .1 — Gi0/0 .2<br/>L3 routed link 10.255.4.0/30" --- DSW1
    DSW1 == "Gi0/1 — Gi0/0<br/>L2 trunk native 999, allowed 10,99" === ASW1
    DSW1 -- "Gi0/2 L2 access VLAN 10" --- PC2
    ASW1 -- "Gi0/1 L2 access VLAN 10" --- PC1
```

## 5. IP Addressing Table

| Device | Interface | Type | IPv4 address | Default gateway | Description |
|---|---|---|---|---|---|
| R1 | Gi0/0 | Router physical (L3) | 10.255.4.1/30 | — | Link to DSW1 |
| R1 | Loopback0 | Virtual (L3) | 10.0.0.1/32 | — | Data-centre stand-in |
| DSW1 | Gi0/0 | Routed port (L3) | 10.255.4.2/30 | — | Link to R1 |
| DSW1 | Vlan10 | SVI | 10.0.10.1/24 | — | USERS gateway |
| DSW1 | Vlan99 | SVI | 10.0.99.1/24 | — | MGMT gateway |
| DSW1 | Gi0/1 | Trunk (L2) | — | — | To ASW1 |
| DSW1 | Gi0/2 | Access (L2) | — | — | PC2 |
| ASW1 | Vlan99 | Management SVI | 10.0.99.11/24 | 10.0.99.1 | Management only |
| PC1 | eth0 | Host | 10.0.10.21/24 | 10.0.10.1 | On ASW1 Gi0/1 |
| PC2 | eth0 | Host | 10.0.10.22/24 | 10.0.10.1 | On DSW1 Gi0/2 |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 (DSW1 Vlan10) | DSW1 Gi0/2, ASW1 Gi0/1; tagged on the trunk |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 (DSW1 Vlan99) | SVIs only; tagged on the trunk |
| 999 | NATIVE-UNUSED | — | — | Native VLAN of the trunk, carries no user traffic |
| — | none | 10.255.4.0/30 | — | DSW1 Gi0/0 is a routed port and belongs to **no** VLAN |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| DSW1 | [configs/final/DSW1.cfg](configs/final/DSW1.cfg) |
| ASW1 | [configs/final/ASW1.cfg](configs/final/ASW1.cfg) |

Starting point: factory-default devices (no `configs/initial`). Machine-readable topology: [lab.yaml](lab.yaml).
Build it in GNS3 with `python3 tools/gns3_lab.py build ccna/07-inter-vlan-routing/labs/ccna-lab-07-04-l2-l3-physical-interfaces`.

## 8. Implementation Steps

**Task 1 — Record the factory state of both device types.** Cable the topology, power on and, before configuring
anything, run on DSW1:

```text
show interfaces status
show interfaces GigabitEthernet0/0 switchport
show ip interface brief
```

Every port shows `Vlan 1` in `show interfaces status`, `Switchport: Enabled` and `Administrative Mode: dynamic auto`
(IOSvL2 default; a 2960/3650 may show `dynamic auto` or `dynamic desirable` depending on model). `show ip interface
brief` lists the physical ports, but they cannot hold an address yet. On R1 run `show ip interface brief`: the router
ports are already Layer 3 interfaces (`unassigned`, administratively down) and accept an IP address immediately.
Record both results in a two-column table: *Switch port default* / *Router port default*.

**Task 2 — Try to address a switchport (expected failure).**

```text
DSW1(config)# interface GigabitEthernet0/0
DSW1(config-if)# ip address 10.255.4.2 255.255.255.252
```

IOS rejects the command with `% IP addresses may not be configured on L2 links.` A switchport forwards frames inside a
VLAN; only an SVI or a routed port can own an IP address.

**Task 3 — Convert Gi0/0 to a routed port and enable routing.**

```text
DSW1(config)# ip routing
DSW1(config)# interface GigabitEthernet0/0
DSW1(config-if)# description L3 routed port to R1 Gi0/0
DSW1(config-if)# no switchport
DSW1(config-if)# ip address 10.255.4.2 255.255.255.252
DSW1(config-if)# no shutdown
DSW1(config-if)# exit
DSW1(config)# ip route 0.0.0.0 0.0.0.0 10.255.4.1
```

`no switchport` removes the port from the Layer 2 forwarding plane: the port leaves VLAN 1, leaves spanning tree and
becomes an interface of the routing engine, exactly like a router port. `ip routing` is required on IOSvL2/Catalyst
for the switch to forward packets between its Layer 3 interfaces (without it the switch behaves as a host).

**Task 4 — Configure R1's Layer 3 physical interface.** Apply [R1.cfg](configs/final/R1.cfg): Gi0/0 10.255.4.1/30,
Loopback0 10.0.0.1/32 and the two return routes for 10.0.10.0/24 and 10.0.99.0/24 via 10.255.4.2. Note that no
`no switchport` is needed or accepted on the IOSv router — its Ethernet ports have no Layer 2 mode. (Routers with a
switch module, such as an ISR with an EHWIC/NIM switch, are the exception: those module ports are switchports.)

**Task 5 — Build the Layer 2 side: VLANs, trunk, access port and SVIs.** On DSW1:

```text
vlan 10
 name USERS
vlan 99
 name MGMT
vlan 999
 name NATIVE-UNUSED
interface GigabitEthernet0/1
 switchport trunk encapsulation dot1q
 switchport mode trunk
 switchport trunk native vlan 999
 switchport trunk allowed vlan 10,99
 switchport nonegotiate
interface GigabitEthernet0/2
 switchport mode access
 switchport access vlan 10
 switchport nonegotiate
 spanning-tree portfast
interface Vlan10
 ip address 10.0.10.1 255.255.255.0
 no shutdown
interface Vlan99
 ip address 10.0.99.1 255.255.255.0
 no shutdown
```

Apply [ASW1.cfg](configs/final/ASW1.cfg) on ASW1 (trunk Gi0/0, access Gi0/1, management SVI Vlan99 with
`ip default-gateway 10.0.99.1`). Configure the hosts: `PC1> ip 10.0.10.21/24 10.0.10.1`, `PC2> ip 10.0.10.22/24 10.0.10.1`.

**Task 6 — Compare the interface types side by side.** On DSW1 fill in this worksheet from command output:

| Check | Gi0/0 (routed) | Gi0/1 (trunk) | Gi0/2 (access) | Vlan10 (SVI) |
|---|---|---|---|---|
| `show interfaces status` → Vlan column | | | | n/a |
| `show interfaces <if> switchport` → Switchport | | | | n/a |
| `show ip interface brief` → IP address | | | | |
| `show spanning-tree interface <if>` | | | | n/a |
| `show mac address-table interface <if>` (after the pings in Task 7) | | | | n/a |

Expected values are in section 10. The key observation: only Gi0/0 has an IP address *and* is a physical port; it has
no VLAN, no spanning-tree instance and no MAC entries.

**Task 7 — Test the data path.** From PC1 and PC2 ping the gateway 10.0.10.1, then R1's loopback 10.0.0.1, then
`trace 10.0.0.1` from PC1. From R1 ping ASW1's management address: `ping 10.0.99.11 source Loopback0`.

**Task 8 — Show that switching modes resets the interface.** On DSW1 enter `interface GigabitEthernet0/0`, then
`switchport`, then `do show running-config interface GigabitEthernet0/0`. The IP address and the routed-port settings
are gone, R1 loses its neighbour (ping 10.255.4.2 fails) and Gi0/0 is again an access port in VLAN 1. Restore it with
`no switchport`, `ip address 10.255.4.2 255.255.255.252` and `no shutdown`, and re-test Task 7. Lesson: plan
Layer 2 ↔ Layer 3 conversions as changes with a back-out — the conversion is not a toggle that keeps your settings.

## 9. Verification

| # | Command | Device | Expected | Proves |
|---|---|---|---|---|
| 1 | `show interfaces GigabitEthernet0/0 switchport` | DSW1 | `Switchport: Disabled` | Gi0/0 is a routed (L3) physical interface |
| 2 | `show interfaces GigabitEthernet0/2 switchport` | DSW1 | `Switchport: Enabled`, `Operational Mode: static access`, `Access Mode VLAN: 10 (USERS)` | Gi0/2 is an L2 access port |
| 3 | `show interfaces trunk` | DSW1, ASW1 | Gi0/1 (DSW1) / Gi0/0 (ASW1) `on 802.1q trunking 999`, VLANs 10,99 forwarding | L2 trunk |
| 4 | `show interfaces status` | DSW1 | Gi0/0 Vlan column `routed`, Gi0/1 `trunk`, Gi0/2 `10` | One-line view of each port type |
| 5 | `show ip interface brief \| exclude unassigned` | DSW1 | Gi0/0 10.255.4.2, Vlan10 10.0.10.1, Vlan99 10.0.99.1 all up/up | L3 interfaces: one physical, two virtual |
| 6 | `show spanning-tree interface GigabitEthernet0/0` | DSW1 | `no spanning tree info available for GigabitEthernet0/0` | Routed ports do not run STP |
| 7 | `show ip route connected` | DSW1 | `C 10.255.4.0/30 ... GigabitEthernet0/0`, `C 10.0.10.0/24 ... Vlan10`, `C 10.0.99.0/24 ... Vlan99` | Each L3 interface creates a connected route |
| 8 | `show cdp neighbors` | DSW1 | R1 on Gi0/0, ASW1 on Gi0/1 | CDP runs on both L2 and L3 ports |
| 9 | PC1 `ping 10.0.0.1`, `trace 10.0.0.1` | PC1 | Replies; hops 10.0.10.1 → 10.255.4.1 | Path L2 access → trunk → SVI → routed port → router |
| 10 | R1 `ping 10.0.99.11 source Loopback0` | R1 | `!!!!!` | Management SVI of a pure L2 switch reachable through DSW1 |

## 10. Expected Output

Representative output (timers, counters and MAC addresses will differ):

```text
DSW1# show interfaces status

Port      Name               Status       Vlan       Duplex  Speed Type
Gi0/0     L3 routed port to  connected    routed     a-full   auto RJ45
Gi0/1     L2 trunk to ASW1 G connected    trunk      a-full   auto RJ45
Gi0/2     L2 access port PC2 connected    10         a-full   auto RJ45
Gi0/3     UNUSED             disabled     1          a-full   auto RJ45
```

```text
DSW1# show interfaces GigabitEthernet0/0 switchport
Name: Gi0/0
Switchport: Disabled

DSW1# show spanning-tree interface GigabitEthernet0/0
no spanning tree info available for GigabitEthernet0/0
```

```text
DSW1# show ip interface brief | exclude unassigned
Interface              IP-Address      OK? Method Status                Protocol
GigabitEthernet0/0     10.255.4.2      YES manual up                    up
Vlan10                 10.0.10.1       YES manual up                    up
Vlan99                 10.0.99.1       YES manual up                    up
```

Completed Task 6 worksheet:

| Check | Gi0/0 (routed) | Gi0/1 (trunk) | Gi0/2 (access) | Vlan10 (SVI) |
|---|---|---|---|---|
| Vlan column | `routed` | `trunk` | `10` | n/a |
| Switchport | Disabled | Enabled (trunk) | Enabled (static access) | n/a |
| IP address | 10.255.4.2 | none | none | 10.0.10.1 |
| Spanning tree | no STP info | VLAN0010/0099/0999 designated FWD | VLAN0010 designated FWD, `P2p Edge` | n/a |
| MAC entries | none | PC1's MAC in VLAN 10, ASW1's in VLAN 99 | PC2's MAC in VLAN 10 | n/a |

```text
PC1> trace 10.0.0.1
trace to 10.0.0.1, 8 hops max, press Ctrl+C to stop
 1   10.0.10.1   1.811 ms  1.204 ms  1.137 ms
 2   *10.255.4.1   2.406 ms (ICMP type:3, code:3, Destination port unreachable)
```

## 11. Troubleshooting Scenarios

**Fault A — Uplink left as a switchport**

- *Break it:* on DSW1 `default interface GigabitEthernet0/0`.
- *Symptoms:* R1 `ping 10.255.4.2` fails; PCs reach 10.0.10.1 but nothing beyond. The link is up/up and CDP still shows R1.
- *Diagnose:* `show interfaces GigabitEthernet0/0 switchport` → `Switchport: Enabled`; `show ip interface brief` → Gi0/0 `unassigned`; `show ip route` → no `C 10.255.4.0/30` and the default route is not installed (next hop unreachable).
- *Root cause:* the port is back in VLAN 1 as a Layer 2 port; the routing engine has no interface in 10.255.4.0/30.
- *Fix:* `no switchport`, `ip address 10.255.4.2 255.255.255.252`, `no shutdown`.

**Fault B — Routed port configured but `ip routing` missing**

- *Break it:* DSW1 `no ip routing` (note: IOS also removes the static routes; re-add them after the fix).
- *Symptoms:* PC1 pings 10.0.10.1 but not 10.255.4.1 or 10.0.0.1; DSW1 itself pings R1 directly.
- *Diagnose:* `show ip route` → `Default gateway is not set` and a host-style output instead of a routing table.
- *Root cause:* the routed port and SVIs exist, but the switch does not forward IP packets between them.
- *Fix:* `ip routing`, then `ip route 0.0.0.0 0.0.0.0 10.255.4.1`.

**Fault C — Access host on a port that was converted to Layer 3**

- *Break it:* on DSW1 `interface GigabitEthernet0/2`, `no switchport`.
- *Symptoms:* PC2 cannot ping its gateway 10.0.10.1; PC1 still can.
- *Diagnose:* `show interfaces status` → Gi0/2 `routed`; `show vlan brief` → Gi0/2 no longer listed in VLAN 10; `show mac address-table interface Gi0/2` empty.
- *Root cause:* a routed port is not a member of any VLAN, so PC2's frames never reach the VLAN 10 SVI.
- *Fix:* `switchport`, `switchport mode access`, `switchport access vlan 10`, `switchport nonegotiate`, `spanning-tree portfast` (the conversion erased them).

## 12. Final Solution

DSW1 has three physical interface types: Gi0/0 is a **routed port** (`no switchport`, 10.255.4.2/30) facing R1, Gi0/1
is a **Layer 2 trunk** and Gi0/2 a **Layer 2 access port**; SVIs Vlan10 and Vlan99 route for the VLANs and
`ip routing` plus a default route via R1 tie them together. R1 uses its native Layer 3 interface Gi0/0 and two return
routes. ASW1 is pure Layer 2 with only a management SVI. Final configurations:
[R1.cfg](configs/final/R1.cfg), [DSW1.cfg](configs/final/DSW1.cfg), [ASW1.cfg](configs/final/ASW1.cfg).

## 13. Lessons Learned

- On Catalyst switches every physical port is Layer 2 until you say `no switchport`; on routers every Ethernet port is Layer 3 (unless it sits on a switch module).
- A routed port is the right choice for switch-to-router and switch-to-switch links that should not carry VLANs: no STP, no shared broadcast domain, faster convergence driven by the routing protocol.
- An SVI is a virtual Layer 3 interface for a whole VLAN; a routed port is a physical Layer 3 interface for one link. Use the first for hosts, the second for point-to-point infrastructure links.
- `show interfaces status` (Vlan column `routed`) and `show interfaces <if> switchport` (`Switchport: Disabled`) are the quickest proofs of the port type.
- Switching between Layer 2 and Layer 3 resets the interface's configuration — save the old config before converting.

## 14. Cleanup and Reset

1. To reuse DSW1 as a plain Layer 2 switch: `default interface GigabitEthernet0/0`, `no interface Vlan10`, `no interface Vlan99`, `no ip route 0.0.0.0 0.0.0.0 10.255.4.1`, `no ip routing`.
2. On R1: `no ip route 10.0.10.0 255.255.255.0 10.255.4.2`, `no ip route 10.0.99.0 255.255.255.0 10.255.4.2`, `default interface GigabitEthernet0/0`, `no interface Loopback0`.
3. Full reset: on every device `write erase`; on the switches also `delete flash:vlan.dat`; then `reload` without saving. VPCS: `clear ip`.
4. GNS3: stop the nodes and delete the project, or rebuild clean with `python3 tools/gns3_lab.py build ccna/07-inter-vlan-routing/labs/ccna-lab-07-04-l2-l3-physical-interfaces --replace`. CML: Stop → Wipe → Delete the lab.
