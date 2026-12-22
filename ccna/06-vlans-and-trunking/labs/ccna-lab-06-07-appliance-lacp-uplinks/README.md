# Lab 06-07 — Network Appliance Uplinks: LACP Bundle, Tagged Zones, Out-of-Band Management and a SPAN Sensor

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-06-07-appliance-lacp-uplinks` |
| Track / Module | CCNA — [06 VLANs and Trunking](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Cisco IOSvL2 15.2 (CML reference image; CML-Free uses IOL-L2); free Linux nodes (Ubuntu cloud image with 3 NICs for FW1); optional licensed virtual firewall — details in section 3 |
| Exam mapping | CCNA 200-301 v2.0 — 2.2.e; CCNA 200-301 v1.1 — 2.4, 2.2.a |
| Validation status | Static review — configurations and scripts not executed on an emulator |

## 1. Objective

- Attach a firewall appliance's data interfaces to a switch with an **LACP port channel** that carries the appliance's zones as **802.1Q VLANs** (inside VLAN 100, DMZ VLAN 200).
- Attach the appliance's **out-of-band management port** as a separate access port, and keep its traffic in a separate routing table on the appliance.
- Attach a **passive appliance** (IDS sensor) to a **SPAN** destination port and confirm it sees copies of DMZ traffic without having an IP address.
- Verify the bundle from both sides (`show etherchannel summary`, `show lacp neighbor`, `/proc/net/bonding/bond0`) and measure the impact of losing one member link.
- Explain which switch-port attributes differ between appliance types (routed firewall, transparent firewall, load balancer, IDS/IPS).

Background: [Module 06 — Edge-host port profiles](../../README.md#edge-host-port-profiles).

## 2. Scenario

The company from Lab 06-06 is adding a DMZ web server and has bought a firewall with spare ports. The security team
wants: no single cable whose failure takes the firewall offline, the DMZ and inside zones on separate VLANs that only
meet inside the firewall, a management port that keeps working when the data plane is broken, and an IDS sensor that
watches every packet to and from the DMZ server. The switch (DSW1) must be configured for all of these appliance
attachments, and the team wants measured evidence that one link can fail without an outage.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | NICs | Qty |
|---|---|---|---|---|
| DSW1 | Distribution switch, gateway for USERS/MGMT, transit to FW1 | Cisco IOSvL2 15.2 | 8 used of 16 | 1 |
| FW1 | Firewall appliance (Linux stand-in, [FW1.sh](scripts/FW1.sh)) | Ubuntu 22.04/24.04 cloud image | 3 (eth0 mgmt, eth1–eth2 data) | 1 |
| DMZ1 | Web server ([DMZ1.sh](scripts/DMZ1.sh)) | Ubuntu cloud image or Alpine with python3 | 1 | 1 |
| IDS1 | Passive sensor ([IDS1.sh](scripts/IDS1.sh)) | Ubuntu cloud image or Alpine with tcpdump | 1 | 1 |
| PC1 | User host | Alpine Linux with curl | 1 | 1 |

**Requirements and licensing** (also in `lab.yaml`):

- Cisco IOSvL2 15.2 — licensed image included with CML; CML-Free substitutes IOL-L2. GNS3/EVE-NG need a legally obtained image.
- Linux nodes — free. FW1 uses the kernel's bonding (802.3ad), VRF and nftables, which the Ubuntu cloud image includes.
- The Linux FW1 is a **stand-in**: commercial NGFW images (Cisco Secure Firewall Threat Defense Virtual, ASAv, FortiGate-VM) need their own licences; pfSense CE is free. Any of them can replace FW1 — the switch side of the lab is identical.
- Packet Tracer is not suitable: its servers and PCs cannot run an LACP bond.
- 5 nodes — fits CML-Free.

## 4. Topology

```mermaid
flowchart TB
    PC1["PC1 10.0.10.21/24"]
    DSW1["DSW1<br/>Vlan10 .1, Vlan99 .1, Vlan100 .1<br/>route 10.0.200.0/24 → 10.0.100.2"]
    FW1["FW1 firewall appliance<br/>bond0.100 10.0.100.2 (inside)<br/>bond0.200 10.0.200.1 (DMZ gateway)<br/>eth0 10.0.99.20 (OOB, VRF mgmt)"]
    DMZ1["DMZ1 web 10.0.200.10"]
    IDS1["IDS1 sensor (no IP)"]
    PC1 -- "Gi0/0 access 10" --- DSW1
    DSW1 == "Gi0/1 + Gi0/2 = Po1 (LACP)<br/>trunk 100,200, native 999<br/>— eth1 + eth2 = bond0" === FW1
    DSW1 -- "Gi0/3 access 99 — eth0 (OOB)" --- FW1
    DSW1 -- "Gi1/0 access 200" --- DMZ1
    DSW1 -. "Gi1/1 SPAN destination<br/>(copy of Gi1/0, both directions)" .-> IDS1
