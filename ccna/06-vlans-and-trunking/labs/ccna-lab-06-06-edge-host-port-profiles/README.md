# Lab 06-06 — Edge-Host Port Profiles for an IP Phone, a Virtualization Host and a Network Appliance

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-06-06-edge-host-port-profiles` |
| Track / Module | CCNA — [06 VLANs and Trunking](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 90 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | Cisco IOSvL2 15.2 (CML reference image; CML-Free uses IOL-L2); three free Linux nodes with iproute2; optional Packet Tracer IP Phone 7960; optional PoE switch + real phone — details in section 3 |
| Exam mapping | CCNA 200-301 v2.0 — 2.2.a, 2.2.c, 2.2.d, 2.2.e, 2.5.c; CCNA 200-301 v1.1 — 2.1.a, 2.2.a, 2.2.c, 2.5.c, 1.12 |
| Validation status | Static review — configurations and scripts not executed on an emulator |

## 1. Objective

- Configure and verify an **IP phone port**: one access port carrying an untagged data VLAN for the PC and a tagged **voice VLAN** for the phone.
- Configure and verify a **virtualization host port**: an edge 802.1Q trunk that carries only the VM and host-management VLANs, with PortFast for trunks and BPDU guard.
- Configure and verify a **network appliance port**: a routed firewall's inside interface in a dedicated transit VLAN.
- Prove from the switch that several MAC addresses and VLANs can legitimately appear behind one edge port (phone + PC, hypervisor + VMs).
- Produce a port-profile sheet that a technician could apply to any new phone, hypervisor or appliance port.

Background: [Module 06 — Edge-host port profiles](../../README.md#edge-host-port-profiles).

## 2. Scenario

A small company is moving its server room and its desks onto a new access switch (ASW1). Three kinds of devices will
plug into it, and the previous network had one port template — "access VLAN 1" — for all of them:

- desks with a **Cisco IP phone** and a PC daisy-chained behind it;
- a **virtualization host** (HV1) running VMs in several VLANs;
- the **firewall appliance** (FW1) that is the Internet edge.

Your job is to define one port profile per device type, apply it, and prove with command output that each device gets
exactly the VLANs it needs and nothing more.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer | Qty |
|---|---|---|---|---|
| DSW1 | Multilayer switch, SVI gateways | Cisco IOSvL2 15.2 | Catalyst 3650-24PS | 1 |
| ASW1 | Access switch (the switch under test) | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 1 |
| DESK1 | Phone + PC on one port | Linux with iproute2 ([DESK1.sh](scripts/DESK1.sh)) | IP Phone 7960 + PC-PT | 1 |
| HV1 | Virtualization host with VM1 | Ubuntu 22.04 cloud image ([HV1.sh](scripts/HV1.sh)) | Server-PT (trunk not supported on a PT server NIC — skip Task 4 in PT) | 1 |
| FW1 | Routed firewall appliance (stand-in) | Ubuntu 22.04 cloud image ([FW1.sh](scripts/FW1.sh)) | ASA 5506-X or Router-PT | 1 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSvL2 15.2 — licensed image included with CML; CML-Free substitutes IOL-L2. GNS3/EVE-NG need a legally obtained image.
- Linux nodes — free. Any distribution with iproute2 works; Alpine needs `apk add iproute2 bash` because BusyBox `ip` lacks some options.
- **Why Linux stand-ins?** Emulators have no IP-phone image and a commercial hypervisor or NGFW image needs its own licence. The Linux nodes send exactly the frames the real devices send: DESK1 sends untagged (PC) and VLAN-20-tagged (phone) frames, HV1 sends VLAN-tagged frames from a host interface and from a VM behind a software bridge, and FW1 answers on one untagged inside interface. Everything verified on the switch is identical to the real devices.
- Optional, Packet Tracer only: IP Phone 7960 (power it with the adapter in its Physical tab, or from a PoE switch) to see a phone learn voice VLAN 20 by CDP.
- Optional, physical only: a PoE Catalyst and a real phone for `show power inline` and LLDP-MED. IOSvL2 has no PoE.
- 5 nodes — fits CML-Free.

## 4. Topology

```mermaid
flowchart TB
    DSW1["DSW1<br/>SVIs .1 in VLAN 10,20,99,100,110,120<br/>default route → FW1 10.0.100.2"]
    ASW1["ASW1<br/>Vlan99 10.0.99.11"]
    DESK1["DESK1<br/>PC eth0 10.0.10.21 (untagged)<br/>phone eth0.20 10.0.20.21 (tag 20)"]
    HV1["HV1 hypervisor<br/>eth0.120 10.0.120.10<br/>br110 → VM1 10.0.110.11"]
    FW1["FW1 firewall appliance<br/>inside 10.0.100.2<br/>test 'Internet' 198.51.100.1"]
    DSW1 == "Gi0/0 — Gi0/0<br/>trunk native 999, allowed 10,20,99,100,110,120" === ASW1
    ASW1 -- "Gi0/1 PROFILE-PHONE<br/>access 10 + voice 20" --- DESK1
    ASW1 == "Gi0/2 PROFILE-HYPERVISOR<br/>edge trunk 110,120" === HV1
    ASW1 -- "Gi0/3 PROFILE-APPLIANCE<br/>access 100" --- FW1
