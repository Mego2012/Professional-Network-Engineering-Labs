# Lab 08-01 — VRF-Lite for Two Customers with GRE over IPsec and IPsec VTI

**Scope:** Exam — ENCOR 350-401 v1.2 (Virtualization: configure and verify VRF, GRE and IPsec tunnelling)

| Item | Value |
|---|---|
| Lab ID | `encor-lab-08-01-vrf-lite-gre-ipsec-vti` |
| Track / Module | CCNP ENCOR — [08 Virtualization: VRF, GRE, IPsec, LISP and VXLAN](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 120 minutes |
| Platforms | GNS3, EVE-NG, CML |
| Requirements | Cisco IOSv 15.9(3)M with crypto (CML reference image or own licensed copy); VPCS (free) |
| Image | Cisco IOSv 15.9(3)M (all routers; includes the crypto feature set); VPCS hosts |
| Exam mapping | ENCOR 350-401 v1.2 — Virtualization: data path virtualization (VRF, GRE and IPsec tunnelling) |
| Validation status | Static review — configurations checked by `tools/lint_configs.py`, not executed on an emulator |

## 1. Objective

- Create two VRFs (CUST-A, CUST-B) on each site router and place overlapping customer LANs in them.
- Build a GRE tunnel for CUST-A and protect it with IPsec (`tunnel protection`, transport mode).
- Build a native IPsec static VTI for CUST-B (`tunnel mode ipsec ipv4`, tunnel mode).
- Keep the Internet underlay in the global routing table and run a separate OSPF process per VRF over the tunnels.
- Verify isolation: identical addresses in both VRFs, no leakage between customers or into the global table.

## 2. Scenario

A managed-service provider shares one router at its head office (HQ-R1) and one
at a branch (BR1-R1) between two customers. Both customers use 10.0.10.0/24 at
HQ and 10.1.10.0/24 at the branch — the address plans overlap completely. The
only connectivity between the sites is the Internet (simulated by router INET).
Customer A's application needs multicast-capable transport later, so it gets
GRE over IPsec; customer B only needs unicast IPv4 and gets a lighter static VTI.
Both tunnels must be encrypted with AES-256.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| HQ-R1 | HQ site router, VRF-Lite, tunnel head-end | IOSv 15.9 | 1 |
| BR1-R1 | Branch site router, VRF-Lite | IOSv 15.9 | 1 |
| INET | Simulated Internet (global routing only) | IOSv 15.9 | 1 |
| PC-A1, PC-B1 | HQ hosts of customers A and B | VPCS | 2 |
| PC-A2, PC-B2 | Branch hosts of customers A and B | VPCS | 2 |

## 4. Topology

```mermaid
flowchart LR
    PCA1["PC-A1 10.0.10.10<br/>(CUST-A)"] -- "Gi0/2" --- HQ
    PCB1["PC-B1 10.0.10.10<br/>(CUST-B)"] -- "Gi0/3" --- HQ
    HQ["HQ-R1<br/>Lo100 198.51.100.1"] -- "Gi0/0 — Gi0/0<br/>203.0.113.0/30" --- INET["INET"]
    INET -- "Gi0/1 — Gi0/0<br/>203.0.113.4/30" --- BR["BR1-R1<br/>Lo100 198.51.100.2"]
    BR -- "Gi0/2" --- PCA2["PC-A2 10.1.10.10<br/>(CUST-A)"]
    BR -- "Gi0/3" --- PCB2["PC-B2 10.1.10.10<br/>(CUST-B)"]
    HQ -. "Tunnel10 GRE/IPsec, VRF CUST-A<br/>172.16.10.0/30, Gi0/0 ↔ Gi0/0" .- BR
    HQ -. "Tunnel20 IPsec VTI, VRF CUST-B<br/>172.16.20.0/30, Lo100 ↔ Lo100" .- BR
```

## 5. IP Addressing Table

| Device | Interface | VRF | IPv4 | Description |
|---|---|---|---|---|
| HQ-R1 | Lo0 | global | 10.0.0.1/32 | Management |
| HQ-R1 | Gi0/0 | global | 203.0.113.1/30 | Internet underlay, Tunnel10 source |
| HQ-R1 | Lo100 | global | 198.51.100.1/32 | Tunnel20 source |
| HQ-R1 | Gi0/2 | CUST-A | 10.0.10.1/24 | Customer A HQ LAN |
| HQ-R1 | Gi0/3 | CUST-B | 10.0.10.254/24 | Customer B HQ LAN (same subnet as CUST-A) |
| HQ-R1 | Tunnel10 | CUST-A | 172.16.10.1/30 | GRE over IPsec to BR1-R1 |
| HQ-R1 | Tunnel20 | CUST-B | 172.16.20.1/30 | IPsec VTI to BR1-R1 |
| BR1-R1 | Lo0 | global | 10.1.0.1/32 | Management |
| BR1-R1 | Gi0/0 | global | 203.0.113.5/30 | Internet underlay, Tunnel10 source |
| BR1-R1 | Lo100 | global | 198.51.100.2/32 | Tunnel20 source |
| BR1-R1 | Gi0/2 | CUST-A | 10.1.10.1/24 | Customer A branch LAN |
| BR1-R1 | Gi0/3 | CUST-B | 10.1.10.254/24 | Customer B branch LAN (same subnet as CUST-A) |
| BR1-R1 | Tunnel10 | CUST-A | 172.16.10.2/30 | GRE over IPsec to HQ-R1 |
| BR1-R1 | Tunnel20 | CUST-B | 172.16.20.2/30 | IPsec VTI to HQ-R1 |
| INET | Gi0/0 | global | 203.0.113.2/30 | To HQ-R1 |
| INET | Gi0/1 | global | 203.0.113.6/30 | To BR1-R1 |
| PC-A1 / PC-B1 | eth0 | — | 10.0.10.10/24, gw 10.0.10.1 (A) / 10.0.10.254 (B) | HQ hosts — identical host addresses |
| PC-A2 / PC-B2 | eth0 | — | 10.1.10.10/24, gw 10.1.10.1 (A) / 10.1.10.254 (B) | Branch hosts — identical host addresses |

| VRF | RD | OSPF process / router ID (HQ-R1, BR1-R1) |
|---|---|---|
| CUST-A | 65001:10 | `router ospf 10 vrf CUST-A` — 10.0.0.11, 10.1.0.11 |
| CUST-B | 65001:20 | `router ospf 20 vrf CUST-B` — 10.0.0.21, 10.1.0.21 |

## 6. VLAN Table

Not applicable — each customer LAN is a dedicated routed interface; segmentation is done at Layer 3 with VRFs, not VLANs.

## 7. Configuration Files

| Device | Final solution |
|---|---|
| HQ-R1 | [configs/final/HQ-R1.cfg](configs/final/HQ-R1.cfg) |
| BR1-R1 | [configs/final/BR1-R1.cfg](configs/final/BR1-R1.cfg) |
| INET | [configs/final/INET.cfg](configs/final/INET.cfg) |

Machine-readable topology: [lab.yaml](lab.yaml).

## 8. Implementation Steps

**Task 1 — Underlay (global table)**

INET routes between the two /30s and has static routes to both Lo100 addresses.
HQ-R1 and BR1-R1 use a static default route to INET. Verify
`ping 198.51.100.2 source Loopback100` from HQ-R1 before building tunnels.

**Task 2 — VRFs and customer interfaces (both sites)**

```text
vrf definition CUST-A
 rd 65001:10
 address-family ipv4
 exit-address-family
vrf definition CUST-B
 rd 65001:20
 address-family ipv4
 exit-address-family
interface GigabitEthernet0/2
 vrf forwarding CUST-A
 ip address 10.0.10.1 255.255.255.0
interface GigabitEthernet0/3
 vrf forwarding CUST-B
 ip address 10.0.10.254 255.255.255.0
```

Both customers use the same subnet and the same host addresses (10.0.10.10).
IOS would even accept the *identical* gateway address on both interfaces because
they are in different VRFs; the lab gives CUST-B the .254 gateway only so that
the repository's config linter (which is not VRF-aware) does not flag a
duplicate address, and so captures are easier to read.

**Task 3 — IKE phase 1 (both sites)**

```text
crypto isakmp policy 10
 encryption aes 256
 hash sha256
 authentication pre-share
 group 14
crypto isakmp key CHANGE_ME_LAB_ONLY address 203.0.113.5     ! BR1-R1 uses 203.0.113.1
crypto isakmp key CHANGE_ME_LAB_ONLY address 198.51.100.2    ! BR1-R1 uses 198.51.100.1
```

**Task 4 — IPsec profiles (both sites)**

```text
crypto ipsec transform-set TS-GRE esp-aes 256 esp-sha256-hmac
 mode transport
crypto ipsec transform-set TS-VTI esp-aes 256 esp-sha256-hmac
 mode tunnel
crypto ipsec profile PROF-GRE
 set transform-set TS-GRE
crypto ipsec profile PROF-VTI
 set transform-set TS-VTI
```

**Task 5 — Tunnel10: GRE over IPsec in VRF CUST-A**

```text
interface Tunnel10
 vrf forwarding CUST-A
 ip address 172.16.10.1 255.255.255.252
 ip mtu 1400
 ip tcp adjust-mss 1360
 tunnel source GigabitEthernet0/0
 tunnel destination 203.0.113.5
 tunnel protection ipsec profile PROF-GRE
```

`vrf forwarding` puts the tunnel's *overlay* (inner) traffic in CUST-A; the
tunnel source and destination are still resolved in the global table because no
`tunnel vrf` command is used.

**Task 6 — Tunnel20: static VTI in VRF CUST-B**

```text
interface Tunnel20
 vrf forwarding CUST-B
 ip address 172.16.20.1 255.255.255.252
 ip mtu 1400
 ip tcp adjust-mss 1360
 tunnel source Loopback100
 tunnel mode ipsec ipv4
 tunnel destination 198.51.100.2
 tunnel protection ipsec profile PROF-VTI
```

Using different tunnel sources gives each tunnel its own IKE peer and IPsec
selectors, so the GRE and VTI SAs never compete for the same address pair.

**Task 7 — Per-VRF OSPF**

```text
router ospf 10 vrf CUST-A
 router-id 10.0.0.11
 passive-interface GigabitEthernet0/2
 network 10.0.10.0 0.0.0.255 area 0
 network 172.16.10.0 0.0.0.3 area 0
router ospf 20 vrf CUST-B
 router-id 10.0.0.21
 passive-interface GigabitEthernet0/3
 network 10.0.10.0 0.0.0.255 area 0
 network 172.16.20.0 0.0.0.3 area 0
```

## 9. Verification

| Command | Device | What it proves |
|---|---|---|
| `show vrf` | HQ-R1 | CUST-A: Gi0/2, Tu10; CUST-B: Gi0/3, Tu20 |
| `show ip route vrf CUST-A` | HQ-R1 | `O 10.1.10.0/24 via 172.16.10.2, Tunnel10` |
| `show ip route vrf CUST-B` | HQ-R1 | `O 10.1.10.0/24 via 172.16.20.2, Tunnel20` |
| `show ip route` | HQ-R1 | Global table has only underlay routes — no 10.0.10.0/24 |
| `show interfaces Tunnel10 \| include protocol\|Tunnel` | HQ-R1 | Tunnel protocol/transport GRE/IP, protection PROF-GRE |
| `show interfaces Tunnel20 \| include protocol\|Tunnel` | HQ-R1 | Tunnel protocol/transport IPSEC/IP |
| `show crypto isakmp sa` | HQ-R1 | Two SAs in `QM_IDLE`, one per peer address |
| `show crypto ipsec sa interface Tunnel10` | HQ-R1 | Transport mode, encaps/decaps increasing |
| `show crypto session` | HQ-R1 | Both sessions UP-ACTIVE |
| PC-A1 `ping 10.1.10.10` | PC-A1 | Reaches PC-A2 only (CUST-A) |
| PC-B1 `ping 10.1.10.10` | PC-B1 | Reaches PC-B2 only (CUST-B) |

## 10. Expected Output

Representative output:

```text
HQ-R1# show vrf
  Name                             Default RD            Protocols   Interfaces
  CUST-A                           65001:10              ipv4        Gi0/2
                                                                     Tu10
  CUST-B                           65001:20              ipv4        Gi0/3
                                                                     Tu20
```

```text
HQ-R1# show ip route vrf CUST-B

Routing Table: CUST-B
Gateway of last resort is not set

      10.0.0.0/8 is variably subnetted, 3 subnets, 2 masks
C        10.0.10.0/24 is directly connected, GigabitEthernet0/3
L        10.0.10.254/32 is directly connected, GigabitEthernet0/3
O        10.1.10.0/24 [110/1001] via 172.16.20.2, 00:03:12, Tunnel20
      172.16.0.0/16 is variably subnetted, 2 subnets, 2 masks
C        172.16.20.0/30 is directly connected, Tunnel20
L        172.16.20.1/32 is directly connected, Tunnel20
```

```text
HQ-R1# show crypto isakmp sa
IPv4 Crypto ISAKMP SA
dst             src             state          conn-id status
203.0.113.5     203.0.113.1     QM_IDLE           1001 ACTIVE
198.51.100.2    198.51.100.1    QM_IDLE           1002 ACTIVE
```

```text
HQ-R1# show crypto ipsec sa interface Tunnel10 | include local ident|remote ident|pkts|mode
   local  ident (addr/mask/prot/port): (203.0.113.1/255.255.255.255/47/0)
   remote ident (addr/mask/prot/port): (203.0.113.5/255.255.255.255/47/0)
    #pkts encaps: 214, #pkts encrypt: 214, #pkts digest: 214
    #pkts decaps: 209, #pkts decrypt: 209, #pkts verify: 209
        in use settings ={Transport, }
```

The GRE proxy identity is protocol 47 between the two physical addresses; the
VTI SA (Tunnel20) shows `0.0.0.0/0.0.0.0/0/0` selectors and `{Tunnel, }` mode.

## 11. Troubleshooting Scenarios

**Fault A — Interface lost its address after VRF assignment**

- *Break it:* on BR1-R1 `interface Gi0/3` → `no vrf forwarding CUST-B` then `vrf forwarding CUST-B` (without re-adding the IP).
- *Symptoms:* IOS prints `% Interface GigabitEthernet0/3 IPv4 disabled and address(es) removed due to enabling VRF CUST-B`; PC-B2 cannot reach its gateway.
- *Diagnose:* `show ip interface brief` — Gi0/3 unassigned.
- *Fix:* `ip address 10.1.10.254 255.255.255.0`.

**Fault B — IKE phase 1 mismatch**

- *Break it:* on BR1-R1 `crypto isakmp policy 10` → `group 5` (an obsolete group, deliberately mismatched).
- *Symptoms:* both tunnels go down for traffic; `show crypto isakmp sa` shows `MM_NO_STATE`; customers lose inter-site connectivity; OSPF neighbours over Tu10 and Tu20 drop.
- *Diagnose:* `debug crypto isakmp` → `atts are not acceptable`; compare `show crypto isakmp policy` on both sides.
- *Fix:* restore `group 14` (and never use DH group 5 in production).

**Fault C — Recursive routing on the GRE tunnel**

- *Break it:* add Tunnel10 to a global OSPF process and advertise 203.0.113.0/30 into it on both routers, while also removing the static default on BR1-R1.
- *Symptoms:* Tunnel10 flaps with `%TUN-5-RECURDOWN: Tunnel10 temporarily disabled due to recursive routing`.
- *Diagnose:* `show ip route 203.0.113.1` on BR1-R1 points out Tunnel10.
- *Fix:* keep the underlay in static/global routing and run OSPF only inside the VRFs over the tunnels (as in the final configs).

**Fault D — Pre-shared key mismatch for one peer**

- *Break it:* on BR1-R1 change the key for address 198.51.100.1 to a different lab value.
- *Symptoms:* CUST-A works; CUST-B fails. `%CRYPTO-4-IKMP_BAD_MESSAGE: IKE message from 198.51.100.1 failed its sanity check or is malformed` appears.
- *Diagnose:* `show crypto isakmp sa` — 198.51.100.x pair stuck in `MM_KEY_EXCH`.
- *Fix:* configure the same key (CHANGE_ME_LAB_ONLY placeholder) on both sides.

## 12. Final Solution

Each site router holds two VRFs with overlapping LANs. CUST-A uses Tunnel10
(GRE, sourced from Gi0/0, protected by an IPsec transport-mode profile); CUST-B
uses Tunnel20 (static IPsec VTI, sourced from Lo100, tunnel mode). IKEv1 phase 1
uses AES-256/SHA-256/DH 14 with per-peer pre-shared keys. OSPF processes 10 and
20 run inside the VRFs; the Internet underlay uses static routes in the global
table. Configs: [HQ-R1](configs/final/HQ-R1.cfg) · [BR1-R1](configs/final/BR1-R1.cfg) ·
[INET](configs/final/INET.cfg).

## 13. Lessons Learned

- `vrf forwarding` on a tunnel puts the overlay in the VRF; the transport stays global unless `tunnel vrf` (front-door VRF) is configured.
- GRE over IPsec supports multicast and non-IP payloads; a VTI is simpler and lighter for unicast IPv4.
- Route-based VPNs (tunnel protection/VTI) remove crypto ACL maintenance and let IGPs run over the tunnel.
- Always set `ip mtu` and `ip tcp adjust-mss` on encrypted tunnels.
- Keep underlay and overlay routing separate to avoid recursive routing.

> **ملاحظة:** الأمر `vrf forwarding` على واجهة النفق يضع حركة العملاء داخل الـ VRF، بينما يبقى عنوان مصدر ووجهة النفق في جدول التوجيه العام.

## 14. Cleanup and Reset

- On HQ-R1 and BR1-R1 remove the overlay first: `no interface Tunnel10`, `no interface Tunnel20`, `no router ospf 10 vrf CUST-A`, `no router ospf 20 vrf CUST-B`.
- Remove crypto objects: `no crypto ipsec profile PROF-GRE`, `no crypto ipsec profile PROF-VTI`, both transform sets, `no crypto isakmp policy 10` and the per-peer `crypto isakmp key` lines; then `clear crypto session`.
- Remove the VRFs last (`no vrf definition CUST-A`, `no vrf definition CUST-B`) — this also deletes the LAN interface addresses.
- Alternatively `write erase` and `reload` each router, or delete the GNS3/EVE-NG/CML project to free host resources.