```

## 5. IP Addressing Table

| Device | Interface | IPv4 address | Gateway | Description |
|---|---|---|---|---|
| DSW1 | Vlan10 | 10.0.10.1/24 | — | USERS gateway |
| DSW1 | Vlan99 | 10.0.99.1/24 | — | MGMT gateway |
| DSW1 | Vlan100 | 10.0.100.1/24 | — | Transit to FW1 inside |
| FW1 | bond0.100 | 10.0.100.2/24 | — (route 10.0.10.0/24 via 10.0.100.1) | Inside zone |
| FW1 | bond0.200 | 10.0.200.1/24 | — | DMZ zone gateway |
| FW1 | eth0 (VRF `mgmt`) | 10.0.99.20/24 | 10.0.99.1 (table 10) | Out-of-band management |
| DMZ1 | eth0 | 10.0.200.10/24 | 10.0.200.1 | Web server |
| PC1 | eth0 | 10.0.10.21/24 | 10.0.10.1 | User |
| IDS1 | eth0 | none | — | Promiscuous sensor |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Ports on DSW1 |
|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | DSW1 | Gi0/0 |
| 99 | MGMT | 10.0.99.0/24 | DSW1 | Gi0/3 (FW1 OOB) |
| 100 | FW-INSIDE | 10.0.100.0/24 | — (transit) | Po1 (tagged) |
| 200 | DMZ | 10.0.200.0/24 | FW1 (no SVI on DSW1) | Po1 (tagged), Gi1/0 |
| 666 | BLACKHOLE | — | — | Gi1/1 (SPAN destination), unused ports |
| 999 | NATIVE-UNUSED | — | — | Native VLAN of Po1 |

DSW1 deliberately has **no SVI in VLAN 200**: if it had one, users could reach the DMZ through DSW1 and bypass the
firewall.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| DSW1 | [configs/final/DSW1.cfg](configs/final/DSW1.cfg) |
| FW1 | [scripts/FW1.sh](scripts/FW1.sh) |
| DMZ1 | [scripts/DMZ1.sh](scripts/DMZ1.sh) |
| IDS1 | [scripts/IDS1.sh](scripts/IDS1.sh) |

PC1: `ip address add 10.0.10.21/24 dev eth0 && ip route add default via 10.0.10.1` (Alpine: `apk add curl`).
Starting point: factory-default DSW1 and fresh Linux nodes. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — VLANs, SVIs and the user port (DSW1).** Create VLANs 10, 99, 100, 200, 666, 999 in VTP transparent mode,
enable `ip routing`, create SVIs Vlan10, Vlan99 and Vlan100 (section 5), configure Gi0/0 as an access port in VLAN 10
with PortFast and BPDU guard, and add the route to the DMZ through the firewall:
`ip route 10.0.200.0 255.255.255.0 10.0.100.2`.

**Task 2 — The appliance data bundle (DSW1 Po1).**

```text
port-channel load-balance src-dst-ip
interface range GigabitEthernet0/1 - 2
 switchport trunk encapsulation dot1q
 switchport mode trunk
 switchport trunk native vlan 999
 switchport trunk allowed vlan 100,200
 switchport nonegotiate
 channel-group 1 mode active
interface Port-channel1
 description FW1 bond0 (LACP) - inside 100, DMZ 200
 spanning-tree portfast edge trunk
 spanning-tree bpduguard enable
