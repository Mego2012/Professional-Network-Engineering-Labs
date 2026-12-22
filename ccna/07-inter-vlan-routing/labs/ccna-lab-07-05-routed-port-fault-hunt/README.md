# Lab 07-05 — Routed-Port Fault Hunt Between a Router and Two Multilayer Switches

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-07-05-routed-port-fault-hunt` |
| Track / Module | CCNA — [07 Inter-VLAN Routing](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 and IOSvL2 15.2 (CML reference images; CML-Free uses IOL/IOL-L2), VPCS (free); or Packet Tracer 8.x (free). 5 nodes — fits CML-Free |
| Exam mapping | CCNA 200-301 v2.0 — 2.1.a, 2.4, 3.2.b; CCNA 200-301 v1.1 — 1.1.b, 3.3.b |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Write a **link design sheet** that states, for both ends of every link, whether the interface must be Layer 2 (access/trunk) or Layer 3 (router interface, routed port, SVI).
- **Audit** a running network against that sheet with `show interfaces status`, `show interfaces switchport`, `show ip interface brief` and `show cdp neighbors detail`.
- Diagnose six planted faults that all involve the Layer 2/Layer 3 nature of a physical interface, including two that only appear under load or in a traceroute.
- Use **extended ping** (size sweep with the DF bit) to find an MTU mismatch on a routed link.
- Use a /31 on a routed point-to-point link and explain why it is only safe on a true point-to-point Layer 3 interface.
- Fix the network, prove it end to end and write a short root-cause summary per fault.

## 2. Scenario

A campus has two buildings. Each building has a multilayer switch (DSW1, DSW2) that routes for its own VLAN. Both are
connected to the core router R1 and to each other by **routed links** — the design forbids VLANs that span buildings.
A contractor finished the installation last night and left four tickets in the queue:

| Ticket | Report |
|---|---|
| T1 | "Building B (PC2) cannot reach the data centre 10.0.0.1." |
| T2 | "PC1 in Building A has no network at all — not even its gateway." |
| T3 | "Once B works: copies from Building A to Building B hang on large files, small pings work." |
| T4 | "Traceroutes from Building B to Building A go through the core router — the direct link is unused." |

The contractor also claims "everything is configured as routed ports". The network lead wants that claim checked on
every link, including links that currently work.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | Core/WAN router, Loopback0 = data centre | Cisco IOSv 15.9 | ISR 4331 | 1 |
| DSW1 | Building A multilayer switch | Cisco IOSvL2 15.2 | Catalyst 3650-24PS | 1 |
| DSW2 | Building B multilayer switch | Cisco IOSvL2 15.2 | Catalyst 3650-24PS | 1 |
| PC1, PC2 | Hosts | VPCS (GNS3/EVE-NG) or Alpine Linux (CML) | PC-PT | 2 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSv 15.9 and IOSvL2 15.2 — licensed images included with CML; CML-Free substitutes IOL-XE / IOL-L2. GNS3/EVE-NG need legally obtained images.
- VPCS — free, bundled with GNS3. VPCS `ping` supports `-l <size>` but not the DF bit, so the MTU test (Task 5) is run from the switches with IOS extended ping.
- Free alternative: Packet Tracer 8.x with two 3650s (add a power supply, use `Gi1/0/x` names). Packet Tracer may reject `ip mtu` on a 3650 port; if it does, skip Fault 4 there.
- 5 nodes — fits CML-Free.

## 4. Topology

```mermaid
flowchart TB
    LO["R1 Loopback0 10.0.0.1/32"]
    R1["R1"]
    DSW1["DSW1 — Building A<br/>Vlan10 10.0.10.1"]
    DSW2["DSW2 — Building B<br/>Vlan20 10.0.20.1"]
    PC1["PC1 10.0.10.10/24"]
    PC2["PC2 10.0.20.10/24"]
    LO --- R1
    R1 -- "Gi0/0 .1 — Gi0/0 .2<br/>10.255.5.0/30 (L3 — L3)" --- DSW1
    R1 -- "Gi0/1 .5 — Gi0/0 .6<br/>10.255.5.4/30 (L3 — L3)" --- DSW2
    DSW1 -- "Gi0/1 .8 — Gi0/1 .9<br/>10.255.5.8/31 (L3 — L3)" --- DSW2
    DSW1 -- "Gi0/2 L2 access VLAN 10" --- PC1
    DSW2 -- "Gi0/2 L2 access VLAN 20" --- PC2