```

## 5. IP Addressing Table

| Device | Interface | IPv4 address | Gateway | Description |
|---|---|---|---|---|
| DSW1 | Vlan10 / 20 / 99 / 100 / 110 / 120 | 10.0.*vlan*.1/24 | — | Gateways |
| ASW1 | Vlan99 | 10.0.99.11/24 | 10.0.99.1 | Management |
| DESK1 | eth0 (PC, untagged) | 10.0.10.21/24 | 10.0.10.1 | Data VLAN 10 |
| DESK1 | eth0.20 (phone, tagged) | 10.0.20.21/24 | on-link | Voice VLAN 20 |
| HV1 | eth0.120 | 10.0.120.10/24 | 10.0.120.1 | Hypervisor management |
| VM1 (namespace on HV1) | vm1-eth0 | 10.0.110.11/24 | 10.0.110.1 | Virtual machine |
| FW1 | eth0 (inside) | 10.0.100.2/24 | — (routes 10.0.0.0/16 to 10.0.100.1) | Appliance inside |
| FW1 | inet0 (dummy) | 198.51.100.1/32 | — | Simulated Internet host |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Edge ports on ASW1 |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | 10.0.10.1 | Gi0/1 data (untagged) |
| 20 | VOICE | 10.0.20.0/24 | 10.0.20.1 | Gi0/1 voice (tagged by the phone) |
| 99 | MGMT | 10.0.99.0/24 | 10.0.99.1 | SVIs only |
| 100 | FW-INSIDE | 10.0.100.0/24 | — (transit) | Gi0/3 |
| 110 | VM-WEB | 10.0.110.0/24 | 10.0.110.1 | Gi0/2 (tagged) |
| 120 | HV-MGMT | 10.0.120.0/24 | 10.0.120.1 | Gi0/2 (tagged) |
| 666 | BLACKHOLE | — | — | Unused ports, shut down |
| 999 | NATIVE-UNUSED | — | — | Native VLAN of both trunks |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| DSW1 | [configs/final/DSW1.cfg](configs/final/DSW1.cfg) |
| ASW1 | [configs/final/ASW1.cfg](configs/final/ASW1.cfg) |
| DESK1 | [scripts/DESK1.sh](scripts/DESK1.sh) |
| HV1 | [scripts/HV1.sh](scripts/HV1.sh) |
| FW1 | [scripts/FW1.sh](scripts/FW1.sh) |

Starting point: factory-default switches and fresh Linux nodes. Run each script as root (`sudo bash HV1.sh`); set
`NIC=ens3` (or similar) if the interface is not called `eth0`. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — VLANs and the uplink trunk (DSW1 and ASW1).** Create VLANs 10, 20, 99, 100, 110, 120, 999 (and 666 on
ASW1) in VTP transparent mode, then configure Gi0/0 on both switches as a static trunk:

```text
interface GigabitEthernet0/0
 switchport trunk encapsulation dot1q
 switchport mode trunk
 switchport trunk native vlan 999
 switchport trunk allowed vlan 10,20,99,100,110,120
 switchport nonegotiate
```

On DSW1 add `ip routing`, the six SVIs from section 5 and `ip route 0.0.0.0 0.0.0.0 10.0.100.2`. On ASW1 add
`interface Vlan99` / `ip address 10.0.99.11 255.255.255.0` and `ip default-gateway 10.0.99.1`. Check with
`show interfaces trunk` that all six VLANs are *allowed and active* and *forwarding*.

**Task 2 — PROFILE-PHONE on ASW1 Gi0/1 (IP phone + PC).**

```text
interface GigabitEthernet0/1
 description PROFILE-PHONE: IP phone (voice 20) + PC behind it (data 10)
 switchport mode access
 switchport access vlan 10
 switchport voice vlan 20
 switchport nonegotiate
 spanning-tree portfast
 spanning-tree bpduguard enable