```

Configure the members identically *before* `channel-group` — a member whose trunk settings differ from the port
channel is suspended. `mode active` sends LACP PDUs, so the bundle only forms when the appliance also speaks LACP; it
never forms by accident with the wrong device. The firewall is an end host that does not bridge, so the port channel
is an edge trunk (PortFast edge trunk + BPDU guard). `src-dst-ip` hashing spreads different conversations over both
links; one flow always stays on one link.

**Task 3 — The appliance side of the bundle (FW1).** Run [FW1.sh](scripts/FW1.sh). It builds `bond0` in mode
`802.3ad` from eth1 and eth2, creates the VLAN interfaces `bond0.100` and `bond0.200`, enables forwarding and loads an
nftables policy (USERS → DMZ1 HTTP and ping allowed, DMZ → inside denied). Verify on both sides:

```text
DSW1# show etherchannel summary
DSW1# show lacp neighbor
DSW1# show interfaces trunk
FW1$ cat /proc/net/bonding/bond0
```

On FW1 both slaves must show the same `Aggregator ID` and a non-zero `Partner Mac Address` (DSW1's system MAC).

**Task 4 — The out-of-band management port (DSW1 Gi0/3 and FW1 eth0).**

```text
interface GigabitEthernet0/3
 description FW1 eth0 - out-of-band management port
 switchport mode access
 switchport access vlan 99
 switchport nonegotiate
 spanning-tree portfast
 spanning-tree bpduguard enable
```

FW1.sh puts eth0 in the VRF `mgmt` with its own default route (table 10). Test from PC1 `ping -c 3 10.0.99.20`, and
on FW1 compare `ip route show` with `ip route show vrf mgmt`: management traffic never uses the data-plane routes,
just as a "management-only" interface on an ASA/FTD or a dedicated MGMT port on most appliances.

**Task 5 — DMZ server and the security policy.** Run [DMZ1.sh](scripts/DMZ1.sh) on DMZ1 and configure Gi1/0 as an access
port in VLAN 200. From PC1: `ping -c 3 10.0.200.10` and `curl -s http://10.0.200.10/` (both allowed). From DMZ1:
`ping -c 2 -W 1 10.0.10.21` (blocked by FW1; `nft list ruleset` shows the drop counter increase). On PC1
`traceroute -n 10.0.200.10` shows the path 10.0.10.1 → 10.0.100.2 → 10.0.200.10 — through the appliance.

**Task 6 — A passive appliance on a SPAN port (DSW1 Gi1/1, IDS1).**

```text
monitor session 1 source interface GigabitEthernet1/0 both
monitor session 1 destination interface GigabitEthernet1/1
```

Run [IDS1.sh](scripts/IDS1.sh), then repeat the `curl` from PC1. IDS1 prints the TCP handshake and HTTP packets of
DMZ1 although it has no IP address and is in no data VLAN. Check `show monitor session 1`. A SPAN destination port
does not forward normal traffic and does not learn MAC addresses; that is why a sensor can sit there safely. (An
*inline* IPS would instead be wired like the firewall, in the traffic path.)

**Task 7 — Fail one bundle member and measure.** Start a continuous ping from PC1 (`ping -i 0.2 10.0.200.10`) and a
second terminal with `curl` in a loop. On DSW1 `interface GigabitEthernet0/1`, `shutdown`; wait 10 seconds; `no
shutdown`. Record: packets lost (from the ping summary), the state in `show etherchannel summary` during the failure,
and the `Link Failure Count` of eth1 in `/proc/net/bonding/bond0`. Repeat with Gi0/2.

**Task 8 — Deliverable: appliance attachment table.** Complete this table from what you configured and measured; it
becomes the template for the next appliance:

| Appliance port | Switch mode | VLAN(s) | Bundle | STP edge | Expected loss on member failure |
|---|---|---|---|---|---|
| FW1 data (eth1+eth2) | | | | | |
| FW1 management (eth0) | | | | | |
| IDS1 sensor | | | | | |

## 9. Verification

