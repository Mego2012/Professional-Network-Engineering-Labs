# Lab 02-03 — EIGRP VRF-Lite Fault Hunt: Two Tenants, IPv4 and IPv6 Address Families, Authentication and BFD

**Scope:** Exam — ENARSI 300-410 v1.1 (1.7 VRF-Lite, 1.9.a and 1.9.b EIGRP in VRF and global, 1.8 BFD); ENCOR 350-401 v1.2 2.2.a.

| Item | Value |
|---|---|
| Lab ID | `enarsi-lab-02-03-eigrp-vrf-lite-dual-stack-fault-hunt` |
| Track / Module | CCNP ENARSI — [02 Advanced EIGRP](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Catalyst 8000V IOS XE 17.9+ (CML reference image; CML-Free uses IOL-XE). 3 nodes — fits CML-Free |
| Exam mapping | ENARSI 300-410 v1.1 — 1.7, 1.9.a, 1.9.b, 1.8; ENCOR 350-401 v1.2 — 2.2.a |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

Prerequisite: [02-02](../enarsi-lab-02-02-eigrp-classic-named-dual-stack-metrics/README.md) (named-mode address families).
Next: [02-04](../enarsi-lab-02-04-eigrp-dual-metrics-ucmp-fault-hunt/README.md).

## 1. Objective

- Configure and verify VRF-Lite: VRF definitions with IPv4 and IPv6 address families, 802.1Q subinterfaces per VRF, per-VRF routing tables and VRF-aware ping/traceroute.
- Run EIGRP named mode with a global IPv4 AF plus IPv4 and IPv6 AFs per VRF, each with its own AS number, router ID and authentication.
- Troubleshoot EIGRP neighbor failures that exist in one VRF or one address family only.
- Attach BFD to EIGRP in a VRF and find a one-sided BFD configuration.
- Prove that two tenants with identical addressing stay isolated.

## 2. Scenario

A managed-service provider connects two tenants between site 1 (R1) and site 3 (R3) across its core router R2 without MPLS: VRF-Lite with one
802.1Q subinterface per tenant on each link. Both tenants were given the same addressing plan (192.168.n.0/24 and 2001:db8:a:n::/64 per site,
and the same transit subnets), so isolation must come from the VRFs. The provider's own management loopbacks live in the global table.

| Element | BLUE | RED | Global |
|---|---|---|---|
| VLAN on each link | 10 | 20 | untagged |
| EIGRP AS (named instance VRF-LAB) | 10 (IPv4 + IPv6) | 20 (IPv4 + IPv6) | 1 (IPv4) |
| Authentication | HMAC-SHA-256 | MD5 key chain RED-KEYS | none (management only) |
| BFD (IPv4 AFs) | yes | yes | no |

After the provisioning script ran, BLUE has no IPv4 routes between sites, RED has nothing between sites at all, and the operations team says "BFD shows one session too few".
The configs you get are in `configs/initial/`.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| R1 | Site 1 edge | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |
| R2 | Provider core | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |
| R3 | Site 3 edge | Catalyst 8000V 17.9+ (or IOL-XE) | 1 |

Subinterfaces work on the emulator's virtual links without any switch; on IOL-XE the physical names become `Ethernet0/0`, `Ethernet0/1`.

## 4. Topology

```mermaid
flowchart LR
    R1["R1 site 1<br/>Lo0 10.0.0.1 (global)<br/>Lo10 BLUE 192.168.1.0/24<br/>Lo20 RED 192.168.1.0/24"] -- "Gi1 — Gi1<br/>untagged 10.255.121.0/30 (global)<br/>.10 BLUE / .20 RED: 10.255.12.0/30, 2001:db8:ffff:12::/64" --- R2["R2 core<br/>Lo0 10.0.0.2"]
    R2 -- "Gi2 — Gi1<br/>untagged 10.255.231.0/30 (global)<br/>.10 BLUE / .20 RED: 10.255.23.0/30, 2001:db8:ffff:23::/64" --- R3["R3 site 3<br/>Lo0 10.0.0.3 (global)<br/>Lo10 BLUE 192.168.3.0/24<br/>Lo20 RED 192.168.3.0/24"]
```

## 5. IP Addressing Table

| Device | Interface | VRF | IPv4 | IPv6 / link-local |
|---|---|---|---|---|
| R1 | Lo0 | global | 10.0.0.1/32 | — |
| R1 | Lo10 / Lo20 | BLUE / RED | 192.168.1.1/24 (both) | 2001:db8:a:1::1/64 (both) |
| R1 | Gi1 | global | 10.255.121.1/30 | — |
| R1 | Gi1.10 / Gi1.20 | BLUE / RED | 10.255.12.1/30 (both) | 2001:db8:ffff:12::1/64, FE80::1 (both) |
| R2 | Lo0 | global | 10.0.0.2/32 | — |
| R2 | Gi1 / Gi2 | global | 10.255.121.2/30, 10.255.231.1/30 | — |
| R2 | Gi1.10 / Gi1.20 | BLUE / RED | 10.255.12.2/30 (both) | 2001:db8:ffff:12::2/64, FE80::2 |
| R2 | Gi2.10 / Gi2.20 | BLUE / RED | 10.255.23.1/30 (both) | 2001:db8:ffff:23::1/64, FE80::2 |
| R3 | Lo0 | global | 10.0.0.3/32 | — |
| R3 | Lo10 / Lo20 | BLUE / RED | 192.168.3.1/24 (both) | 2001:db8:a:3::1/64 (both) |
| R3 | Gi1 | global | 10.255.231.2/30 | — |
| R3 | Gi1.10 / Gi1.20 | BLUE / RED | 10.255.23.2/30 (both) | 2001:db8:ffff:23::2/64, FE80::3 (both) |

## 6. VLAN Table

| VLAN (802.1Q tag) | Name / VRF | Subnets | Interfaces |
|---|---|---|---|
| untagged | Global (provider management) | 10.255.121.0/30, 10.255.231.0/30 | Gi1 on R1/R2/R3, Gi2 on R2 |
| 10 | BLUE | 10.255.12.0/30, 10.255.23.0/30 + IPv6 /64s | Gi1.10, Gi2.10 |
| 20 | RED | identical to BLUE | Gi1.20, Gi2.20 |

## 7. Configuration Files

| Device | Start state (faulty) | Final solution |
|---|---|---|
| R1 | [configs/initial/R1.cfg](configs/initial/R1.cfg) | [configs/final/R1.cfg](configs/final/R1.cfg) |
| R2 | [configs/initial/R2.cfg](configs/initial/R2.cfg) | [configs/final/R2.cfg](configs/final/R2.cfg) |
| R3 | [configs/initial/R3.cfg](configs/initial/R3.cfg) | [configs/final/R3.cfg](configs/final/R3.cfg) |

## 8. Implementation Steps

**Task 1 — Understand the VRF-Lite build (read before you fix).** In the final configs identify, for R2:

1. `vrf definition BLUE` with `address-family ipv4` and `address-family ipv6` — without the IPv6 AF in the VRF, no IPv6 address can be configured on a BLUE interface.
2. `interface GigabitEthernet1.10` → `encapsulation dot1Q 10` → `vrf forwarding BLUE` **before** the addresses (applying `vrf forwarding` later removes every IP address on the interface).
3. `router eigrp VRF-LAB` → `address-family ipv4 unicast vrf BLUE autonomous-system 10` — one AF per VRF and per protocol family, each with its own AS, router ID and `af-interface` settings.

**Task 2 — Baseline per table.** Load the initial configs, wait one minute, then on every router:

```text
show vrf
show ip vrf interfaces
show eigrp address-family ipv4 neighbors
show eigrp address-family ipv4 vrf BLUE neighbors
show eigrp address-family ipv4 vrf RED neighbors
show eigrp address-family ipv6 vrf BLUE neighbors
show eigrp address-family ipv6 vrf RED neighbors
show bfd neighbors vrf BLUE
show bfd neighbors vrf RED
```

Build a table "VRF × AF × link → neighbor up?" — six adjacencies per VRF are expected (2 links × 2 AFs, counted on both ends). Mark every gap.

**Task 3 — Fix RED.**

1. `show ip vrf interfaces RED` on R2: is Gi2.20 listed? An interface that is missing here is in the global table — `show ip interface brief | include 2.20` shows it still has an address. Put it in the VRF and re-enter its IPv4 and IPv6 addresses.
2. With the interface fixed, RED IPv4 R2–R3 still fails. Compare `show eigrp protocols vrf RED` on R2 and R3 (AS numbers). Named-mode AFs cannot change AS in place: `no address-family ipv4 unicast vrf RED autonomous-system 21` and re-create it with AS 20 and its settings.
3. RED IPv4 now works between sites, IPv6 does not: `show eigrp address-family ipv6 vrf RED neighbors` on R2 is empty — check `show running-config | section router eigrp` for the IPv6 RED AF.

**Task 4 — Fix BLUE.**

1. BLUE IPv6 is up between all routers, BLUE IPv4 R2–R3 is down. `show eigrp address-family ipv4 vrf BLUE interfaces detail GigabitEthernet2.10` on R2 versus `… GigabitEthernet1.10` on R3: compare the authentication mode.
2. `debug eigrp packets hello` (then `undebug all`) on R2 shows hellos from 10.255.23.2 rejected for authentication. Fix R3's BLUE IPv4 AF to HMAC-SHA-256.

**Task 5 — BFD in the VRFs.** `show bfd neighbors vrf BLUE details` on R2 lists a session to R3 but not to R1. On R1 `show running-config interface GigabitEthernet1.10`
— the EIGRP client (`af-interface … bfd`) is configured, the interface timers are not, so no session can start. Add `bfd interval 300 min_rx 300 multiplier 3`.
Confirm with `show bfd neighbors vrf BLUE details` that the registered protocol is EIGRP.

**Task 6 — Prove isolation and reachability.**

1. `ping vrf BLUE 192.168.3.1 source Loopback10` and `ping vrf RED 192.168.3.1 source Loopback20` on R1 — both succeed and each reply comes from a different VRF's Loopback on R3.
2. `ping vrf BLUE 2001:db8:a:3::1 source Loopback10` and the RED equivalent.
3. `show ip route vrf BLUE` and `show ip route vrf RED` on R2: identical prefixes, different tables. `show ip route 192.168.3.0` (global) on R2: `% Network not in table`.
4. `traceroute vrf RED 192.168.3.1 source Loopback20` on R1: two hops via 10.255.12.2 — inside RED.
5. Global: `ping 10.0.0.3 source Loopback0` on R1 succeeds; `ping vrf BLUE 10.0.0.3` fails — management is not reachable from tenants.

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show ip vrf interfaces` | R2 | Gi1.10/Gi2.10 in BLUE, Gi1.20/Gi2.20 in RED |
| `show eigrp address-family ipv4 vrf RED neighbors` | R2 | Neighbors 10.255.12.1 and 10.255.23.2 in AS 20 |
| `show eigrp address-family ipv6 vrf RED neighbors` | R2 | Link-local neighbors FE80::1 and FE80::3 |
| `show eigrp address-family ipv4 vrf BLUE interfaces detail` | R2, R3 | `Authentication mode is HMAC-SHA-256` on both ends |
| `show eigrp protocols vrf RED` | R3 | IPv4 and IPv6 AFs in AS 20, router ID 10.0.0.3 |
| `show bfd neighbors vrf BLUE` | R2 | Two sessions Up (R1, R3) |
| `show ip route vrf RED eigrp` | R1 | `D 192.168.3.0/24` and `D 10.255.23.0/30` via 10.255.12.2 |
| `show ipv6 route vrf BLUE eigrp` | R1 | `D 2001:db8:a:3::/64` and `D 2001:db8:ffff:23::/64` |
| `show ip route eigrp` | R1 | Global table: only 10.0.0.2, 10.0.0.3 and 10.255.231.0/30 |
| `ping vrf BLUE/RED …` | R1 | Tenant reachability per VRF |

## 10. Expected Output

Representative output after all fixes:

```text
R2# show ip vrf interfaces
Interface              IP-Address      VRF                              Protocol
Gi1.10                 10.255.12.2     BLUE                             up
Gi2.10                 10.255.23.1     BLUE                             up
Gi1.20                 10.255.12.2     RED                              up
Gi2.20                 10.255.23.1     RED                              up
```

```text
R2# show eigrp address-family ipv4 vrf RED neighbors
EIGRP-IPv4 VR(VRF-LAB) Address-Family Neighbors for AS(20)
           VRF(RED)
H   Address                 Interface              Hold Uptime   SRTT   RTO  Q  Seq
                                                   (sec)         (ms)       Cnt Num
1   10.255.23.2             Gi2.20                   13 00:03:12    2   100  0  6
0   10.255.12.1             Gi1.20                   12 00:21:40    1   100  0  9
```

```text
R1# show ip route vrf RED eigrp

Routing Table: RED
      10.0.0.0/8 is variably subnetted, 3 subnets, 2 masks
D        10.255.23.0/30 [90/15360] via 10.255.12.2, 00:03:05, GigabitEthernet1.20
      192.168.3.0/24 is subnetted, 1 subnets
D        192.168.3.0 [90/2575360] via 10.255.12.2, 00:03:05, GigabitEthernet1.20
```

```text
R2# show bfd neighbors vrf BLUE

IPv4 Sessions
NeighAddr                              LD/RD         RH/RS     State     Int
10.255.12.1                             3/1          Up        Up        Gi1.10
10.255.23.2                             1/1          Up        Up        Gi2.10
```

## 11. Troubleshooting Scenarios

Answer key for the start state:

| # | Device | Symptom | Evidence | Root cause | Fix |
|---|---|---|---|---|---|
| 1 | R2 | No RED adjacency R2–R3 in either AF | `show ip vrf interfaces RED` lacks Gi2.20; the interface is in the global table | `vrf forwarding RED` missing on Gi2.20 | Add it, then re-enter `ip address 10.255.23.1 255.255.255.252` and both IPv6 addresses |
| 2 | R3 | RED IPv4 still down after fix 1 | `show eigrp protocols vrf RED`: AS 21 on R3, AS 20 on R2 | Wrong AS in R3's RED IPv4 AF | Remove and re-create the AF with AS 20 |
| 3 | R2 | RED IPv6 has no neighbors anywhere on R2 | No `address-family ipv6 unicast vrf RED` under `router eigrp VRF-LAB` | IPv6 AF for RED never configured on the transit router | Add the AF with MD5 authentication and router ID 10.0.0.2 |
| 4 | R3 | BLUE IPv4 R2–R3 down, BLUE IPv6 up | Interface detail: MD5 on R3, HMAC-SHA-256 on R2; hello debug shows authentication failures | R3's BLUE IPv4 AF uses MD5 | `af-interface default` → `authentication mode hmac-sha-256 CHANGE_ME_LAB_ONLY` (and remove the key-chain line) |
| 5 | R1 | BLUE BFD session R1–R2 missing; failover would wait for the 15 s hold time | `show bfd neighbors vrf BLUE` on R2 shows only R3 | `bfd interval` missing on R1 Gi1.10 | Add `bfd interval 300 min_rx 300 multiplier 3` |

**Extra scenario — leaking by mistake.**
*Break:* on R3 move Loopback10 into RED (`vrf forwarding RED` on Lo10). IOS removes its addresses and refuses to re-add 192.168.3.1/24 because Lo20 already
owns that subnet in RED. *Lesson:* overlapping addressing is legal only across VRFs; inside one VRF the usual overlap check applies.

## 12. Final Solution

VRFs BLUE and RED with IPv4 and IPv6 AFs on all routers; one dot1Q subinterface per VRF per link; EIGRP named instance VRF-LAB with global AS 1 and per-VRF
AFs (BLUE AS 10 HMAC-SHA-256, RED AS 20 MD5) for IPv4 and IPv6; BFD on both ends of every VRF IPv4 adjacency.
Configs: [R1](configs/final/R1.cfg) · [R2](configs/final/R2.cfg) · [R3](configs/final/R3.cfg).

## 13. Lessons Learned

- Check VRF membership first (`show ip vrf interfaces`): an interface outside its VRF looks healthy in `show ip interface brief`.
- `vrf forwarding` removes the interface's IP addresses — re-enter them.
- Every VRF × address family is a separate EIGRP instance: AS, authentication and router ID are checked per instance.
- Use VRF-aware tools: `ping vrf`, `traceroute vrf`, `show ip route vrf`, `show bfd neighbors vrf`.
- BFD needs the interface interval and the EIGRP client on both ends.

> **ملاحظة:** في VRF-Lite كل VRF جدول توجيه مستقل؛ يمكن تكرار نفس العناوين في VRF مختلفة، لكن يجب تشغيل عائلة عناوين EIGRP منفصلة لكل VRF ولكل من IPv4 وIPv6.

## 14. Cleanup and Reset

1. `undebug all`.
2. Remove the lab: `no router eigrp VRF-LAB`, delete the subinterfaces (`no interface GigabitEthernet1.10` …), `no vrf definition BLUE`, `no vrf definition RED` and `no key chain RED-KEYS`.
3. To repeat the hunt: `write erase`, `reload` without saving and paste the `configs/initial` files.
4. GNS3: stop the nodes and delete the project, or rebuild it with `python3 tools/gns3_lab.py build ccnp-enterprise/enarsi/02-advanced-eigrp/labs/enarsi-lab-02-03-eigrp-vrf-lite-dual-stack-fault-hunt --replace`. CML: Stop → Wipe → Delete the lab.
