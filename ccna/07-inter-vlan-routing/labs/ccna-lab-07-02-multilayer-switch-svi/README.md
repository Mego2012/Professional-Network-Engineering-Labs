# Lab 07-02 — Inter-VLAN Routing on a Multilayer Switch with SVIs and a Routed Uplink

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-07-02-multilayer-switch-svi` |
| Track / Module | CCNA — [07 Inter-VLAN Routing](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 75 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 and IOSvL2 15.2 (CML reference images; CML-Free uses IOL/IOL-L2), VPCS (free); or Packet Tracer 8.x (free). 6 nodes — omit PRN1 to fit CML-Free |
| Exam mapping | CCNA 200-301 v1.1 — 2.1.c, 1.1.b, 3.3 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Enable IPv4 and IPv6 routing on a multilayer switch and create SVIs as VLAN gateways.
- Build a routed (`no switchport`) uplink to an upstream router.
- Configure IPv4/IPv6 default routes on the switch and summarised return routes on the router.
- Prove the SVI autostate rules by breaking them.
- Compare the path with the router-on-a-stick design of Lab 07-01.

## 2. Scenario

A growing site has outgrown router-on-a-stick: printing and user traffic
saturate the single trunk to the router. The site is being rebuilt with a
collapsed distribution switch (DSW1) that routes all VLANs in hardware, an access
switch (ASW1) for users and printers, and an upstream router (R1) that hosts
the server LAN and, later, the WAN. The site follows the academy addressing
standard (site 0): VLAN 10 USERS, VLAN 40 PRINTERS, VLAN 99 MGMT, servers in
10.0.100.0/24.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| DSW1 | Multilayer distribution switch | Cisco IOSvL2 15.2 | Catalyst 3650-24PS | 1 |
| ASW1 | Access switch | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 1 |
| R1 | Upstream router | Cisco IOSv 15.9 | ISR 4331 | 1 |
| PC-A, PRN1, SRV1 | Hosts | VPCS / Linux | PC-PT, Printer-PT, Server-PT | 3 |

> **Packet Tracer mapping:** the 3650 uses `GigabitEthernet1/0/1-24` and needs a
> power supply added in the Physical tab. Map DSW1 `Gi0/0` → `Gi1/0/1` (routed),
> `Gi0/1` → `Gi1/0/2` (trunk). The 3650 supports only 802.1Q, so omit
> `switchport trunk encapsulation dot1q` there. On the 2960 use `Gi0/1` as the
> trunk and `Fa0/1`, `Fa0/2` for hosts. A 2960 cannot replace DSW1 unless you set
> `sdm prefer lanbase-routing` and reload.

## 4. Topology

```mermaid
flowchart TB
    SRV1["SRV1<br/>10.0.100.10"] -- "Gi0/1<br/>10.0.100.0/24" --- R1["R1"]
    R1 -- "Gi0/0 .1 — Gi0/0 .2 (routed port)<br/>10.255.0.0/30<br/>2001:db8:ffff:1::/64" --- DSW1["DSW1 ip routing<br/>Vlan10 10.0.10.1<br/>Vlan40 10.0.40.1<br/>Vlan99 10.0.99.1"]
    DSW1 == "Gi0/1 — Gi0/0<br/>802.1Q trunk, native 999<br/>allowed 10,40,99" === ASW1["ASW1<br/>Vlan99 10.0.99.11"]
    ASW1 -- "Gi0/1 VLAN 10" --- PCA["PC-A<br/>10.0.10.11"]
    ASW1 -- "Gi0/2 VLAN 40" --- PRN1["PRN1<br/>10.0.40.21"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 | Description |
|---|---|---|---|---|
| R1 | Gi0/0 | 10.255.0.1/30 | 2001:db8:ffff:1::1/64, fe80::1 | To DSW1 |
| R1 | Gi0/1 | 10.0.100.1/24 | 2001:db8:0:100::1/64, fe80::1 | Server LAN gateway |
| DSW1 | Gi0/0 (routed) | 10.255.0.2/30 | 2001:db8:ffff:1::2/64, fe80::2 | To R1 |
| DSW1 | Vlan10 | 10.0.10.1/24 | 2001:db8:0:10::1/64, fe80::1 | USERS gateway |
| DSW1 | Vlan40 | 10.0.40.1/24 | 2001:db8:0:40::1/64, fe80::1 | PRINTERS gateway |
| DSW1 | Vlan99 | 10.0.99.1/24 | — | MGMT gateway |
| ASW1 | Vlan99 | 10.0.99.11/24 (gw 10.0.99.1) | — | Management |
| PC-A | eth0 | 10.0.10.11/24 gw 10.0.10.1 | SLAAC | User |
| PRN1 | eth0 | 10.0.40.21/24 gw 10.0.40.1 | SLAAC | Printer |
| SRV1 | eth0 | 10.0.100.10/24 gw 10.0.100.1 | SLAAC | Server |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | ASW1 ports | DSW1 ports |
|---|---|---|---|---|---|
| 10 | USERS | 10.0.10.0/24 | DSW1 Vlan10 | Gi0/1 | trunk Gi0/1 |
| 40 | PRINTERS | 10.0.40.0/24 | DSW1 Vlan40 | Gi0/2 | trunk Gi0/1 |
| 99 | MGMT | 10.0.99.0/24 | DSW1 Vlan99 | SVI | trunk Gi0/1 |
| 666 | BLACKHOLE | — | — | Gi0/3, Gi1/0–3 (shut) | Gi0/2–3, Gi1/0–3 (shut) |
| 999 | NATIVE-UNUSED | — | — | trunk native | trunk native |

## 7. Configuration Files

| Device | Final solution |
|---|---|
| DSW1 | [configs/final/DSW1.cfg](configs/final/DSW1.cfg) |
| ASW1 | [configs/final/ASW1.cfg](configs/final/ASW1.cfg) |
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |

Start from factory defaults. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — VLANs and trunk on both switches.** Create VLANs 10, 40, 99, 666, 999
(VTP transparent) and build the Gi0/1–Gi0/0 trunk exactly as in Module 06.
Assign ASW1 Gi0/1 to VLAN 10 and Gi0/2 to VLAN 40.

**Task 2 — Enable routing on DSW1.**

```text
ip routing
ipv6 unicast-routing
```

**Task 3 — SVIs.**

```text
interface Vlan10
 ip address 10.0.10.1 255.255.255.0
 ipv6 address fe80::1 link-local
 ipv6 address 2001:db8:0:10::1/64
 no shutdown
interface Vlan40
 ip address 10.0.40.1 255.255.255.0
 ipv6 address fe80::1 link-local
 ipv6 address 2001:db8:0:40::1/64
 no shutdown
interface Vlan99
 ip address 10.0.99.1 255.255.255.0
 no shutdown
```

**Task 4 — Routed uplink.**

```text
interface GigabitEthernet0/0
 no switchport
 ip address 10.255.0.2 255.255.255.252
 ipv6 address fe80::2 link-local
 ipv6 address 2001:db8:ffff:1::2/64
```

**Task 5 — Default routes on DSW1, return routes on R1.**

```text
DSW1(config)# ip route 0.0.0.0 0.0.0.0 10.255.0.1
DSW1(config)# ipv6 route ::/0 GigabitEthernet0/0 fe80::1
R1(config)# ip route 10.0.0.0 255.255.0.0 10.255.0.2
R1(config)# ipv6 route 2001:db8::/48 GigabitEthernet0/0 fe80::2
```

R1's summary 10.0.0.0/16 also covers its own 10.0.100.0/24, but the connected
/24 is more specific and wins (longest prefix match).

**Task 6 — Management of ASW1.** `interface Vlan99` → `ip address 10.0.99.11 255.255.255.0`,
`ip default-gateway 10.0.99.1`.

**Task 7 — Hosts.** Configure IPv4 per the table; `ip auto` for SLAAC.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip route` | DSW1 | `C` routes for 10.0.10.0/24, 10.0.40.0/24, 10.0.99.0/24, 10.255.0.0/30; `S*` default via 10.255.0.1; "Gateway of last resort is 10.255.0.1" |
| `show ipv6 route` | DSW1 | Connected /64s and `S ::/0 via FE80::1, GigabitEthernet0/0` |
| `show ip interface brief \| include Vlan\|0/0` | DSW1 | SVIs up/up, Gi0/0 up/up with IP |
| `show interfaces Gi0/0 switchport` | DSW1 | `Switchport: Disabled` (routed port) |
| `show interfaces trunk` | DSW1, ASW1 | Trunk with VLANs 10, 40, 99 forwarding, native 999 |
| `show ip route static` | R1 | `S 10.0.0.0/16 [1/0] via 10.255.0.2` |
| PC-A `ping 10.0.40.21`, `ping 10.0.100.10` | PC-A | Inter-VLAN and routed-uplink reachability |
| PC-A `trace 10.0.100.10` | PC-A | Hops 10.0.10.1 → 10.255.0.1 → SRV1 |
| R1 `ping 10.0.99.11` | R1 | Management of ASW1 from outside its subnet |

## 10. Expected Output

Representative output:

```text
DSW1# show ip route | begin Gateway
Gateway of last resort is 10.255.0.1 to network 0.0.0.0

S*    0.0.0.0/0 [1/0] via 10.255.0.1
      10.0.0.0/8 is variably subnetted, 8 subnets, 3 masks
C        10.0.10.0/24 is directly connected, Vlan10
L        10.0.10.1/32 is directly connected, Vlan10
C        10.0.40.0/24 is directly connected, Vlan40
L        10.0.40.1/32 is directly connected, Vlan40
C        10.0.99.0/24 is directly connected, Vlan99
L        10.0.99.1/32 is directly connected, Vlan99
C        10.255.0.0/30 is directly connected, GigabitEthernet0/0
L        10.255.0.2/32 is directly connected, GigabitEthernet0/0
```

```text
DSW1# show interfaces GigabitEthernet0/0 switchport
Name: Gi0/0
Switchport: Disabled
```

```text
PC-A> trace 10.0.100.10
trace to 10.0.100.10, 8 hops max, press Ctrl+C to stop
 1   10.0.10.1     1.402 ms  1.155 ms  1.120 ms
 2   10.255.0.1    2.530 ms  2.211 ms  2.187 ms
 3   *10.0.100.10  3.410 ms (ICMP type:3, code:3, Destination port unreachable)
```

## 11. Troubleshooting Scenarios

**Fault A — `ip routing` disabled**

- *Break it:* DSW1 `no ip routing`.
- *Symptoms:* PC-A can ping 10.0.10.1 but not PRN1 or SRV1. `show ip route` on DSW1 shows "Default gateway is not set" and no routing table; the static default route is removed from the configuration.
- *Diagnose:* `show running-config | include ip routing`.
- *Root cause:* without `ip routing` a Catalyst switch only uses SVIs for management.
- *Fix:* `ip routing` and re-enter `ip route 0.0.0.0 0.0.0.0 10.255.0.1`.

**Fault B — SVI down because the VLAN has no active port (autostate)**

- *Break it:* on DSW1 `interface Gi0/1` → `switchport trunk allowed vlan remove 40`.
- *Symptoms:* `%LINEPROTO-5-UPDOWN: Line protocol on Interface Vlan40, changed state to down`; route 10.0.40.0/24 disappears; PRN1 unreachable.
- *Diagnose:* `show interfaces vlan 40` → "up, line protocol is down"; `show interfaces trunk` — VLAN 40 not allowed; DSW1 has no other port in VLAN 40.
- *Root cause:* an SVI needs at least one forwarding Layer 2 port in its VLAN.
- *Fix:* `switchport trunk allowed vlan add 40`.

**Fault C — Missing return route on R1**

- *Break it:* R1 `no ip route 10.0.0.0 255.255.0.0 10.255.0.2`.
- *Symptoms:* PC-A → SRV1 fails; DSW1 → SRV1 succeeds when sourced from 10.255.0.2 but fails with `ping 10.0.100.10 source vlan 10`.
- *Diagnose:* `show ip route 10.0.10.11` on R1 → "% Subnet not in table".
- *Fix:* restore the summary route.

**Fault D — Uplink left as a switchport**

- *Break it:* DSW1 `interface Gi0/0` → `switchport`.
- *Symptoms:* the IP address is removed; `C 10.255.0.0/30` disappears; the default route becomes unusable.
- *Diagnose:* `show interfaces Gi0/0 switchport` → "Switchport: Enabled".
- *Fix:* `no switchport` and re-apply the IPv4/IPv6 addresses.

## 12. Final Solution

DSW1 routes VLANs 10, 40 and 99 with SVIs in hardware (IPv4 and IPv6), reaches
R1 over a routed point-to-point port and uses default routes towards R1. R1
returns traffic with a 10.0.0.0/16 and 2001:db8::/48 summary. ASW1 is a pure
Layer 2 access switch managed in VLAN 99. Configs: [DSW1.cfg](configs/final/DSW1.cfg) ·
[ASW1.cfg](configs/final/ASW1.cfg) · [R1.cfg](configs/final/R1.cfg).

## 13. Lessons Learned

- `ip routing` is off by default on Catalyst switches — the most common reason SVIs "do not route".
- SVIs follow the VLAN's health (autostate); an unexpected `up/down` SVI usually points to a VLAN or trunk issue.
- Routed ports give clean point-to-point Layer 3 links with no STP dependency.
- Summarised return routes keep the upstream router simple — design addressing so that a site fits one prefix.
- Compared with ROAS, traffic between VLANs never leaves DSW1, so the uplink only carries north-south traffic.

> **ملاحظة:** الـ SVI لا تعمل (up/up) إلا إذا كان في الـ VLAN منفذ واحد نشط على الأقل، سواء Access أو Trunk يسمح بها.

## 14. Cleanup and Reset

1. Remove routing from DSW1 if the switch is reused as Layer 2 only: `no ip route 0.0.0.0 0.0.0.0 10.255.0.1`, `no ipv6 route ::/0 GigabitEthernet0/0 fe80::1`, `no interface Vlan10` / `Vlan40`, `default interface GigabitEthernet0/0`, `no ip routing`, `no ipv6 unicast-routing`.
2. On R1 remove the summary return routes: `no ip route 10.0.0.0 255.255.0.0 10.255.0.2` and `no ipv6 route 2001:db8::/48 GigabitEthernet0/0 fe80::2`.
3. Full reset: on every device `write erase`, on the switches also `delete flash:vlan.dat`, then `reload` without saving. Clear the hosts with `clear ip` / `clear ipv6` (VPCS).
4. GNS3: stop the nodes and delete the project in the GUI, or rebuild clean with `python3 tools/gns3_lab.py build ccna/07-inter-vlan-routing/labs/ccna-lab-07-02-multilayer-switch-svi --replace`. CML: Stop → Wipe → Delete the lab.