| # | Command / check | Device | Expected (acceptance criterion) | Proves |
|---|---|---|---|---|
| 1 | `show etherchannel summary` | DSW1 | `Po1(SU) LACP Gi0/1(P) Gi0/2(P)` | Bundle in use, both members bundled |
| 2 | `show lacp neighbor` | DSW1 | Two partner ports with FW1's bond MAC as system ID | The appliance negotiates LACP |
| 3 | `cat /proc/net/bonding/bond0` | FW1 | `IEEE 802.3ad Dynamic link aggregation`; both slaves same `Aggregator ID`; partner MAC = DSW1 | Bundle seen from the appliance |
| 4 | `show interfaces trunk` | DSW1 | Po1 trunking, native 999, allowed 100,200 | Appliance zones as tagged VLANs |
| 5 | `show spanning-tree interface Port-channel1 portfast` | DSW1 | `VLAN0100 enabled`, `VLAN0200 enabled` | Edge trunk |
| 6 | PC1 `curl http://10.0.200.10/`; `traceroute -n 10.0.200.10` | PC1 | Page returned; hop 2 = 10.0.100.2 | DMZ only reachable through FW1 |
| 7 | DMZ1 `ping 10.0.10.21` | DMZ1 | 100 % loss; FW1 `nft list ruleset` drop counter > 0 | Zone policy enforced by the appliance |
| 8 | PC1 `ping 10.0.99.20`; FW1 `ip route show vrf mgmt` | PC1, FW1 | Replies; `default via 10.0.99.1 dev eth0` | OOB management path separate from data plane |
| 9 | `show monitor session 1`; IDS1 capture | DSW1, IDS1 | Source Gi1/0 both, destination Gi1/1; IDS1 shows DMZ1 packets | Passive appliance on SPAN |
| 10 | Task 7 measurement | PC1 | 0–2 pings lost per member failure; Po1 stays `SU` with one `(D)` member | Bundle protects the appliance uplink |

## 10. Expected Output

Representative output (MAC addresses, counters and timers will differ):

```text
DSW1# show etherchannel summary
Flags:  D - down        P - bundled in port-channel
        I - stand-alone s - suspended
        S - Layer2      U - in use
...
Group  Port-channel  Protocol    Ports
------+-------------+-----------+-----------------------------------------------
1      Po1(SU)         LACP      Gi0/1(P)    Gi0/2(P)

DSW1# show lacp neighbor
Channel group 1 neighbors

Partner's information:

                  LACP port                        Admin  Oper   Port    Port
Port      Flags   Priority  Dev ID          Age    key    Key    Number  State
Gi0/1     SA      255       5254.00ab.f101  12s    0x0    0x9    0x1     0x3D
Gi0/2     SA      255       5254.00ab.f101  12s    0x0    0x9    0x2     0x3D
```

```text
FW1$ cat /proc/net/bonding/bond0
Bonding Mode: IEEE 802.3ad Dynamic link aggregation
Transmit Hash Policy: layer3+4 (1)
...
Slave Interface: eth1
MII Status: up
Aggregator ID: 1
    Partner Mac Address: 52:54:00:12:d1:00
Slave Interface: eth2
MII Status: up
Aggregator ID: 1
    Partner Mac Address: 52:54:00:12:d1:00
```

```text
IDS1$ tcpdump -ni eth0 -e -c 20 'host 10.0.200.10'
10:42:01.112 52:54:00:ab:f1:02 > 52:54:00:12:20:10, IPv4, 10.0.10.21.51544 > 10.0.200.10.80: Flags [S], ...
10:42:01.113 52:54:00:12:20:10 > 52:54:00:ab:f1:02, IPv4, 10.0.200.10.80 > 10.0.10.21.51544: Flags [S.], ...
```

During Task 7 (Gi0/1 shut):

```text
DSW1# show etherchannel summary | include Po1
1      Po1(SU)         LACP      Gi0/1(D)    Gi0/2(P)

PC1$ ping -i 0.2 10.0.200.10
...
--- 10.0.200.10 ping statistics ---
150 packets transmitted, 149 received, 0.666667% packet loss
```

## 11. Troubleshooting Scenarios

**Fault A — Static bundle on the switch, LACP on the appliance**