```

`switchport voice vlan 20` makes the port accept 802.1Q-tagged frames for VLAN 20 while it stays an *access* port
(it is not a trunk; `show interfaces trunk` will not list it). The switch announces VLAN 20 to a Cisco phone in CDP (and
to other phones in LLDP-MED); the phone tags its own frames with VLAN 20 and CoS 5 and passes the PC's untagged frames
through into VLAN 10. On a physical PoE switch `power inline auto` (the default) powers the phone.

Run [DESK1.sh](scripts/DESK1.sh): the untagged `eth0` is the PC, the tagged `eth0.20` is the phone. Then:

```text
DESK1$ ping -c 3 10.0.10.1                # PC to its gateway
DESK1$ ping -c 3 -I eth0.20 10.0.20.1     # phone to its gateway, tagged VLAN 20
ASW1# show interfaces GigabitEthernet0/1 switchport
ASW1# show mac address-table interface GigabitEthernet0/1
```

Packet Tracer variant: connect switch → IP Phone 7960 "Switch" port → phone "PC" port → PC. `show cdp neighbors
detail` on ASW1 lists the phone and its platform; `show mac address-table interface Fa0/1` shows the phone's MAC in
VLAN 20 and the PC's in VLAN 10.

**Task 3 — Measure the voice VLAN's effect.** On ASW1 temporarily remove the voice VLAN (`no switchport voice vlan 20`),
repeat `ping -I eth0.20 10.0.20.1` on DESK1 (it fails — the access port drops tagged VLAN 20 frames), then restore
`switchport voice vlan 20` and confirm the ping works again. Record the result in the profile sheet (Task 6).

**Task 4 — PROFILE-HYPERVISOR on ASW1 Gi0/2 (virtualized host).**

```text
interface GigabitEthernet0/2
 description PROFILE-HYPERVISOR: HV1 vSwitch uplink, tagged 110,120
 switchport trunk encapsulation dot1q
 switchport mode trunk
 switchport trunk native vlan 999
 switchport trunk allowed vlan 110,120
 switchport nonegotiate
 spanning-tree portfast edge trunk
 spanning-tree bpduguard enable
```

A hypervisor's virtual switch does not run spanning tree and never forwards frames between its physical uplinks, so
the port is an **edge trunk**: PortFast lets it forward immediately after a host reboot or vMotion-style MAC move, and
BPDU guard protects the network if someone bridges two NICs inside a VM. The allowed list is limited to the port
groups the host really uses. (`spanning-tree portfast edge trunk` is the IOS 15.2(2)E+/IOS XE syntax that IOSvL2 uses;
a Packet Tracer 2960 running 15.0 expects `spanning-tree portfast trunk`.)

Run [HV1.sh](scripts/HV1.sh). It creates the host's management interface on VLAN 120, a bridge `br110` (the port group)
uplinked to VLAN 110, and the VM namespace `vm1` attached to the bridge by a veth pair. Then:

```text
HV1$ ping -c 3 10.0.120.1                         # host management
HV1$ sudo ip netns exec vm1 ping -c 3 10.0.110.1  # VM1 through the virtual switch
HV1$ bridge fdb show br br110 | grep -v permanent  # MACs learned by the virtual switch
ASW1# show interfaces trunk
ASW1# show spanning-tree interface GigabitEthernet0/2 portfast
ASW1# show mac address-table interface GigabitEthernet0/2
```

**Task 5 — PROFILE-APPLIANCE on ASW1 Gi0/3 (routed firewall).**

```text
interface GigabitEthernet0/3
 description PROFILE-APPLIANCE: FW1 inside interface (routed firewall)
 switchport mode access
 switchport access vlan 100
 switchport nonegotiate
 spanning-tree portfast
 spanning-tree bpduguard enable
