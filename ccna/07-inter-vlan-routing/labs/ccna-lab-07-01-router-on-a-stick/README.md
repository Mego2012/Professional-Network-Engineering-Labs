# Lab 07-01 — Router-on-a-Stick Inter-VLAN Routing

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-07-01-router-on-a-stick` |
| Track / Module | CCNA — [07 Inter-VLAN Routing](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 60 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 and IOSvL2 15.2 (CML reference images; CML-Free uses IOL/IOL-L2), VPCS (free); or Packet Tracer 8.x (free). 7 nodes — drop PC3/PC4 to fit CML-Free |
| Exam mapping | CCNA 200-301 v1.1 — 2.1.c, 2.2, 1.8 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Add a router to the two-switch VLAN network from [Lab 06-01](../../../06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/README.md).
- Configure 802.1Q subinterfaces as default gateways for VLANs 10, 20 and 99.
- Match the router's native VLAN (999) to the switch trunk with a native subinterface that carries no IP.
- Add IPv6 gateways to the user VLANs (dual stack).
- Verify routing between VLANs and explain the hairpin path.

## 2. Scenario

The office from Lab 06-01 now needs Sales and Engineering to share a file server
and to manage switches from the management VLAN. Budget allows only a small
branch router with one free Gigabit port. You connect it to SW1 as a trunk and
route all VLANs on that single link. Security rules from Module 06 still apply:
native VLAN 999, explicit allowed list, no DTP.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | Router-on-a-stick | Cisco IOSv 15.9 | ISR 4331 | 1 |
| SW1, SW2 | Access switches | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 2 |
| PC1–PC4 | Hosts | VPCS | PC-PT | 4 |

> **Packet Tracer mapping:** ISR 4331 `Gi0/0/0` replaces `Gi0/0`, so subinterfaces
> become `Gi0/0/0.10` etc. On the 2960 connect R1 to `Gi0/2` (Lab 06-01 used `Gi0/1`
> as the inter-switch trunk) and remove `switchport trunk encapsulation dot1q`,
> which the 2960 rejects. Packet Tracer supports `encapsulation dot1Q 999 native`.

## 4. Topology

```mermaid
flowchart TB
    R1["R1<br/>Gi0/0.10 192.168.10.254<br/>Gi0/0.20 192.168.20.254<br/>Gi0/0.99 192.168.99.254<br/>Gi0/0.999 native"]
    R1 == "Gi0/0 — Gi0/3<br/>802.1Q trunk, native 999, allowed 10,20,99" === SW1
    SW1["SW1<br/>Vlan99 192.168.99.11"] == "Gi0/0 — Gi0/0<br/>802.1Q trunk, native 999" === SW2["SW2<br/>Vlan99 192.168.99.12"]
    SW1 -- Gi0/1 --- PC1["PC1 VLAN 10<br/>192.168.10.11"]
    SW1 -- Gi0/2 --- PC2["PC2 VLAN 20<br/>192.168.20.12"]
    SW2 -- Gi0/1 --- PC3["PC3 VLAN 10<br/>192.168.10.13"]
    SW2 -- Gi0/2 --- PC4["PC4 VLAN 20<br/>192.168.20.14"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | Gateway | Description |
|---|---|---|---|---|---|
| R1 | Gi0/0 | — | — | — | Trunk parent, no IP |
| R1 | Gi0/0.10 | 192.168.10.254/24 | 2001:db8:0:10::1/64, fe80::1 | — | VLAN 10 gateway |
| R1 | Gi0/0.20 | 192.168.20.254/24 | 2001:db8:0:20::1/64, fe80::1 | — | VLAN 20 gateway |
| R1 | Gi0/0.99 | 192.168.99.254/24 | — | — | VLAN 99 gateway |
| R1 | Gi0/0.999 | — | — | — | Native VLAN, no IP |
| SW1 | Vlan99 | 192.168.99.11/24 | — | 192.168.99.254 | Management |
| SW2 | Vlan99 | 192.168.99.12/24 | — | 192.168.99.254 | Management |
| PC1 | eth0 | 192.168.10.11/24 | SLAAC 2001:db8:0:10::/64 | .254 / fe80::1 | Sales |
| PC2 | eth0 | 192.168.20.12/24 | SLAAC 2001:db8:0:20::/64 | .254 / fe80::1 | Engineering |
| PC3 | eth0 | 192.168.10.13/24 | SLAAC 2001:db8:0:10::/64 | .254 / fe80::1 | Sales |
| PC4 | eth0 | 192.168.20.14/24 | SLAAC 2001:db8:0:20::/64 | .254 / fe80::1 | Engineering |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway (R1) | Ports SW1 | Ports SW2 |
|---|---|---|---|---|---|
| 10 | SALES | 192.168.10.0/24, 2001:db8:0:10::/64 | Gi0/0.10 | Gi0/1 | Gi0/1 |
| 20 | ENGINEERING | 192.168.20.0/24, 2001:db8:0:20::/64 | Gi0/0.20 | Gi0/2 | Gi0/2 |
| 99 | MGMT | 192.168.99.0/24 | Gi0/0.99 | SVI | SVI |
| 666 | BLACKHOLE | — | — | Gi1/0–3 (shut) | Gi0/3, Gi1/0–3 (shut) |
| 999 | NATIVE-UNUSED | — | Gi0/0.999 (no IP) | Trunks Gi0/0, Gi0/3 native | Trunk Gi0/0 native |

## 7. Configuration Files

| Device | Initial | Final solution |
|---|---|---|
| R1 | Factory default | [configs/final/R1.cfg](configs/final/R1.cfg) |
| SW1 | [Lab 06-01 final SW1](../../../06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/configs/final/SW1.cfg) | [configs/final/SW1.cfg](configs/final/SW1.cfg) |
| SW2 | [Lab 06-01 final SW2](../../../06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking/configs/final/SW2.cfg) | [configs/final/SW2.cfg](configs/final/SW2.cfg) (unchanged) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Start from Lab 06-01.** Load the Lab 06-01 final configs on SW1 and SW2
and verify that same-VLAN pings work and cross-VLAN pings fail.

**Task 2 — Convert SW1 Gi0/3 from black-hole to trunk.**

```text
interface GigabitEthernet0/3
 no shutdown
 description TRUNK to R1 Gi0/0 (router-on-a-stick)
 switchport trunk encapsulation dot1q
 switchport mode trunk
 switchport trunk native vlan 999
 switchport trunk allowed vlan 10,20,99
 switchport nonegotiate
```

(The `no switchport access vlan 666` is optional: access VLAN is ignored in trunk mode.)

**Task 3 — Router physical interface.**

```text
interface GigabitEthernet0/0
 no ip address
 no shutdown
```

**Task 4 — Subinterfaces.**

```text
interface GigabitEthernet0/0.10
 encapsulation dot1Q 10
 ip address 192.168.10.254 255.255.255.0
interface GigabitEthernet0/0.20
 encapsulation dot1Q 20
 ip address 192.168.20.254 255.255.255.0
interface GigabitEthernet0/0.99
 encapsulation dot1Q 99
 ip address 192.168.99.254 255.255.255.0
interface GigabitEthernet0/0.999
 encapsulation dot1Q 999 native
```

`encapsulation` must be configured before IOS accepts an IP address on a subinterface.

**Task 5 — IPv6 on user VLANs.**

```text
ipv6 unicast-routing
interface GigabitEthernet0/0.10
 ipv6 address fe80::1 link-local
 ipv6 address 2001:db8:0:10::1/64
interface GigabitEthernet0/0.20
 ipv6 address fe80::1 link-local
 ipv6 address 2001:db8:0:20::1/64
```

**Task 6 — Hosts.** Keep IPv4 from Lab 06-01 (gateways .254 already set) and run
`ip auto` on each VPCS for SLAAC.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip interface brief` | R1 | Gi0/0 and all subinterfaces up/up; Gi0/0 and Gi0/0.999 unassigned |
| `show vlans` | R1 | VLAN ID per subinterface; 999 marked native; packet counters increase |
| `show ip route connected` | R1 | Three `C` routes: 192.168.10.0/24, .20.0/24, .99.0/24 |
| `show ipv6 route connected` | R1 | 2001:db8:0:10::/64 and :20::/64 |
| `show interfaces trunk` | SW1 | Gi0/0 and Gi0/3 trunking, native 999, VLANs 10,20,99 forwarding |
| `show cdp neighbors` | SW1 | R1 on Gi0/3 (no native VLAN mismatch messages) |
| PC1 `ping 192.168.20.14` / `trace 192.168.20.14` | PC1 | Cross-VLAN, cross-switch success; first hop 192.168.10.254 |
| PC1 `ping 2001:db8:0:20:…` (PC4 SLAAC address) | PC1 | IPv6 inter-VLAN routing |
| SW1 `ping 192.168.99.12`, R1 `ssh -l netadmin 192.168.99.11` | | Management VLAN routed and reachable |

## 10. Expected Output

Representative output:

```text
R1# show ip interface brief
Interface              IP-Address      OK? Method Status                Protocol
GigabitEthernet0/0     unassigned      YES NVRAM  up                    up
GigabitEthernet0/0.10  192.168.10.254  YES manual up                    up
GigabitEthernet0/0.20  192.168.20.254  YES manual up                    up
GigabitEthernet0/0.99  192.168.99.254  YES manual up                    up
GigabitEthernet0/0.999 unassigned      YES unset  up                    up
GigabitEthernet0/1     unassigned      YES unset  administratively down down
```

```text
R1# show vlans

Virtual LAN ID:  10 (IEEE 802.1Q Encapsulation)

   vLAN Trunk Interface:   GigabitEthernet0/0.10

   Protocols Configured:   Address:              Received:        Transmitted:
           IP              192.168.10.254              128                 97

Virtual LAN ID:  999 (IEEE 802.1Q Encapsulation)

   vLAN Trunk Interface:   GigabitEthernet0/0.999

 This is configured as native Vlan for the following interface(s) :
GigabitEthernet0/0   Native-vlan Tx-type: Untagged
```

```text
PC1> trace 192.168.20.14
trace to 192.168.20.14, 8 hops max, press Ctrl+C to stop
 1   192.168.10.254   2.114 ms  1.802 ms  1.766 ms
 2   *192.168.20.14   3.551 ms (ICMP type:3, code:3, Destination port unreachable)
```

## 11. Troubleshooting Scenarios

**Fault A — Wrong VLAN ID on a subinterface**

- *Break it:* on R1 `interface Gi0/0.20` → `encapsulation dot1Q 30` (IOS removes the IP address when encapsulation changes on some releases — re-add it if needed).
- *Symptoms:* VLAN 20 hosts cannot ping 192.168.20.254; VLAN 10 still works.
- *Diagnose:* `show vlans` shows Gi0/0.20 on VLAN 30; `show interfaces trunk` on SW1 shows VLAN 30 is not allowed (and does not exist), so frames tagged 30 are dropped.
- *Root cause:* the subinterface number is a label; the `encapsulation` VLAN ID must match the access VLAN.
- *Fix:* `encapsulation dot1Q 20` and restore `ip address 192.168.20.254 255.255.255.0`.

**Fault B — VLAN missing from the router trunk's allowed list**

- *Break it:* on SW1 `interface Gi0/3` → `switchport trunk allowed vlan remove 99`.
- *Symptoms:* SW1 and SW2 can still ping each other's Vlan99 (it crosses Gi0/0) but neither can reach 192.168.99.254; SSH from R1 fails.
- *Diagnose:* `show interfaces trunk` on SW1 — VLAN 99 absent on Gi0/3; `show vlans` on R1 shows no received packets on Gi0/0.99.
- *Fix:* `switchport trunk allowed vlan add 99`.

**Fault C — Native VLAN mismatch between router and switch**

- *Break it:* on R1 `no interface Gi0/0.999` (the router's native VLAN reverts to 1).
- *Symptoms:* `%CDP-4-NATIVE_VLAN_MISMATCH: Native VLAN mismatch discovered on GigabitEthernet0/3 (999), with R1 GigabitEthernet0/0 (1)` on SW1. User VLANs keep working because they are tagged, but untagged traffic (CDP, any native VLAN frames) lands in different VLANs on each side.
- *Fix:* recreate `interface Gi0/0.999` with `encapsulation dot1Q 999 native`.

**Fault D — Physical interface shut down**

- *Break it:* R1 `interface Gi0/0` → `shutdown`.
- *Symptoms:* every subinterface goes down; all inter-VLAN traffic stops.
- *Diagnose:* `show ip interface brief` — all Gi0/0.x `administratively down`.
- *Fix:* `no shutdown` on the parent interface.

## 12. Final Solution

R1 routes VLANs 10, 20 and 99 through subinterfaces on one trunk link, with a
native-VLAN subinterface (999, no IP) matching the switches and IPv6 gateways on
the user VLANs. SW1 Gi0/3 is a static, non-negotiating trunk allowing only
10, 20 and 99; SW2 is unchanged from Lab 06-01. Configs:
[R1.cfg](configs/final/R1.cfg) · [SW1.cfg](configs/final/SW1.cfg) · [SW2.cfg](configs/final/SW2.cfg).

## 13. Lessons Learned

- The subinterface number is cosmetic; `encapsulation dot1Q` defines the VLAN — keep them identical to avoid confusion.
- The router side of a trunk must match the switch's native VLAN, even if no IP is used on it.
- All inter-VLAN traffic hairpins over one link: monitor its utilisation (`show interfaces Gi0/0 | include rate`) before adding VLANs.
- Shutting the parent interface takes down every VLAN gateway at once — ROAS is a single point of failure.
- For larger sites, move gateways to a multilayer switch ([Lab 07-02](../ccna-lab-07-02-multilayer-switch-svi/README.md)).

> **ملاحظة:** رقم الواجهة الفرعية مجرد اسم؛ الأمر `encapsulation dot1Q` هو الذي يحدد رقم الـ VLAN فعلياً.

## 14. Cleanup and Reset

1. Remove the router-on-a-stick from R1 if you want to reuse the router: `no interface GigabitEthernet0/0.10` (repeat for .20, .99 and .999) and `default interface GigabitEthernet0/0`.
2. On SW1, return the router port to an unused access port: `default interface GigabitEthernet0/3`, then `switchport mode access`, `switchport access vlan 666`, `shutdown` (or leave it if you continue with Lab 07-02).
3. For a full reset of every device: `write erase`, on the switches also `delete flash:vlan.dat`, then `reload` without saving. Clear VPCS hosts with `clear ip` and `clear ipv6`.
4. GNS3: stop all nodes and delete the project in the GUI, or rebuild a clean copy with `python3 tools/gns3_lab.py build ccna/07-inter-vlan-routing/labs/ccna-lab-07-01-router-on-a-stick --replace`. CML: Stop → Wipe → Delete the lab in the dashboard.