```

## 5. IP Addressing Table

| Device | Interface | Required type | IPv4 address | Description |
|---|---|---|---|---|
| R1 | Gi0/0 | Router physical (L3) | 10.255.5.1/30 | To DSW1 |
| R1 | Gi0/1 | Router physical (L3), **no subinterface** | 10.255.5.5/30 | To DSW2 |
| R1 | Loopback0 | Virtual | 10.0.0.1/32 | Data centre |
| DSW1 | Gi0/0 | Routed port | 10.255.5.2/30 | To R1 |
| DSW1 | Gi0/1 | Routed port | 10.255.5.8/31 | To DSW2 |
| DSW1 | Gi0/2 | L2 access, VLAN 10 | — | PC1 |
| DSW1 | Vlan10 | SVI | 10.0.10.1/24 | Gateway Building A |
| DSW2 | Gi0/0 | Routed port | 10.255.5.6/30 | To R1 |
| DSW2 | Gi0/1 | Routed port | 10.255.5.9/31 | To DSW1 |
| DSW2 | Gi0/2 | L2 access, VLAN 20 | — | PC2 |
| DSW2 | Vlan20 | SVI | 10.0.20.1/24 | Gateway Building B |
| PC1 | eth0 | Host | 10.0.10.10/24, gw 10.0.10.1 | Building A |
| PC2 | eth0 | Host | 10.0.20.10/24, gw 10.0.20.1 | Building B |

Static routing design: R1 reaches 10.0.10.0/24 via 10.255.5.2 and 10.0.20.0/24 via 10.255.5.6. Each DSW has a default
route to R1 and a **network route to the other building over the direct /31** (DSW1 → 10.255.5.9, DSW2 → 10.255.5.8).
All links use the default IP MTU of 1500 bytes.

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports |
|---|---|---|---|---|
| 10 | USERS-A | 10.0.10.0/24 | DSW1 Vlan10 | DSW1 Gi0/2 |
| 20 | USERS-B | 10.0.20.0/24 | DSW2 Vlan20 | DSW2 Gi0/2 |

No VLAN is allowed on any inter-device link: all three links are routed. Any VLAN other than 10 and 20 found during the
audit is a finding.

## 7. Configuration Files

| Device | Starting point (broken) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| DSW1 | [configs/initial/DSW1.cfg](configs/initial/DSW1.cfg) | [configs/final/DSW1.cfg](configs/final/DSW1.cfg) |
| DSW2 | [configs/initial/DSW2.cfg](configs/initial/DSW2.cfg) | [configs/final/DSW2.cfg](configs/final/DSW2.cfg) |

Do not read the initial files before the hunt — load them and diagnose from the CLI. Machine-readable topology:
[lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Load the broken network.** Build the topology, paste each `configs/initial/*.cfg` into a factory-default
device, and configure the hosts (`PC1> ip 10.0.10.10/24 10.0.10.1`, `PC2> ip 10.0.20.10/24 10.0.20.1`). Reproduce T1
and T2 with `ping 10.0.0.1` from both PCs.

**Task 2 — Write the link design sheet.** Before touching the CLI again, complete this table from sections 4–5 (it is
your audit baseline):

| Link | End A: device/interface/type | End B: device/interface/type | Expected VLAN | Subnet |
|---|---|---|---|---|
| L1 | R1 Gi0/0 router L3 | DSW1 Gi0/0 routed port | none | 10.255.5.0/30 |
| L2 | R1 Gi0/1 router L3 (untagged) | DSW2 Gi0/0 routed port | none | 10.255.5.4/30 |
| L3 | DSW1 Gi0/1 routed port | DSW2 Gi0/1 routed port | none | 10.255.5.8/31 |
| L4 | DSW1 Gi0/2 L2 access | PC1 | 10 | 10.0.10.0/24 |
| L5 | DSW2 Gi0/2 L2 access | PC2 | 20 | 10.0.20.0/24 |

**Task 3 — Layer 2/Layer 3 audit of every switch port.** On DSW1 and DSW2 run:

```text
show interfaces status
show interfaces GigabitEthernet0/0 switchport
show interfaces GigabitEthernet0/1 switchport
show interfaces GigabitEthernet0/2 switchport
show vlan brief
show spanning-tree summary
```

Compare the **Vlan** column of `show interfaces status` with the sheet: a routed port shows `routed`, an access port
its VLAN number. Mark every mismatch, even on links that pass traffic. A switch that has a routed design should show
spanning tree only for the host VLAN.

**Task 4 — Layer 3 audit of every interface.** On all three devices:

```text
show ip interface brief
show ip route connected
show cdp neighbors detail
show arp
```

On R1 also `show interfaces GigabitEthernet0/1.20` if it exists, and `show running-config interface GigabitEthernet0/1`.
Every link subnet must appear as a connected route on **both** ends, on a physical interface (not an SVI, not a
subinterface). CDP tells you which neighbour interface you are facing even when IP is broken.

**Task 5 — MTU test on the routed links with extended ping.** After T1/T2 are fixed, on DSW2 run an extended ping
towards PC1 with a size sweep and the DF bit set:

```text
DSW2# ping
Protocol [ip]:
Target IP address: 10.0.10.10
Repeat count [5]: 1
Datagram size [100]:
Timeout in seconds [2]:
Extended commands [n]: y
Source address or interface: Vlan20
Type of service [0]:
Set DF bit in IP header? [no]: yes
Validate reply data? [no]:
Data pattern [0x0000ABCD]:
Loose, Strict, Record, Timestamp, Verbose[none]:
Sweep range of sizes [n]: y
Sweep min size [36]: 1300
Sweep max size [18024]: 1500
Sweep interval [1]: 50
```

Repeat on DSW1 towards PC2 (`ping 10.0.20.10 size 1500 df-bit source Vlan10` is the one-line form). Record the
largest size that succeeds in each direction; a direction-dependent result points at the egress interface of the
sending side. Then check `show ip interface GigabitEthernet0/1 | include MTU` on both switches.

**Task 6 — Path audit with traceroute.** From PC2 `trace 10.0.10.10` and from PC1 `trace 10.0.20.10`. With the
design in section 5 both traces have exactly two router hops: the local gateway and the other building's switch via
the /31. On DSW2 run `show ip route 10.0.10.10` and `show ip route static` and explain which route is used and why.

**Task 7 — Fix the faults in a safe order.** Fix physical/Layer 2 mismatches first (they change the interface
configuration), then Layer 3 addressing, then routing, then MTU. For each change re-run the check that found the
fault. Remember that `no switchport` / `switchport` reset the interface configuration — note the old commands first.

**Task 8 — Final proof and root-cause summary.** Run the verification table in section 9, save the configs
(`copy running-config startup-config`) and write one line per fault: symptom → evidence → root cause → fix.

## 9. Verification

| # | Command | Device | Expected after the fix | Proves |
|---|---|---|---|---|
| 1 | `show interfaces status` | DSW1, DSW2 | Gi0/0 and Gi0/1 `routed`; Gi0/2 `10` (DSW1) / `20` (DSW2) | Port types match the design sheet |
| 2 | `show interfaces Gi0/1 switchport` | DSW2 | `Switchport: Disabled` | L3 link is routed on both ends (no SVI workaround) |
| 3 | `show vlan brief` | DSW2 | No VLAN 900; Gi0/2 in VLAN 20 | Leftover transit VLAN removed |
| 4 | `show ip interface brief` | R1 | Gi0/1 10.255.5.5 up/up; no Gi0/1.20 | Router uses the physical L3 interface |
| 5 | `show ip route connected` | all | 10.255.5.0/30, 10.255.5.4/30 and 10.255.5.8/31 each on a GigabitEthernet interface | Every link is a routed physical link |
| 6 | `ping 10.0.20.10 size 1500 df-bit source Vlan10` | DSW1 | `!!!!!` | MTU 1500 end to end A → B |
| 7 | `ping 10.0.10.10 size 1500 df-bit source Vlan20` | DSW2 | `!!!!!` | MTU 1500 end to end B → A |
| 8 | `show ip route static` | DSW2 | `S 10.0.10.0/24 [1/0] via 10.255.5.8`, `S* 0.0.0.0/0 [1/0] via 10.255.5.5` | Network route uses the direct link |
| 9 | PC2 `trace 10.0.10.10` | PC2 | 10.0.20.1 → 10.255.5.8 → PC1 | T4 closed |
| 10 | PC1 and PC2 `ping 10.0.0.1` | PCs | Replies | T1 and T2 closed |

## 10. Expected Output

Representative output (counters, timers and MAC addresses will differ).

During the hunt — DSW2 with the planted faults:

```text
DSW2# show interfaces status
Port      Name               Status       Vlan       Duplex  Speed Type
Gi0/0     L3 link to R1 Gi0/ connected    1          a-full   auto RJ45
Gi0/1     link to DSW1 Gi0/1 connected    900        a-full   auto RJ45
Gi0/2     L2 access port PC2 connected    20         a-full   auto RJ45
Gi0/3     UNUSED             disabled     1          a-full   auto RJ45

DSW2# show ip route static | include 10.0.10
DSW2#
```

During the hunt — DSW1 MTU test before Fault 4 is fixed:

```text
DSW1# ping 10.0.20.10 size 1500 df-bit source Vlan10
Type escape sequence to abort.
Sending 5, 1500-byte ICMP Echos to 10.0.20.10, timeout is 2 seconds:
Packet sent with a source address of 10.0.10.1
Packet sent with the DF bit set
M.M.M
Success rate is 0 percent (0/5)

DSW1# show ip interface GigabitEthernet0/1 | include MTU
  MTU is 1400 bytes
```

After the fixes:

```text
DSW2# show ip route static | begin Gateway
Gateway of last resort is 10.255.5.5 to network 0.0.0.0

S*    0.0.0.0/0 [1/0] via 10.255.5.5
      10.0.0.0/8 is variably subnetted, 6 subnets, 4 masks
S        10.0.10.0/24 [1/0] via 10.255.5.8

PC2> trace 10.0.10.10
trace to 10.0.10.10, 8 hops max, press Ctrl+C to stop
 1   10.0.20.1    1.512 ms  1.123 ms  1.098 ms
 2   10.255.5.8   2.204 ms  2.087 ms  2.011 ms
 3   *10.0.10.10  3.118 ms (ICMP type:3, code:3, Destination port unreachable)
```

## 11. Troubleshooting Scenarios

The six faults are already planted by the initial configurations. Hidden answers:

<details>
<summary>Fault 1 — DSW2 uplink to R1 is still a switchport (T1)</summary>

- *Symptoms:* PC2 cannot reach 10.0.0.1; DSW2 has no default route installed; CDP on DSW2 shows R1 on Gi0/0.
- *Diagnose:* `show interfaces status` → Gi0/0 Vlan `1`; `show interfaces Gi0/0 switchport` → `Switchport: Enabled`; `show ip interface brief` → Gi0/0 `unassigned`; `show ip route static` → no `S*` (next hop 10.255.5.5 not resolvable).
- *Root cause:* the port was never converted with `no switchport`, so `ip address` was rejected when the contractor pasted the config.
- *Fix:* `interface Gi0/0`, `no switchport`, `ip address 10.255.5.6 255.255.255.252`, `no shutdown`.
</details>

<details>
<summary>Fault 2 — R1 faces a routed port with an 802.1Q subinterface (T1, second layer)</summary>

- *Symptoms:* after Fault 1 is fixed, R1 and DSW2 still cannot ping each other; both links show up/up and CDP works (CDP is untagged).
- *Diagnose:* R1 `show ip interface brief` → Gi0/1 `unassigned`, Gi0/1.20 10.255.5.5; `show interfaces Gi0/1.20` → `Encapsulation 802.1Q Virtual LAN, Vlan ID 20`; DSW2 `show arp` → `10.255.5.5 ... Incomplete`.
- *Root cause:* R1 sends tagged frames (VLAN 20) and only accepts tagged frames on the subinterface; a routed port sends and expects untagged frames.
- *Fix:* `no interface GigabitEthernet0/1.20`, then on Gi0/1 `ip address 10.255.5.5 255.255.255.252`.
</details>

<details>
<summary>Fault 3 — PC1's port converted to a routed port (T2)</summary>

- *Symptoms:* PC1 cannot ping 10.0.10.1; DSW1 `show ip interface brief` shows Vlan10 `up/down`.
- *Diagnose:* `show interfaces status` → Gi0/2 `routed`; `show vlan brief` → VLAN 10 has no ports, so SVI autostate keeps Vlan10 down.
- *Root cause:* `no switchport` on a host-facing port: a routed port belongs to no VLAN.
- *Fix:* `switchport`, `switchport mode access`, `switchport access vlan 10`, `switchport nonegotiate`, `spanning-tree portfast`.
</details>

<details>
<summary>Fault 4 — IP MTU 1400 on DSW1's routed link (T3)</summary>

- *Symptoms:* small pings between buildings work; `ping 10.0.20.10 size 1500 df-bit` from DSW1 returns `M.M.M`. From DSW2 towards A the request passes; whether the 1500-byte reply returns depends on whether the host sets DF on its reply (if it does not, DSW1 fragments it).
- *Diagnose:* the sweep in Task 5 succeeds up to 1400 bytes from DSW1 only; `show ip interface Gi0/1 | include MTU` → 1400 on DSW1, 1500 on DSW2.
- *Root cause:* `ip mtu 1400` on DSW1 Gi0/1 — the router side of a PMTUD black hole when ICMP "fragmentation needed" is filtered somewhere on the path.
- *Fix:* `interface Gi0/1`, `no ip mtu`. Both ends of a routed link must agree on IP MTU (OSPF would refuse the adjacency at ExStart with a mismatch).
</details>

<details>
<summary>Fault 5 — Network route with an off-link next hop (T4)</summary>

- *Symptoms:* PC2 → PC1 traceroute shows 10.255.5.5 (R1) as hop 2; traffic works but takes the long path.
- *Diagnose:* DSW2 `show running-config | include ip route` → `ip route 10.0.10.0 255.255.255.0 10.255.5.10`; `show ip route 10.0.10.10` → matched by the default route (or by a recursive route via 10.255.5.5); 10.255.5.10 is not inside 10.255.5.8/31.
- *Root cause:* a /31 has only two addresses (.8 and .9); the contractor used the "/30 habit" of the next address.
- *Fix:* `no ip route 10.0.10.0 255.255.255.0 10.255.5.10`, `ip route 10.0.10.0 255.255.255.0 10.255.5.8`.
</details>

<details>
<summary>Fault 6 — SVI workaround on the DSW1–DSW2 link (latent, found only by the audit)</summary>

- *Symptoms:* none for users — DSW1 (routed /31) and DSW2 (SVI Vlan900 /31) exchange packets.
- *Diagnose:* DSW2 `show interfaces status` → Gi0/1 Vlan `900`; `show interfaces Gi0/1 switchport` → `Switchport: Enabled`; `show spanning-tree vlan 900` → Gi0/1 designated forwarding; `show ip route connected` → 10.255.5.8/31 on `Vlan900`, not on Gi0/1.
- *Root cause:* the contractor could not get `ip address` accepted on Gi0/1 and built an SVI instead. The link now has a spanning-tree instance, a VLAN that could be extended by mistake, and its state depends on SVI autostate rather than the physical link.
- *Fix:* `no interface Vlan900`, `no vlan 900`, then `interface Gi0/1`, `no switchport`, `ip address 10.255.5.9 255.255.255.254`, `no shutdown`.
</details>

## 12. Final Solution

All three inter-device links are Layer 3 on both ends: R1 uses its physical interfaces (no subinterface), DSW1 and
DSW2 use routed ports (`no switchport`), the DSW1–DSW2 link uses a /31, and only the host ports remain Layer 2 access
ports behind SVIs. Each DSW has a default route to R1 and a network route to the other building via the /31; all
links run IP MTU 1500. Final configurations: [R1.cfg](configs/final/R1.cfg), [DSW1.cfg](configs/final/DSW1.cfg),
[DSW2.cfg](configs/final/DSW2.cfg).

## 13. Lessons Learned

- "It pings" is not an audit. Fault 6 passed traffic for months in real networks like this; only comparing `show interfaces status` with a design sheet finds it.
- A routed port and a router interface both send **untagged** frames. A dot1Q subinterface on the router side, or a trunk/access port on the switch side, breaks the link even though CDP — which is untagged — still shows the neighbour.
- Converting Layer 2 ↔ Layer 3 erases the interface configuration; when a port "loses" its settings, check whether somebody toggled `switchport`.
- /31 is ideal for routed point-to-point links (RFC 3021) but leaves no room for the "/30 next address" habit.
- Use extended ping with DF and a size sweep to test MTU across routed links; a one-directional failure points to the sender's egress interface.

## 14. Cleanup and Reset

1. To repeat the hunt: `write erase` and `delete flash:vlan.dat` on DSW1/DSW2, `write erase` on R1, `reload` without saving, then paste `configs/initial/*.cfg` again.
2. To keep the fixed network for Module 08, save the final state (`copy running-config startup-config`) and keep the configs from `configs/final`.
3. VPCS: `clear ip`, or close the console.
4. GNS3: stop and delete the project, or rebuild clean with `python3 tools/gns3_lab.py build ccna/07-inter-vlan-routing/labs/ccna-lab-07-05-routed-port-fault-hunt --replace`. CML: Stop → Wipe → Delete the lab.