```

A routed-mode firewall is a Layer 3 hop that does not bridge, so its inside port is an edge access port in a dedicated
transit VLAN (no users in VLAN 100). Run [FW1.sh](scripts/FW1.sh) and test:

```text
DESK1$ ping -c 3 198.51.100.1
DESK1$ traceroute -n 198.51.100.1
HV1$ sudo ip netns exec vm1 ping -c 3 198.51.100.1
ASW1# show interfaces GigabitEthernet0/3 switchport
DSW1# show ip route 0.0.0.0
DSW1# show ip arp 10.0.100.2
```

**Task 6 — Deliverable: the port-profile sheet.** Fill in one row per profile from your own command output and check it
against the acceptance criteria in section 9:

| Profile | Mode | Data/untagged VLAN | Tagged VLANs | PortFast | BPDU guard | MACs seen on port (VLAN) |
|---|---|---|---|---|---|---|
| PHONE | | | | | | |
| HYPERVISOR | | | | | | |
| APPLIANCE | | | | | | |

## 9. Verification

| # | Command / check | Device | Expected (acceptance criterion) | Proves |
|---|---|---|---|---|
| 1 | `show interfaces trunk` | ASW1 | Gi0/0 and Gi0/2 trunking, native 999; Gi0/2 allowed **110,120 only**; Gi0/1 **not** listed | Uplink and hypervisor trunk; phone port is not a trunk |
| 2 | `show interfaces Gi0/1 switchport` | ASW1 | `Operational Mode: static access`, `Access Mode VLAN: 10 (USERS)`, `Voice VLAN: 20 (VOICE)` | Phone profile |
| 3 | `show mac address-table interface Gi0/1` | ASW1 | DESK1's MAC in VLAN 10 **and** VLAN 20 (in PT: PC MAC in 10, phone MAC in 20) | Two VLANs on one access port |
| 4 | DESK1 `ping -I eth0.20 10.0.20.1` with / without voice VLAN | DESK1 | Works with it, fails without it (Task 3) | Voice VLAN admits tagged frames |
| 5 | `show spanning-tree interface Gi0/2 portfast` | ASW1 | `VLAN0110 enabled`, `VLAN0120 enabled` | Edge trunk for the hypervisor |
| 6 | `show mac address-table interface Gi0/2` | ASW1 | HV1's NIC MAC in VLAN 120, VM1's MAC in VLAN 110 | Virtual machines appear behind the host port |
| 7 | `ip netns exec vm1 ping 10.0.110.1` | HV1 | Replies | VM → vSwitch → tagged uplink → gateway |
| 8 | `show interfaces Gi0/3 switchport` | ASW1 | `static access`, `Access Mode VLAN: 100 (FW-INSIDE)`, no voice VLAN | Appliance profile |
| 9 | DESK1 `traceroute -n 198.51.100.1` | DESK1 | 10.0.10.1 → 198.51.100.1 | Appliance is the next hop of DSW1's default route |
| 10 | `show spanning-tree interface Gi0/1 detail \| include portfast\|BPDU` | ASW1 | `The port is in the portfast edge mode`, `Bpdu guard is enabled` | PortFast and BPDU guard on edge ports |

## 10. Expected Output

Representative output (MAC addresses, counters and timers will differ):

```text
ASW1# show interfaces GigabitEthernet0/1 switchport
Name: Gi0/1
Switchport: Enabled
Administrative Mode: static access
Operational Mode: static access
Administrative Trunking Encapsulation: negotiate
Operational Trunking Encapsulation: native
Negotiation of Trunking: Off
Access Mode VLAN: 10 (USERS)
Trunking Native Mode VLAN: 1 (default)
Administrative Native VLAN tagging: enabled
Voice VLAN: 20 (VOICE)
```

```text
ASW1# show mac address-table interface GigabitEthernet0/1
          Mac Address Table
-------------------------------------------
Vlan    Mac Address       Type        Ports
----    -----------       --------    -----
  10    5254.0012.0a21    DYNAMIC     Gi0/1
  20    5254.0012.0a21    DYNAMIC     Gi0/1
Total Mac Addresses for this criterion: 2

ASW1# show mac address-table interface GigabitEthernet0/2
Vlan    Mac Address       Type        Ports
----    -----------       --------    -----
 110    7a3c.91d2.4e11    DYNAMIC     Gi0/2
 120    5254.0012.0b10    DYNAMIC     Gi0/2
Total Mac Addresses for this criterion: 2
```

```text
ASW1# show interfaces trunk

Port        Mode             Encapsulation  Status        Native vlan
Gi0/0       on               802.1q         trunking      999
Gi0/2       on               802.1q         trunking      999

Port        Vlans allowed on trunk
Gi0/0       10,20,99,100,110,120
Gi0/2       110,120

