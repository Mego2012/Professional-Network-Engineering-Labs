# Lab 04-01 — Dual-Stack IPv4 and IPv6 Addressing with SLAAC and EUI-64

| Item | Value |
|---|---|
| Lab ID | `ccna-lab-04-01-dual-stack-addressing` |
| Track / Module | CCNA — [04 IPv4 and IPv6 Addressing](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Beginner |
| Estimated time | 90 minutes |
| Platforms | Packet Tracer, GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9 / IOSvL2 15.2 images (CML licence or own images; CML-Free uses IOL) or free Packet Tracer; free VPCS/Linux hosts — details in section 3 |
| Exam mapping | CCNA 200-301 v1.1 — 1.6, 1.8, 1.9, 1.10 |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Configure IPv4 and IPv6 on the same router interfaces (dual stack).
- Use three IPv6 assignment methods on routers: static GUA, prefix with modified EUI-64, and manual link-local.
- Let hosts autoconfigure with SLAAC and compare with a statically addressed host.
- Calculate an EUI-64 interface ID by hand and confirm it on the router.
- Verify connected/local routes, Neighbor Discovery caches and end-to-end IPv4/IPv6 reachability, including from client operating systems.

## 2. Scenario

The company is deploying IPv6 alongside IPv4 at HQ (site 0) and Branch 1
(site 1), following the academy addressing standard: `10.<site>.<vlan>.0/24` and
`2001:db8:<site>:<vlan>::/64`. Users must receive IPv6 automatically (SLAAC),
servers use static addresses, and engineers want every router gateway to be the
easy-to-type link-local `fe80::1`, so that host routing tables and static routes
are readable.

## 3. Required Devices

| Device | Role | GNS3 / EVE-NG / CML image | Packet Tracer model | Qty |
|---|---|---|---|---|
| R1 | HQ router | Cisco IOSv 15.9 | ISR 4331 | 1 |
| R2 | Branch router | Cisco IOSv 15.9 | ISR 4331 | 1 |
| SW1 | HQ access switch | Cisco IOSvL2 15.2 | Catalyst 2960-24TT | 1 |
| PC1, PC2, PC3 | Hosts | VPCS (supports `ip auto`) or Linux | PC-PT | 3 |

> **Packet Tracer mapping:** ISR 4331 `Gi0/0/0` = `Gi0/0`, `Gi0/0/1` = `Gi0/1`.
> On PT PCs choose *IPv6 Configuration → Automatic* for SLAAC. If a PT router
> rejects `ipv6 address fe80::1 link-local`, update to Packet Tracer 8.x. The 2960
> forwards IPv6 frames at Layer 2 without any configuration.

> **Requirements and licensing** (also in `lab.yaml`):
>
> - Cisco IOSv 15.9 (CML reference platform image; CML-Free substitutes IOL) or Packet Tracer ISR 4331 (free with a Cisco Networking Academy account)
> - Cisco IOSvL2 15.2 (CML reference platform image; CML-Free substitutes IOL-L2) or Packet Tracer Catalyst 2960
> - VPCS (free; supports SLAAC with `ip auto`) or a Linux container/VM (free); Packet Tracer PC-PT
> - One emulator: GNS3 2.2 (free), EVE-NG Community (free), Cisco CML 2.x (CML-Free is limited to 5 running nodes) or Packet Tracer 8.x (free)
> - Cisco IOSv/IOSvL2 images are licensed Cisco software (included with a CML licence); Packet Tracer and VPCS are free, so the lab can be completed at no cost in Packet Tracer.

## 4. Topology

```mermaid
flowchart LR
    PC1["PC1<br/>10.0.10.11<br/>IPv6 SLAAC"] -- Gi0/1 --- SW1
    PC2["PC2<br/>10.0.10.12<br/>2001:db8:0:10::12"] -- Gi0/2 --- SW1
    SW1["SW1<br/>Vlan1 10.0.10.2"] -- "Gi0/0 — Gi0/0<br/>10.0.10.0/24<br/>2001:db8:0:10::/64" --- R1["R1<br/>Lo0 10.0.0.1 / 2001:db8::1"]
    R1 -- "Gi0/1 — Gi0/1<br/>10.255.1.0/30<br/>2001:db8:ffff:1::/64<br/>R1 EUI-64, R2 ::2" --- R2["R2<br/>Lo0 10.1.0.2 / 2001:db8::2"]
    R2 -- "Gi0/0<br/>10.1.10.0/24<br/>2001:db8:1:10::/64" --- PC3["PC3<br/>10.1.10.13<br/>IPv6 SLAAC"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | IPv6 global | IPv6 link-local | Description |
|---|---|---|---|---|---|
| R1 | Gi0/0 | 10.0.10.1/24 | 2001:db8:0:10::1/64 (static) | fe80::1 | HQ LAN gateway |
| R1 | Gi0/1 | 10.255.1.1/30 | 2001:db8:ffff:1:&lt;EUI-64&gt;/64 | fe80::1 | To R2 |
| R1 | Lo0 | 10.0.0.1/32 | 2001:db8::1/128 | auto | Loopback |
| R2 | Gi0/1 | 10.255.1.2/30 | 2001:db8:ffff:1::2/64 | fe80::2 | To R1 |
| R2 | Gi0/0 | 10.1.10.1/24 | 2001:db8:1:10::1/64 | fe80::1 | Branch LAN gateway |
| R2 | Lo0 | 10.1.0.2/32 | 2001:db8::2/128 | auto | Loopback |
| SW1 | Vlan1 | 10.0.10.2/24 (gw 10.0.10.1) | — | — | Management (IPv4 only) |
| PC1 | eth0 | 10.0.10.11/24 gw .1 | SLAAC from 2001:db8:0:10::/64 | auto | Gateway fe80::1 learned from RA |
| PC2 | eth0 | 10.0.10.12/24 gw .1 | 2001:db8:0:10::12/64 | auto | Gateway fe80::1 (static) |
| PC3 | eth0 | 10.1.10.13/24 gw .1 | SLAAC from 2001:db8:1:10::/64 | auto | Gateway fe80::1 learned from RA |

## 6. VLAN Table

Not applicable — each LAN is a single broadcast domain in VLAN 1; the
addressing plan reserves VLAN number 10 in the third octet / fourth hextet so the
same subnets can be moved into VLAN 10 later without renumbering.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| R1 | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/final/R2.cfg](configs/final/R2.cfg) |
| SW1 | [configs/final/SW1.cfg](configs/final/SW1.cfg) |

Start from factory-default devices. Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — IPv4 first.** Configure the IPv4 addresses from the table on R1, R2,
SW1 and the hosts; verify each directly connected ping (PC1 → 10.0.10.1, R1 → 10.255.1.2).

**Task 2 — Enable IPv6 routing on both routers.**

```text
ipv6 unicast-routing
```

Without it, routers neither forward IPv6 nor send Router Advertisements.

**Task 3 — LAN interfaces: static GUA and manual link-local.**

```text
interface GigabitEthernet0/0
 ipv6 address fe80::1 link-local
 ipv6 address 2001:db8:0:10::1/64
```

**Task 4 — Point-to-point: EUI-64 on R1, static on R2.**

```text
R1(config)# interface GigabitEthernet0/1
R1(config-if)# ipv6 address fe80::1 link-local
R1(config-if)# ipv6 address 2001:db8:ffff:1::/64 eui-64
R2(config)# interface GigabitEthernet0/1
R2(config-if)# ipv6 address fe80::2 link-local
R2(config-if)# ipv6 address 2001:db8:ffff:1::2/64
```

Note that both R1 interfaces use `fe80::1`: a link-local address only has to be
unique on its own link.

**Task 5 — Predict the EUI-64 address.** Read R1's MAC with
`show interfaces Gi0/1 | include address`. Example: `5254.0012.0101` →
insert `FFFE` → `5254:00ff:fe12:0101` → flip bit 7 of `52` → `5054:00ff:fe12:0101`.
Predicted address: `2001:db8:ffff:1:5054:ff:fe12:101`. Compare with `show ipv6 interface brief`.

**Task 6 — Loopbacks and static routes** (preview of [Module 09](../../../09-static-routing/README.md)):

```text
R1(config)# ip route 10.1.0.0 255.255.0.0 10.255.1.2
R1(config)# ipv6 route 2001:db8:1::/48 GigabitEthernet0/1 fe80::2
R1(config)# ipv6 route 2001:db8::2/128 GigabitEthernet0/1 fe80::2
R2(config)# ip route 10.0.0.0 255.255.0.0 10.255.1.1
R2(config)# ipv6 route 2001:db8::/48 GigabitEthernet0/1 fe80::1
```

A link-local next hop **must** be paired with the outgoing interface.

**Task 7 — Hosts.**

```text
PC1> ip 10.0.10.11/24 10.0.10.1
PC1> ip auto                                  ! SLAAC
PC2> ip 10.0.10.12/24 10.0.10.1
PC2> ip 2001:db8:0:10::12/64                  ! VPCS uses the RA router as gateway
PC3> ip 10.1.10.13/24 10.1.10.1
PC3> ip auto
```

Linux equivalents: `sudo sysctl net.ipv6.conf.eth0.accept_ra=1` (SLAAC) or
`sudo ip -6 address add 2001:db8:0:10::12/64 dev eth0 && sudo ip -6 route add default via fe80::1 dev eth0`.
Windows: `netsh interface ipv6 add address "Ethernet" 2001:db8:0:10::12/64` and
`netsh interface ipv6 add route ::/0 "Ethernet" fe80::1`.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ipv6 interface brief` | R1, R2 | Each interface lists link-local `FE80::1`/`FE80::2` and its global address |
| `show ipv6 interface Gi0/0` | R1 | Joined groups FF02::1, FF02::2, FF02::1:FF00:1; "hosts use stateless autoconfig for addresses" |
| `show ipv6 route` | R1 | `C 2001:DB8:0:10::/64`, `L 2001:DB8:0:10::1/128`, `S 2001:DB8:1::/48 via FE80::2, Gi0/1` |
| `show ip route` | R2 | Connected, local and `S 10.0.0.0/16 [1/0] via 10.255.1.1` |
| `show ipv6 neighbors` | R1 | PC1/PC2 global and link-local addresses, state REACH/STALE |
| `show ip` (VPCS) / `ip -6 addr` / `ipconfig /all` | PC1 | SLAAC GUA in 2001:db8:0:10::/64; IPv6 gateway fe80::1 |
| `ping 2001:db8:1:10:<PC3-ID>` | PC1 | End-to-end IPv6 |
| `ping ipv6 fe80::2` → `Output Interface: GigabitEthernet0/1` | R1 | Link-local reachability needs an interface |
| `traceroute 2001:db8::2` | R1 | One hop via the static route |

## 10. Expected Output

Representative output (EUI-64 values depend on the MAC address):

```text
R1# show ipv6 interface brief
GigabitEthernet0/0     [up/up]
    FE80::1
    2001:DB8:0:10::1
GigabitEthernet0/1     [up/up]
    FE80::1
    2001:DB8:FFFF:1:5054:FF:FE12:101
GigabitEthernet0/2     [administratively down/down]
    unassigned
GigabitEthernet0/3     [administratively down/down]
    unassigned
Loopback0              [up/up]
    FE80::5054:FF:FE12:100
    2001:DB8::1
```

```text
R1# show ipv6 route
IPv6 Routing Table - default - 8 entries
S   2001:DB8::2/128 [1/0]
     via FE80::2, GigabitEthernet0/1
LC  2001:DB8::1/128 [0/0]
     via Loopback0, receive
C   2001:DB8:0:10::/64 [0/0]
     via GigabitEthernet0/0, directly connected
L   2001:DB8:0:10::1/128 [0/0]
     via GigabitEthernet0/0, receive
S   2001:DB8:1::/48 [1/0]
     via FE80::2, GigabitEthernet0/1
C   2001:DB8:FFFF:1::/64 [0/0]
     via GigabitEthernet0/1, directly connected
L   2001:DB8:FFFF:1:5054:FF:FE12:101/128 [0/0]
     via GigabitEthernet0/1, receive
L   FF00::/8 [0/0]
     via Null0, receive
```

```text
PC1> show ipv6
NAME              : PC1[1]
LINK-LOCAL SCOPE  : fe80::250:79ff:fe66:6801/64
GLOBAL SCOPE      : 2001:db8:0:10:2050:79ff:fe66:6801/64
ROUTER LINK-LAYER : 52:54:00:12:01:00
```

```text
R1# show ipv6 neighbors
IPv6 Address                              Age Link-layer Addr State Interface
2001:DB8:0:10:2050:79FF:FE66:6801           0 0050.7966.6801  REACH Gi0/0
FE80::250:79FF:FE66:6801                    0 0050.7966.6801  REACH Gi0/0
FE80::2                                     1 5254.0012.0201  STALE Gi0/1
```

## 11. Troubleshooting Scenarios

**Fault A — IPv6 routing disabled**

- *Break it:* on R2 `no ipv6 unicast-routing`.
- *Symptoms:* PC3 keeps only its link-local address (no SLAAC GUA after re-running `ip auto`); IPv6 pings between sites fail while IPv4 works. IOS also removes the IPv6 static routes from the config when routing is disabled.
- *Diagnose:* `show ipv6 interface Gi0/0` no longer says "hosts use stateless autoconfig"; `show ipv6 route` lacks static routes.
- *Root cause:* without IPv6 routing IOS behaves as a host: no RAs, no forwarding.
- *Fix:* `ipv6 unicast-routing`, then re-add the `ipv6 route` statement.

**Fault B — Link-local next hop without interface**

- *Break it:* on R1 `no ipv6 route 2001:db8:1::/48 GigabitEthernet0/1 fe80::2`, then try `ipv6 route 2001:db8:1::/48 fe80::2`.
- *Symptoms:* `% Interface has to be specified for a link-local nexthop`; branch IPv6 is unreachable.
- *Root cause:* fe80::2 could exist on every link, so IOS needs the exit interface.
- *Fix:* `ipv6 route 2001:db8:1::/48 GigabitEthernet0/1 fe80::2`.

**Fault C — Duplicate address**

- *Break it:* configure PC2 with `2001:db8:0:10::1/64` (the router's address).
- *Symptoms:* the host's DAD detects the duplicate (VPCS/Linux log "duplicate address detected"; Windows shows "Duplicate"), the address is unusable.
- *Diagnose:* `show ipv6 neighbors` on R1, host address state (`ip -6 addr` shows `dadfailed`).
- *Fix:* restore `2001:db8:0:10::12/64`.

**Fault D — Wrong IPv4 mask on R2 LAN**

- *Break it:* R2 Gi0/0 `ip address 10.1.10.1 255.255.255.128`; PC3 address 10.1.10.200.
- *Symptoms:* PC3 cannot reach its gateway over IPv4 but IPv6 works.
- *Diagnose:* `show ip interface brief` and `show ip route connected` show 10.1.10.0/25 — .200 is outside the router's subnet.
- *Fix:* restore /24.

## 12. Final Solution

Both routers run dual stack with `ipv6 unicast-routing`. LAN gateways use static
GUAs `::1` and link-local `fe80::1`; the transit link uses EUI-64 on R1 and
`::2` on R2 with link-locals fe80::1/fe80::2; loopbacks follow the addressing
standard. Hosts use SLAAC (PC1, PC3) or static (PC2) IPv6 with gateway fe80::1.
Summarised static routes (10.0.0.0/16, 10.1.0.0/16, 2001:db8::/48, 2001:db8:1::/48)
provide end-to-end reachability. Configs: [R1.cfg](configs/final/R1.cfg) ·
[R2.cfg](configs/final/R2.cfg) · [SW1.cfg](configs/final/SW1.cfg).

## 13. Lessons Learned

- `ipv6 unicast-routing` is the first IPv6 command on any router; without it there are no RAs and no forwarding.
- Manual link-local addresses (fe80::1 on every gateway) make host gateways and static routes easy to read and survive NIC replacement.
- EUI-64 is predictable but exposes the MAC; operating systems usually randomise SLAAC interface IDs.
- Every IPv6 interface has at least two addresses (link-local + global) and joins several multicast groups.
- IPv4 and IPv6 are independent: a fault in one stack does not break the other — test both.

> **ملاحظة:** عنوان Link-local يجب أن يكون فريداً على الوصلة فقط، لذلك يمكن استخدام fe80::1 على كل واجهات الراوتر.

## 14. Cleanup and Reset

1. **Reset the hosts.** VPCS: `clear ip`, `clear ipv6` and restart the node; Linux:
   `sudo ip -6 address flush dev eth0 scope global` and `sudo ip address flush dev eth0`. SLAAC addresses
   otherwise survive until their lifetimes expire.
2. **Reset the routers and switch.** This lab has no `configs/initial`; the starting point is a blank
   device. On R1, R2 and SW1 run `write erase` and `reload` (answer `no` to *Save?*). Clear neighbour
   caches if you keep the devices running: `clear ipv6 neighbors`, `clear arp-cache`.
3. **Emulator project.** GNS3: delete the project (GUI or `python3 tools/gns3_launcher.py`) or rebuild it
   with `python3 tools/gns3_lab.py build <lab-dir> --server http://<gns3>:80 --replace`. CML: stop, wipe and
   delete the lab. Packet Tracer: close without saving.