- *Break it:* on DSW1 `interface range Gi0/1 - 2`, `no channel-group 1`, then `channel-group 1 mode on`.
- *Symptoms:* Po1 shows `(SU)` with both members `(P)`, but roughly half of the flows to the DMZ fail.
- *Diagnose:* `show lacp neighbor` is empty; on FW1 `/proc/net/bonding/bond0` shows `Partner Mac Address: 00:00:00:00:00:00` and two different `Aggregator ID` values — Linux uses only one slave and drops frames received on the other.
- *Fix:* `channel-group 1 mode active` on both members (never mix `on` with LACP).

**Fault B — Member configuration differs from the port channel**

- *Break it:* `interface Gi0/2`, `switchport trunk allowed vlan 100`.
- *Symptoms:* bundle drops to one link; `%EC-5-CANNOT_BUNDLE2` or a suspended member in the log.
- *Diagnose:* `show etherchannel summary` → Gi0/2 `(s)` or `(I)`; `show interfaces Gi0/2 switchport` vs `show interfaces Po1 switchport` → different allowed lists.
- *Fix:* configure the trunk parameters on `interface Port-channel1` (they propagate to members) or make the member match.

**Fault C — DMZ gateway created on the switch**

- *Break it:* on DSW1 `interface Vlan200`, `ip address 10.0.200.254 255.255.255.0`, `no shutdown`, and change DMZ1's gateway to 10.0.200.254.
- *Symptoms:* DMZ1 can now ping PC1 — the firewall policy is bypassed. `traceroute` from PC1 no longer shows 10.0.100.2.
- *Diagnose:* `show ip route 10.0.200.0` on DSW1 → `C ... Vlan200` instead of `S ... via 10.0.100.2`.
- *Fix:* `no interface Vlan200`, restore DMZ1's gateway 10.0.200.1. Rule: a VLAN that sits behind a firewall must not have an SVI on the switch.

## 12. Final Solution

DSW1 attaches FW1's data NICs with LACP port channel Po1 (`mode active`, trunk 100/200, native 999, PortFast edge
trunk, BPDU guard), FW1's management NIC with an access port in VLAN 99, DMZ1 in VLAN 200 with no SVI on the switch,
and IDS1 on a SPAN destination copying Gi1/0. FW1 bonds eth1/eth2 with 802.3ad, routes between inside and DMZ under an
nftables policy and keeps management in VRF `mgmt`. Files: [DSW1.cfg](configs/final/DSW1.cfg),
[FW1.sh](scripts/FW1.sh), [DMZ1.sh](scripts/DMZ1.sh), [IDS1.sh](scripts/IDS1.sh).

## 13. Lessons Learned

- Appliances usually attach with **LACP bundles carrying tagged zones**; the switch port configuration is a trunk + port channel, the zones are VLANs.
- Use `mode active` (LACP) with appliances; `mode on` against an LACP host silently loses traffic.
- Keep the management port **separate** (own access port, own VRF on the appliance) so you can reach the box when the data plane is the problem.
- Passive appliances (IDS, packet brokers, recorders) attach to SPAN/TAP ports; inline appliances (firewall, IPS, load balancer) attach in the path.
- A transparent-mode firewall bridges and forwards BPDUs: do **not** put BPDU guard on its ports — that is the main difference from a routed appliance.

## 14. Cleanup and Reset

1. DSW1: `no monitor session 1`, `no interface Port-channel1`, `default interface range GigabitEthernet0/0 - 3`, `default interface range GigabitEthernet1/0 - 1`; or full reset with `write erase`, `delete flash:vlan.dat`, `reload` without saving.
2. FW1: reboot, or `nft delete table inet fw`, `ip link del bond0.100`, `ip link del bond0.200`, `ip link del bond0`, `ip link del mgmt`, `sysctl -w net.ipv4.ip_forward=0`.
3. DMZ1: `pkill -f "http.server 80"`; IDS1: `ip link set eth0 promisc off`.
4. GNS3: stop and delete the project, or rebuild clean with `python3 tools/gns3_lab.py build ccna/06-vlans-and-trunking/labs/ccna-lab-06-07-appliance-lacp-uplinks --replace`. CML: Stop → Wipe → Delete the lab.