ASW1# show spanning-tree interface GigabitEthernet0/2 portfast
VLAN0110            enabled
VLAN0120            enabled
```

Completed profile sheet:

| Profile | Mode | Data/untagged VLAN | Tagged VLANs | PortFast | BPDU guard | MACs seen on port (VLAN) |
|---|---|---|---|---|---|---|
| PHONE | access + voice | 10 | 20 (voice) | edge | yes | PC (10), phone (20) |
| HYPERVISOR | trunk, DTP off | 999 (unused native) | 110, 120 | edge trunk | yes | host (120), every VM (110) |
| APPLIANCE | access | 100 | none | edge | yes | firewall inside MAC (100) |

## 11. Troubleshooting Scenarios

**Fault A — Phone port configured as a plain access port**

- *Break it:* ASW1 `interface Gi0/1`, `no switchport voice vlan 20`.
- *Symptoms:* the PC (DESK1 `eth0`) works; the phone (`eth0.20`) cannot reach 10.0.20.1. A real phone may register in the data VLAN, losing voice QoS separation.
- *Diagnose:* `show interfaces Gi0/1 switchport` → `Voice VLAN: none`; `show mac address-table interface Gi0/1` → only the VLAN 10 entry.
- *Fix:* `switchport voice vlan 20`.

**Fault B — VM VLAN not allowed on the hypervisor trunk**

- *Break it:* ASW1 `interface Gi0/2`, `switchport trunk allowed vlan 120`.
- *Symptoms:* HV1 management works, VM1 cannot reach 10.0.110.1. On HV1, `bridge fdb show br br110` still shows VM1's MAC — the problem is upstream.
- *Diagnose:* `show interfaces trunk` → Gi0/2 allowed `120`; `show mac address-table vlan 110` → no entry on Gi0/2.
- *Fix:* `switchport trunk allowed vlan add 110`.

**Fault C — Appliance port in the wrong VLAN**

- *Break it:* ASW1 `interface Gi0/3`, `switchport access vlan 10`.
- *Symptoms:* nothing reaches 198.51.100.1; `DSW1# show ip arp 10.0.100.2` → `Incomplete`.
- *Diagnose:* `show interfaces status` → Gi0/3 in VLAN `10`; `show mac address-table interface Gi0/3` → FW1's MAC in VLAN 10.
- *Root cause:* the firewall's inside subnet is VLAN 100; in VLAN 10 nobody owns 10.0.100.0/24.
- *Fix:* `switchport access vlan 100`.

## 12. Final Solution

ASW1 has three edge-host profiles: **PHONE** (access 10 + voice 20, PortFast, BPDU guard), **HYPERVISOR** (static
802.1Q edge trunk, native 999, allowed 110 and 120 only, PortFast edge trunk, BPDU guard) and **APPLIANCE** (access in
transit VLAN 100, PortFast, BPDU guard). DSW1 routes all VLANs and sends unknown destinations to the firewall. Files:
[DSW1.cfg](configs/final/DSW1.cfg), [ASW1.cfg](configs/final/ASW1.cfg), [DESK1.sh](scripts/DESK1.sh),
[HV1.sh](scripts/HV1.sh), [FW1.sh](scripts/FW1.sh).

## 13. Lessons Learned

- One access port can carry two VLANs: the untagged data VLAN and the tagged voice VLAN. It is still an access port, not a trunk.
- A hypervisor uplink is a trunk to an *end host*: allow only the VLANs of its port groups and treat it as an edge port (PortFast trunk, BPDU guard).
- Many MAC addresses behind one port are normal for phones and hypervisors — size port-security limits accordingly (for example, 2–3 on a phone port).
- A routed firewall attaches like a host in its own transit VLAN; a transparent (bridging) firewall would not, because it forwards BPDUs — check the appliance mode before applying BPDU guard.
- Write the profiles down and reuse them; most edge-port incidents are a wrong profile on the right device.

## 14. Cleanup and Reset

1. Linux nodes: reboot them, or remove what the scripts created: DESK1 `ip link del eth0.20`; HV1 `ip netns del vm1`, `ip link del br110`, `ip link del eth0.110`, `ip link del eth0.120`; FW1 `ip link del inet0`, `sysctl -w net.ipv4.ip_forward=0`.
2. Switches: `default interface range GigabitEthernet0/1 - 3` on ASW1 to remove the profiles, or full reset with `write erase`, `delete flash:vlan.dat`, `reload` without saving.
3. GNS3: stop and delete the project, or rebuild clean with `python3 tools/gns3_lab.py build ccna/06-vlans-and-trunking/labs/ccna-lab-06-06-edge-host-port-profiles --replace`. CML: Stop → Wipe → Delete the lab.
